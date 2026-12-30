extends SceneTree
## Moves clips from Quaternius' Universal Animation Library 1 and 2 (CC0) onto the 24-bone skeleton our people stand on.
##   godot --headless --path . --script tools/clips/retarget_ual.gd -- DIR   (DIR holds ual1_standard.glb and ual2_standard.glb)
## Writes assets/characters/meshy/clips/<name>.res. Each source bone's turn away from its own T-pose is put on ours, limb by limb;
## the hips keep their height and lose their travel, because the board moves people itself.

const MAP := {"Hips": "pelvis", "Spine02": "spine_01", "Spine01": "spine_02", "Spine": "spine_03", "neck": "neck_01", "Head": "Head",
	"LeftShoulder": "clavicle_l", "LeftArm": "upperarm_l", "LeftForeArm": "lowerarm_l", "LeftHand": "hand_l",
	"RightShoulder": "clavicle_r", "RightArm": "upperarm_r", "RightForeArm": "lowerarm_r", "RightHand": "hand_r",
	"LeftUpLeg": "thigh_l", "LeftLeg": "calf_l", "LeftFoot": "foot_l", "LeftToeBase": "ball_l",
	"RightUpLeg": "thigh_r", "RightLeg": "calf_r", "RightFoot": "foot_r", "RightToeBase": "ball_r"}
