extends Node3D

const BRAND_RED := Color(0.92, 0.06, 0.08)
const CHARCOAL := Color(0.035, 0.04, 0.05)
const RUBBER := Color(0.055, 0.06, 0.07)
const WALL := Color(0.72, 0.74, 0.76)
const STEEL := Color(0.14, 0.16, 0.18)

var status_label: Label
var phase_label: Label
var mirror_viewport: SubViewport

var _community_lounge := false
var _rugby_den := false
var _perf_label: Label
var _perf_elapsed := 0.0
var _perf_frames := 0
var _perf_worst_ms := 0.0
var _perf_room := ""
var _perf_enabled := false
var _perf_transition_start := 0
var _perf_transition_ms := -1

func _setup_performance_monitor() -> void:
	if not OS.has_feature("web"):
		return
	_perf_enabled = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('perf') || ''")) == "1"
	if not _perf_enabled:
		return
	var layer := CanvasLayer.new()
	layer.name = "LocalPerformanceMonitor"
	layer.layer = 90
	get_parent().add_child.call_deferred(layer)
	_perf_label = Label.new()
	_perf_label.position = Vector2(12, 80)
	_perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_label.add_theme_font_size_override("font_size", 14)
	_perf_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_perf_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_perf_label)

func _performance_room() -> String:
	if _community_lounge:
		return "Community"
	if not _rdh_suspended:
		return "Rugby Den" if _rugby_den else "RDH"
	if is_instance_valid(_rugby_arena) and _rugby_arena.visible:
		return "Rugby HQ"
	return "Underwater"

func _begin_performance_transition() -> void:
	if _perf_enabled:
		_perf_transition_start = Time.get_ticks_usec()

func _finish_performance_transition() -> void:
	if _perf_enabled and _perf_transition_start > 0:
		_perf_transition_ms = int((Time.get_ticks_usec() - _perf_transition_start) / 1000.0)
		_perf_transition_start = 0

func _sample_performance(delta: float) -> void:
	if not _perf_enabled or not is_instance_valid(_perf_label):
		return
	var room := _performance_room()
	if room != _perf_room:
		_perf_room = room
		_perf_elapsed = 0.0
		_perf_frames = 0
		_perf_worst_ms = 0.0
	_perf_elapsed += delta
	_perf_frames += 1
	_perf_worst_ms = maxf(_perf_worst_ms, delta * 1000.0)
	if _perf_elapsed < 1.0:
		return
	var fps := float(_perf_frames) / _perf_elapsed
	_perf_label.text = "%s | %.1f FPS | %.1f ms avg | %.1f ms worst\nDraw calls: %d | Render objects: %d | Switch CPU: %s" % [room, fps, 1000.0 / fps, _perf_worst_ms, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), "n/a" if _perf_transition_ms < 0 else "%d ms" % _perf_transition_ms]
	_perf_elapsed = 0.0
	_perf_frames = 0
	_perf_worst_ms = 0.0


func _ready() -> void:
	if OS.has_feature("web"):
		var requested_room := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('room') || ''"))
		_community_lounge = requested_room == "community"
		_rugby_den = requested_room == "rugby_den"
	_build_environment()
	_setup_performance_monitor()
	if _community_lounge:
		_build_community_art.call_deferred()
		_build_rdh_elevator()
		return
	if _rugby_den:
		_build_rugby_den_identity.call_deferred()
	_load_rdh_gallery.call_deferred()
	_build_rdh_rugby_portal()
	_build_rdh_elevator()

