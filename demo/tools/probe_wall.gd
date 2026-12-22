extends SceneTree
## Same shove with and without a reachable wall, then the limits of a catch.
## Use --fixed-fps 60 so the animation and the physics clock advance together.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures := 0
	for scenario: String in ["off", "front", "edge", "back", "open", "hard", "glancing", "low"]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		var actor := scene.get_node("Standing") as CharacterBody3D
		var ar: ActiveRagdoll = actor.ragdoll
		actor.global_position = Vector3(3.0 if scenario == "edge" else -1.5, 0, -3.85)
		actor.rotation.y = 0.0 if scenario == "back" else PI
		if scenario == "off":
			ar.wall_mask = 0
		if scenario == "open":
			actor.position.z = 0.0
		if scenario == "low":
			scene.get_node("Level/Wall").position.y = -0.5
		for i in 30:
			await physics_frame
		var impulse := Vector3.FORWARD * (240.0 if scenario == "hard" else 145.0)
		if scenario == "glancing":
			impulse.x = 45.0
		var start := actor.position
		actor.shove(&"UpperChest", impulse)
		var first := -1
		var arms := 0
		var nearest := INF
		var head: PhysicalBone3D = ar.bones["Head"]
		for i in 135:
			await physics_frame
			nearest = minf(nearest, head.global_position.z + 4.85)
			if ar.wall_bracing():
				arms = maxi(arms, ar._wall_planes.size())
			for side: String in ["Left", "Right"]:
				var arm: PhysicalBone3D = ar.bones[side + "LowerArm"]
				var wrist := arm.global_position - arm.global_basis.z * (0.5 * float(arm.get_meta(&"ragdoll_length")))
				if first < 0 and wrist.z + 4.85 < 0.04 and wrist.y > 1.0 and absf(wrist.x) < 3.0:
					first = i
		var travel := actor.position.x - start.x
		print("WALL %s arms %d wrist tick %d min head center %.3f m sideways %.2f m down %s" %
			[scenario, arms, first, nearest, travel, actor.down])
		var ok := not ar.stumbling() and not ar.wall_bracing()
		match scenario:
			"front":
				ok = ok and arms == 2 and first >= 0 and first < 30 and nearest > 0.15 and not actor.down
			"edge":
				ok = ok and arms == 1
			"hard":
				ok = ok and actor.down
			"glancing":
				ok = ok and arms > 0 and travel > 0.15
			_:
				ok = ok and arms == 0 and actor.down
		if not ok:
			print("FAIL wall ", scenario)
			failures += 1
		scene.queue_free()
		await process_frame
	quit(1 if failures else 0)
