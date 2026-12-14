extends Node3D
# RA-01: separate field foundation; no changes to underwater learning.
const FIELD_ORIGIN := Vector3(0, 0, -200)
const FIELD_SIZE := Vector3(34, 0.3, 52)
var field: Node3D
var stadium_batches: Dictionary = {}
const PICKUP_RADIUS := 1.5
var balls: Array[RigidBody3D] = []
var carrier: GymPlayerController
var held_ball: RigidBody3D
var pickup_button: Button
var saved_layer: int
var saved_mask: int

func _ready() -> void:
	field = Node3D.new()
	field.name = "RugbyField"
	field.position = FIELD_ORIGIN
	add_child(field)
	var turf := StandardMaterial3D.new()
	turf.albedo_color = Color(0.10, 0.38, 0.16)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)
	var boundary := StandardMaterial3D.new()
	boundary.albedo_color = Color(0.10, 0.15, 0.12)
	_static_box("Turf", FIELD_SIZE, Vector3(0, -0.15, 0), turf, field)
	for x in [-17.0, 17.0]:
		_static_box("SideBoundary", Vector3(0.3, 1.2, 52), Vector3(x, 0.6, 0), boundary, field)
	for z in [-26.0, 26.0]:
		_static_box("EndBoundary", Vector3(34, 1.2, 0.3), Vector3(0, 0.6, z), boundary, field)
	for x in [-15.0, 15.0]:
		_visual_box("Touchline", Vector3(0.10, 0.015, 48), Vector3(x, 0.012, 0), white, field)
	for z in [-24.0, -19.0, 0.0, 19.0, 24.0]:
		_visual_box("FieldLine", Vector3(30, 0.015, 0.10), Vector3(0, 0.012, z), white, field)
	for z in [-19.0, 19.0]:
		for x in [-2.8, 2.8]:
			_visual_box("Upright", Vector3(0.12, 6, 0.12), Vector3(x, 3, z), white, field)
		_visual_box("Crossbar", Vector3(5.6, 0.12, 0.12), Vector3(0, 3, z), white, field)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-65, -25, 0)
	light.light_energy = 0.8
	field.add_child(light)
	_build_return_gate(white)
	_build_stadium()
	for pos in [Vector3(-5, 0.35, 12), Vector3(0, 0.35, 0), Vector3(5, 0.35, -12)]:
		_build_ball(pos)
	var hud := CanvasLayer.new()
	hud.layer = 8
	add_child(hud)
	pickup_button = Button.new()
	pickup_button.text = "Pick up"
	pickup_button.custom_minimum_size = Vector2(120, 48)
	hud.add_child(pickup_button)
	pickup_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	pickup_button.offset_left = -136
	pickup_button.offset_right = -16
	pickup_button.offset_top = -24
	pickup_button.offset_bottom = 24
	pickup_button.hide()
	pickup_button.pressed.connect(_pickup_nearest)

