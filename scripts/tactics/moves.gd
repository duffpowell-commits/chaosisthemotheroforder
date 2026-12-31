extends RefCounted
## What everybody's body does in a fight: which clip, turned which way, how fast, and when a blow is seen to land.
## Looks only (combat animation review, Dec 30, 2026): battle.gd has already decided everything before anything here runs, and
## nothing here is read back by a rule, a save or the bot. Clips and where they come from: assets/characters/meshy/SOURCES.md.

const Battle = preload("res://scripts/tactics/battle.gd")
## How much ground a clip covers in a second at its own pace (measured by tools/clips/retarget_ual.gd). It is played as fast as
## the body travels, so feet stay where they are put: the old sneak covered 0.4 m of every 2.9.
const PACE := {"run": 4.73, "crouch_walk": 1.51, "limp": 5.32, "walk": 1.42}
const PUT_AWAY := ["throw", "kneel_work", "use", "radio", "punch", "talk", "get_up"]   # both hands are busy: no gun in them
const RELOAD_AFTER := 3   # shots; only something to see, nobody runs out
const AIM_S := 0.24       # from raising the gun to the shot
const REACH_S := 0.30     # from the first step in to the blow
const THROW_S := 0.52     # from the wind-up to the can leaving the hand
const FLY_S := 0.38       # in the air
const WORK_S := 0.55      # from bending over a box, a radio or a person to it showing
const AWAY_S := 0.5       # out of the street
const FADE := 0.14

var t                     # the fight (tactical.gd)
var cues := {}            # unit -> [clip, until (ms), speed, from (s)]
var shown := {}           # unit -> what is seen of them until the blow lands: {hp, up, gave_up, stable, out}
var last := {}            # unit -> [where the feet were, the hp that was seen]
var waiting := 0          # blows and throws still on their way
var behind := {}          # unit -> did the last blow come from behind them?
var owed := {}            # unit -> blows still to land on them
var fired := {}           # unit -> shots since they last reloaded
var grips := {}           # body -> how a gun lies in that hand
var yaw := {}             # unit -> which way the body is seen to look, on its way to where the rules say


func _init(fight) -> void:
	t = fight


# ---------- what is seen ----------

## Keep showing everybody as they are now, while the rules go ahead.
func hold(who: Array = t.battle.units) -> void:
	for u in who:
		if not shown.has(u):
			shown[u] = {"hp": u.hp, "up": u.alive(), "gave_up": u.surrendered, "stable": u.stabilized, "out": u.escaped, "dead": u.dead,
				"stun": u.stun, "side": u.side}


## Everybody nothing is about to land on: shown as they are.
func let_go_but(who: Array) -> void:
	for u in shown.keys():
		if u not in who:
			shown.erase(u)


func let_go(u) -> void:
	shown.erase(u)


func let_all_go() -> void:
	shown.clear()


func hp(u) -> int:
	return shown[u].hp if shown.has(u) else u.hp


func up(u) -> bool:
	return shown[u].up if shown.has(u) else u.alive()


func gave_up(u) -> bool:
	return shown[u].gave_up if shown.has(u) else u.surrendered


func out(u) -> bool:
	return shown[u].out if shown.has(u) else u.escaped


func stable(u) -> bool:
	return shown[u].stable if shown.has(u) else u.stabilized


func dead(u) -> bool:
	return shown[u].dead if shown.has(u) else u.dead


func stunned(u) -> bool:
	return (shown[u].stun if shown.has(u) else u.stun) > 0


func ours(u) -> bool:
	return (shown[u].side if shown.has(u) else u.side) == Battle.US