func _material(color: Color, metallic := 0.0, roughness := 0.7, emission := Color.BLACK, emission_energy := 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = emission_energy
	return material

func _box(node_name: String, size: Vector3, pos: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	parent.add_child(mesh_instance)
	return mesh_instance

func _cylinder(node_name: String, radius: float, height: float, pos: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	parent.add_child(mesh_instance)
	return mesh_instance

func _sphere(node_name: String, radius: float, pos: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	parent.add_child(mesh_instance)
	return mesh_instance

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "GymWorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.028, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.52, 0.60)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)

	var floor_material := _material(RUBBER, 0.0, 0.93)
	var floor_body := StaticBody3D.new()
	floor_body.name = "RubberFloor"
	floor_body.add_to_group("pocketpt_floor_collision")
	add_child(floor_body)
	_box("FloorMesh", Vector3(18.0, 0.24, 14.0), Vector3(0, -0.12, 0), floor_material, floor_body)
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(18.0, 0.24, 14.0)
	floor_collision.shape = floor_shape
	floor_collision.position = Vector3(0, -0.12, 0)
	floor_body.add_child(floor_collision)

	var stripe_material := _material(Color(0.095, 0.10, 0.115), 0.0, 0.88)
	for x in range(-8, 9):
		if x % 2 == 0:
			_box("FloorMatStripe_%d" % x, Vector3(0.025, 0.008, 13.5), Vector3(float(x), 0.01, 0), stripe_material)

	var ceiling_material := _material(CHARCOAL, 0.15, 0.82)
	_box("CharcoalCeiling", Vector3(18.0, 0.25, 14.0), Vector3(0, 5.9, 0), ceiling_material)
	var wall_material := _material(WALL, 0.0, 0.78)
	_box("BrandWall", Vector3(18.0, 6.0, 0.25), Vector3(0, 2.9, -7.0), wall_material)
	_box("RightWall", Vector3(0.25, 6.0, 14.0), Vector3(9.0, 2.9, 0), wall_material)
	var entry_material := _material(Color(0.60, 0.62, 0.65), 0.0, 0.75)
	if OS.has_feature("web"):
		for section in [Vector3(-6.15, 5.7, 0), Vector3(4.35, 9.3, 0)]:
			_box("EntryWallSide", Vector3(section.y, 6.0, 0.25), Vector3(section.x, 2.9, 7.0), entry_material)
			_add_boundary_collision("EntryWallSideCollision", Vector3(section.y, 6.0, 0.25), Vector3(section.x, 2.9, 7.0))
		_box("EntryLintel", Vector3(3.0, 3.1, 0.25), Vector3(-1.8, 4.35, 7.0), entry_material)
	else:
		_box("EntryWall", Vector3(18.0, 6.0, 0.25), Vector3(0, 2.9, 7.0), entry_material)
		_add_boundary_collision("EntryWallCollision", Vector3(18.0, 6.0, 0.25), Vector3(0, 2.9, 7.0))
	_add_boundary_collision("BrandWallCollision", Vector3(18.0, 6.0, 0.25), Vector3(0, 2.9, -7.0))
	_add_boundary_collision("RightWallCollision", Vector3(0.25, 6.0, 14.0), Vector3(9.0, 2.9, 0))
	_add_boundary_collision("MirrorWallCollision", Vector3(0.25, 6.0, 14.0), Vector3(-9.0, 2.9, 0))
	_build_navigation_region()

	_build_ceiling_lights()
	if _community_lounge:
		_box("CommunityLeftWall", Vector3(0.25, 6.0, 14.0), Vector3(-9, 2.9, 0), wall_material)
		_build_camera()
		return
	_build_mirror_wall()
	_build_brand_wall()
	_build_test_zone()
	_build_power_rack(Vector3(5.9, 0, -3.7))
	_build_bench(Vector3(5.9, 0, -1.0))
	_build_dumbbell_rack(Vector3(5.9, 0, 3.0))
	_build_mat_area(Vector3(2.6, 0, 3.7))
	_build_scoreboard()
	_build_camera()

func _build_ceiling_lights() -> void:
	var panel_material := _material(Color(0.9, 0.94, 1.0), 0.0, 0.15, Color(0.9, 0.95, 1.0), 5.0)
	for x in [-5.5, 0.0, 5.5]:
		for z in [-3.8, 0.0, 3.8]:
			_box("CeilingLight", Vector3(2.6, 0.08, 0.65), Vector3(x, 5.72, z), panel_material)
			var light := OmniLight3D.new()
			light.name = "CeilingOmni"
			light.position = Vector3(x, 5.45, z)
			light.light_color = Color(0.86, 0.91, 1.0)
			light.light_energy = 1.45
			light.omni_range = 7.0
			light.shadow_enabled = x == 0.0 and z == 0.0
			add_child(light)

	var key := DirectionalLight3D.new()
	key.name = "GymKeyLight"
	key.rotation_degrees = Vector3(-55, -25, 0)
	key.light_color = Color(1.0, 0.93, 0.86)
	key.light_energy = 0.65
	key.shadow_enabled = true
	add_child(key)

func _build_mirror_wall() -> void:
	var mirror_frame := Node3D.new()
	mirror_frame.name = "MirrorWall"
	add_child(mirror_frame)
	var frame_mat := _material(Color(0.035, 0.04, 0.045), 0.75, 0.22)
	var mirror_mat := _material(Color(0.52, 0.60, 0.68), 0.9, 0.08)

	mirror_viewport = SubViewport.new()
	mirror_viewport.name = "MirrorViewport"
	mirror_viewport.size = Vector2i(1024, 512)
	mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror_viewport.transparent_bg = false
	mirror_viewport.own_world_3d = false
	add_child(mirror_viewport)
	var mirror_camera := Camera3D.new()
	mirror_camera.name = "MirrorCamera"
	mirror_camera.position = Vector3(-6.4, 2.0, 4.2)
	mirror_camera.look_at_from_position(mirror_camera.position, Vector3(0, 0.75, 0), Vector3.UP)
	mirror_camera.fov = 48.0
	mirror_camera.cull_mask = 1
	mirror_viewport.add_child(mirror_camera)

	for panel_index in range(4):
		var z := -5.15 + panel_index * 3.45
		_box("MirrorFrame_%d" % panel_index, Vector3(0.16, 4.75, 3.35), Vector3(-8.86, 2.55, z), frame_mat, mirror_frame)
		var panel := _box("MirrorPanel_%d" % panel_index, Vector3(0.08, 4.55, 3.18), Vector3(-8.76, 2.55, z), mirror_mat, mirror_frame)
		panel.layers = 2

	# One functional live mirror surface spans the central panels.
	var live_surface := MeshInstance3D.new()
	live_surface.name = "LiveMirrorSurface"
	var quad := QuadMesh.new()
	quad.size = Vector2(6.65, 4.45)
	var live_mat := StandardMaterial3D.new()
	live_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	live_mat.albedo_texture = mirror_viewport.get_texture()
	live_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = live_mat
	live_surface.mesh = quad
	live_surface.position = Vector3(-8.69, 2.55, 0)
	live_surface.rotation_degrees = Vector3(0, 90, 0)
	live_surface.layers = 2
	mirror_frame.add_child(live_surface)

func _build_brand_wall() -> void:
	var backing := _box("BrandSignBacking", Vector3(8.2, 3.8, 0.16), Vector3(0, 3.0, -6.78), _material(Color(0.025, 0.028, 0.035), 0.25, 0.38))
	var accent := _box("BrandAccent", Vector3(8.4, 0.10, 0.09), Vector3(0, 0.98, -6.65), _material(BRAND_RED, 0.15, 0.3, BRAND_RED, 2.5))
	var label := Label3D.new()
	label.name = "UnleashDaBeastSign"
	label.text = "UNLEASH\nDA\nBEAST"
	label.font_size = 96
	label.outline_size = 12
	label.modulate = Color.WHITE
	label.outline_modulate = Color(0.05, 0.05, 0.06)
	label.position = Vector3(0, 2.55, -6.60)
	label.pixel_size = 0.0045
	label.no_depth_test = false
	add_child(label)
	var sub := Label3D.new()
	sub.name = "BrandTagline"
	sub.text = "TRAIN • TEST • TRANSFORM"
	sub.font_size = 42
	sub.modulate = BRAND_RED
	sub.position = Vector3(0, 1.42, -6.60)
	sub.pixel_size = 0.005
	add_child(sub)

func _build_test_zone() -> void:
	var zone_mat := _material(Color(0.12, 0.13, 0.15), 0.0, 0.92)
	_box("MovementTestZone", Vector3(5.2, 0.025, 4.4), Vector3(-1.7, 0.025, 0.2), zone_mat)
	var line_mat := _material(BRAND_RED, 0.1, 0.45, BRAND_RED, 1.3)
	_box("ZoneLineFront", Vector3(5.2, 0.018, 0.055), Vector3(-1.7, 0.045, 2.4), line_mat)
	_box("ZoneLineBack", Vector3(5.2, 0.018, 0.055), Vector3(-1.7, 0.045, -2.0), line_mat)
	_box("ZoneLineLeft", Vector3(0.055, 0.018, 4.4), Vector3(-4.3, 0.045, 0.2), line_mat)
	_box("ZoneLineRight", Vector3(0.055, 0.018, 4.4), Vector3(0.9, 0.045, 0.2), line_mat)

func _build_power_rack(origin: Vector3) -> void:
	var rack := Node3D.new()
	rack.name = "PowerRack"
	rack.position = origin
	add_child(rack)
	var steel := _material(STEEL, 0.75, 0.28)
	var red := _material(BRAND_RED, 0.45, 0.32)
	for x in [-1.15, 1.15]:
		for z in [-0.9, 0.9]:
			_box("RackPost", Vector3(0.14, 3.2, 0.14), Vector3(x, 1.6, z), steel, rack)
	for z in [-0.9, 0.9]:
		_box("RackTop", Vector3(2.45, 0.14, 0.14), Vector3(0, 3.17, z), red, rack)
	_box("PullupBar", Vector3(2.5, 0.08, 0.08), Vector3(0, 3.42, -0.9), steel, rack)
	var bar := _cylinder("Barbell", 0.045, 3.0, Vector3(0, 2.0, 0), steel, rack)
	bar.rotation_degrees.z = 90
	for x in [-1.38, 1.38]:
		var plate := _cylinder("WeightPlate", 0.38, 0.16, Vector3(x, 2.0, 0), red, rack)
		plate.rotation_degrees.z = 90

func _build_bench(origin: Vector3) -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	bench.position = origin
	add_child(bench)
	var pad := _material(Color(0.09, 0.095, 0.105), 0.0, 0.72)
	var steel := _material(STEEL, 0.7, 0.3)
	_box("BenchPad", Vector3(0.8, 0.18, 2.4), Vector3(0, 0.72, 0), pad, bench)
	for z in [-0.75, 0.75]:
		_box("BenchLeg", Vector3(0.12, 0.65, 0.12), Vector3(0, 0.34, z), steel, bench)
		_box("BenchFoot", Vector3(1.1, 0.10, 0.18), Vector3(0, 0.05, z), steel, bench)

func _build_dumbbell_rack(origin: Vector3) -> void:
	var rack := Node3D.new()
	rack.name = "DumbbellRack"
	rack.position = origin
	add_child(rack)
	var steel := _material(STEEL, 0.72, 0.3)
	_box("RackShelf", Vector3(3.6, 0.12, 0.65), Vector3(0, 0.75, 0), steel, rack)
	_box("RackBase", Vector3(3.6, 0.12, 0.75), Vector3(0, 0.08, 0), steel, rack)
	for x in [-1.55, 1.55]:
		_box("RackSupport", Vector3(0.12, 0.8, 0.12), Vector3(x, 0.4, 0), steel, rack)
	var weight_mat := _material(Color(0.035, 0.038, 0.045), 0.45, 0.45)
	for i in range(6):
		var dumbbell := Node3D.new()
		dumbbell.name = "Dumbbell_%d" % i
		dumbbell.position = Vector3(-1.35 + i * 0.54, 1.0, 0)
		rack.add_child(dumbbell)
		var handle := _cylinder("Handle", 0.035, 0.34, Vector3.ZERO, steel, dumbbell)
		handle.rotation_degrees.z = 90
		for x in [-0.20, 0.20]:
			var end := _cylinder("Weight", 0.14 + i * 0.008, 0.11, Vector3(x, 0, 0), weight_mat, dumbbell)
			end.rotation_degrees.z = 90

func _build_mat_area(origin: Vector3) -> void:
	var mats := Node3D.new()
	mats.name = "ExerciseMatArea"
	mats.position = origin
	add_child(mats)
	var arrival := Marker3D.new()
	arrival.name = "PocketPTMatArrival"
	arrival.position = Vector3(0.0, 0.0, -2.0)
	arrival.add_to_group("pocketpt_mat_target")
	mats.add_child(arrival)
	var mat_body := StaticBody3D.new()
	mat_body.name = "ExerciseMatSelectable"
	mat_body.add_to_group("pocketpt_mat")
	mats.add_child(mat_body)
	_box("ExerciseMat", Vector3(1.3, 0.035, 3.0), Vector3.ZERO, _material(Color(0.12, 0.16, 0.20), 0.0, 0.88), mat_body)
	var mat_collision := CollisionShape3D.new()
	var mat_shape := BoxShape3D.new()
	mat_shape.size = Vector3(1.3, 0.05, 3.0)
	mat_collision.shape = mat_shape
	mat_collision.position.y = 0.025
	mat_body.add_child(mat_collision)
	_sphere("MedicineBall", 0.38, Vector3(1.4, 0.39, -0.8), _material(BRAND_RED, 0.0, 0.72), mats)
	_sphere("StabilityBall", 0.62, Vector3(1.65, 0.63, 1.0), _material(Color(0.16, 0.20, 0.25), 0.0, 0.62), mats)

func _build_scoreboard() -> void:
	_box("Scoreboard", Vector3(3.1, 1.45, 0.12), Vector3(5.3, 3.7, -6.72), _material(Color(0.015, 0.018, 0.022), 0.3, 0.28))
	var title := Label3D.new()
	title.name = "ScoreboardText"
	title.text = "MOVEMENT LAB\nREADY  •  00:00"
	title.font_size = 48
	title.modulate = Color(0.20, 1.0, 0.55)
	title.position = Vector3(5.3, 3.72, -6.62)
	title.pixel_size = 0.005
	add_child(title)

func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.name = "GymTestCamera"
	camera.position = Vector3(2.8, 1.65, 3.8)
	camera.look_at_from_position(camera.position, Vector3(0, 0.68, 0), Vector3.UP)
	camera.fov = 48.0
	camera.current = false
	add_child(camera)

func _add_boundary_collision(node_name: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _build_navigation_region() -> void:
	var region := NavigationRegion3D.new()
	region.name = "GymNavigationRegion"
	region.add_to_group("pocketpt_navigation_region")
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.vertices = PackedVector3Array([
		Vector3(-8.65, 0.0, -6.65),
		Vector3(8.65, 0.0, -6.65),
		Vector3(8.65, 0.0, 6.65),
		Vector3(-8.65, 0.0, 6.65),
	])
	navigation_mesh.add_polygon(PackedInt32Array([0, 3, 2, 1]))
	region.navigation_mesh = navigation_mesh
	add_child(region)

func _build_status_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MovementLabHUD"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 24)
	panel.custom_minimum_size = Vector2(290, 128)
	layer.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.028, 0.035, 0.90)
	style.border_color = BRAND_RED
	style.set_border_width_all(2)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	panel.add_child(stack)
	var brand := Label.new()
	brand.text = "UNLEASH DA BEAST"
	brand.add_theme_font_size_override("font_size", 22)
	brand.add_theme_color_override("font_color", BRAND_RED)
	stack.add_child(brand)
	var lab := Label.new()
	lab.text = "MOVEMENT LAB"
	lab.add_theme_font_size_override("font_size", 15)
	stack.add_child(lab)
	status_label = Label.new()
	status_label.text = "STATUS: READY"
	status_label.add_theme_font_size_override("font_size", 16)
	stack.add_child(status_label)
	phase_label = Label.new()
	phase_label.text = "1: RUN SQUAT   R: RESTORE"
	phase_label.add_theme_font_size_override("font_size", 13)
	phase_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.82))
	stack.add_child(phase_label)

func set_movement_status(status: String, detail := "") -> void:
	if status_label:
		status_label.text = "STATUS: " + status
	if phase_label:
		phase_label.text = detail

# RDH Living Gallery: visual-only, no collision or gameplay changes.
# Use existing same-origin Rugby HQ assets; leave original room intact on failure.
const RDH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D gallery : source_color, filter_linear;
uniform float wall_start;
uniform float wall_length;
uniform float image_width = 8.0;
uniform float image_count = 9.0;
uniform float scroll_speed = 0.35;
uniform float vertical_scale = 1.0;
uniform float vertical_offset = 0.0;
void fragment() {
	float position = (wall_start + UV.x * wall_length - TIME * scroll_speed) / image_width;
	float tile = mod(floor(position), image_count);
	vec2 cell = vec2(mod(tile, 3.0), floor(tile / 3.0));
	vec2 local_uv = clamp(vec2(fract(position), vertical_offset + UV.y * vertical_scale), vec2(0.002, 0.004), vec2(0.998, 0.996));
	ALBEDO = texture(gallery, (cell + local_uv) / 3.0).rgb;
}
"""

func _load_rdh_gallery() -> void:
	if not OS.has_feature("web"):
		return
	if not ResourceLoader.exists("res://assets/rdh_gallery/atlas.jpg") or not ResourceLoader.exists("res://assets/rdh_gallery/ceiling.jpg"):
		return
	var texture := load("res://assets/rdh_gallery/atlas.jpg") as Texture2D
	var ceiling_texture := load("res://assets/rdh_gallery/ceiling.jpg") as Texture2D
	if texture == null or ceiling_texture == null:
		return
	var shader := Shader.new()
	shader.code = RDH_SHADER
	var gallery := Node3D.new()
	gallery.name = "RDHLivingGallery"
	add_child(gallery)
	# Same perimeter coordinate on each wall; mirror remains unobstructed.
	_rdh_wall(gallery, shader, texture, Vector3(0, 2.8, -6.86), 0, 17.72, 5.2, 0.0, 0.0)
	_rdh_wall(gallery, shader, texture, Vector3(8.86, 2.8, 0), -90, 13.72, 5.2, 17.72, 0.0)
	_rdh_wall(gallery, shader, texture, Vector3(4.28, 2.8, 6.86), 180, 9.16, 5.2, 31.44, 0.0)
	_rdh_wall(gallery, shader, texture, Vector3(-6.08, 2.8, 6.86), 180, 5.56, 5.2, 43.60, 0.0)
	_rdh_wall(gallery, shader, texture, Vector3(-1.8, 4.1, 6.86), 180, 3.0, 2.6, 40.60, 0.0)
	_rdh_wall(gallery, shader, texture, Vector3(-8.68, 5.28, 0), 90, 13.72, 0.65, 49.16, 0.0)
	var gold := _material(Color(0.76, 0.57, 0.23), 0.55, 0.35)
	for z in [-6.84, 6.84]:
		_box("RDHGoldTrim", Vector3(17.72, 0.12, 0.06), Vector3(0, 5.62, z), gold, gallery)
	for x in [-8.84, 8.84]:
		_box("RDHGoldTrim", Vector3(0.06, 0.12, 13.72), Vector3(x, 5.62, 0), gold, gallery)
	var ceiling_mat := StandardMaterial3D.new()
	ceiling_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ceiling_mat.albedo_texture = ceiling_texture
	var ceiling := MeshInstance3D.new()
	ceiling.name = "RDHCeilingArtwork"
	var quad := QuadMesh.new()
	quad.size = Vector2(16.0, 9.0)
	quad.material = ceiling_mat
	ceiling.mesh = quad
	ceiling.position = Vector3(0, 5.76, 0)
	ceiling.rotation_degrees.x = 90
	gallery.add_child(ceiling)

func _rdh_wall(parent: Node3D, shader: Shader, texture: Texture2D, pos: Vector3, yaw: float, width: float, height: float, offset: float, _reserved: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("gallery", texture)
	material.set_shader_parameter("wall_start", offset)
	material.set_shader_parameter("wall_length", width)
	material.set_shader_parameter("vertical_scale", height / 5.2)
	# Nine images per full perimeter, so the final corner loops seamlessly.
	material.set_shader_parameter("image_width", 62.88 / 9.0)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(width, height)
	mesh.material = material
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	panel.position = pos
	panel.rotation_degrees.y = yaw
	parent.add_child(panel)


var _rdh_portal_ball: MeshInstance3D
var _rdh_portal_pending := false
var _rugby_arena: Node3D
var _rdh_suspended := false
var _room_snapshot: Dictionary = {}

func _build_rdh_rugby_portal() -> void:
	if not OS.has_feature("web"):
		return
	var gate := Node3D.new()
	gate.name = "RDHRugbyPortal"
	add_child(gate)
	gate.position = Vector3(-5.8, 0.0, -0.5)
	var gold := _material(Color(0.85, 0.65, 0.22), 0.3, 0.4, Color(0.85, 0.65, 0.22), 1.2)
	var emerald := _material(Color(0.02, 0.35, 0.22), 0.1, 0.4, Color(0.02, 0.35, 0.22), 1.5)
	_cylinder("PortalRim", 1.05, 0.06, Vector3(0, 0.03, 0), gold, gate)
	_cylinder("PortalPad", 0.92, 0.07, Vector3(0, 0.04, 0), emerald, gate)
	_rdh_portal_ball = _sphere("RugbyBall", 0.42, Vector3(0, 1.35, 0), _rdh_ball_material(), gate)
	_rdh_portal_ball.scale = Vector3(1.48, 0.90, 0.90)
	var area := Area3D.new()
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	area.add_child(collision)
	gate.add_child(area)
	area.body_entered.connect(_on_rdh_rugby_portal_entered)

func _process(delta: float) -> void:
	_sample_performance(delta)
	if not _rdh_suspended and is_instance_valid(_rdh_portal_ball):
		_rdh_portal_ball.rotate_y(delta * 0.45)

func _on_rdh_rugby_portal_entered(body: Node3D) -> void:
	if _rdh_portal_pending or not body is GymPlayerController:
		return
	_enter_rugby_arena.call_deferred(body)

func _enter_rugby_arena(body: GymPlayerController) -> void:
	if not is_instance_valid(body) or _rdh_suspended:
		return
	if not is_instance_valid(_rugby_arena):
		var arena_script = load("res://scripts/games/rugby_arena_foundation.gd")
		if arena_script == null or not arena_script.can_instantiate():
			push_error("RA-01: Rugby Arena resource unavailable; RDH retained")
			return
		_rugby_arena = arena_script.new()
		add_child(_rugby_arena)
	if _rdh_suspended:
		return
	_restore_room_nodes(_rugby_arena)
	_rugby_arena.call("enter_field", body)
	suspend_rdh_for_destination()

func suspend_rdh_for_destination() -> void:
	if _rdh_suspended:
		return
	_begin_performance_transition()
	_rdh_suspended = true
	for child in get_children():
		if child != _rugby_arena and not child is WorldEnvironment and not child is Camera3D:
			_suspend_room_node(child)
	var gym_model := get_parent().get_node_or_null("MufasaGym")
	if gym_model != null:
		_suspend_room_node(gym_model)
	_finish_performance_transition()

func restore_rdh_from_rugby() -> void:
	if not _rdh_suspended:
		return
	_begin_performance_transition()
	for child in get_children():
		if child != _rugby_arena:
			_restore_room_nodes(child)
	var gym_model := get_parent().get_node_or_null("MufasaGym")
	if gym_model != null:
		_restore_room_nodes(gym_model)
	_rdh_suspended = false
	_finish_performance_transition()

func suspend_rugby_after_return() -> void:
	if is_instance_valid(_rugby_arena):
		_suspend_room_node(_rugby_arena)

func _suspend_room_node(node: Node) -> void:
	if _room_snapshot.has(node):
		return
	var saved := {"process": node.process_mode}
	if node is Node3D or node is CanvasLayer or node is CanvasItem:
		saved["visible"] = node.visible
		node.visible = false
	if node is SubViewport:
		saved["viewport"] = node.render_target_update_mode
		node.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if node is NavigationRegion3D:
		saved["navigation"] = node.enabled
		node.enabled = false
	_room_snapshot[node] = saved
	node.process_mode = Node.PROCESS_MODE_DISABLED
	for child in node.get_children():
		_suspend_room_node(child)

func _restore_room_nodes(node: Node) -> void:
	if _room_snapshot.has(node):
		var saved: Dictionary = _room_snapshot[node]
		node.process_mode = saved["process"]
		if saved.has("visible"):
			node.visible = saved["visible"]
		if saved.has("viewport"):
			node.render_target_update_mode = saved["viewport"]
		if saved.has("navigation"):
			node.enabled = saved["navigation"]
		_room_snapshot.erase(node)
	for child in node.get_children():
		_restore_room_nodes(child)

func _rdh_ball_material() -> StandardMaterial3D:
	var image := Image.new()
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="512" viewBox="0 0 1024 512"><rect width="1024" height="512" fill="#f4f1e8"/><path d="M0 0H1024V64Q768 132 512 64T0 64Z M0 512H1024V448Q768 380 512 448T0 448Z" fill="#101418"/><path d="M0 74Q256 142 512 74T1024 74 M0 438Q256 370 512 438T1024 438" fill="none" stroke="#c91b25" stroke-width="24"/><path d="M0 103Q256 171 512 103T1024 103 M0 409Q256 341 512 409T1024 409" fill="none" stroke="#087044" stroke-width="12"/><g id="brand"><path d="M256 126l-36 14-19 28 13 31 42 22 42-22 13-31-19-28z" fill="#cba34d" stroke="#151515" stroke-width="5"/><path d="M225 165l18-13 13 9 13-9 18 13-9 25-22 15-22-15z" fill="#151515"/><text x="256" y="275" text-anchor="middle" font-family="sans-serif" font-weight="900" font-size="55" fill="#111">MILELE FIT</text><path d="M65 292H447L420 352H92Z" fill="#111" stroke="#c91b25" stroke-width="5"/><text x="256" y="336" text-anchor="middle" font-family="sans-serif" font-weight="900" font-size="47" fill="#e4b94f">RUGBY HQ</text></g><g transform="translate(512 0)"><path d="M256 126l-36 14-19 28 13 31 42 22 42-22 13-31-19-28z" fill="#cba34d" stroke="#151515" stroke-width="5"/><path d="M225 165l18-13 13 9 13-9 18 13-9 25-22 15-22-15z" fill="#151515"/><text x="256" y="275" text-anchor="middle" font-family="sans-serif" font-weight="900" font-size="55" fill="#111">MILELE FIT</text><path d="M65 292H447L420 352H92Z" fill="#111" stroke="#c91b25" stroke-width="5"/><text x="256" y="336" text-anchor="middle" font-family="sans-serif" font-weight="900" font-size="47" fill="#e4b94f">RUGBY HQ</text></g></svg>"""
	var material := _material(Color.WHITE, 0.0, 0.62)
	if image.load_svg_from_string(svg) == OK:
		material.albedo_texture = ImageTexture.create_from_image(image)
	return material

# E01-A/B: local destination selector; room allocation is not implemented here.
const RDH_DESTINATIONS := [
	{"id": "rugby_backs", "label": "01  Backs Training", "enabled": true},
	{"id": "rugby_forwards", "label": "02  Forwards Training", "enabled": true},
	{"id": "rugby_coaching", "label": "03  One-on-One Coaching", "enabled": true},
	{"id": "restricted_04", "label": "04  Restricted", "enabled": false},
	{"id": "restricted_05", "label": "05  Restricted", "enabled": false},
	{"id": "restricted_06", "label": "06  Restricted", "enabled": false},
	{"id": "restricted_07", "label": "07  Restricted", "enabled": false},
	{"id": "restricted_08", "label": "08  Restricted", "enabled": false},
	{"id": "restricted_09", "label": "09  Restricted", "enabled": false},
	{"id": "restricted_10", "label": "10  Restricted", "enabled": false},
	{"id": "restricted_11", "label": "11  Restricted", "enabled": false},
	{"id": "restricted_12", "label": "12  Restricted", "enabled": false},
	{"id": "restricted_13", "label": "13  Restricted", "enabled": false},
	{"id": "restricted_14", "label": "14  Restricted", "enabled": false},
	{"id": "restricted_15", "label": "15  Restricted", "enabled": false},
	{"id": "restricted_16", "label": "16  Restricted", "enabled": false},
	{"id": "restricted_17", "label": "17  Restricted", "enabled": false},
	{"id": "restricted_18", "label": "18  Restricted", "enabled": false},
	{"id": "restricted_19", "label": "19  Restricted", "enabled": false},
	{"id": "restricted_20", "label": "20  Restricted", "enabled": false},
	{"id": "restricted_21", "label": "21  Restricted", "enabled": false},
	{"id": "restricted_22", "label": "22  Restricted", "enabled": false},
	{"id": "restricted_23", "label": "23  Restricted", "enabled": false},
	{"id": "restricted_24", "label": "24  Restricted", "enabled": false},
	{"id": "restricted_25", "label": "25  Restricted", "enabled": false}
]
var _rdh_elevator_left: MeshInstance3D
var _rdh_elevator_right: MeshInstance3D
var _rdh_elevator_panel: CenterContainer
var _rdh_elevator_inside := false
var _world_elevator_callback: JavaScriptObject

# The browser shell owns the authenticated room directory. Keep the local
# training selector for older shells and for the existing rugby destinations.
func _bind_world_elevator() -> void:
	_world_elevator_callback = JavaScriptBridge.create_callback(_show_training)
	var browser := JavaScriptBridge.get_interface("window")
	browser.mileleShowTraining = _world_elevator_callback
	JavaScriptBridge.eval("""
		window.addEventListener("message", e => {
			if (e.source === window.parent && e.origin === location.origin &&
				e.data?.type === "POCKETPT_GODOT_BRIDGE" && e.data.protocolVersion === 1 &&
				e.data.event === "ELEVATOR_TRAINING") window.mileleShowTraining();
		});
	""")

func _show_training(_args: Array) -> void:
	if _rdh_elevator_inside and not _community_lounge and not _rdh_elevator_departing:
		_rdh_elevator_panel.show()

func _notify_world_elevator(inside: bool) -> bool:
	var event := "ELEVATOR_OPEN" if inside else "ELEVATOR_CLOSE"
	return JavaScriptBridge.eval("""
		(() => {
			try {
				if (parent === window || parent.mileleElevatorVersion !== 1) return false;
				parent.postMessage({type:"POCKETPT_GODOT_BRIDGE", protocolVersion:1, event:"%s"}, location.origin);
				return true;
			} catch (_) { return false; }
		})()
	""" % event) == true

var _rdh_elevator_departing := false

func _build_rdh_elevator() -> void:
	if not OS.has_feature("web"):
		return
	_bind_world_elevator()
	var cabin := Node3D.new()
	cabin.name = "RDHElevator"
	cabin.position = Vector3(-1.8, 0, 7.45)
	add_child(cabin)
	var metal := _material(Color(0.22, 0.25, 0.24), 0.65, 0.4)
	var trim := _material(Color(0.72, 0.58, 0.30), 0.4, 0.4)
	_box("Back", Vector3(3.0, 2.8, 0.15), Vector3(0, 1.4, 0.55), metal, cabin)
	for x in [-1.5, 1.5]:
		_box("Side", Vector3(0.15, 2.8, 1.2), Vector3(x, 1.4, 0), metal, cabin)
		_box("DoorFrame", Vector3(0.18, 2.8, 0.18), Vector3(x, 1.4, -0.6), trim, cabin)
	_rdh_elevator_left = _box("LeftDoor", Vector3(1.4, 2.65, 0.12), Vector3(-2.1, 1.35, -0.62), metal, cabin)
	_rdh_elevator_right = _box("RightDoor", Vector3(1.4, 2.65, 0.12), Vector3(2.1, 1.35, -0.62), metal, cabin)
	_box("Roof", Vector3(3.15, 0.15, 1.2), Vector3(0, 2.8, 0), metal, cabin)
	_box("Threshold", Vector3(2.8, 0.04, 1.2), Vector3(0, 0.02, 0), trim, cabin)
	_add_boundary_collision("ElevatorFloorCollision", Vector3(3.0, 0.24, 1.3), cabin.position + Vector3(0, -0.12, 0))
	_add_boundary_collision("ElevatorBackCollision", Vector3(3.0, 2.8, 0.15), cabin.position + Vector3(0, 1.4, 0.55))
	for x in [-1.5, 1.5]:
		_add_boundary_collision("ElevatorSideCollision", Vector3(0.15, 2.8, 1.2), cabin.position + Vector3(x, 1.4, 0))
	var sign := Label3D.new()
	sign.text = "ELEVATOR"
	sign.font_size = 48
	sign.pixel_size = 0.005
	sign.position = Vector3(0, 3.05, -0.65)
	sign.rotation_degrees.y = 180
	cabin.add_child(sign)
	var area := Area3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.0, 0.8)
	collision.shape = shape
	collision.position = Vector3(0, 1.0, 0.05)
	area.add_child(collision)
	cabin.add_child(area)
	area.body_entered.connect(_rdh_elevator_enter)
	area.body_exited.connect(_rdh_elevator_exit)
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_rdh_elevator_panel = CenterContainer.new()
	layer.add_child(_rdh_elevator_panel)
	_rdh_elevator_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rdh_elevator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _rdh_card_style(Color("#081b16"), Color("#c9ac68"), 18, 12))
	_rdh_elevator_panel.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	panel.add_child(stack)
	var heading := Label.new()
	heading.text = "MILELE FIT  /  DESTINATIONS"
	heading.add_theme_color_override("font_color", Color("#e8ce91"))
	heading.add_theme_font_size_override("font_size", 22)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(heading)
	var status := Label.new()
	status.text = "25 FLOORS  •  COMING SOON" if _community_lounge else "25 FLOORS  •  03 AVAILABLE"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("#8bd9ad"))
	stack.add_child(status)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	stack.add_child(grid)
	for i in range(RDH_DESTINATIONS.size()):
		var destination: Dictionary = RDH_DESTINATIONS[i]
		var button := Button.new()
		button.text = "%02d" % (i + 1)
		button.tooltip_text = destination["label"]
		button.custom_minimum_size = Vector2(62, 46)
		button.add_theme_font_size_override("font_size", 22)
		button.add_theme_stylebox_override("normal", _rdh_card_style(Color("#214b36"), Color("#c9ac68"), 9, 3))
		button.add_theme_stylebox_override("hover", _rdh_card_style(Color("#376e50"), Color("#f0d391"), 9, 3))
		button.add_theme_stylebox_override("disabled", _rdh_card_style(Color("#142720"), Color("#30463b"), 9, 3))
		button.add_theme_color_override("font_color", Color("#f4dfab"))
		button.add_theme_color_override("font_disabled_color", Color("#87998e"))
		button.disabled = _community_lounge or not destination["enabled"]
		button.pressed.connect(_rdh_elevator_select.bind(destination["id"]))
		grid.add_child(button)
	var legend := Label.new()
	legend.text = "01  Backs Training\n02  Forwards Training\n03  One-on-One Coaching\n04–25  Restricted"
	legend.add_theme_font_size_override("font_size", 17)
	legend.add_theme_color_override("font_color", Color("#e4e9df"))
	stack.add_child(legend)
	var cancel := Button.new()
	cancel.text = "Cancel / leave elevator"
	cancel.custom_minimum_size.y = 44
	cancel.pressed.connect(_rdh_elevator_panel.hide)
	stack.add_child(cancel)
	_rdh_elevator_panel.hide()

