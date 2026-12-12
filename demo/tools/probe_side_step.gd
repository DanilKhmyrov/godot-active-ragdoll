extends SceneTree
## Compare the two directions of a side shove. Measure horizontal travel near the floor.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failed := false
	for force: float in [90.0, -90.0]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		for tick in 60:
			await physics_frame
		var actor := scene.get_node("Standing") as CharacterBody3D
		var left: PhysicalBone3D = actor.ragdoll.bones["LeftFoot"]
		var right: PhysicalBone3D = actor.ragdoll.bones["RightFoot"]
		var start := actor.global_position
		var previous := [left.global_position, right.global_position]
		var slide := 0.0
		var widest := 0.0
		actor.shove(&"UpperChest", Vector3.RIGHT * force)
		for tick in 105:
			await physics_frame
			var positions := [left.global_position, right.global_position]
			for i in 2:
				var pos: Vector3 = positions[i]
				var last: Vector3 = previous[i]
				if maxf(pos.y, last.y) < 0.105:
					slide += (pos - last).slide(Vector3.UP).length()
			previous = positions
			widest = maxf(widest, absf(left.global_position.x - right.global_position.x))
		var travel := (actor.global_position.x - start.x) * signf(force)
		print("SIDE %.0f Ns: travel %.2f m, near-floor travel %.2f m, stance %.2f m" % [force, travel, slide, widest])
		if actor.down or actor.ragdoll.stumbling() or travel < 0.35 or widest < 0.55 or slide > 0.85:
			failed = true
		scene.queue_free()
		await process_frame
	quit(1 if failed else 0)
