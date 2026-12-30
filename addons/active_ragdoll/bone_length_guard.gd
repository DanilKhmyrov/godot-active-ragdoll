class_name BoneLengthGuard
extends SkeletonModifier3D
## Keeps bone lengths while a ragdoll simulates. PhysicalBoneSimulator3D copies each body's full transform into the
## skeleton, so when the solver lets joints separate for a moment (a hard hit, a wall, a kinematic parent moving fast
## during a partial ragdoll) the mesh stretches like rubber. Placed right after the simulator, this modifier keeps
## the physics rotations but puts every simulated bone (except the ragdoll's root) back at its rest offset from its
## parent:
## a leg near the floor can relax its rest offset to avoid clipping. In puppet mode this also shows the
## ActiveRagdoll.kinematic bones exactly at their target.

var ragdoll: ActiveRagdoll
var _bones: PackedInt32Array = []
var _leg_bodies := {}
var _fingers := {}


func setup(ar: ActiveRagdoll) -> void:
	ragdoll = ar
	_bones.clear()
	_leg_bodies.clear()
	var sk := ar.skeleton
	_fingers.clear()
	for side: String in ["Left", "Right"]:
		var fingers := PackedInt32Array()
		for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			for joint: String in ["Metacarpal", "Proximal", "Intermediate", "Distal"]:
				var index := sk.find_bone(side + finger + joint)
				if index >= 0:
					fingers.append(index)
		_fingers[side] = fingers
	for n: String in ar.bones:
		var i := sk.find_bone(n)
		# the ragdoll's root (hips: no physical parent) moves freely — its offset from the skeleton root is the fall
		if i >= 0 and ar.physical_parent(n) != "":
			_bones.append(i)
			if ragdoll._group[n] == "legs":
				_leg_bodies[i] = ar.bones[n]
		# bones between physical ones (neck, shoulders) take their offset from animation — already right


## Compatibility callback for Godot 4.4.
func _process_modification() -> void:
	_process_modification_with_delta(0.0)


func _process_modification_with_delta(_delta: float) -> void:
	if ragdoll == null or not (ragdoll.is_running() or ragdoll.hitting()):
		return
	var sk := get_skeleton()
	if sk == null:
		return
	for i in _bones:
		sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin)
		if ragdoll.is_running() and not ragdoll.is_puppet() and _leg_bodies.has(i):
			_keep_above_floor(sk, i, _leg_bodies[i])
	var palm_weight := ragdoll._palm_weight()
	if palm_weight > 0.0:
		if not ragdoll.is_puppet() and ragdoll.bones.has("Head"):
			_keep_head_clear(sk, ragdoll.bones["Head"])
		for side: String in ragdoll._wall_planes:
			_open_hand(sk, side, ragdoll._wall_planes[side], palm_weight)
	elif ragdoll.tripped() and not ragdoll.is_puppet():
		if ragdoll.bones.has("Head"):
			_keep_above_floor(sk, ragdoll._idx["Head"], ragdoll.bones["Head"])
		for side: String in ["Left", "Right"]:
			_open_hand(sk, side, Plane(), 1.0)
	if ragdoll.tripped() or (ragdoll.stumbling() and ragdoll.step_mask != 0):
		_step_clearance(sk)
	# puppet: bones shown exactly as the target (a hand holding something)
	if ragdoll.is_puppet() and not ragdoll.kinematic.is_empty() and ragdoll._target_mod:
		var tg: Dictionary = ragdoll._target_mod.targets
		for n: String in ragdoll.kinematic:
			if tg.has(n):
				sk.set_bone_global_pose(ragdoll._idx[n], tg[n])


