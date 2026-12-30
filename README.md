# Active Ragdoll for Godot 4

![Hits, a shove, a knock-down, a kicked leg](docs/hits.gif)

Active ragdolls for humanoid `Skeleton3D`s. Physical bones are driven by muscles towards the animated pose, so
bodies react to hits, stumble, fall, lie on the ground and get up instead of just going limp.

- Puppet mode: the body is always physical, the animation is the target. Hits push the struck part, heavy ones make
  the character stumble and step to catch itself, or fall.
- Knock-downs from the hit point: the struck part goes first and the body topples over its feet.
- Falling alive: arms reach for the ground, the head is protected. Death: legs give out first.
- Lying hurt: the body moves, holds the wound, then gets up from where it lies (from the back or onto hands and
  knees).
- Hit reactions and stagger on plain animation, a procedural crawl, self-collision, no rubber stretching.

Godot 4.4+, Jolt or Godot Physics.

![Getting up from the back and from face down](docs/getup.gif)

## New in 0.7.0

![The same 125 N·s shove towards a 32 cm curb in 0.6.0 and 0.7.0](docs/curb-070.gif)

Press **G** for a forward trip over a curb. **Shift+G** repeats the shove with obstacle detection disabled.
A slow stumble can stop against a step. At higher speed the feet stop, the torso continues forward and the arms
reach out to cushion the landing. The controller must actually lose travel with a low obstacle in a foot's path.
The check runs during a stumble, so it leaves ordinary walking and stair climbing to your controller.

Set `step_mask` to the static world layers in `collision_mask` and keep moving the controller at
`stumble_velocity()`. The default mask is zero. `trip_speed` sets the speed into the obstacle needed to trip
(default 0.85 m/s). Use `tripped()` in the `balance_lost` callback to identify a blocked step, then call
`release("fall")` as usual. The forward reach uses a +Z-facing humanoid with an UpperChest and both arm chains.

The demo sets optional `step_clearance` samples for its mannequin. Each Vector4 holds a bone-local point
and a clearance radius in metres. Fit these to your own mesh in parent-to-child order. The visual correction
uses extra rays during stumbles and after trips. Small intersections can remain at corners.

Run `godot --headless --fixed-fps 60 --script res://demo/tools/probe_step.gd` for the obstacle and recovery cases.
Use `probe_step_mesh.gd` with the same options to check the skinned head, hands and legs against the floor and curb.

## New in 0.6.0

![The same forward shove toward a wall in 0.5.0 and 0.6.0](docs/wall-060.gif)

Press **V** to replay a 145 N·s shove from one metre away. **Shift+V** repeats it with the wall catch disabled.
The puppet reaches with each arm independently, bends its elbows and opens its hands. A wrist near the wall slows the
stumble along the wall normal. A glancing impact can still carry the character sideways, and a hard hit can overwhelm the arms.

Set `wall_mask` to static world layers included in `collision_mask` to enable this on your puppet. It defaults to zero.
The reach expects a humanoid facing local +Z, with UpperArm and LowerArm bodies on each participating side.
Keep moving the controller at `stumble_velocity()` during the catch. Hands and fingers are posed visually on the
standard humanoid rig. The forearms provide the physical contact. Moving obstacles and low rails are outside this feature.

Run `godot --headless --fixed-fps 60 --script res://demo/tools/probe_wall.gd` for the eight wall cases.
Use `probe_wall_mesh.gd` with the same options to check skinned head and hand clearance in the demo.

## New in 0.5.0

![Crate impact at 14 and 20 m/s](docs/crate-050.gif)

Press Q to throw a crate. Light contact barely shifts the character, a stronger impact triggers a catch step, and a heavy impact can knock the character down. Side shoves now lead with the foot in the direction of travel.

## New in 0.4.0

![The same fall in 0.3.0 and 0.4.0](docs/fall-040.gif)

During a sideways fall, the arms keep reaching toward the floor as the torso rolls. When a supporting leg buckles, the brace follows the motion of the chest and hips. Opposing thighs can collide, and the visible legs are corrected near the floor after the skeleton restores their lengths.

## New in 0.3.0

![The same two shoves in 0.2.0 and 0.3.0](docs/balance-030.gif)

A second shove changes the momentum of a stumble. Push in the same direction and the feet can lose the race. Push back before the trip and the character can catch itself. A hit to a raised leg lets the other foot support the body. The demo also passes the contact point into shoves and knock-downs, so hitting one side of the chest turns it.

## Install

Copy `addons/active_ragdoll` into your project's `addons/`. Enabling the plugin is optional, the classes are global.

## Demo

The repository is a Godot project, open it and press F5. Click a mannequin to shoot, shove, kill or knock it down
(1–4, power slider). WASD walks, Q throws a crate, C crawl, R get up, P puppet mode, T slow motion, B shows the
physical bodies.

`demo/tools/` has headless checks (`demo_check.gd`) and probes for each behaviour. The demo isn't included in the
addon download.

