extends SceneTree
## Replay two shoves. Opposing impulses can save a stumble, aligned impulses compound.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var failures := 0
	for second: float in [0.0, 60.0, -60.0]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		for frame in 60:
			await physics_frame
		var c := scene.get_node("Standing") as CharacterBody3D
		c.shove(&"UpperChest", Vector3.FORWARD * 160.0)
		for frame in 8:
			await physics_frame
		if second != 0.0:
			c.shove(&"UpperChest", Vector3.BACK * second)
		for frame in 90:
			await physics_frame
		print("BALANCE second impulse ", second, " down ", c.down, " stumbling ", c.ragdoll.stumbling())
		if c.down != (second <= 0.0) or c.ragdoll.stumbling():
			failures += 1
		scene.queue_free()
		await process_frame
	quit(1 if failures else 0)
