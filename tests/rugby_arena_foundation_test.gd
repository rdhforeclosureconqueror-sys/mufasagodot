extends SceneTree

const PlayerScript = preload("res://player.gd")
const GymScript = preload("res://gym_environment.gd")
const PreviewScript = preload("res://scripts/games/rugby_arena_foundation.gd")

var failures: Array[String] = []
var player: GymPlayerController
var preview: Node3D

func _initialize() -> void:
	var scene := Node3D.new()
	scene.name = "RugbyArenaTestScene"
	root.add_child(scene)
	current_scene = scene

	player = PlayerScript.new()
	player.name = "player"
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.5
	collision.shape = capsule
	player.add_child(collision)
	var spring_arm := SpringArm3D.new()
	spring_arm.name = "SpringArm3D"
	player.add_child(spring_arm)
	var agent := NavigationAgent3D.new()
	agent.name = "NavigationAgent3D"
	player.add_child(agent)
	var avatar_anchor := Node3D.new()
	avatar_anchor.name = "avataranchor"
	player.add_child(avatar_anchor)
	scene.add_child(player)

	preview = PreviewScript.new()
	scene.add_child(preview)
	call_deferred("_run")

func _run() -> void:
	_expect(preview.get_node_or_null("RugbyField/Turf") is StaticBody3D, "solid turf exists")
	_expect(preview.get_node_or_null("RugbyField/RugbyReturnGate") is Area3D, "return portal exists")
	var balls: Array[RigidBody3D] = []
	var batches := 0
	var instances := 0
	for child in preview.get_node("RugbyField").get_children():
		if child is RigidBody3D:
			balls.append(child)
			_expect(child.get_child(1) is CollisionShape3D, "ball collision exists")
			var hull := (child.get_child(1) as CollisionShape3D).shape as ConvexPolygonShape3D
			_expect(hull != null and hull.points.size() == 42, "bounded ball collision complexity")
			_expect(absf(child.mass - 0.43) < 0.001, "ball mass")
		if child is MultiMeshInstance3D:
			batches += 1
			instances += child.multimesh.instance_count
			_expect(child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "stadium shadows disabled")
	_expect(balls.size() == 3, "three physical rugby balls")
	_expect(batches == 3 and instances == 60, "stadium geometry preserved in three batches")
	var uprights := 0
	var crossbars := 0
	for child in preview.get_node("RugbyField").get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			if child.mesh.size.is_equal_approx(Vector3(0.12, 6, 0.12)):
				uprights += 1
			if child.mesh.size.is_equal_approx(Vector3(5.6, 0.12, 0.12)):
				crossbars += 1
	_expect(uprights == 4 and crossbars == 2, "two complete H posts")
	var floor := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(18, 0.24, 14)
	collision.shape = shape
	collision.position.y = -0.12
	floor.add_child(collision)
	current_scene.add_child(floor)
	for i in range(2):
		preview.enter_field(player)
		_expect(player.global_position.distance_to(Vector3(0, 0.76, -179)) < 0.001, "field spawn")
		for frame in range(30):
			await physics_frame
		_expect(player.is_on_floor(), "avatar grounded on rugby turf")
		preview._return_to_rdh(player)
		_expect(player.global_position.distance_to(Vector3(-3.5, 0.76, -0.5)) < 0.001, "return spawn")
		for frame in range(30):
			await physics_frame
		_expect(player.is_on_floor(), "avatar grounded after RDH return")
	for frame in range(60):
		await physics_frame
	for ball in balls:
		_expect(ball.global_position.y > 0.05 and ball.global_position.y < 0.5, "ball rests above turf")
	preview.enter_field(player)
	_expect(preview._nearest_loose_ball() == null, "no pickup from distance")
	player.global_position = balls[0].global_position + Vector3(0, 0.65, 0.8)
	preview._pickup_nearest()
	_expect(preview.held_ball == balls[0] and balls[0].freeze, "explicit pickup freezes nearest ball")
	_expect(balls[0].collision_layer == 0 and balls[0].collision_mask == 0, "held ball collision disabled")
	preview._pickup_nearest()
	_expect(preview.held_ball == balls[0] and not balls[1].freeze, "single possession")
	player.global_position += Vector3(2, 0, 0)
	preview._update_held_ball()
	_expect(balls[0].global_position.distance_to(player.global_position) < 1.0, "held ball follows avatar")
	preview._return_to_rdh(player)
	_expect(preview.held_ball == null and not balls[0].freeze and balls[0].collision_layer != 0, "return releases ball and restores collision")
	var host := GymScript.new()
	var visual := Node3D.new()
	var hidden := Node3D.new()
	hidden.visible = false
	visual.add_child(hidden)
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visual.add_child(viewport)
	var nav := NavigationRegion3D.new()
	visual.add_child(nav)
	host._suspend_room_node(visual)
	_expect(not visual.visible and visual.process_mode == Node.PROCESS_MODE_DISABLED, "inactive room hidden and disabled")
	_expect(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "inactive mirror disabled")
	_expect(not nav.enabled, "inactive navigation disabled")
	host._restore_room_nodes(visual)
	_expect(visual.visible and not hidden.visible, "original visibility restored")
	_expect(visual.process_mode == Node.PROCESS_MODE_INHERIT, "original process mode restored")
	_expect(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and nav.enabled, "viewport and navigation restored")
	visual.free()
	host.free()
	# Exercise the real host and destination lifecycle, not just isolated helpers.
	floor.queue_free()
	preview.queue_free()
	await process_frame
	var integrated := GymScript.new()
	integrated.name = "GymEnvironment"
	current_scene.add_child(integrated)
	await process_frame
	_expect(not integrated._perf_enabled and not is_instance_valid(integrated._perf_label), "diagnostics disabled by default")
	integrated._perf_enabled = true
	var diagnostic_label := Label.new()
	current_scene.add_child(diagnostic_label)
	integrated._perf_label = diagnostic_label
	for sample in range(65):
		integrated._sample_performance(1.0 / 60.0)
	_expect(diagnostic_label.text.contains("RDH") and diagnostic_label.text.contains("FPS"), "diagnostics report room and frame rate")
	var reef := UnderwaterLearningPreview.new()
	current_scene.add_child(reef)
	await process_frame
	var reef_root := reef.get_node("UnderwaterLearningReef") as Node3D
	_expect(not reef_root.visible, "reef dormant on startup")
	for i in range(2):
		integrated._enter_rugby_arena(player)
		var arena := integrated.get("_rugby_arena") as Node3D
		_expect(integrated._performance_room() == "Rugby HQ" and integrated._perf_transition_ms >= 0, "rugby diagnostic room and timing")
		_expect(arena.visible and not reef_root.visible, "only rugby destination visible")
		_expect(not integrated.get_node("RubberFloor").visible, "RDH hidden in rugby")
		for frame in range(30):
			await physics_frame
		_expect(player.is_on_floor(), "integrated rugby grounding")
		arena.call("_return_to_rdh", player)
		for frame in range(30):
			await physics_frame
		_expect(player.is_on_floor() and not arena.visible, "integrated RDH return and rugby dormant")
		_expect(reef.enter_preview_for_test(), "reef entry succeeds")
		_expect(integrated._performance_room() == "Underwater", "reef diagnostic room")
		_expect(reef_root.visible and not arena.visible, "only reef destination visible")
		for frame in range(30):
			await physics_frame
		_expect(player.is_on_floor(), "integrated reef grounding")
		reef._return_to_gym()
		for frame in range(30):
			await physics_frame
		_expect(player.is_on_floor() and not reef_root.visible, "integrated reef return")
		_expect(integrated._performance_room() == "RDH", "diagnostics restore RDH room")
	if failures.is_empty():
		print("RUGBY_ARENA_TEST: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