Mannequin and animations: [Quaternius Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html)
1 and 2 (CC0). The face-down get-up is built from key poses in `demo/getup_front.gd`.

## Usage

```gdscript
# Skeleton retargeted to SkeletonProfileHumanoid bone names (import with a BoneMap).
var ragdoll := ActiveRagdoll.create($Skeleton3D, RagdollProfile.humanoid())
ragdoll.collision_layer = 1 << 9   # own layer, not in the mask
ragdoll.collision_mask = 1         # world
ragdoll.wall_mask = 1              # optional forward wall catches
ragdoll.step_mask = 1              # optional trips on blocked catch steps

# Puppet mode
ragdoll.puppet(true)
ragdoll.puppet_hit(&"LeftUpperArm", dir * 12.0)
ragdoll.balance_lost.connect(func(): ragdoll.release("fall"))
# while ragdoll.stumbling(): move the character at ragdoll.stumble_velocity()

# Knocked down / killed
ragdoll.knock(&"UpperChest", dir * 150.0, "fall", velocity)
ragdoll.knock(&"Head", dir * 20.0, "die", velocity)

# On the ground
ragdoll.settled.connect(func(): ragdoll.writhe())

# Getting up: place the character on the lying body, play the clip, let the body follow it
var clip := anim.get_animation("GetUp")
character.global_transform = ragdoll.get_up_transform(character, ActiveRagdoll.clip_pose(skeleton, clip, "Hips"))
anim.play("GetUp")
ragdoll.get_up(clip.length)

# Without puppet mode
ragdoll.hit(&"LeftUpperArm", dir * 7.0)       # upper body reacts, legs keep animating
ragdoll.stagger(&"UpperChest", dir * 12.0)    # step at ragdoll.stagger_velocity() while staggering()
```

See `demo/character.gd` for a complete character.

For a shove or knock-down at a known contact point, pass its world position as the final argument to `puppet_hit`, `stagger` or `knock`. An off-centre impulse can turn the struck physical bone.

For lateral recovery steps, set `ragdoll.lateral_steps = true` on a humanoid with `LeftFoot` and `RightFoot`. Keep moving at `stumble_velocity()` and play a standing pose while `side_stepping()` is true. The foot pins move the leading foot sideways and then bring the trailing foot under the body. The demo enables this option.

For collisions already resolved by the physics engine, call `puppet_contact(bone_name, impulse)` with the new world-space impulse transferred during a physics tick in N·s. This triggers a balance response without adding a second physical impulse. The demo crate uses its change in horizontal momentum and splits it across simultaneous contacts.

## How it works

Each physical bone has a muscle: a velocity motor that turns it relative to its physical parent towards the target
pose, giving the parent the opposite change, so momentum is kept. Torque springs are unstable on light bodies at game
tick rates and tear the joints apart. In puppet mode pins also pull bodies towards their animated place (the upper
body relative to the hips, the hips and feet in the world). Behaviours change muscle tone, pins and targets.

## API

`ActiveRagdoll`:

| | |
|---|---|
| `create(skeleton, profile)` | build bodies and modifiers |
| `start(v)`, `stop()`, `is_running()` | whole-body ragdoll on / off |
| `collapse()`, `fall()` | death, alive fall (call after `start`) |
| `knock(bone, impulse, how, v)` | knocked down by a blow, from any mode |
| `hit(bone, impulse)` | upper-body hit reaction on plain animation |
| `stagger(bone, impulse)`, `staggering()`, `stagger_velocity()` | blow that may knock over, without puppet mode |
| `puppet(on)`, `puppet_hit(bone, impulse, unpin, balance)`, `release(how)` | puppet mode |
| `drift()`, `stumbling()`, `stumble_velocity()` | where the feet should go |
| `tripped()` | a low obstacle caused the fall, cleared on the next start, puppet reset or stop |
| `wall_bracing()` | at least one arm is reaching for a static wall |
| `writhe()`, `writhing()` | hurt on the ground |
| `lying_on_back()`, `lying_face_down()`, `roll_over()` | lying |
| `get_up_transform()`, `clip_pose()`, `get_up(duration)` | getting up along a clip |
| `add_crawl_modifier()` | procedural crawl (`CrawlModifier`) |
| signals `settled`, `balance_lost`, `recovered` | |

Most numbers are exported on the node (pins, stumbling, muscle stiffness, `max_arm_twist`, `writhe_time` …).

`RagdollProfile.humanoid()` gives 15 bodies, 75 kg. Each bone: capsule `to`/`radius`, `mass`, `joint` (cone or
hinge) and `limits`, `group`, optional `hang` (centre the limits on a hanging arm for T-pose rigs). Fit the radii to
your mesh, see `MANNEQUIN_RADII` in the demo.

## Tips

- If knees or elbows bend the wrong way, flip `knee_sign` / `elbow_sign` in the profile.
- Puppet mode costs the most. Switch it off for characters far away.

## License

MIT © 2026 Danil Khmyrov, see [`LICENSE`](addons/active_ragdoll/LICENSE).
