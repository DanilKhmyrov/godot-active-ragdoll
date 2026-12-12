extends RigidBody3D

## One collision can transfer momentum over several ticks before the crate separates.
const IMPACT_WINDOW := 0.065

var characters: Array[CharacterBody3D]
var _previous_velocity := Vector3.INF
var _contact_age := {}


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var contacts := {}
	var total := 0.0
	for index in state.get_contact_count():
		var magnitude := state.get_contact_impulse(index).length()
		total += magnitude
		var bone := state.get_contact_collider_object(index) as PhysicalBone3D
		if not bone:
			continue
		var key := StringName(bone.bone_name)
		for actor in characters:
			if not is_instance_valid(actor) or actor.ragdoll.bones.get(key) != bone:
				continue
			if not contacts.has(actor):
				contacts[actor] = {"bone": key, "peak": magnitude, "weight": 0.0}
			var hit: Dictionary = contacts[actor]
			hit.weight += magnitude
			if magnitude > hit.peak:
				hit.bone = key
				hit.peak = magnitude
			break
	# A fast CCD collision can report only part of its impulse on the first contact.
	# Share the measured horizontal momentum change across simultaneous contacts.
	if _previous_velocity.is_finite() and total > 0.0:
		var lost := (_previous_velocity - state.linear_velocity).slide(Vector3.UP) * mass
		for actor in contacts:
			var hit: Dictionary = contacts[actor]
			var age: float = _contact_age.get(actor, 0.0)
			if age < IMPACT_WINDOW:
				actor.ragdoll.puppet_contact(hit.bone, lost * (hit.weight / total))
	var next_age := {}
	for actor in contacts:
		next_age[actor] = float(_contact_age.get(actor, 0.0)) + state.step
	_contact_age = next_age
	_previous_velocity = state.linear_velocity