func _static_box(node_name: String, size: Vector3, pos: Vector3, material: Material, parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	parent.add_child(body)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body

func _visual_box(node_name: String, size: Vector3, pos: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.position = pos
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh_instance.mesh = mesh
	parent.add_child(mesh_instance)
	return mesh_instance


func enter_field(player: GymPlayerController) -> void:
	carrier = player
	player.stop_navigation()
	player.global_position = field.global_position + Vector3(0, 0.76, 21)
	player.velocity = Vector3.ZERO

func _build_return_gate(material: Material) -> void:
	var gate := Area3D.new()
	gate.name = "RugbyReturnGate"
	gate.position = Vector3(13, 0.1, 22)
	field.add_child(gate)
	_visual_box("ReturnPad", Vector3(2, 0.1, 2), Vector3.ZERO, material, gate)
	var label := Label3D.new()
	label.text = "RETURN TO RDH"
	label.position.y = 2
	label.font_size = 64
	label.pixel_size = 0.004
	gate.add_child(label)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, 2, 2)
	collision.shape = shape
	collision.position.y = 1
	gate.add_child(collision)
	gate.body_entered.connect(_return_to_rdh, CONNECT_DEFERRED)

func _return_to_rdh(body: Node3D) -> void:
	if not body is GymPlayerController:
		return
	var player := body as GymPlayerController
	if player != carrier:
		return
	_release_possession()
	carrier = null
	pickup_button.hide()
	player.stop_navigation()
	var room_host := get_parent()
	if room_host.has_method("restore_rdh_from_rugby"):
		room_host.call("restore_rdh_from_rugby")
	player.global_position = Vector3(-3.5, 0.76, -0.5)
	player.velocity = Vector3.ZERO
	if room_host.has_method("suspend_rugby_after_return"):
		room_host.call("suspend_rugby_after_return")

func _build_stadium() -> void:
	var concrete := StandardMaterial3D.new()
	concrete.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	concrete.albedo_color = Color(0.16, 0.19, 0.23)
	var seats := StandardMaterial3D.new()
	seats.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seats.albedo_color = Color(0.05, 0.28, 0.19)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(0.85, 0.64, 0.18)
	for side in [-1, 1]:
		for tier in range(6):
			var h := float(tier + 1) * 0.65
			_stadium_box("SideStand", Vector3(1.5, h, 54), Vector3(side * (18.5 + tier * 1.5), h / 2, 0), concrete, field)
			_stadium_box("SeatRow", Vector3(1.2, 0.22, 53), Vector3(side * (18.5 + tier * 1.5), h + 0.12, 0), seats, field)
			_stadium_box("EndStand", Vector3(34, h, 1.5), Vector3(0, h / 2, side * (27.5 + tier * 1.5)), concrete, field)
			_stadium_box("EndSeatRow", Vector3(33, 0.22, 1.2), Vector3(0, h + 0.12, side * (27.5 + tier * 1.5)), seats, field)
		_stadium_box("StadiumWall", Vector3(1, 7, 72), Vector3(side * 28, 3.5, 0), concrete, field)
		_stadium_box("EndStadiumWall", Vector3(56, 7, 1), Vector3(0, 3.5, side * 37), concrete, field)
		for z in [-30, 30]:
			_stadium_box("FloodlightMast", Vector3(0.3, 12, 0.3), Vector3(side * 26, 6, z), concrete, field)
			_stadium_box("FloodlightPanel", Vector3(2.4, 0.7, 0.4), Vector3(side * 26, 12, z), gold, field)
	_flush_stadium_batches()
	var sign := Label3D.new()
	sign.text = "MILELE FIT RUGBY HQ"
	sign.font_size = 96
	sign.pixel_size = 0.012
	sign.modulate = Color(1, 0.82, 0.35)
	sign.position = Vector3(0, 5.8, -36.4)
	field.add_child(sign)

func _stadium_box(_node_name: String, size: Vector3, pos: Vector3, material: Material, _parent: Node3D) -> void:
	if not stadium_batches.has(material):
		stadium_batches[material] = []
	stadium_batches[material].append(Transform3D(Basis.from_scale(size), pos))

func _flush_stadium_batches() -> void:
	for material in stadium_batches:
		var transforms: Array = stadium_batches[material]
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = material
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		for i in range(transforms.size()):
			batch.set_instance_transform(i, transforms[i])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = batch
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		field.add_child(visual)
	stadium_batches.clear()

func _build_ball(pos: Vector3) -> void:
	var ball := RigidBody3D.new()
	ball.name = "RugbyBall"
	ball.position = pos
	ball.mass = 0.43
	ball.can_sleep = true
	var physics := PhysicsMaterial.new()
	physics.friction = 0.65
	physics.bounce = 0.35
	ball.physics_material_override = physics
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.radius = 0.095
	mesh.height = 0.29
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.93, 0.85)
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(visual)
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for latitude in range(1, 6):
		var angle := PI * float(latitude) / 6.0
		for longitude in range(8):
			var azimuth := TAU * float(longitude) / 8.0
			points.append(Vector3(0.095 * sin(angle) * cos(azimuth), 0.145 * cos(angle), 0.095 * sin(angle) * sin(azimuth)))
	points.append(Vector3(0, 0.145, 0))
	points.append(Vector3(0, -0.145, 0))
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	ball.add_child(collision)
	field.add_child(ball)
	ball.rotation.z = PI / 2
	balls.append(ball)

func _nearest_loose_ball() -> RigidBody3D:
	if not is_instance_valid(carrier) or is_instance_valid(held_ball):
		return null
	var nearest: RigidBody3D
	var distance := PICKUP_RADIUS
	for ball in balls:
		if not is_instance_valid(ball):
			continue
		var gap := carrier.global_position.distance_to(ball.global_position)
		if gap <= distance:
			distance = gap
			nearest = ball
	return nearest

func _pickup_nearest() -> void:
	var ball := _nearest_loose_ball()
	if ball == null:
		return
	held_ball = ball
	saved_layer = ball.collision_layer
	saved_mask = ball.collision_mask
	ball.freeze = true
	ball.collision_layer = 0
	ball.collision_mask = 0
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	_update_held_ball()
	pickup_button.hide()

func _update_held_ball() -> void:
	if not is_instance_valid(held_ball) or not is_instance_valid(carrier):
		return
	# Match the visible avatar's +Z facing axis, including stationary turns.
	var direction := carrier.global_transform.basis * (Basis(Vector3.UP, carrier._visual_facing_yaw()) * Vector3.BACK)
	direction.y = 0
	held_ball.global_position = carrier.global_position + direction.normalized() * 0.48 + Vector3(0, 0.35, 0)

func _release_possession() -> void:
	if not is_instance_valid(held_ball):
		return
	# Separate the released ball from the avatar before restoring collision.
	if is_instance_valid(carrier):
		var direction := held_ball.global_position - carrier.global_position
		direction.y = 0
		held_ball.global_position = carrier.global_position + direction.normalized() * 0.9
	held_ball.collision_layer = saved_layer
	held_ball.collision_mask = saved_mask
	held_ball.freeze = false
	held_ball.sleeping = false
	held_ball = null

func _physics_process(_delta: float) -> void:
	if is_instance_valid(held_ball):
		_update_held_ball()
	if is_instance_valid(pickup_button):
		pickup_button.visible = _nearest_loose_ball() != null