const TIP := {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
	"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
## ours: [library, theirs, from, to (0 = the end), loop]
const CLIPS := {
	"stand": [1, "Idle_Loop", 0.0, 0.0, true],
	"fire": [1, "Pistol_Shoot", 0.0, 0.0, false],
	"reload": [1, "Pistol_Reload", 0.0, 0.0, false],
	"ready": [1, "Pistol_Idle_Loop", 0.0, 0.0, true],
	"crouch": [1, "Crouch_Idle_Loop", 0.0, 0.0, true],
	"kneel_work": [1, "Fixing_Kneeling", 0.0, 0.0, true],
	"use": [1, "Interact", 0.0, 0.0, false],
	"talk": [1, "Idle_Talking_Loop", 0.0, 0.0, true],
	"punch": [1, "Punch_Cross", 0.0, 0.0, false],
	"swing": [1, "Sword_Attack", 0.0, 0.0, false],
	"hit_chest": [1, "Hit_Chest", 0.0, 0.0, false],
	"hit_head": [1, "Hit_Head", 0.0, 0.0, false],
	"dive": [1, "Roll", 0.0, 0.0, false],
	"jog": [1, "Jog_Fwd_Loop", 0.0, 0.0, true],
	"throw": [2, "OverhandThrow", 0.0, 0.0, false],
	"radio": [2, "Idle_TalkingPhone_Loop", 0.0, 0.0, true],
	"knockback": [2, "Hit_Knockback", 0.0, 0.0, false],
	"get_up": [2, "LayToIdle", 0.0, 0.0, false],
	"shield": [2, "Idle_Shield_Loop", 0.0, 0.0, true],
	"stagger": [2, "Idle_Shield_Break", 0.0, 0.0, false],
	"agree": [2, "Yes", 0.0, 0.0, false],
}
const FPS := 30.0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var ours: Node = (load("res://assets/characters/meshy/duff.glb") as PackedScene).instantiate()
	var to: Skeleton3D = ours.find_children("*", "Skeleton3D", true, false)[0]
	var path := str(ours.get_path_to(to))
	var libs := {}
	for n in [1, 2]:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file(dir.path_join("ual%d_standard.glb" % n), st)
		var s := doc.generate_scene(st)
		root.add_child(s)
		libs[n] = [s.find_children("*", "Skeleton3D", true, false)[0], s.find_children("*", "AnimationPlayer", true, false)[0]]
	await process_frame   # a player only moves its skeleton once it is in the tree
	for name in CLIPS:
		var c: Array = CLIPS[name]
		var a := _move(libs[c[0]][0], libs[c[0]][1], c[1], c[2], c[3], to, path)
		a.loop_mode = Animation.LOOP_LINEAR if c[4] else Animation.LOOP_NONE
		ResourceSaver.save(a, "res://assets/characters/meshy/clips/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
		print("%s <- %s %.2f s" % [name, c[1], a.length])
	# Nobody sells these three, so they are put together from the ones above.
	_keep("hands_up", _mix(_clip("kneel_work"), 2.0, 2.0, _clip("stand"), {"LeftArm": Vector3(0.86, 0.5, 0.1), "LeftForeArm": Vector3(-0.42, 0.9, -0.1),
		"RightArm": Vector3(-0.86, 0.5, 0.1), "RightForeArm": Vector3(0.42, 0.9, -0.1)}, 0.0, to, path))
	var hurt := {"LeftArm": Vector3(0.45, -0.85, 0.25), "LeftForeArm": Vector3(-0.90, -0.05, 0.42)}   # a hand pressed to the side
	_keep("wounded", _mix(_clip("stand"), 0.0, -1.0, _clip("stand"), hurt, 0.16, to, path))
	_keep("limp", _mix(_clip("jog"), 0.0, -1.0, _clip("jog"), hurt, 0.20, to, path))
	for name in ["walk", "run", "crouch_walk", "limp"]:   # moves.gd PACE
		print("SPEED %s %.2f m/s" % [name, _speed(_clip(name), to)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://assets/characters/meshy/clips/jog.res"))   # only the limp needed it
	quit()


func _clip(name: String) -> Animation:
	return ResourceLoader.load("res://assets/characters/meshy/clips/%s.res" % name, "", ResourceLoader.CACHE_MODE_IGNORE)


func _keep(name: String, a: Animation) -> void:
	a.loop_mode = Animation.LOOP_LINEAR
	ResourceSaver.save(a, "res://assets/characters/meshy/clips/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	print("%s, put together, %.2f s" % [name, a.length])


## Every bone's place on our skeleton at a moment of one of our clips, parents first.
func _stand(a: Animation, at: float, to: Skeleton3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in to.get_bone_count():
		var l := to.get_bone_rest(i)
		for k in a.get_track_count():
			if a.track_get_path(k).get_concatenated_subnames() == to.get_bone_name(i):
				if a.track_get_type(k) == Animation.TYPE_ROTATION_3D:
					l.basis = Basis(a.rotation_track_interpolate(k, at))
				elif a.track_get_type(k) == Animation.TYPE_POSITION_3D:
					l.origin = a.position_track_interpolate(k, at)
		out.append(out[to.get_bone_parent(i)] * l if to.get_bone_parent(i) >= 0 else l)
	return out


const LEGS := ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]

## `legs` from one clip (held still when from == to), the rest from another; `arms` says which way a limb points; `lean` bends the back forward.
func _mix(legs: Animation, from: float, end: float, top: Animation, arms: Dictionary, lean: float, to: Skeleton3D, path: String) -> Animation:
	var out := Animation.new()
	out.length = top.length
	out.step = 1.0 / FPS
	var track := {}
	for i in to.get_bone_count():
		if MAP.has(to.get_bone_name(i)):
			track[i] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(track[i], "%s:%s" % [path, to.get_bone_name(i)])
	var hips := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hips, "%s:Hips" % path)
	for k in int(round(out.length * FPS)) + 1:
		var at := k / FPS
		var low := _stand(legs, from if from == end else fmod(at, legs.length + 0.0001), to)
		var high := _stand(top, minf(at, top.length), to)
		var now := {}
		for i in to.get_bone_count():
			var b := to.get_bone_name(i)
			var up := to.get_bone_parent(i)
			var q: Quaternion = (low if b in LEGS else high)[i].basis.get_rotation_quaternion()
			if not b in LEGS and lean > 0.0:
				var much: float = {"Spine02": 0.4, "Spine01": 0.8, "neck": 0.55, "Head": 0.2}.get(b, 1.0)
				q = Quaternion(Vector3.RIGHT, lean * much) * q
			if arms.has(b):
				var d := (to.get_bone_global_rest(to.find_bone(TIP[b])).origin - to.get_bone_global_rest(i).origin).normalized()
				q = Quaternion(d, (arms[b] as Vector3).normalized()) * to.get_bone_global_rest(i).basis.get_rotation_quaternion()
			elif up >= 0 and arms.has(to.get_bone_name(up)) and b.ends_with("Hand"):
				q = now[up] * to.get_bone_rest(i).basis.get_rotation_quaternion()
			now[i] = q
			if track.has(i):
				out.rotation_track_insert_key(track[i], at, ((now[up] as Quaternion).inverse() * q).normalized() if up >= 0 else q)
		out.position_track_insert_key(hips, at, low[to.find_bone("Hips")].origin)
	return out


## How fast this clip covers ground: how quickly the foot that is down slides back under the body.
func _speed(a: Animation, to: Skeleton3D) -> float:
	var all := []
	for side in ["LeftToeBase", "RightToeBase"]:
		var i := to.find_bone(side)
		var ps: Array[Vector3] = []
		var n := 60
		for k in n:
			ps.append(_stand(a, a.length * k / n, to)[i].origin)
		var floor_y: float = ps.map(func(p): return p.y).min()
		for k in n - 1:
			if ps[k].y < floor_y + 3.0 and ps[k + 1].y < floor_y + 3.0:
				all.append((ps[k].z - ps[k + 1].z) / 100.0 / (a.length / n))
	all.sort()
	return all[all.size() / 2] if not all.is_empty() else 0.0


func _move(from: Skeleton3D, ap: AnimationPlayer, clip: String, start: float, end: float, to: Skeleton3D, path: String) -> Animation:
	var src := ap.get_animation(clip)
	if end <= 0.0:
		end = src.length
	var out := Animation.new()
	out.length = end - start
	out.step = 1.0 / FPS
	var align := {}   # turns our limb, as it rests, to where theirs points in the T-pose
	for b in TIP:
		var i := to.find_bone(b)
		var d := (to.get_bone_global_rest(to.find_bone(TIP[b])).origin - to.get_bone_global_rest(i).origin).normalized()
		var s := (from.get_bone_global_rest(from.find_bone(MAP[TIP[b]])).origin - from.get_bone_global_rest(from.find_bone(MAP[b])).origin).normalized()
		align[b] = Quaternion(d, s)
	align["LeftHand"] = align["LeftForeArm"]
	align["RightHand"] = align["RightForeArm"]
	var track := {}
	for i in to.get_bone_count():
		var b := to.get_bone_name(i)
		if MAP.has(b):
			track[b] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(track[b], "%s:%s" % [path, b])
	var hips := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hips, "%s:Hips" % path)
	var pelvis := from.find_bone("pelvis")
	var size := to.get_bone_global_rest(to.find_bone("Hips")).origin.y / from.get_bone_global_rest(pelvis).origin.y
	var n := int(round((end - start) * FPS))
	ap.play(clip)
	for k in n + 1:
		ap.seek(minf(start + k / FPS, src.length), true)
		var now := {}
		for i in to.get_bone_count():   # parents come first
			var b := to.get_bone_name(i)
			var up := to.get_bone_parent(i)
			var above: Quaternion = now[up] if up >= 0 else Quaternion.IDENTITY
			var rest := to.get_bone_rest(i).basis.get_rotation_quaternion()
			if not MAP.has(b):
				now[i] = above * rest
				continue
			var j := from.find_bone(MAP[b])
			var turn := from.get_bone_global_pose(j).basis.get_rotation_quaternion() * from.get_bone_global_rest(j).basis.get_rotation_quaternion().inverse()
			now[i] = (turn * align.get(b, Quaternion.IDENTITY) * to.get_bone_global_rest(i).basis.get_rotation_quaternion()).normalized()
			out.rotation_track_insert_key(track[b], k / FPS, (above.inverse() * now[i]).normalized())
		var h := to.get_bone_rest(to.find_bone("Hips")).origin
		h.y += (from.get_bone_global_pose(pelvis).origin.y - from.get_bone_global_rest(pelvis).origin.y) * size
		out.position_track_insert_key(hips, k / FPS, h)
	return out
