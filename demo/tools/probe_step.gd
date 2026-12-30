extends SceneTree
## Trip only when a low obstacle actually blocks a fast catch step.
## Run with --fixed-fps 60.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failed := false
	for scenario: String in ["off", "weak", "far", "clear", "wall", "curb", "higher", "rotated", "getup"]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		var actor := scene.get_node("Standing") as CharacterBody3D
		var ar: ActiveRagdoll = actor.ragdoll
		var obstacle := scene.get_node("Level/LowBox") as CSGBox3D
		var height := 0.32
		var distance := 0.65
		var force := 125.0
		match scenario:
			"off":
				ar.step_mask = 0
			"weak":
				distance = 0.5
				force = 95.0
			"far":
				distance = 1.1
			"wall":
				height = 1.9
			"higher":
				height = 0.40
			"rotated":
				actor.rotation.y = PI / 2.0
		var direction := actor.global_basis.z
		var edge := Vector3(-8.0, 0, 3.86)
		actor.global_position = edge - direction * distance
		obstacle.rotation.y = actor.rotation.y
		obstacle.position = edge + direction * 0.14 + Vector3.UP * height * 0.5
		obstacle.size = Vector3(2.4, height, 0.28)
		if scenario == "clear":
			obstacle.position.x += 3.0
		for i in 30:
			await physics_frame
		actor.shove(&"UpperChest", direction * force)
		var fall := -1
		var hand := -1
		var head := -1
		var speed := 0.0
		var blocked := 0
		for tick in 150:
			await physics_frame
			if ar.stumbling() and absf((edge - actor.global_position).dot(direction) - 0.25) < 0.02:
				blocked += 1
			if actor.down and fall < 0:
				fall = tick
			var skull := ar.bones["Head"] as PhysicalBone3D
			if head < 0 and skull.global_position.y < 0.2:
				head = tick
				speed = -skull.linear_velocity.y
			for side: String in ["Left", "Right"]:
				var arm := ar.bones[side + "LowerArm"] as PhysicalBone3D
				var wrist := arm.global_position - arm.global_basis.z * (0.5 * float(arm.get_meta(&"ragdoll_length")))
				if hand < 0 and wrist.y < 0.09:
					hand = tick
		print("STEP %s blocked %d frames, fall %d, wrist %d, head %d at %.2f m/s" %
			[scenario, blocked, fall, hand, head, speed])
		var trip := scenario in ["curb", "higher", "rotated", "getup"]
		var ok: bool = ar.tripped() == trip and actor.down == trip and not ar.stumbling()
		if trip:
			ok = ok and fall > 0 and blocked <= 8 and hand > fall and (head < 0 or hand < head)
		if scenario == "weak":
			ok = ok and blocked > 0 and blocked < 30
		if scenario == "getup":
			actor.get_up()
			for i in 285:
				await physics_frame
			ok = ok and not actor.down and not ar.tripped() and ar.is_puppet() and (actor.position - edge).dot(direction) > 0.4
		if not ok:
			failed = true
			print("FAIL step ", scenario)
		scene.queue_free()
		await process_frame
	quit(1 if failed else 0)
