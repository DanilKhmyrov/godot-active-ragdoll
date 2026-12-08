extends SceneTree
## Apply the same shove at three points and measure chest rotation around world up.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var turns: Array[float] = []
	for offset in [-0.12, 0.0, 0.12]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		for i in 60:
			await physics_frame
		var c := scene.get_node("Standing") as CharacterBody3D
		var chest: PhysicalBone3D = c.ragdoll.bones["UpperChest"]
		var start := chest.global_basis
		c.shove(&"UpperChest", Vector3.BACK * 40, chest.global_position + Vector3.RIGHT * offset)
		for i in 5:
			await physics_frame
		var rotation := (chest.global_basis * start.inverse()).orthonormalized().get_rotation_quaternion()
		var yaw := rad_to_deg(rotation.get_axis().y * rotation.get_angle())
		turns.append(yaw)
		scene.queue_free()
		await process_frame
	print("CONTACT opposite edges and centre: ", turns)
	var left_twist := turns[0] - turns[1]
	var right_twist := turns[2] - turns[1]
	quit(0 if left_twist > 2.0 and right_twist < -2.0 else 1)
