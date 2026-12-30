extends "res://demo/tools/probe_wall_mesh.gd"
## Skinned mesh contact with both the floor and the demo curb. Run with --fixed-fps 60.

func _sample_vertex(group: String, pos: Vector3) -> void:
	var d := (pos - Vector3(-8.0, 0.16, 4.0)).abs() - Vector3(1.2, 0.16, 0.14)
	_minimum.curb = minf(_minimum.curb, maxf(d.x, maxf(d.y, d.z)))
	_minimum[group] = minf(_minimum[group], pos.y)


func _run() -> void:
	var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var actor := scene.get_node("Standing") as CharacterBody3D
	actor.position = Vector3(-8.0, 0, 3.21)
	var box := scene.get_node("Level/LowBox") as CSGBox3D
	box.position = Vector3(-8.0, 0.16, 4.0)
	box.size = Vector3(2.4, 0.32, 0.28)
	var sk: Skeleton3D = actor.skeleton
	_collect(sk, true)
	for i in 30:
		await physics_frame
	_minimum = {"head": INF, "hand": INF, "leg": INF, "curb": INF}
	sk.skeleton_updated.connect(_measure.bind(sk))
	actor.shove(&"UpperChest", Vector3.BACK * 125.0)
	for i in 150:
		await physics_frame
	var failed: bool = _frames < 140 or not actor.down or _minimum.hand > 0.05
	for group: String in _minimum:
		var clearance: float = _minimum[group]
		print("STEP MESH %s minimum clearance %.1f mm" % [group, clearance * 1000])
		if not is_finite(clearance) or clearance < -0.005:
			failed = true
	quit(1 if failed else 0)
