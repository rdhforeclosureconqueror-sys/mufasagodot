extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var bootstrap := preload("res://scripts/pocketpt/pocketpt_bootstrap.gd").new()
	var player := GymPlayerController.new()
	player.add_child(SpringArm3D.new())
	player.get_child(0).name = "SpringArm3D"
	player.add_child(NavigationAgent3D.new())
	player.get_child(1).name = "NavigationAgent3D"
	root.add_child(player)
	bootstrap.local_player = player
	bootstrap._place_elevator_arrival({})
	assert(player.position == Vector3.ZERO)
	player.velocity = Vector3.ONE
	bootstrap._place_elevator_arrival({"arrival": "elevator"})
	assert(player.velocity == Vector3.ZERO)
	assert(player.position.is_equal_approx(Vector3(-1.8, 0.76, 5.25)))
	assert(player.position.z + 0.5 < 7.1)
	player.free()
	bootstrap.free()
	print("Elevator arrival passed")
	quit()