# The controller may stop against a step before the toes clear it. Test the
# visible pose after the physics rotations and rest offsets have been applied.
func _step_clearance(sk: Skeleton3D) -> void:
	var space := sk.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = ragdoll.collision_mask & ~ragdoll.collision_layer
	for bone: String in ragdoll.step_clearance:
		if ragdoll.kinematic.has(bone):
			continue
		var i := sk.find_bone(bone)
		if i < 0:
			continue
		var pose := sk.get_bone_global_pose(i)
		var world := sk.global_transform * pose
		var lift := 0.0
		var push := Vector3.ZERO
		for sample: Vector4 in ragdoll.step_clearance[bone]:
			var center := world * Vector3(sample.x, sample.y, sample.z)
			ray.to = center - Vector3.UP * sample.w
			ray.from = ray.to + Vector3.UP * 0.085
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and hit.normal.y > 0.6:
				lift = maxf(lift, hit.position.y - ray.to.y)
			if ragdoll.tripped() and not bone.ends_with("UpperLeg") and bone != "Head":
				# The toes approach the near face. Knees may come down on
				# the far face after crossing the edge.
				var span := ragdoll._trip_dir * sample.w
				for sign_value: float in [-1.0, 1.0]:
					ray.from = center
					ray.to = center + span * sign_value
					hit = space.intersect_ray(ray)
					if not hit.is_empty() and absf(hit.normal.y) < 0.25:
						var normal: Vector3 = hit.normal
						var depth := sample.w - normal.dot(center - hit.position)
						if depth > push.length():
							push = normal * depth
		if lift > 0.0 or not push.is_zero_approx():
			pose.origin += sk.global_basis.inverse() * (Vector3.UP * lift + push).limit_length(0.07)
			sk.set_bone_global_pose(i, pose)


## Softly limit the rest-length correction when it would push a limb or head through the ground.
func _keep_above_floor(sk: Skeleton3D, i: int, body: PhysicalBone3D) -> void:
	var pose := sk.get_bone_global_pose(i)
	var visible_body := sk.global_transform * pose * body.body_offset
	var radius: float = body.get_meta(&"ragdoll_radius", 0.05)
	var length: float = body.get_meta(&"ragdoll_length", 0.2)
	var half_segment := maxf(length * 0.5 - radius * 0.75, 0.005)
	var axis := visible_body.basis.z.normalized()
	var start_height := maxf(radius, body.global_position.y - visible_body.origin.y + radius)
	var lift := 0.0
	var space := sk.get_world_3d().direct_space_state
	for offset: float in [-half_segment, 0.0, half_segment]:
		var surface := visible_body.origin + axis * offset - Vector3.UP * radius
		var ray := PhysicsRayQueryParameters3D.create(surface + Vector3.UP * start_height, surface, ragdoll.collision_mask)
		ray.exclude = [body.get_rid()]
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and (hit.normal as Vector3).y >= 0.5:
			lift = maxf(lift, (hit.position as Vector3).y - surface.y)
	if lift > 0.0:
		pose.origin += sk.global_basis.inverse() * (Vector3.UP * lift)
		sk.set_bone_global_pose(i, pose)


