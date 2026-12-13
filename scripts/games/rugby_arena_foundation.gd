extends Node3D
# RA-01: separate field foundation; no changes to underwater learning.
const FIELD_ORIGIN := Vector3(0, 0, -200)
const FIELD_SIZE := Vector3(34, 0.3, 52)
var field: Node3D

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
	player.stop_navigation()
	player.global_position = Vector3(-3.5, 0.76, -0.5)
	player.velocity = Vector3.ZERO
