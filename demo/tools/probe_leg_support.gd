extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var failures := 0
	for lifted in [true, false]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		var c := scene.get_node("Walking") as CharacterBody3D
		for i in 60:
			await physics_frame
		var tested := false
		for i in 240:
			await physics_frame
			var left: PhysicalBone3D = c.ragdoll.bones["LeftFoot"]
			var right: PhysicalBone3D = c.ragdoll.bones["RightFoot"]
			var dy := left.global_position.y - right.global_position.y
			if absf(dy) < 0.09:
				continue
			var bone := &"LeftLowerLeg" if (dy > 0) == lifted else &"RightLowerLeg"
			c.shove(bone, Vector3.BACK * 65.0)
			tested = true
			for tick in 60:
				await physics_frame
			print("LEG raised ", lifted, " down ", c.down)
			if c.down == lifted:
				failures += 1
			break
		if not tested:
			failures += 1
		scene.queue_free()
		await process_frame
	quit(1 if failures else 0)