func _rdh_card_style(fill: Color, border: Color, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style

func _rdh_elevator_enter(body: Node3D) -> void:
	if body is GymPlayerController and not _rdh_elevator_departing:
		_rdh_elevator_inside = true
		if not _notify_world_elevator(true):
			_rdh_elevator_panel.show()

func _rdh_elevator_exit(body: Node3D) -> void:
	if body is GymPlayerController:
		_rdh_elevator_inside = false
		_notify_world_elevator(false)
		_rdh_elevator_panel.hide()

func _rdh_elevator_select(destination_id: String) -> void:
	if _community_lounge or not _rdh_elevator_inside or _rdh_elevator_departing:
		return
	for destination in RDH_DESTINATIONS:
		if destination["id"] == destination_id and destination["enabled"]:
			_rdh_elevator_departing = true
			_rdh_elevator_panel.hide()
			var doors := create_tween().set_parallel(true)
			doors.tween_property(_rdh_elevator_left, "position:x", -0.7, 0.45)
			doors.tween_property(_rdh_elevator_right, "position:x", 0.7, 0.45)
			await doors.finished
			if not _rdh_elevator_inside:
				_rdh_elevator_left.position.x = -2.1
				_rdh_elevator_right.position.x = 2.1
				_rdh_elevator_departing = false
				return
			JavaScriptBridge.eval("window.parent.location.assign('/game/rugby-hq/index.html?entry=rdh-training&destination=" + destination_id + "')")
			return

func _build_community_art() -> void:
	var lion := get_parent().get_node_or_null("MufasaGym")
	if lion != null:
		lion.queue_free()
	var paths := ["waterfallsoundbowl", "yoga", "poolside", "runclub", "fitness"]
	var positions := [Vector3(-4.4, 2.8, -6.84), Vector3(4.4, 2.8, -6.84), Vector3(8.84, 2.8, 0), Vector3(-8.84, 2.8, -3.4), Vector3(-8.84, 2.8, 3.4)]
	var rotations := [0, 0, -90, 90, 90]
	for i in range(paths.size()):
		var texture := load("res://assets/rdh_gallery/community_" + paths[i] + ".jpg") as Texture2D
		if texture == null:
			continue
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var quad := QuadMesh.new()
		quad.size = Vector2(7.8 if i < 2 else 6.4, 4.4)
		quad.material = material
		var picture := MeshInstance3D.new()
		picture.mesh = quad
		picture.position = positions[i]
		picture.rotation_degrees.y = rotations[i]
		add_child(picture)

func _build_rugby_den_identity() -> void:
	var sign := Label3D.new()
	sign.name = "RugbyDenIdentity"
	sign.text = "MILELE FIT • RUGBY DEN"
	sign.font_size = 96
	sign.pixel_size = 0.008
	sign.modulate = Color(0.95, 0.78, 0.25)
	sign.outline_size = 12
	sign.position = Vector3(0, 4.7, -6.65)
	add_child(sign)
