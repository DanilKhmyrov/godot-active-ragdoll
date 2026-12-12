extends SceneTree
## Launch the demo crate from a fixed distance. Light contact should not drag the controller.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failed := false
	for speed in [4.0, 14.0, 20.0]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		var actor := scene.get_node("Standing") as CharacterBody3D
		for tick in 60:
			await physics_frame
		var initial := actor.global_position
		var crate: RigidBody3D = scene._throw_crate()
		crate.global_position = initial + Vector3(0, 1.37, 1.15)
		crate.linear_velocity = Vector3.FORWARD * speed
		crate.angular_velocity = Vector3.ZERO
		var stepped := false
		for tick in 106:
			await physics_frame
			stepped = stepped or actor.ragdoll.stumbling()
		var travel := initial.z - actor.global_position.z
		print("CRATE %.0f m/s: travel %.2f m, stepped %s, down %s" % [speed, travel, stepped, actor.down])
		if speed == 4.0:
			failed = failed or stepped or actor.down or absf(travel) > 0.1
		elif speed == 14.0:
			failed = failed or not stepped or actor.down or travel < 0.1 or travel > 1.5
		else:
			failed = failed or not actor.down
		scene.queue_free()
		await process_frame
	quit(1 if failed else 0)