## One blow of several has landed: what is shown goes down by one, and the last one shows the truth.
func struck(u, last_one := true, from = null) -> void:
	if from != null and t.unit_nodes.has(u) and t.unit_nodes.has(from):   # they go down away from it
		var n: Node3D = t.unit_nodes[u]
		behind[u] = (t.unit_nodes[from].global_position - n.global_position).dot(-n.global_basis.z) < 0.0
	owed[u] = maxi(0, owed.get(u, 0) - 1)
	if last_one and owed[u] == 0 or not shown.has(u):
		let_go(u)
	else:
		shown[u].hp = maxi(1, shown[u].hp - 1)


# ---------- cues ----------

func cue(u, clip: String, seconds := 0.0, speed := 1.0, from := 0.0) -> void:
	if not t.unit_nodes.has(u) or not t.unit_nodes[u].has_meta("anim"):
		return
	var ap: AnimationPlayer = t.unit_nodes[u].get_meta("anim")
	var a := ap.get_animation("c/" + clip)
	ap.speed_scale = 1.0
	if seconds <= 0.0:
		seconds = (a.length - from) / speed
	cues[u] = [clip, _now() + int(seconds * 1000.0), speed, from]
	ap.play("c/" + clip, FADE, speed)
	ap.seek(from, true)


var clock := 0.0   # game seconds, so a paused or slowed fight holds its poses too

func _now() -> int:
	return int(clock * 1000.0)


func busy(u) -> bool:
	return cues.has(u) and cues[u][1] > _now()


func turn_to(u, at: Vector3) -> void:
	var n: Node3D = t.unit_nodes.get(u)
	var d: Vector3 = at - n.global_position if n != null else Vector3.ZERO
	if Vector2(d.x, d.z).length() > 0.05:
		n.rotation.y = atan2(d.x, d.z) + PI


## Something that happens when the hand gets there.
func after(seconds: float, what: Callable) -> void:
	waiting += 1
	t.get_tree().create_timer(seconds, false).timeout.connect(func():
		waiting -= 1
		if is_instance_valid(t) and t.is_inside_tree() and t.moves == self:   # not after leaving, nor in the next fight
			what.call())


## Gun up and turned. The shot itself is AIM_S later (tactical.gd _shot_lands).
func aim(from, to) -> void:
	turn_to(from, t.to_world(to.pos))
	cue(from, "ready", AIM_S + 0.1)


func shoot(from) -> void:
	cue(from, "fire", 0.55)
	fired[from] = fired.get(from, 0) + 1


# ---------- every picture ----------

func step(delta: float) -> void:
	clock += delta
	for u in t.battle.units:
		var n: Node3D = t.unit_nodes.get(u)
		if n == null or not n.has_meta("anim"):
			continue
		var ap: AnimationPlayer = n.get_meta("anim")
		var feet := n.global_position
		var was: Array = last.get(u, [feet, hp(u)])
		var way: Vector3 = feet - was[0]
		var speed := Vector2(way.x, way.z).length() / maxf(delta, 0.0001) if way.length() < 3.0 else 0.0   # further is a board being set up
		var fresh := not last.has(u)
		if was[1] > hp(u) and up(u):
			cue(u, "hit_head" if behind.get(u, false) else "hit_chest", 0.0, 0.8)
		last[u] = [feet, hp(u)]
		_turn_body(u, n, delta)
		_in_hand(u, n)
		if busy(u) and up(u) and not (speed > 0.3 and cues[u][0] != "dive"):
			continue
		if speed <= 0.3 and up(u) and cues.has(u) and cues[u][0] == "fire" and fired.get(u, 0) >= RELOAD_AFTER:
			fired[u] = 0
			cue(u, "reload", 0.0, 1.25)
			continue
		cues.erase(u)
		var want := _rest(u)
		var pace := 1.0
		if up(u) and speed > 0.3:
			want = "limp" if ours(u) and hp(u) <= 1 else ("crouch_walk" if t.sneak_walk and u == t.selected and t.busy else "run")
			if not ours(u) and u.state == Battle.PATROL and u.nerve > 0:
				want = "walk"
			pace = clampf(speed / PACE[want], 0.4, 2.4)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(way.x, way.z) + PI, minf(1.0, delta * 14.0))
		var full := "c/" + want
		if ap.assigned_animation != full:
			ap.play(full, 0.22 if pace == 1.0 else FADE)
			if ap.get_animation(full).loop_mode != Animation.LOOP_NONE and pace == 1.0:
				ap.seek(fmod(feet.x * 1.7 + feet.z * 0.9 + 20.0, ap.current_animation_length))   # nobody breathes in step
			if fresh and not up(u):
				ap.seek(ap.current_animation_length, true)   # a fight picked up again: they went down a while ago
		ap.speed_scale = pace