## Humanoid hands extend beyond the physical forearms. Rotate fingers up as the
## wrist nears the wall, leaving physical and explicitly driven hands alone.
func _open_hand(sk: Skeleton3D, side: String, wall: Plane, blend: float) -> void:
	var hand := side + "Hand"
	var i := sk.find_bone(hand)
	if i < 0 or ragdoll.bones.has(hand) or ragdoll.kinematic.has(hand):
		return
	var wrist := sk.global_transform * sk.get_bone_global_pose(i).origin
	var lower := sk.find_bone(side + "LowerArm")
	var upper := sk.find_bone(side + "UpperArm")
	if lower < 0 or upper < 0:
		return
	var space := sk.get_world_3d().direct_space_state
	var near_wall := wall.normal != Vector3.ZERO and wall.distance_to(wrist) < 0.32
	# After a fall, guard a trapped hand only where the wall still exists.
	if near_wall and not ragdoll.wall_bracing():
		var at := wall.project(wrist + Vector3.UP * 0.10)
		var ray := PhysicsRayQueryParameters3D.create(at + wall.normal * 0.25,
			at - wall.normal * 0.05, ragdoll.wall_mask & ragdoll.collision_mask)
		var hit := space.intersect_ray(ray)
		near_wall = not hit.is_empty() and wall.normal.dot(hit.normal) > 0.9
	# Restoring bone lengths can put the wrist behind the physical forearm.
	if near_wall:
		_clear_link(sk, upper, lower, wall, 0.065, blend)
		_clear_link(sk, lower, i, wall, 0.049, blend)
		wrist = sk.global_transform * sk.get_bone_global_pose(i).origin
	var ground := Plane()
	if not ragdoll.is_puppet():
		var down := PhysicsRayQueryParameters3D.create(wrist + Vector3.UP * 0.25,
			wrist - Vector3.UP * 0.32, ragdoll.collision_mask)
		var hit := space.intersect_ray(down)
		if not hit.is_empty() and hit.normal.y > 0.75:
			ground = Plane(hit.normal, hit.position)
			_clear_link(sk, upper, lower, ground, 0.06, blend)
			_clear_link(sk, lower, i, ground, 0.062, blend)
	var near_floor := ground.normal != Vector3.ZERO
	if not near_wall and not near_floor:
		return
	var world := sk.global_transform * sk.get_bone_global_pose(i)
	var elbow := sk.global_transform * sk.get_bone_global_pose(lower).origin
	var surface := wall if near_wall else ground
	var distance := surface.distance_to(world.origin)
	var up := Vector3.UP
	var along := (world.origin - elbow).slide(surface.normal)
	if near_wall:
		world.origin += wall.normal * blend * clampf(0.049 - distance, 0.0, 0.049)
		if not ragdoll.is_puppet() and along.length() > 0.05:
			up = up.slerp(along.normalized(), smoothstep(0.25, 0.55, ragdoll._t))
	else:
		up = along.normalized() if along.length() > 0.05 else Vector3.FORWARD
	if near_floor:
		var height := ground.distance_to(world.origin)
		world.origin += ground.normal * clampf(0.062 - height, 0.0, 0.06)
		if near_wall:
			# At a corner the fingers can only extend along the intersection.
			var sideways := wall.normal.cross(ground.normal).normalized()
			if side == "Right":
				sideways = -sideways
			up = sideways.slerp(up, smoothstep(0.15, 0.30, height))
			distance = minf(distance, height)
	var weight := blend * (1.0 - smoothstep(0.19, 0.32, distance))
	var palm := Basis.looking_at(surface.normal, up)
	world.basis = world.basis.orthonormalized().slerp(palm, weight).scaled(world.basis.get_scale())
	world.origin += wall.normal * blend * clampf(0.049 - distance, 0.0, 0.049)
	sk.set_bone_global_pose(i, sk.global_transform.affine_inverse() * world)
	for finger: int in _fingers[side]:
		var rest := sk.get_bone_rest(finger).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(finger, sk.get_bone_pose_rotation(finger).slerp(rest, weight))


# Rotate about the joint, preserving the length and the in-plane direction.
func _clear_link(sk: Skeleton3D, parent: int, tip: int, wall: Plane, clearance: float, blend: float) -> void:
	var world := sk.global_transform * sk.get_bone_global_pose(parent)
	var end := sk.global_transform * sk.get_bone_global_pose(tip).origin
	if wall.distance_to(end) >= clearance:
		return
	var arm := end - world.origin
	var tangent := arm.slide(wall.normal)
	if tangent.is_zero_approx() or arm.is_zero_approx():
		return
	var normal := clampf((clearance - wall.distance_to(world.origin)) / arm.length(), -1.0, 1.0)
	var direction := wall.normal * normal + tangent.normalized() * sqrt(maxf(0.0, 1.0 - normal * normal))
	var swing := Quaternion(arm.normalized(), direction.normalized())
	world.basis = Basis(Quaternion.IDENTITY.slerp(swing, blend)) * world.basis
	sk.set_bone_global_pose(parent, sk.global_transform.affine_inverse() * world)


func _keep_head_clear(sk: Skeleton3D, body: PhysicalBone3D) -> void:
	var i: int = ragdoll._idx["Head"]
	var pose := sk.get_bone_global_pose(i)
	var center := (sk.global_transform * pose * body.body_offset).origin
	var radius := float(body.get_meta(&"ragdoll_radius", 0.1))
	for plane: Plane in ragdoll._wall_planes.values():
		var depth := radius + 0.015 - plane.distance_to(center)
		if depth <= 0.0:
			continue
		var ray := PhysicsRayQueryParameters3D.create(center + plane.normal * radius,
			center - plane.normal * (radius + 0.015), ragdoll.wall_mask & ragdoll.collision_mask)
		var hit := sk.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and plane.normal.dot(hit.normal) > 0.9:
			pose.origin += sk.global_basis.inverse() * (plane.normal * minf(depth, 0.06))
			sk.set_bone_global_pose(i, pose)
			return
