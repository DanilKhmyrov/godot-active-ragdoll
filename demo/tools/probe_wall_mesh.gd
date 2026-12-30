extends SceneTree
## Reconstruct skinned head and hand vertices after the last modifier.
## Sample the demo wall and the floor at 60 Hz. Run with --fixed-fps 60.

var _samples: Array = []
var _minimum := {}
var _frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _collect(sk: Skeleton3D, include_legs := false) -> void:
	_samples.clear()
	var mesh := sk.find_child("Mannequin", true, false) as MeshInstance3D
	var skin := mesh.skin
	var ids := PackedInt32Array()
	var groups := {}
	for b in skin.get_bind_count():
		var bone := skin.get_bind_name(b)
		var i := sk.find_bone(bone) if bone != &"" else skin.get_bind_bone(b)
		ids.append(i)
		if i == sk.find_bone("Head"):
			groups[b] = "head"
		for side: String in ["Left", "Right"]:
			if include_legs and sk.get_bone_name(i) in [side + "UpperLeg", side + "LowerLeg", side + "Foot", side + "Toes"]:
				groups[b] = "leg"
			var hand := sk.find_bone(side + "Hand")
			var ancestor := i
			while ancestor >= 0 and ancestor != hand:
				ancestor = sk.get_bone_parent(ancestor)
			if ancestor == hand:
				groups[b] = "hand"
	for surface in mesh.mesh.get_surface_count():
		var data := mesh.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var count := bones.size() / verts.size()
		for j in verts.size():
			var first := j * count
			var best := first
			for k in range(first, first + count):
				if weights[k] > weights[best]:
					best = k
			if not groups.has(bones[best]):
				continue
			var parts := []
			for k in range(first, first + count):
				if weights[k] > 0.0:
					var b := bones[k]
					parts.append([ids[b], skin.get_bind_pose(b) * verts[j], weights[k]])
			_samples.append([groups[bones[best]], parts])


func _measure(sk: Skeleton3D) -> void:
	_frames += 1
	var transforms: Array[Transform3D] = []
	for i in sk.get_bone_count():
		transforms.append(sk.global_transform * sk.get_bone_global_pose(i))
	for sample: Array in _samples:
		var pos := Vector3.ZERO
		for part: Array in sample[1]:
			pos += (transforms[part[0]] * (part[1] as Vector3)) * float(part[2])
		_sample_vertex(sample[0], pos)


func _sample_vertex(group: String, pos: Vector3) -> void:
	_minimum[group] = minf(_minimum[group], pos.z + 4.85)
	if group == "hand":
		_minimum.floor = minf(_minimum.floor, pos.y)


func _run() -> void:
	var failed := false
	for force: float in [145.0, 240.0]:
		var scene := (load("res://demo/demo.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		var actor := scene.get_node("Standing") as CharacterBody3D
		actor.position = Vector3(-1.5, 0, -3.85)
		actor.rotation.y = PI
		var sk: Skeleton3D = actor.skeleton
		_collect(sk)
		for i in 30:
			await physics_frame
		_minimum = {"head": INF, "hand": INF, "floor": INF}
		_frames = 0
		sk.skeleton_updated.connect(_measure.bind(sk))
		actor.shove(&"UpperChest", Vector3.FORWARD * force)
		for i in 150:
			await physics_frame
		print("MESH %.0f Ns, %d frames, clearance (mm) head-wall %.1f hand-wall %.1f hand-floor %.1f" %
			[force, _frames, _minimum.head * 1000, _minimum.hand * 1000, _minimum.floor * 1000])
		if _frames < 140 or _minimum.hand > 0.04:
			failed = true
		for clearance: float in _minimum.values():
			if not is_finite(clearance) or clearance < -0.005:
				failed = true
		scene.queue_free()
		await process_frame
	quit(1 if failed else 0)