## Rules turn people in one go; bodies take a moment over it. A shield turns with its owner, so he doesn't.
func _turn_body(u, n: Node3D, delta: float) -> void:
	var want := n.rotation.y
	if u.kind == "shield" or not yaw.has(u) or not up(u):
		yaw[u] = want
	yaw[u] = lerp_angle(yaw[u], want, 1.0 - exp(-delta * 18.0))
	(n.get_node("Body") as Node3D).rotation.y = PI + angle_difference(want, yaw[u])


## Standing still, or not standing at all.
func _rest(u) -> String:
	if gave_up(u):
		return "hands_up"
	if not up(u):
		return "death" if behind.get(u, not ours(u)) else "knockback"
	if stunned(u):
		return "stagger"
	if u.busy > 0:
		return "radio"
	if u.hidden and u.side == Battle.US or _behind_low_cover(u) and u.kind != "marksman":
		return "crouch"
	if u.kind == "shield" and u.side == Battle.REGIME:
		return "shield"
	if _armed(u) and (u.overwatch or t.selected == u and t.aimed != null and ours(u) or not ours(u) and u.state != Battle.PATROL):
		return "ready"
	if u.side == Battle.US and hp(u) <= 1:
		return "wounded"
	return "stand"


## The rifles stay slung at a strike or a march until somebody fires.
func _armed(u) -> bool:
	return not t.battle.nonviolent or t.battle.shots_fired


## Shooting has started and there is a crate to get behind.
func _behind_low_cover(u) -> bool:
	if t.battle.nonviolent and not t.battle.shots_fired or u.side == Battle.REGIME and u.state == Battle.PATROL:
		return false
	if u.side == Battle.US and not t.battle.alive_units(Battle.REGIME).any(func(g): return g.state != Battle.PATROL):
		return false
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if Battle.in_bounds(u.pos + d) and t.battle.tile(u.pos + d) == Battle.HALF:
			return true
	return false


# ---------- in the hand ----------

## What they fight with: a pistol for ours, a carbine for the police, the marksman's long rifle, and a baton while a strike or a
## march is still batons. All of it is boxes, so the painted yards draw every weapon in one go (painted_yard.gd hand_parts).
func arm(u, n: Node3D) -> void:
	var skel: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var hand := BoneAttachment3D.new()
	hand.bone_name = "RightHand"
	skel.add_child(hand)
	var gun := Node3D.new()
	hand.add_child(gun)
	gun.transform = _grip(n, skel)
	var parts := [[Vector3(0.034, 0.045, 0.2), Vector3(0, 0.045, -0.055)], [Vector3(0.03, 0.1, 0.045), Vector3(0, -0.01, 0.012)]]
	var tip := Vector3(0, 0.05, -0.17)
	if u.side == Battle.REGIME:
		var long: bool = u.kind == "marksman"
		var barrel := 0.5 if long else 0.18
		parts = [[Vector3(0.045, 0.075, 0.34), Vector3(0, 0.045, -0.08)], [Vector3(0.03, 0.1, 0.045), Vector3(0, -0.01, 0.012)],
			[Vector3(0.024, 0.024, barrel), Vector3(0, 0.055, -0.25 - barrel / 2.0)], [Vector3(0.035, 0.08, 0.17), Vector3(0, 0.025, 0.17)],
			[Vector3(0.04, 0.045, 0.2), Vector3(0, 0.115, -0.06)] if long else [Vector3(0.03, 0.14, 0.05), Vector3(0, -0.05, -0.16)]]
		tip = Vector3(0, 0.055, -0.26 - barrel)
		var stick := Node3D.new()
		hand.add_child(stick)
		stick.transform = gun.transform
		_part(stick, Vector3(0.036, 0.56, 0.036), Vector3(0, 0.2, -0.05)).rotation.x = -0.35
		n.set_meta("stick", stick)
	for p in parts:
		_part(gun, p[0], p[1])
	gun.set_meta("tip", tip)
	n.set_meta("gun", gun)


func _part(on: Node3D, size: Vector3, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = t._flat(Color(0.06, 0.06, 0.07), 0.4)
	mi.position = at
	on.add_child(mi)
	return mi


## How it lies in the palm: worked out from the aiming pose, so that a raised barrel looks exactly where its owner does.
func _grip(n: Node3D, skel: Skeleton3D) -> Transform3D:
	var kind := str(skel.get_bone_count()) + str(n.get_node("Body").get_meta("kind", n.get_node("Body").scene_file_path))
	if not grips.has(kind):
		var ap: AnimationPlayer = n.get_meta("anim")
		ap.play("c/ready")
		ap.seek(0.0, true)
		var palm: Transform3D = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("RightHand"))
		ap.play("c/stand")
		grips[kind] = Transform3D(palm.basis.inverse() * n.global_transform.basis, Vector3(0, 8.0, 2.0))
	return grips[kind]


func _in_hand(u, n: Node3D) -> void:
	if not n.has_meta("gun"):
		return
	var away: bool = gave_up(u) or cues.has(u) and cues[u][0] in PUT_AWAY and busy(u)
	(n.get_meta("gun") as Node3D).visible = not away and _armed(u)
	if n.has_meta("stick"):
		(n.get_meta("stick") as Node3D).visible = not away and not _armed(u)


## The end of the barrel: where the flash, the smoke and the shot come from.
func muzzle(u) -> Vector3:
	var n: Node3D = t.unit_nodes.get(u)
	var gun: Node3D = n.get_meta("gun") if n != null and n.has_meta("gun") else null
	return gun.global_transform * (gun.get_meta("tip") as Vector3) if gun != null else t.to_world(u.pos) + Vector3(0, t._ground(u.pos) + 1.35, 0)


## The shot itself, for the blink it can be seen: from the barrel to the chest, or past the shoulder.
func tracer(from, to, hit: bool) -> void:
	var a := muzzle(from)
	var b: Vector3 = t.unit_nodes[to].global_position + Vector3(0, 1.2, 0)
	if not hit:
		var way := (b - a).normalized()
		b += way.cross(Vector3.UP).normalized() * 0.45 + way * 1.5
	if a.distance_to(b) < 0.3:
		return
	var line := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.022, 0.022, a.distance_to(b))
	line.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.86, 0.55, 0.85)
	line.material_override = mat
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.world_root.add_child(line)
	line.look_at_from_position((a + b) / 2.0, b, Vector3.UP)
	var tw: Tween = line.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.tween_callback(line.queue_free)


## A can in the air from somebody's hand to a tile.
func lob(u, to: Vector3, col: Color) -> void:
	var can := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.045
	m.bottom_radius = 0.045
	m.height = 0.16
	can.mesh = m
	can.material_override = t._flat(col, 0.5)
	t.world_root.add_child(can)
	var from := muzzle(u)
	can.global_position = from
	var tw: Tween = can.create_tween()
	tw.tween_method(func(k: float):
		can.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * (0.8 + from.distance_to(to) * 0.12), 0)
		can.rotation = Vector3(k * 11.0, k * 5.0, 0), 0.0, 1.0, FLY_S)
	tw.tween_callback(can.queue_free)
