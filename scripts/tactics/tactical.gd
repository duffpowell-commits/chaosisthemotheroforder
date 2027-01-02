extends "res://scripts/render_test.gd"
## Tactical map: the Rail Yards street with a grid on it, driven by
## scripts/tactics/battle.gd. Two modes:
## - Skirmish (M4, the title's Skirmish button): kill or rout the guards.
## - Signal Box mission (M5): launched by game.gd with Engine meta "mission".
##   Upload the footage at the box, get out the south edge, and the result goes
##   back to the run.
## Tap a squad member (or their button), tap a blue tile to move, tap a guard to
## aim. Actions sit in the column on the right.
## `res://scenes/tactical.tscn -- --capture-tactical` saves skirmish renders,
## `-- --capture-mission` saves mission renders, both to docs/renders/.

const Battle = preload("res://scripts/tactics/battle.gd")
const SettingsSheet = preload("res://scripts/ui/settings_sheet.gd")
const FightSave = preload("res://scripts/fight_save.gd")
const Sfx = preload("res://scripts/audio.gd")
const Feel = preload("res://scripts/tactics/feel.gd")
const Moves = preload("res://scripts/tactics/moves.gd")
const PlayStats = preload("res://scripts/stats.gd")
const Data = preload("res://scripts/sim/data.gd")
const Cel = preload("res://scripts/cel.gd")
const Poster = preload("res://scripts/ui/poster.gd")
const FightHud = preload("res://scripts/tactics/fight_hud.gd")
const GroundMarks = preload("res://scripts/tactics/ground_marks.gd")
const PaintedYard = preload("res://scripts/painted/painted_yard.gd")
const OLD_STREET := "res://assets/polyhaven/hdri/night.hdr"

const C_FG := Color("e7e3da")
const C_MUTED := Color("9b988f")
const C_ACCENT := Color("e2713b")
const C_PANEL := Color("171a1f")
const C_RED := Color("e05a46")
const C_GOOD := Color("7fbf7a")
# Chalk on the ground: a line round where you can go, and hardly any fill (it used to be a wash of blue over the yard).
const C_MOVE := Color(0.96, 0.90, 0.74, 0.045)
const C_SNEAK := Color(0.62, 0.74, 1.0, 0.07)
const C_SPOTTED := Color(1.0, 0.22, 0.14, 0.30)   # sneaking there gets you noticed: red, and crossed out
const C_EXIT := Color(0.45, 0.85, 0.45, 0.20)
# J1 readability. Team colours live in the 2D overlay (above the grade, which
# drains 3D colour to 7%): red rings for the movement, cold blue for the regime.
const C_RING_US := Color(0.93, 0.33, 0.24)
const C_RING_REGIME := Color(0.42, 0.68, 1.0)
const C_RING_WAVER := Color(1.0, 0.85, 0.4)
const C_THREAT_MOVE := Color(0.95, 0.30, 0.20, 0.13)  # map red: danger, not accent orange
const C_THREAT_SHOOT := Color(0.95, 0.30, 0.20, 0.05)
const C_SMOKE := Color(0.82, 0.83, 0.85)
const C_DARK := Color(0.0, 0.0, 0.0, 0.45)  # near-black: blue is taken by move range and the regime
const C_TOOL := Color(0.92, 0.92, 0.88)  # tool targeting: neutral, not team or danger
const TAG_SIZE := 22   # was 19; Blitzo (build 75): guard labels too small on the busy board
const GRADE_GRAIN := 0.06  # cel-shaded comic look (NOOT M2): nearly no grain, flat colour, banded light
const GRADE_CRUSH := 0.3
const GRADE_SAT := 0.92      # comic colour; the district's cold-to-warm tint stays as a light layer on top
const CEL_STEPS := 7.0
const FRAME_GUARD_RANGE := 4  # guards this close to the selected unit stay in frame
const FRAME_ALLY_RANGE := 4   # squad mates this close to it too (was: whole squad + guards within 6)

# What tags, markers and the camera keep clear of. Nothing here is a bar any more: the yard runs to the edge.
const TOP_H := 84
const BOTTOM_H := 140
const END_W := 168
const AIM_W := 250     # the card that opens on the right when a guard is tapped

var battle
var painted: PaintedYard   # the painted look, on the missions that have a painted yard; null = the comic street
var seed_value := 1
var mission_meta := {}  # set when the run launched the Signal Box
var unit_nodes := {}    # Battle.Unit -> Node3D
var moves: Moves        # what bodies do, and when a blow is seen to land (looks only)
var unit_tags := {}     # Battle.Unit -> [text, colour], drawn in 2D (or absent = hidden)
var threat := {}        # {"move", "shoot"} for the tapped guard, or empty
## Diversion tools (J1.5): two steps, like every action that costs noise.
## Press a tool to preview it (area, affected guards, noise, chance), then
## Confirm. Smoke and Flash also need a target tile tapped in between.
var tool_mode := ""     # "", "smoke", "flash", "lights", "radio"
var tool_at := Vector2i(-1, -1)
var lamp_energy := {}   # OmniLight3D -> lit energy, for lights out
## Grid highlights are drawn in 2D above the colour grade, so the grade
## can't wash out the move range and the target.
var overlay: Node2D
var top_overlay: Node2D  # tags and odds, drawn above the cutout characters
var rig_root: Node2D     # cutout characters: above rings and grid, below tags
var rigs := {}           # unit -> CutoutRig (HD-2D cutouts; Duff's call Nov 11)
var rig_clips := {}      # unit -> Node2D that clips its rig behind walls
var rig_seen := {}       # unit -> [last 3D position, last hp]
var rig_ghosts := {}     # unit -> silhouette rig shown where walls hide the real one
var ghost_clips := {}    # unit -> Node2D that limits the silhouette to the walls in front
var marks: MeshInstance3D  # the chalk: tiles, their outline, cover
var beam_nodes := {}      # guard -> [MeshInstance3D, where, which way, state] it was built for
var ring_batch: GroundMarks.Batch
var beam_batch: GroundMarks.Batch
var ring_nodes := {}      # unit -> [MeshInstance3D, what it was drawn as]
var tile_fill := {}     # Vector2i -> Color for this frame
var selected = null
var aimed = null
var sneaking := false
var busy := false:
	set(on):
		if on != busy:
			_no_orders()   # whatever finger is down was put down for something else
		busy = on
var acting := false    # the regime's turn is being shown; the rules are through with it already
var arrived := false   # ...and its reinforcements have come
var feel: Feel   # shake, hit-stop, buzz, flashes (scripts/tactics/feel.gd)
var alarm_heard := true   # the alarm sounds once, when it trips (a resumed alarmed fight stays quiet)
var world_root: Node3D
## Camera follow (J1 review): the fight drifts north and ended up tiny at the
## top of the screen. The camera keeps its angle but slides to the squad and
## the guards near them, and moves in when they're bunched.
const CAM_HOME := Vector3(0.6, 0.0, 0.2)
var cam_offset := Vector3.ZERO
var cam_goal := Vector3.INF
var cam_tween: Tween

var top_label: Label
var meter_label: Label
var log_label: Label
var squad_row: HBoxContainer
var column: VBoxContainer      # a tapped guard: shoot, talk, take him by hand; or a tool waiting for Confirm
var acts: HFlowContainer       # what the selected person can do that needs no target
var noise: FightHud.NoiseBar
var end_btn: Button
var result_panel: PanelContainer
var result_title: Label      # how it went, in one line; the rest of the news is result_label
var result_label: Label
var result_buttons: VBoxContainer
var goal_btn: Button
var pause_btn: Button   # Dec 1: the web has no back button, so the pause menu needs its own way in
var _vis_cb: JavaScriptObject   # web: pause when the tab is hidden (keeps the callback alive)
var hud_layer: CanvasLayer
var brief_panel: PanelContainer:   # 8.5 pass: what the mission wants, before turn 1 and on "Goal"
	set(p):
		if p != brief_panel:
			_no_orders()
		brief_panel = p
var regime_panel: PanelContainer:  # 8.5 pass: what the regime just did, one line per event
	set(p):
		if p != regime_panel:
			_no_orders()
		regime_panel = p
var card_closed_ms := -100000  # when a card last closed: the taps right after it don't reach the map
var card_closed_frame := -100
const CARD_TAP_GUARD_MS := 450  # a second tap on Go (slow phone, double tap) mustn't move or deselect anyone
const CARD_TAP_GUARD_FRAMES := 3  # ...also counted in frames: on a slow frame the queued taps land after 450 ms
var tip_label: Label              # 8.5 pass: one-time tips (?, Wavering, ALARM, nerve)


func _ready() -> void:
	rng.seed = 7
	# The old comic street isn't shipped (export_presets.cfg): only the skirmish renders in this repo still use it. Any fight
	# without a yard of its own, like a very old save, gets the Signal Box's.
	if PaintedYard.covers(_mission_ahead()) or not ResourceLoader.exists(OLD_STREET):
		painted = PaintedYard.new()
		_build_painted_air()
	else:
		_build_environment()
		_build_street()
		_build_buildings()
		_build_lamps()
	_build_rain()
	_build_tactical_camera()
	if painted == null:   # nothing goes over a painted picture: no grain, no filter
		_build_grade_only()
	_build_hud()
	_watch_tab_visibility()
	var keys := _PauseKeys.new()   # Esc / P open and close the pause menu (desktop browsers)
	keys.fight = self
	add_child(keys)
	feel = Feel.new()
	add_child(feel)
	feel.setup(cam, self)
	if painted == null:
		_apply(0.0)
		env.fog_density = 0.012  # keep the far end of the grid readable
		grade_mat.set_shader_parameter("grain_mul", GRADE_GRAIN)
		grade_mat.set_shader_parameter("crush_mul", GRADE_CRUSH)
		grade_mat.set_shader_parameter("regime_sat", GRADE_SAT)
		grade_mat.set_shader_parameter("cel_steps", CEL_STEPS)   # the comic look: banded light (scripts/cel.gd inks the models)
		Cel.apply(self, false)   # the street and its buildings: banded, no outlines
		_comic_world()
		# Key light on the cast only (light layer UNIT_LAYER): dark clothes vanished into the night
		# yard once the pale mannequins became real models. Lights bodies, never the street.
		var key := DirectionalLight3D.new()
		key.light_cull_mask = UNIT_LAYER
		key.light_energy = UNIT_KEY
		# Warm and from the side (Nov 25): a cold light from the camera flattened the cast into pale
		# grey shapes; side light gives form, warmth keeps skin and the movement red alive.
		key.light_color = Color(1.0, 0.88, 0.74)
		key.rotation = cam.rotation + Vector3(0, deg_to_rad(UNIT_KEY_YAW), 0)
		add_child(key)
	apply_graphics()
	var st := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	if st:
		st.changed.connect(func(k: String):
			if k == "low_graphics":
				apply_graphics())
	var args := OS.get_cmdline_user_args()
	if ("--capture-mission" in args or "--autoplay" in args or "--capture-tools" in args or "--capture-rig" in args or "--capture-white-flag" in args or "--capture-8-5" in args or "--capture-fox" in args) and not Engine.has_meta("mission"):
		Engine.set_meta("mission", {"params": {"guards": 5, "legitimacy": 1, "seed": 4, "squad": [
			{"name": "You", "op": 0, "is_you": true}, {"name": "Mara", "op": 1, "is_you": false},
			{"name": "Kesh", "op": 2, "is_you": false}, {"name": "Teodor", "op": 3, "is_you": false}]}})
		# `-- --autoplay --mission <id>`: any mission from data/missions.json at its reference squad (NOOT M2).
		var mid := _arg_after(args, "--mission", "")
		var mdef: Dictionary = Data.mission(mid)
		if not mdef.is_empty():
			var names := ["You", "Mara", "Kesh", "Teodor", "Ilse", "Dov"]
			var classes := ["talker", "medic", "scout", "steward", "shooter", "steward"]
			var crew := []
			for i in range(int(mdef.get("ref_squad", 4))):
				crew.append({"name": names[i], "op": i, "is_you": i == 0, "cls": classes[i]})
			Engine.set_meta("mission", {"params": {"mission": mid, "guards": int(mdef.get("guards", 4)), "legitimacy": 2,
				"seed": int(_arg_after(args, "--seed", "4")), "squad": crew}})
	if Engine.has_meta("mission"):
		mission_meta = Engine.get_meta("mission")
	_new_battle(seed_value)
	alarm_heard = battle.alarm
	Sfx.music("music_fight")
	Sfx.bed("rain_loop" if rain.visible else "")   # nobody hears rain in the Ledger Room
	_save_fight()  # first checkpoint: leaving now resumes here, not a replayed week
	var plain := true
	for a in args:
		if a.begins_with("--capture") or a == "--autoplay" or a == "--shots":
			plain = false
	if plain and battle.mission and battle.turn == 1 and battle.upload == 0:
		_show_brief.call_deferred()
	# The web canvas can settle its size after the first frame: frame the squad again once it has
	# (first-timer: units started under the bottom bar).
	get_tree().create_timer(0.4).timeout.connect(func():
		if is_instance_valid(self) and battle != null:
			cam_goal = Vector3.INF
			_frame_camera())
	get_viewport().size_changed.connect(func():   # turned over, or a browser bar came or went
		if battle != null:
			_frame_camera.call_deferred())
	if "--capture-tactical" in args:
		_capture_tactical()
	elif "--capture-mission" in args:
		_capture_mission()
	elif "--capture-tools" in args:
		_capture_tools()
	elif "--capture-white-flag" in args:
		_capture_white_flag()
	elif "--capture-8-5" in args:
		_capture_8_5()
	elif "--capture-fox" in args:
		_capture_fox()
	elif "--capture-rig" in args:
		_capture_rig(_arg_after(args, "--out", "/tmp/rig"))
	elif "--capture-sprite-sizes" in args:
		_capture_sprite_sizes()
	elif "--autoplay" in args:
		_autoplay("--loud" in args, _arg_after(args, "--out", "/tmp/autoplay"))


# ---------- coordinates ----------

static func to_world(p: Vector2i) -> Vector3:
	return Vector3(p.x - 6.5, 0.0, p.y - 9.0)


static func to_tile(w: Vector3) -> Vector2i:
	return Vector2i(floori(w.x + 7.0), floori(w.z + 9.5))


func _ground(p: Vector2i) -> float:
	return 0.9 if battle.tile(p) == Battle.HIGH else 0.0


# ---------- build ----------

## Framed so the whole 14x14 grid sits between the top bar, the bottom panel
## and the action column (M4's camera put the squad's start row under the HUD).
func _build_tactical_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 55  # J1: a touch wider so the squad's start row clears the bottom panel
	add_child(cam)
	cam.position = Vector3(3.6, 13.6, 9.9)
	cam.look_at(CAM_HOME)
	cam_offset = cam.position - CAM_HOME
	cam.current = true


## The mission this fight is about to load (the world is built before the battle is).
func _mission_ahead() -> String:
	if "--autoplay" in OS.get_cmdline_user_args():
		return _arg_after(OS.get_cmdline_user_args(), "--mission", "")   # the run below picks its squad later
	if not Engine.has_meta("mission"):
		return ""
	var m: Dictionary = Engine.get_meta("mission")
	if m.has("resume"):
		return str(m.resume.get("mission_id", ""))
	return str(m.get("params", {}).get("mission", ""))


## Night air for the painted yards: a flat dark sky and a film curve. The light itself is in the paint.
func _build_painted_air() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.030, 0.042, 0.066)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.35
	env.tonemap_white = 2.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _meshy_body(kind: String) -> Node3D:
	return PaintedYard.body(kind) if painted != null else super(kind)


## High and low for the painted yards (docs/painted-look.md): smooth edges cost a phone little and the paint needs them.
func apply_graphics() -> void:
	super()
	if painted != null:
		painted.set_low(_low_graphics())
		env.glow_enabled = false   # nothing goes over a painted picture
		get_viewport().msaa_3d = Viewport.MSAA_2X if _low_graphics() else Viewport.MSAA_4X


func _build_grade_only() -> void:
	var post := CanvasLayer.new()
	post.layer = 1
	add_child(post)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_mat = ShaderMaterial.new()
	grade_mat.shader = load("res://shaders/frontline.gdshader")
	rect.material = grade_mat
	post.add_child(rect)


func _new_battle(s: int) -> void:
	seed_value = s
	if world_root:
		world_root.queue_free()
	world_root = Node3D.new()
	add_child(world_root)
	if mission_meta.is_empty():
		battle = Battle.create_skirmish(s)
		PlayStats.log_event("fight_start", {"kind": "skirmish"})
	elif mission_meta.has("resume"):
		# Continue from the title: the fight as it stood at the last save (QoL step 4).
		battle = Battle.from_dict(mission_meta.resume)
		mission_meta.erase("resume")
		resumed_over = battle.is_over()  # its fight_end is logged already; no fight_start for a resume either
	else:
		battle = Battle.create_mission(mission_meta.params)
		# Mascot cameo: rare (Battle.FOX_CHANCE), but a player's first ever mission fight always has the fox.
		# Marked in coach.cfg as soon as it is forced, so it is forced once, found or not. Renders/autoplay skip it.
		if battle.fox.x < 0 and not _fox_forced_before() and not _scripted_run():
			battle.place_fox(FOX_FIRST_WALL)
			var cfg := ConfigFile.new()
			cfg.load(COACH_FILE)
			cfg.set_value("tips", "fox_forced", true)
			cfg.save(COACH_FILE)
		PlayStats.log_event("fight_start", {"kind": "run" if mission_meta.has("state") else "fight now",
			"guards": int(mission_meta.params.get("guards", 0)), "squad": mission_meta.params.get("squad", []).size()})
	unit_nodes.clear()
	unit_tags.clear()
	moves = Moves.new(self)
	smoke_coming = NO_TILE
	dark_coming = false
	acting = false
	ring_nodes.clear()
	beam_nodes.clear()
	marks = GroundMarks.node(world_root)
	for c in rig_clips.values():
		c.queue_free()
	for g in ghost_clips.values():
		g.queue_free()
	ghost_clips.clear()
	rigs.clear()
	rig_ghosts.clear()
	rig_clips.clear()
	rig_seen.clear()
	cam_goal = Vector3.INF
	# A resumed fight can already be over (saved on the result screen): nobody to select,
	# and _refresh then puts the result panel up so "Back to the week" still works.
	var ours: Array = battle.alive_units(Battle.US)
	selected = ours[0] if not ours.is_empty() else null
	aimed = null
	sneaking = false
	tool_mode = ""
	busy = false
	if painted != null:
		painted = PaintedYard.new()
		ring_batch = GroundMarks.Batch.new()
		ring_batch.output = GroundMarks.node(world_root, 0.5)
		beam_batch = GroundMarks.Batch.new()
		beam_batch.output = GroundMarks.node(world_root)
		beam_batch.output.material_override = PaintedYard.beam_material()
		painted.build(world_root, _low_graphics(), battle.mission_id if PaintedYard.PLACES.has(battle.mission_id) else "signal_box")
		rain.visible = not painted.place.get("indoors", false)
		_build_fox()
	else:
		_build_cover()
		Cel.apply(world_root, not _low_graphics())   # cover, the objective, props
		_district_tint()
	result_panel.visible = false
	_refresh()


func _build_cover() -> void:
	var steel := [_flat(Color(0.16, 0.24, 0.24), 0.55), _flat(Color(0.33, 0.15, 0.1), 0.55), _flat(Color(0.2, 0.21, 0.24), 0.5)]
	var rib := _flat(Color(0.08, 0.08, 0.09), 0.6)
	var deck := _flat(Color(0.2, 0.2, 0.21), 0.45)
	var rail := _flat(Color(0.55, 0.42, 0.12), 0.5)
	var n := 0
	for y in range(Battle.H):
		for x in range(Battle.W):
			var p := Vector2i(x, y)
			var w := to_world(p)
			match battle.tile(p):
				Battle.FULL:
					# Shipping containers: colour by 2x2 block so neighbours read as one box.
					var m: Material = steel[(x / 2 + y / 2) % steel.size()]
					_box(Vector3(1.0, 2.5, 1.0), w + Vector3(0, 1.25, 0), m, world_root)
					_box(Vector3(1.02, 0.06, 1.02), w + Vector3(0, 2.5, 0), rib, world_root)
				Battle.HALF:
					n += 1
					if n % 2 == 0:
						_model("concrete_road_barrier", w, 90 if (x + y) % 2 == 0 else 0, 1.0, world_root)
					else:
						_model("barrel_03", w + Vector3(-0.2, 0, 0.1), 0, 1.0, world_root)
						_model("barrel_03", w + Vector3(0.22, 0, -0.15), 40, 1.0, world_root)
				Battle.HIGH:
					_box(Vector3(1.0, 0.12, 1.0), w + Vector3(0, 0.84, 0), deck, world_root)
					for c in [Vector3(-0.45, 0.42, -0.45), Vector3(0.45, 0.42, 0.45)]:
						_box(Vector3(0.08, 0.84, 0.08), w + c, rib, world_root)
					_box(Vector3(1.0, 0.05, 0.05), w + Vector3(0, 1.85, -0.48), rail, world_root)
				Battle.BOX:
					_build_signal_box(w)
				Battle.JUNCTION:
					_build_junction(w)
	_build_fox()


## The studio fox (docs/MASCOT.md), sprayed on the south face of a 2-wide container block.
## The texture is the paint cut out of the wall (alpha), so the white stencil shows on dark steel too.
const FOX_FIRST_WALL := 1    # Battle.FOX_WALLS index forced on a player's first fight: mid-yard, in view
const FOX_SIZE := Vector2(1.45, 2.15)

func _fox_forced_before() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(COACH_FILE)
	return cfg.get_value("tips", "fox_forced", false) or cfg.get_value("tips", "fox", false)


## Captures and autoplay keep the dice-rolled fox only, so older renders stay reproducible.
func _scripted_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture") or a == "--autoplay" or a == "--shots":
			return true
	return false


func _build_fox() -> void:
	if battle == null or battle.fox.x < 0:
		return
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/props/fox_graffiti.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.8
	if painted != null:   # no engine light here: paint that sits in the yard's own dusk
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.50, 0.52, 0.58)
	var q := MeshInstance3D.new()
	var pm := QuadMesh.new()
	pm.size = FOX_SIZE
	q.mesh = pm
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = to_world(battle.fox) + Vector3(0.5, 1.2, 0.515)
	q.name = "FoxGraffiti"
	world_root.add_child(q)


## The signal box: a grey relay cabinet with a lit screen facing the yard and
## a cable mast. The light is the only warm thing in the depot.
func _build_signal_box(w: Vector3) -> void:
	_box(Vector3(0.9, 1.9, 0.8), w + Vector3(0, 0.95, 0), _flat(Color(0.3, 0.31, 0.3), 0.5), world_root)
	_box(Vector3(0.95, 0.08, 0.85), w + Vector3(0, 1.94, 0), _flat(Color(0.1, 0.1, 0.11), 0.6), world_root)
	_box(Vector3(0.62, 0.42, 0.03), w + Vector3(0, 1.3, 0.42), _flat(Color(0.1, 0.12, 0.1), 0.3, Color(0.95, 0.6, 0.25), 2.2), world_root)
	_box(Vector3(0.06, 1.6, 0.06), w + Vector3(0.38, 2.7, -0.3), _flat(Color(0.08, 0.08, 0.09), 0.6), world_root)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.62, 0.3)
	glow.light_energy = 1.6
	glow.omni_range = 3.2
	glow.position = w + Vector3(0, 1.3, 0.9)
	world_root.add_child(glow)


## The floodlight's junction box: a grey cabinet on the yard's west wall with
## a small status lamp that goes out with the lights.
var junction_lamp: StandardMaterial3D

func _build_junction(w: Vector3) -> void:
	_box(Vector3(0.45, 1.3, 0.7), w + Vector3(-0.25, 0.9, 0), _flat(Color(0.27, 0.28, 0.27), 0.6), world_root)
	_box(Vector3(0.06, 1.8, 0.06), w + Vector3(-0.42, 1.9, 0.25), _flat(Color(0.08, 0.08, 0.09), 0.6), world_root)
	junction_lamp = _flat(Color(0.2, 0.2, 0.2), 0.4, Color(0.4, 1.0, 0.45), 2.5)
	_box(Vector3(0.04, 0.1, 0.1), w + Vector3(-0.01, 1.35, 0.2), junction_lamp, world_root)


func _spawn_unit(u) -> void:
	var p: Vector3 = to_world(u.pos) + Vector3(0, _ground(u.pos), 0)
	var n := _meshy_person(_cast_model(u), p, 180 if u.side == Battle.US else 0, world_root)
	unit_nodes[u] = n
	moves.arm(u, n)
	if painted != null:
		painted.dress(n, u.side == Battle.REGIME, _cast_tint(u) if _cast_look(u) == "" else Color.WHITE, _cast_look(u))
	else:
		Cel.tint(n, _cast_tint(u))
		Cel.apply(n, not _low_graphics())
	_kind_props(u, n)
	n.set_meta("defected", u.defected)
	# No fresnel rim on the Meshy cast: on bodies this small it washed them out to pale ghosts;
	# the unit-only key light (UNIT_KEY) does the separating now.


## Which Meshy model plays a unit (Nov 25: real 3D cast replaces mannequins + cutouts).
## Recruits without their own model borrow a squad body until they get one.
func _cast_model(u) -> String:
	if u.side == Battle.REGIME:
		return "guard"
	if u.defected:
		return "teodor" if u.name.length() % 2 == 0 else "kesh"   # helmet off: a face (the helmet rule)
	if u.is_you and not _your_look().is_empty():
		return str(_your_look().model)
	var c := _cast_row(u)
	if not c.is_empty():
		return str(c.get("model", "kesh"))
	match u.name:
		"You":
			return "duff"
		"Mara":
			return "mara"
		"Kesh":
			return "kesh"
		"Teodor":
			return "teodor"
	return "kesh" if u.name.length() % 2 == 0 else "teodor"


## The cast table's row for a squad member (by name or short name), or {}.
func _cast_row(u) -> Dictionary:
	for c in Data.cast():
		if c.name == u.name or c.get("short", "") == u.name:
			return c
	return {}


## Recoloured models stand in for people who have no model of their own yet (data/cast.json "tint").
func _cast_tint(u) -> Color:
	if u.side == Battle.REGIME:
		return {"shield": Color(0.72, 0.78, 1.0), "marksman": Color(0.8, 0.95, 0.8), "officer": Color(1.0, 0.92, 0.7),
			"rookie": Color(1.0, 1.0, 1.15)}.get(u.kind, Color.WHITE)
	if u.defected:
		return Color(0.8, 0.85, 1.0)
	var t: Array = (_your_look() if u.is_you and not _your_look().is_empty() else _cast_row(u)).get("tint", [1, 1, 1])
	return Color(float(t[0]), float(t[1]), float(t[2]))


## Who has clothes and skin of their own on the body they borrow ("" = they come as that body).
func _cast_look(u) -> String:
	var id := str(_cast_row(u).get("id", ""))
	var own: bool = u.side == Battle.US and not u.is_you and not u.defected and id != "" and ResourceLoader.exists(PaintedYard.CAST + id + "_high.png")
	return id if own else ""


## Whose face goes on their button, and its tint: their own (tools/painted/faces.py), or the one whose body they borrow.
func _cast_face(u) -> Array:
	var id := str(_cast_row(u).get("id", ""))
	if u.side == Battle.US and not u.is_you and not u.defected and id != "" and ResourceLoader.exists(FightHud.FACE % id):
		return [id, Color.WHITE]
	return [_cast_model(u), _cast_tint(u)]


## The look the player chose for You (scripts/ui/text.gd LOOKS), from the mission's squad list; {} = the default.
func _your_look() -> Dictionary:
	for m in mission_meta.get("params", {}).get("squad", []):
		if m.get("is_you", false) and m.has("look"):
			for look in load("res://scripts/ui/text.gd").LOOKS:
				if look.id == m.look:
					return look
	return {}


func _low_graphics() -> bool:
	var st := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	return st != null and st.get_value("low_graphics")


## What marks a guard's kind on the board (code-drawn, like the pistols; a body looks down its own -Z): a riot shield, an officer's
## gold band. A marksman's long rifle is in his hands (moves.gd arm). A rookie just looks nervous (his tag says so).
func _kind_props(u, n: Node3D) -> void:
	if u.side != Battle.REGIME:
		return
	match u.kind:
		"shield":
			_shield(n)
		"officer":
			_box(Vector3(0.44, 0.07, 0.3), Vector3(0, 1.52, 0.0), _flat(Color(0.95, 0.75, 0.2), 0.4, Color(0.95, 0.75, 0.2), 0.6), n)


## A riot shield, held in front of him (a body looks down its own -Z). On a painted street its colours are paint too: engine light would turn it to chalk.
func _shield(n: Node3D) -> void:
	var sh := _box(Vector3(0.62, 1.05, 0.06), Vector3(0, 0.95, -0.36), _flat(Color(0.16, 0.2, 0.3), 0.6), n)
	sh.name = "Shield"
	var rim := _box(Vector3(0.5, 0.16, 0.02), Vector3(0, 1.25, -0.4), _flat(Color(0.75, 0.82, 0.9), 0.4), n)
	if painted == null:
		return
	var parts := [[sh, Color(0.030, 0.045, 0.080)], [rim, Color(0.36, 0.42, 0.50)], [_box(Vector3(0.66, 0.04, 0.07), Vector3(0, 1.48, -0.36), _flat(Color.WHITE, 0.4), n), Color(0.20, 0.27, 0.38)]]
	for p in parts:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = p[1]
		(p[0] as MeshInstance3D).material_override = m


## A cool fresnel rim on every surface of a unit (units only, not the street),
## so a body separates from crates and barrels in the dark. Added as a
## next_pass on a per-unit copy of each material, so shared assets stay clean.
var _rim_mat: ShaderMaterial

func _add_rim(n: Node3D) -> void:
	if _rim_mat == null:
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = load("res://shaders/unit_rim.gdshader")
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(i)
			if m == null or m.next_pass != null:
				continue
			var c: Material = m.duplicate()
			c.next_pass = _rim_mat
			mi.set_surface_override_material(i, c)


func _build_hud() -> void:
	var grid_layer := CanvasLayer.new()
	grid_layer.layer = 2
	add_child(grid_layer)
	overlay = Node2D.new()
	overlay.draw.connect(_draw_overlay)
	grid_layer.add_child(overlay)
	rig_root = Node2D.new()
	grid_layer.add_child(rig_root)
	top_overlay = Node2D.new()
	top_overlay.draw.connect(_draw_top)
	grid_layer.add_child(top_overlay)
	var ui := CanvasLayer.new()
	ui.layer = 3
	add_child(ui)
	hud_layer = ui

	# Top left: the goal, which is also the button that explains it. Under it, whose turn it is.
	goal_btn = Button.new()
	goal_btn.pressed.connect(_show_brief)
	goal_btn.custom_minimum_size = Vector2(300, 60)
	goal_btn.position = Vector2(20, 14)
	goal_btn.tooltip_text = "What the job is"
	FightHud.skin(goal_btn, Poster.RED, Poster.CREAM, Poster.BLACK, 3, 0.10)
	goal_btn.add_theme_font_size_override("font_size", _fs(26))
	ui.add_child(goal_btn)
	top_label = FightHud.words("", _fs(20), Poster.CREAM, 8)
	top_label.position = Vector2(24, 78)
	ui.add_child(top_label)
	# Top middle: noise filling up. Under it, anything that can't wait (the alarm, a line that is breaking).
	noise = FightHud.NoiseBar.new()
	noise.set_anchors_preset(Control.PRESET_CENTER_TOP)
	noise.grow_horizontal = Control.GROW_DIRECTION_BOTH
	noise.offset_top = 22
	noise.offset_left = -185
	ui.add_child(noise)
	meter_label = FightHud.words("", _fs(20), Poster.CREAM, 8)
	meter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meter_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	meter_label.offset_top = 56
	ui.add_child(meter_label)
	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.name = "pause_btn"
	pause_btn.pressed.connect(func(): _set_paused(true))
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause_btn.offset_left = -96
	pause_btn.offset_right = -20
	pause_btn.offset_top = 14
	pause_btn.offset_bottom = 78
	pause_btn.tooltip_text = "Pause: settings, save and quit (Esc / P)"
	FightHud.skin(pause_btn, Poster.BLACK, Poster.CREAM, Poster.CREAM, 3)
	pause_btn.add_theme_font_size_override("font_size", 28)
	ui.add_child(pause_btn)

	# Bottom left: the squad, as faces. Over them, the last thing that happened.
	squad_row = HBoxContainer.new()
	squad_row.add_theme_constant_override("separation", 8)
	squad_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	squad_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	squad_row.offset_left = 20
	squad_row.offset_bottom = -16
	squad_row.offset_top = -16 - FightHud.FACE_SIZE.y
	ui.add_child(squad_row)
	log_label = _hud_label("", 20, Color(Poster.CREAM, 0.92))
	log_label.add_theme_color_override("font_outline_color", Color(Poster.BLACK, 0.95))
	log_label.add_theme_constant_override("outline_size", 8)
	log_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	log_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_label.offset_left = 22
	log_label.offset_right = 520
	log_label.offset_bottom = -BOTTOM_H - 16
	log_label.offset_top = log_label.offset_bottom - 52
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(log_label)

	# Bottom right: end the turn, and beside it what this person can do. The tiles stack upward when there are many.
	end_btn = Button.new()
	end_btn.text = "END TURN"
	end_btn.pressed.connect(_on_end_turn)
	end_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	end_btn.offset_left = -20 - END_W
	end_btn.offset_right = -20
	end_btn.offset_top = -16 - FightHud.TILE.y
	end_btn.offset_bottom = -16
	FightHud.skin(end_btn, Poster.RED, Poster.CREAM, Poster.BLACK, 4)
	end_btn.add_theme_font_size_override("font_size", 30)
	ui.add_child(end_btn)
	acts = HFlowContainer.new()
	acts.alignment = FlowContainer.ALIGNMENT_END
	acts.reverse_fill = true
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acts.add_theme_constant_override("h_separation", 8)
	acts.add_theme_constant_override("v_separation", 8)
	acts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	acts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	acts.offset_right = -20 - END_W - 12
	acts.offset_left = acts.offset_right - (FightHud.TILE.x * 4 + 24)
	acts.offset_bottom = -16
	acts.offset_top = -16 - FightHud.TILE.y
	ui.add_child(acts)

	# Right: opens when a guard is tapped (or a tool is waiting), over the end of the tiles.
	column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	column.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	column.offset_left = -20 - AIM_W
	column.offset_right = -20
	column.offset_top = TOP_H + 10
	column.offset_bottom = -BOTTOM_H + 12
	column.alignment = BoxContainer.ALIGNMENT_END
	ui.add_child(column)

	result_panel = PanelContainer.new()
	result_panel.set_anchors_preset(Control.PRESET_CENTER)
	result_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	result_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	result_panel.add_theme_stylebox_override("panel", FightHud.box(Poster.CREAM, Poster.BLACK, 5, 0.0, 22))
	ui.add_child(result_panel)
	_build_coach(ui)
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", 14)
	result_panel.add_child(rc)
	result_title = FightHud.words("", _fs(36), Poster.RED)
	result_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rc.add_child(result_title)
	result_label = _hud_label("", 24, Poster.BLACK)
	result_label.custom_minimum_size = Vector2(560, 0)
	rc.add_child(result_label)
	result_buttons = VBoxContainer.new()
	result_buttons.add_theme_constant_override("separation", 10)
	rc.add_child(result_buttons)
	result_panel.visible = false
	_clear_hole()
	var turned := Timer.new()   # turning the phone round moves the hole and changes nothing else, so nobody tells us
	turned.wait_time = 0.4
	turned.autostart = true
	turned.process_mode = Node.PROCESS_MODE_ALWAYS
	turned.timeout.connect(_clear_hole)
	add_child(turned)


## What stands at the sides of the fight, `side_px` in from the glass: 20, or past the phone's camera hole, the same on both sides.
var side_px := 0.0
var glass := 4.0   # names and markers may come nearer: only the hole itself stops them

func _clear_hole() -> void:
	var Page = load("res://scripts/ui/district_page.gd")
	glass = Page.edge(get_window(), 4.0)
	var e: float = Page.edge(get_window(), 20.0)
	if is_equal_approx(e, side_px):
		return
	side_px = e
	goal_btn.position.x = e
	top_label.position.x = e + 4
	squad_row.offset_left = e
	log_label.offset_left = e + 2
	log_label.offset_right = e + 500
	pause_btn.offset_left = -e - 76
	pause_btn.offset_right = -e
	end_btn.offset_left = -e - END_W
	end_btn.offset_right = -e
	acts.offset_right = -e - END_W - 12
	acts.offset_left = acts.offset_right - (FightHud.TILE.x * 4 + 24)
	column.offset_left = -e - AIM_W
	column.offset_right = -e
	_place_noise(noise_slot)
	if battle != null and cam_goal != Vector3.INF:   # what the buttons took from the view, somebody may be standing in
		get_tree().process_frame.connect(_frame_camera.bind(true), CONNECT_ONE_SHOT)   # once they are laid out


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Poster.BLACK, 0.92)   # poster HUD (M3): black ink, a red rule, cream lettering
	sb.border_color = Poster.RED
	sb.border_width_bottom = 3
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _hud_label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", _fs(size))
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _hud_button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(150, 64)
	b.add_theme_font_size_override("font_size", _fs(24))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # phone text size: long labels wrap, never clip
	b.pressed.connect(cb)
	# Poster blocks: cream on black with a hard red edge; a pressed block sits down into the page.
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("1e1a19") if st != "pressed" else Poster.RED.darkened(0.3)
		if st == "hover" or st == "focus":
			sb.bg_color = Color("2a2423")
		sb.border_color = Poster.RED if st != "disabled" else Color("4a403c")
		sb.border_width_left = 4
		sb.border_width_bottom = 2 if st == "pressed" else 4
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Poster.CREAM)
	b.add_theme_color_override("font_hover_color", Poster.CREAM)
	b.add_theme_color_override("font_pressed_color", Poster.CREAM)
	b.add_theme_color_override("font_disabled_color", Color(Poster.CREAM, 0.45))
	return b


# ---------- state -> screen ----------

func _refresh() -> void:
	_no_orders()   # what's selected, aimed at or armed may have changed under a finger
	_ring_alarm()
	var over: bool = battle.is_over()
	if acting:   # the rules are a turn ahead by now; the top of the screen isn't (Vig, PR #64)
		top_label.text = "TURN %d  ·  THEIR MOVE" % (battle.turn - 1)
	else:
		_refresh_top()
	if not busy:   # while something is being acted out, the news waits for it
		_show_news(battle.log.size())
	_tips()
	if selected != null and not moves.up(selected):
		selected = null
	if aimed != null and (not aimed.alive() or aimed.side == Battle.US):
		aimed = null
	_refresh_squad()
	_frame_camera()
	_refresh_units()
	_refresh_tiles()
	_refresh_column()
	end_btn.disabled = busy or over
	if over and not busy and moves.waiting == 0 and not result_panel.visible:   # not before the last blow has landed
		_show_result()
	if over and coach != null and is_instance_valid(coach):
		coach.visible = false  # no "Tap a blue tile" over a result (e.g. a resumed, finished fight)


## The turn, the job, the noise and what presses.
func _refresh_top() -> void:
	var who := "your move" if battle.side == Battle.US else "their move"
	top_label.text = "TURN %d  ·  %s" % [battle.turn, who.to_upper()]
	noise.visible = battle.mission and not battle.nonviolent
	if battle.mission:
		var done: bool = battle.objective_done()
		goal_btn.text = _goal_line()
		var say := ""
		if battle.kind == "hold" and not done:
			say = "%d of %d places manned (need %d)" % [battle.picket_count(), battle.pickets.size(), battle.hold_need]
		elif battle.kind == "escort" and not done:
			say = "The march broke: get out south" if battle.crowd_broken else "The march's nerve %s" % _pips(maxi(0, battle.crowd_morale), "♥")
		if battle.alarm:
			say = "ALARM" + (": %d more in %d" % [battle.reinforcements, battle.reinforce_in] if battle.reinforce_in > 0 else "")
		elif battle.nonviolent and battle.shots_fired:
			say = "SHOTS FIRED"
		meter_label.text = say.to_upper()
		meter_label.add_theme_color_override("font_color", Color("ff8d7d") if battle.alarm or battle.shots_fired and battle.nonviolent else Poster.CREAM)
		noise.value = battle.noise
		noise.top = Battle.NOISE_MAX
		noise.alarm = battle.alarm
		noise.queue_redraw()
	else:
		goal_btn.text = "GUARDS LEFT: %d" % battle.alive_units(Battle.REGIME).size()
		meter_label.text = ""


## The last two lines of news, as of line `n`.
func _show_news(n: int) -> void:
	log_label.text = "\n".join(battle.log.slice(maxi(0, n - 2), n))


## Once, and not before whatever set it off has been heard.
func _ring_alarm(told := false) -> void:
	if battle and battle.alarm and not alarm_heard and moves.waiting == 0 and (told or not acting):
		alarm_heard = true
		Sfx.fx("alarm")
		feel.alarm_pulse()
		feel.shake(0.45)
		feel.buzz(180)


## A blow has landed: show what it did. Only what is drawn on the board, so a finger already on a button keeps its tap.
func _seen() -> void:
	_refresh_units()
	if busy:
		_refresh_squad()
	_ring_alarm()
	if battle.is_over() and not busy and moves.waiting == 0 and not result_panel.visible:
		moves.let_all_go()
		_refresh()


## The job in three or four words and how far along it is.
func _goal_line() -> String:
	var said: String = _obj("goal", mission_name())
	if battle.objective_done() or battle.crowd_broken:
		return "GET OUT SOUTH"
	var n := "%d/%d" % [battle.upload, battle.upload_turns]
	if battle.kind == "escort":
		n = "%d/%d" % [battle.crowd_i, battle.crowd_route.size() - 1]
	return "%s   %s" % [said.to_upper(), n]


func _refresh_squad() -> void:
	for c in squad_row.get_children():
		squad_row.remove_child(c)
		c.queue_free()
	var ours: Array = battle.units.filter(func(u): return u.side == Battle.US)
	for u in ours:
		var note := ""
		var up: bool = moves.up(u)
		if moves.out(u):
			note = "OUT"
		elif moves.dead(u):
			note = "OUT COLD" if battle.rescue else "DEAD"
		elif not up:
			note = "STABLE" if moves.stable(u) else "DOWN: %d" % u.bleed
		var b := FightHud.face(_cast_face(u)[0], _cast_face(u)[1], _short_name(u), _hearts(moves.hp(u)) if up else "", 0 if acting else u.ap, note,
			u == selected, not up or (u.ap <= 0 and battle.side == Battle.US and not acting), func(): _select(u))
		b.disabled = not u.alive() or busy
		squad_row.add_child(b)


func _short_name(u) -> String:
	var c := _cast_row(u)
	return str(c.get("short", u.name))


## Sneaking, but a guard who is already looking for the squad has them in reach: he can shoot, so they aren't hidden.
func _given_away(u) -> bool:
	return battle.mission and battle.alive_units(Battle.REGIME).any(func(g): return g.state != Battle.PATROL and battle._can_target(g, u))


func _refresh_units() -> void:
	for u in battle.units:
		if unit_nodes.has(u) and u.defected and not moves.shown.has(u) and not unit_nodes[u].get_meta("defected", false):
			unit_nodes[u].queue_free()   # he came over: the visor goes, a face shows (the helmet rule)
			unit_nodes.erase(u)
		if not unit_nodes.has(u):
			if acting and not arrived:
				continue   # nobody has said they're here yet
			_spawn_unit(u)  # reinforcements
		if moves.shown.has(u):
			continue   # something is on its way to them: their name says what it said until it lands
		var n: Node3D = unit_nodes[u]
		unit_tags.erase(u)
		if u.escaped:
			n.visible = false
			continue
		if not u.alive():
			if not n.has_meta("anim"):
				n.rotation.x = deg_to_rad(-88)  # downed (the Meshy cast plays its death clip instead)
			if u.side == Battle.US and u.downed():
				unit_tags[u] = ["%s %s" % [u.name, "stable" if u.stabilized else "bleeding"], C_FG if u.stabilized else C_RED, "%s +" % u.name.left(1)]
			elif u.surrendered:
				unit_tags[u] = ["⚐ hands up", C_FG, "⚐"]  # White Flag: a prisoner, not a body
			continue
		var text := ""
		var col := C_FG
		if u.side == Battle.US:
			text = _short_name(u)   # hearts and moves are on their face, bottom left
			col = C_ACCENT if u == selected else C_FG
			if u.hidden and not _given_away(u):
				text += " (hidden)"
			if u.overwatch:
				text += " ◎"
			if u.flash > 0:
				text += " ✦"
		else:
			# A guard you haven't touched says one thing: what kind he is and whether he has seen you. Tap him, or
			# hurt him, and the numbers come out. Which way he looks is the wedge on his ring.
			var words: Array[String] = []
			if u.wavering:
				words.append("Wavering")
			if u.kind != "":
				words.append(u.kind.capitalize())
			if u == aimed or u.hp < Battle.MAX_HP:
				words.append(_hearts(u.hp))
			if battle.white_flag and battle.mission and (u == aimed or u.nerve < Battle.NERVE):
				words.append(_nerve_pips(u))
			if u.nerve <= 0:
				words.append("running")
			elif u.stun > 0:
				words.append("stunned")
			elif u.busy > 0:
				words.append("on a fake call")
			elif battle.stunned > 0:
				words.append("watching")
			else:
				words.append("?" if u.state == Battle.PATROL else "!")
			text = " ".join(words)
			col = C_RING_WAVER if u.wavering else C_RING_REGIME.lightened(0.35)
		unit_tags[u] = [text.to_upper(), col, _short_tag(u).to_upper()]
		_face(u)


const C_PICKET := Color(1.0, 0.82, 0.3, 0.34)


func _refresh_tiles() -> void:
	tile_fill.clear()
	var ours: bool = battle.side == Battle.US and not busy and not battle.is_over()
	if battle.mission and battle.kind == "hold" and not battle.objective_done():
		for p in battle.pickets:
			tile_fill[p] = C_PICKET
	if battle.mission and (battle.objective_done() or battle.crowd_broken):
		for x in range(Battle.W):
			tile_fill[Vector2i(x, Battle.H - 1)] = C_EXIT
	threat = {}
	_apply_dark()
	if battle.mission and battle.dark > 0:
		for y in range(Battle.DARK_ROWS + 1):
			for x in range(Battle.W):
				tile_fill[Vector2i(x, y)] = C_DARK
	if tool_mode != "" and ours:
		_tool_tiles()
	elif aimed != null and ours:
		threat = battle.threat(aimed)
		for p in threat.shoot:
			tile_fill[p] = C_THREAT_SHOOT
		for p in threat.move:
			tile_fill[p] = C_THREAT_MOVE
	elif selected != null and ours:
		if sneaking:
			for p in battle.sneak_reach(selected):
				tile_fill[p] = C_SNEAK if battle.sneak_spotters(selected, p).is_empty() else C_SPOTTED
		else:
			for p in battle.reachable(selected, selected.ap):
				tile_fill[p] = C_MOVE
	if selected != null and threat.is_empty():
		tile_fill[selected.pos] = Color(1.0, 0.85, 0.5, 0.05)
	if aimed != null:
		tile_fill[aimed.pos] = Color(1.0, 0.25, 0.15, 0.30)
	marks.mesh = GroundMarks.mesh(tile_fill, _exit_line() + _edge_lines() + _cover_lines() + _spotted_lines(), _ground)
	overlay.queue_redraw()


## Only actions that make sense right now; a phone has no room for greyed-out walls.
func _refresh_column() -> void:
	for box in [column, acts]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	if busy or battle.is_over() or battle.side != Battle.US or selected == null:
		return
	var u = selected
	column.offset_bottom = -BOTTOM_H + 12
	if battle.mission and tool_mode != "":
		_tool_column(u)
		return
	if battle.mission:
		if battle.smoke_left > 0 and u.ap >= 1:
			acts.add_child(FightHud.act("Smoke", "tool_smoke", false, func(): _start_tool("smoke")))
		if battle.can_lights_out(u):
			acts.add_child(FightHud.act("Lights", "tool_lights_out", false, func(): _start_tool("lights")))
		if battle.can_radio(u):
			acts.add_child(FightHud.act("Radio %d%%" % battle.radio_chance(), "tool_radio_call", false, func(): _start_tool("radio")))
		if u.flash > 0 and u.ap >= 1:
			acts.add_child(FightHud.act("Flash", "tool_flashbang", false, func(): _start_tool("flash")))
		if u.ap >= Battle.AP_PER_TURN:
			acts.add_child(FightHud.act("Sneak", "action_lay_low", sneaking, _on_sneak_toggle))
		if battle.can_upload(u):
			acts.add_child(FightHud.act(str(_obj("verb", "Upload")), "action_expose", true, _on_upload))
		var hurt = battle.stabilize_target(u)
		if hurt != null:
			acts.add_child(FightHud.act("Stabilize", "action_aid", true, _on_stabilize))
		var up = battle.revive_target(u)
		if up != null:
			acts.add_child(FightHud.act("Get up", "action_recruit", true, _on_revive))
		if battle.can_leave(u):
			acts.add_child(FightHud.act("Leave", "▼", battle.objective_done(), _on_leave))
		if u.ap >= 1 and not (battle.nonviolent and not battle.shots_fired):
			acts.add_child(FightHud.act("Overwatch", "◎", false, _on_overwatch))
	if aimed == null:
		return   # nobody tapped: the yard keeps that side of the screen
	if battle.mission:
		if battle.can_persuade(u, aimed):
			column.add_child(FightHud.choice("Persuade %d%%" % battle.persuade_chance(u), [], false, false, _on_persuade, AIM_W))
		elif aimed.wavering and aimed.alive():
			# Talk-down is the point of a wavering guard: show it, and what it needs (8.5 pass).
			var can_talk: bool = u.is_you or u.cls == "talker"
			var need := "Get within %d" % _persuade_reach() if can_talk else "Only You or a talker"
			var pb := FightHud.choice("Persuade", [need], false, false, _on_persuade, AIM_W)
			pb.disabled = true
			column.add_child(pb)
		if battle.can_subdue(u, aimed):
			column.add_child(FightHud.choice("Subdue", ["Quiet, by hand" if battle.subdue_cost(u, aimed) == 1 else "By hand. Takes the whole turn"], false, false, _on_subdue, AIM_W))
		elif aimed.alive() and aimed.side == Battle.REGIME and Battle._cheb(u.pos, aimed.pos) == 1:
			# No hidden rules: say why the hand-to-hand option isn't there.
			var sb2 := FightHud.choice("Subdue", ["His shield: get behind him" if battle.shield_blocks(u, aimed) else "Needs both moves"], false, false, _on_subdue, AIM_W)
			sb2.disabled = true
			column.add_child(sb2)
	var pv: Dictionary = battle.shot_preview(u, aimed)
	var c: int = pv.chance
	var title := "Shoot %d%%" % c
	var notes: Array[String] = []
	var warn := false
	if u.ap < 1:
		title = "Shoot"
		notes.append("No moves left")
	elif c <= 0:
		title = "Shoot"
		notes.append("No line of sight")
	else:
		var does := "Downs him" if pv.result == "down" else "Wounds him"
		var breaks: int = battle.breaks_on_hit(aimed)
		if breaks > 0:
			does += ", he breaks" if pv.result != "down" else ", %d break%s" % [breaks, "s" if breaks == 1 else ""]
		if pv.noise > 0 and not battle.alarm:
			does += " · ALARM" if battle.trips_alarm(pv.noise) else " · +%d noise" % pv.noise
		notes.append(does)
		# Why the number is what it is (height, facing, shields, class): one short line.
		var why: Array[String] = []
		for part in pv.get("parts", []):
			why.append("%s %s%d" % [part[0], "+" if int(part[1]) > 0 else "", int(part[1])])
		if not why.is_empty():
			notes.append(" · ".join(why))
		if pv.get("first_shot", false):
			notes.append("FIRST SHOT: ends the peace")
			warn = true
		var ours: int = battle.alive_units(Battle.US).size()
		var theirs: int = battle.alive_units(Battle.REGIME).size()
		if battle.goes_loud() and ours < theirs:
			notes.append("GOES LOUD · %d vs %d" % [ours, theirs])
			warn = true
	var shoot := FightHud.choice(title, notes, true, warn, _on_shoot, AIM_W)
	shoot.disabled = c <= 0 or u.ap < 1
	column.add_child(shoot)
	_lift_column()


## The card for a tapped guard reaches out over the action tiles beside END TURN. When those need a second row, the
## card sits above that row, or it would cover the last tile in it.
func _lift_column() -> void:
	var rows := ceili(acts.get_child_count() / 4.0)
	column.offset_bottom = -BOTTOM_H + 12 - maxi(rows - 1, 0) * (FightHud.TILE.y + 8.0)


## Tool targeting overlay: valid targets faint, the chosen 3x3 strong; lights
## out previews the zone that will go dark.
func _tool_tiles() -> void:
	match tool_mode:
		"smoke", "flash":
			for y in range(Battle.H):
				for x in range(Battle.W):
					var p := Vector2i(x, y)
					var ok: bool = battle.can_smoke(selected, p) if tool_mode == "smoke" else battle.can_flash(selected, p)
					if ok:
						tile_fill[p] = Color(C_TOOL, 0.22)
			if tool_at.x >= 0:
				for p in Battle.area3(tool_at):
					tile_fill[p] = Color(C_TOOL, 0.42)
		"lights":
			for y in range(Battle.DARK_ROWS + 1):
				for x in range(Battle.W):
					tile_fill[Vector2i(x, y)] = C_DARK


## Guards the pending tool would hit, for the white preview outline.
func _tool_affected() -> Array:
	if selected == null:
		return []
	match tool_mode:
		"flash":
			return battle.flash_targets(tool_at) if tool_at.x >= 0 else []
		"radio":
			return battle.radio_targets(selected)
		"lights":
			var near = battle.lights_checker()
			return [near] if near != null else []
		"smoke":
			if tool_at.x < 0:
				return []
			return battle.alive_units(Battle.REGIME).filter(func(g): return g.state == Battle.PATROL \
				and Battle._cheb(g.pos, tool_at) <= battle.sight and battle.line_of_sight(g.pos, tool_at))
	return []


func _apply_dark() -> void:
	if lamp_energy.is_empty():
		for l in lamps:
			lamp_energy[l] = l.light_energy
	var off: bool = battle.mission and battle.dark > 0 and not dark_coming
	if painted != null:
		painted.north_lamps(not off)
		return
	for l in lamps:
		l.light_energy = lamp_energy[l] * (0.08 if off and l.position.z < -2.0 else 1.0)
	if junction_lamp:
		junction_lamp.emission_energy_multiplier = 0.0 if off or battle.lights_used else 2.5


## `must`: the clear part of the screen changed, so even a small step is taken.
func _frame_camera(must := false) -> void:
	if not is_inside_tree():
		return   # the phone was turned as the fight closed
	var ours: Array = battle.alive_units(Battle.US)
	if ours.is_empty() or cam_offset == Vector3.ZERO:
		return
	# Phone readability (Nov 25): frame the unit you're moving plus who's near it, not the
	# whole squad, so the camera can get close enough that bodies read on a phone.
	var focus = selected if selected != null and selected.alive() else ours[0]
	var near: Array[Vector2i] = [focus.pos]
	var foes: Array[Vector2i] = []
	for u in ours:
		if u != focus and Battle._cheb(u.pos, focus.pos) <= FRAME_ALLY_RANGE:
			near.append(u.pos)
	for g in battle.alive_units(Battle.REGIME):
		if Battle._cheb(g.pos, focus.pos) <= FRAME_GUARD_RANGE:
			foes.append(g.pos)
	var all: Array[Vector2i] = []
	for u in battle.units:
		if u.side == Battle.US and (u.alive() or u.downed()):   # whoever is down still has to be reached
			all.append(u.pos)
	# The whole squad if that still leaves them big enough to see (on the first turn, whatever it takes: nobody should
	# start a fight off the edge of the screen), then who is close, then the home framing.
	var goal := CAM_HOME + cam_offset
	var target := CAM_HOME
	var keep := cam.global_transform
	# Of the views that hold them, the closest; but it steps back or slides over a little when that brings a guard out
	# from behind the goal or the pause button, or stops the top edge cutting one in half. The noise bar moves by itself.
	for want in [[all + foes, 1.06 if battle.turn == 1 else 0.9], [all, 1.06 if battle.turn == 1 else 0.9], [near + foes, 1.0], [near, 1.0]]:
		var pts: Array[Vector2i] = []
		pts.assign(want[0])
		var lo := Vector2(pts[0])
		var hi := Vector2(pts[0])
		for p in pts:
			lo = lo.min(Vector2(p))
			hi = hi.max(Vector2(p))
		var mid := (lo + hi) / 2.0 - Vector2(6.5, 9.0)
		var best := INF
		for zoom in [0.5, 0.58, 0.66, 0.74, 0.82, 0.9, 1.0, 1.06]:
			if zoom > float(want[1]) or zoom >= best:
				break
			for down in 12:
				for side in [0.3, -1.2, 1.8]:
					var t := Vector3(clampf(mid.x + side, -3.0, 3.5), 0, clampf(mid.y - 4.8 + down * 0.6, -6.0, 3.2))
					if not _fits(t + cam_offset * zoom, t, pts):
						continue
					var cost: float = zoom + 0.12 * _guards_covered() + 0.01 * absf(side - 0.3)
					if cost < best:
						best = cost
						target = t
						goal = t + cam_offset * zoom
		if best < INF:
			break
	cam.global_transform = Transform3D(Basis(), goal).looking_at(target)
	_place_noise(_noise_slot())
	cam.global_transform = keep
	if not must and cam_goal != Vector3.INF and goal.distance_to(cam_goal) < 0.3:
		return
	var first := cam_goal == Vector3.INF
	cam_goal = goal
	if cam_tween:
		cam_tween.kill()
	var look := Transform3D(Basis(), goal).looking_at(target).basis
	if first:
		cam.position = goal
		cam.basis = look
		return
	cam_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	cam_tween.tween_property(cam, "position", goal, 0.45)
	cam_tween.tween_property(cam, "quaternion", look.get_rotation_quaternion(), 0.45)
	cam_tween.pause()   # _process steps it


## Every guard in the picture, as a box on the screen from where the camera is now.
func _guard_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var view := get_viewport().get_visible_rect()
	for g in battle.alive_units(Battle.REGIME):
		var foot := cam.unproject_position(to_world(g.pos) + Vector3(0, _ground(g.pos), 0))
		var head := cam.unproject_position(to_world(g.pos) + Vector3(0, _ground(g.pos) + 1.9, 0))
		if view.has_point(foot):
			out.append(Rect2(foot, Vector2.ZERO).expand(head).grow_individual(16, 0, 16, 0))
	return out


## How many guards the top edge of the screen covers or cuts in half.
func _guards_covered() -> int:
	var n := _covers(_noise_slot())
	for body in _guard_boxes():
		if body.position.y < 4.0 or body.intersects(goal_btn.get_global_rect().grow(6)) or body.intersects(pause_btn.get_global_rect().grow(6)):
			n += 1
	return n


## The noise bar sits in the middle unless a guard is there; then beside the goal, or toward the pause button.
const NOISE_W := 372.0
var noise_slot := 0


func _noise_x(slot: int) -> float:
	var w := get_viewport().get_visible_rect().size.x
	return [(w - NOISE_W) / 2.0, goal_btn.get_global_rect().end.x + 26.0, pause_btn.get_global_rect().position.x - NOISE_W - 26.0][slot]


func _covers(slot: int) -> int:
	if not noise.visible:
		return 0
	var bar := Rect2(_noise_x(slot), 16, NOISE_W, 50 if meter_label.text == "" else 76)
	return _guard_boxes().filter(func(b: Rect2) -> bool: return b.intersects(bar)).size()


func _noise_slot() -> int:
	var best := noise_slot   # it stays put unless moving helps
	for i in 3:
		if _covers(i) < _covers(best):
			best = i
	return best


func _place_noise(slot: int) -> void:
	noise_slot = slot
	var dx := _noise_x(slot) - _noise_x(0)
	noise.offset_left = -NOISE_W / 2.0 + dx
	noise.offset_right = NOISE_W / 2.0 + dx
	meter_label.offset_left = dx - 200.0
	meter_label.offset_right = dx + 200.0


## Would a camera at `at` looking at `target` show all `pts` (feet and heads)
## inside the safe area? Moves the camera; the caller restores it.
func _fits(at: Vector3, target: Vector3, pts: Array[Vector2i]) -> bool:
	cam.global_transform = Transform3D(Basis(), at).looking_at(target)
	var vp := get_viewport().get_visible_rect().size
	var safe := Rect2(side_px + 10, TOP_H + 30, vp.x - side_px * 2 - 20, vp.y - TOP_H - 56)
	var left := squad_row.get_global_rect().grow(18)   # the faces and the buttons are in the corners; between them is yard
	left.position.y -= 24   # the hearts over the faces
	var right := acts.get_global_rect().merge(end_btn.get_global_rect()).grow(34)
	var faces := squad_row.get_global_rect()
	var keys := acts.get_global_rect().merge(end_btn.get_global_rect())
	for p in pts:
		var w := to_world(p) + Vector3(0, _ground(p), 0)
		for y in [0.0, 1.9]:
			var q := w + Vector3(0, y, 0)
			if cam.is_position_behind(q):
				return false
			var at_px := cam.unproject_position(q)
			if not safe.has_point(at_px) or left.has_point(at_px) or right.has_point(at_px):
				return false
		for a in 8:   # the ring round their feet clears the buttons too
			var rim := cam.unproject_position(w + Vector3(0.48, 0, 0).rotated(Vector3.UP, a * PI / 4))
			if faces.has_point(rim) or keys.has_point(rim):
				return false
	return true


## While a tool is pending the column is just its preview + Confirm / Cancel.
func _tool_column(u) -> void:
	var info := ""
	var ready := true
	var cost := 0
	match tool_mode:
		"smoke":
			ready = tool_at.x >= 0
			cost = Battle.NOISE_SMOKE
			info = "3x3, 2 turns: blocks sight\nedge -30 to hit\n" + _noise_note(cost) if ready else "Tap a tile\nwithin %d" % Battle.SMOKE_RANGE
		"flash":
			ready = tool_at.x >= 0
			cost = Battle.NOISE_FLASH
			var n: int = battle.flash_targets(tool_at).size() if ready else 0
			info = "Stuns %d for 1 turn\n" % n + _noise_note(cost) if ready else "Tap a tile\nwithin %d" % Battle.FLASH_RANGE
		"lights":
			cost = Battle.NOISE_LIGHTS
			info = "North yard dark %d turns\nwhite ring comes to look\n" % Battle.DARK_TURNS + _noise_note(cost)
		"radio":
			cost = Battle.NOISE_RADIO_FAIL
			info = "%d%%: 2 ringed guards leave\nfail: all alert, " % battle.radio_chance() + _noise_note(cost)
	var ok := FightHud.choice("Confirm", info.split("\n"), true, ready and battle.trips_alarm(cost), _confirm_tool, AIM_W)
	ok.disabled = not ready
	column.add_child(FightHud.choice("Cancel", [], false, false, func(): _start_tool(""), AIM_W))
	column.add_child(ok)


## "+4 noise", or "+4 noise: ALARM, 3 riot police in 2" when it would trip it.
func _noise_note(n: int) -> String:
	if battle.trips_alarm(n):
		return "+%d noise: ALARM\n%d riot police in %d" % [n, battle.reinforcements, battle.reinforce_delay]
	return "+%d noise (%d/%d)" % [n, mini(Battle.NOISE_MAX, battle.noise + n), Battle.NOISE_MAX]


func _start_tool(mode: String) -> void:
	if busy:
		return
	_coach_done()
	tool_mode = mode
	tool_at = Vector2i(-1, -1)
	aimed = null
	sneaking = false
	_refresh()


var smoke_coming := Vector2i(-1, -1)   # a can still in the air
var dark_coming := false               # the box is being worked; the lamps are still on

func _confirm_tool() -> void:
	if busy:
		return
	var u = selected
	var at := tool_at
	var mode := tool_mode
	tool_mode = ""
	moves.hold()
	match mode:
		"smoke":
			if battle.smoke(u, at):
				smoke_coming = at
				_throw(u, at, C_SMOKE, func():
					smoke_coming = NO_TILE
					Sfx.fx("smoke")
					feel.shake(0.2)
					_pop_at(at, "SMOKE", C_SMOKE))
		"flash":
			var hit: Array = battle.flash_targets(at)
			if battle.flashbang(u, at):
				_throw(u, at, Color(0.35, 0.37, 0.36), func():
					Sfx.fx("flash")
					feel.screen_flash(Color(1, 1, 0.95, 0.7), 0.5)
					feel.shake(0.6)
					feel.buzz(90)
					_pop_at(at, "FLASH", Color(1, 1, 0.85))
					for g in hit:
						_pop(g, "STUNNED", C_FG))
		"lights":
			if battle.lights_out(u):
				dark_coming = true
				moves.turn_to(u, to_world(battle.junction))
				moves.cue(u, "use", 0.9, 1.4)
				_then(Moves.WORK_S, func():
					dark_coming = false
					Sfx.fx("lights")
					feel.screen_flash(Color(0, 0, 0, 0.55), 0.7)
					_pop(u, "LIGHTS OUT", C_FG))
		"radio":
			var tried: bool = battle.can_radio(u)
			var ok: bool = battle.radio(u)
			if tried:
				Sfx.fx("static", -4.0)
				moves.cue(u, "radio", 1.8)
				_then(Moves.WORK_S, func(): _pop(u, "THEY BUY IT" if ok else "BLOWN", C_GOOD if ok else C_RED))
			else:
				_pop(u, "BLOWN", C_RED)
	if not busy:
		moves.let_all_go()   # it came to nothing
	_refresh()


## Somebody is at it for a moment, and nobody else moves meanwhile; then it shows.
func _then(seconds: float, what: Callable) -> void:
	busy = true
	moves.after(seconds, func():
		what.call()
		_settled())


## It has been seen: everything is shown as it is, and the next order can come.
func _settled() -> void:
	moves.let_all_go()
	busy = false
	_refresh()


func _throw(u, at: Vector2i, col: Color, lands: Callable) -> void:
	moves.turn_to(u, to_world(at))
	moves.cue(u, "throw")
	moves.after(Moves.THROW_S, func(): moves.lob(u, to_world(at) + Vector3(0, _ground(at) + 0.1, 0), col))
	_then(Moves.THROW_S + Moves.FLY_S, lands)


func _pop_at(p: Vector2i, text: String, col: Color) -> void:
	var dummy := Battle.Unit.new()
	dummy.pos = p
	_pop(dummy, text, col)


func _tile_poly(p: Vector2i, inset: float) -> PackedVector2Array:
	var c := to_world(p) + Vector3(0, _ground(p) + 0.02, 0)
	var h := 0.5 - inset
	var out := PackedVector2Array()
	for o in [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]:
		out.append(cam.unproject_position(c + o))
	return out


func _draw_overlay() -> void:
	if battle == null:
		return
	_draw_smoke()
	_draw_map_labels()
	_draw_checker_path()
	_draw_rings()


## Until the job is done the way out is a thin green line along the south edge: under people's feet, not over them.
func _exit_line() -> Array:
	if not battle.mission or battle.objective_done() or battle.crowd_broken:
		return []   # then the whole row is marked instead (C_EXIT)
	var z := Battle.H - 1 - 9.5
	return [[Vector3(-7.0, 0.024, z), Vector3(Battle.W - 7.0, 0.024, z), Color(C_GOOD, 0.55), 0.05]]


## A chalk line round each patch of marked ground, instead of a box round every tile in it.
func _edge_lines() -> Array:
	var out := []
	for p: Vector2i in tile_fill:
		var c: Color = tile_fill[p]
		if c == C_DARK or c == C_THREAT_SHOOT or (selected != null and p == selected.pos):
			continue
		var o := Vector3(p.x - 7.0, _ground(p) + 0.026, p.y - 9.5)
		for e in [[Vector2i(0, -1), Vector3(0, 0, 0), Vector3(1, 0, 0)], [Vector2i(1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)],
				[Vector2i(0, 1), Vector3(1, 0, 1), Vector3(0, 0, 1)], [Vector2i(-1, 0), Vector3(0, 0, 1), Vector3(0, 0, 0)]]:
			var q: Vector2i = p + e[0]
			if tile_fill.get(q, Color.TRANSPARENT) == c or (selected != null and q == selected.pos):
				continue
			out.append([o + e[1], o + e[2], Color(c, 0.9), 0.055])
	return out


func _draw_top() -> void:
	if battle == null:
		return
	_draw_threat_odds()
	_draw_tags()


## Slide a tag rect up (dir -1) or down (dir 1) until it clears every placed tag.
static func _place_tag(r: Rect2, placed: Array[Rect2], dir: int) -> Rect2:
	var moved := true
	var tries := 0
	while moved and tries < 16:
		moved = false
		tries += 1
		for q in placed:
			if r.intersects(q):
				r.position.y = q.position.y - r.size.y - 1.0 if dir < 0 else q.end.y + 1.0
				moved = true
	return r


func _process(delta: float) -> void:
	super(delta)
	# The camera goes first, by hand. Tweens run after _process and after the drawing, so names, EXIT and the pill were laid
	# out from where it had been a picture earlier, up to 2.5 m off on a slow phone (Vig, PR #63).
	if _camera_moving():
		cam_tween.custom_step(delta)
	_lift_shade()
	_keep_coach_clear()
	_keep_tip_clear()
	if overlay:
		overlay.queue_redraw()  # rings and tags follow units while they tween
		top_overlay.queue_redraw()
	_update_rigs()
	moves.step(delta)
	_update_rings()
	_exit_frame = -1           # the pill and the tip asked before the rings moved: look again for the picture itself
	_marker_cache_frame = -1
	_update_beams()
	if painted != null:
		ring_batch.update(ring_nodes)
		beam_batch.update(beam_nodes)
		painted.light_people()


func _feet(u) -> Vector3:
	return unit_nodes[u].global_position + Vector3(0, 0.03, 0)


## Lights out preview: the guard who'll come to check the box, and his walk, in
## danger red. He's the cost you have to plan around (spec §2.2).
func _draw_checker_path() -> void:
	if tool_mode != "lights":
		return
	var g = battle.lights_checker()
	if g == null:
		return
	var dest := Vector2i(-1, -1)
	for p in Battle.area3(battle.junction):
		if battle.standable(p) and (dest.x < 0 or Battle._manhattan(p, g.pos) < Battle._manhattan(dest, g.pos)):
			dest = p
	if dest.x < 0:
		return
	var pts := PackedVector2Array([cam.unproject_position(to_world(g.pos) + Vector3(0, 0.05, 0))])
	for p in battle.path_to(g, dest):
		pts.append(cam.unproject_position(to_world(p) + Vector3(0, _ground(p) + 0.05, 0)))
	if pts.size() > 1:
		overlay.draw_polyline(pts, Color(C_RING_US, 0.9), 3.0, true)
		overlay.draw_circle(pts[pts.size() - 1], 6.0, C_RING_US)


static var _chalk_font: FontVariation


## Everything written on the yard itself, in the poster lettering the buttons use (symbols fall back to ones that have them).
static func _map_font() -> Font:
	if _chalk_font == null:
		_chalk_font = FontVariation.new()
		_chalk_font.base_font = Poster.FONT
		_chalk_font.spacing_glyph = 1
		_chalk_font.fallbacks = [load("res://assets/fonts/symbols_dejavu.ttf"), ThemeDB.fallback_font]
	return _chalk_font


## Points of interest the player should know exist (no hidden map features):
## the floodlight junction box until it's been used.
func _draw_map_labels() -> void:
	if not battle.mission:
		return
	_draw_goal_markers()
	if battle.lights_used or not Battle.in_bounds(battle.junction) or battle.tile(battle.junction) != Battle.JUNCTION:
		return
	var font := _map_font()
	var at := cam.unproject_position(to_world(battle.junction) + Vector3(0, 1.7, 0))
	if at.y < TOP_H + 12:
		return   # off the top: the noise bar is there
	var t := "⚡ FLOODLIGHT"
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	overlay.draw_rect(Rect2(at.x - 4, at.y - 17, w + 8, 21), Color(0.05, 0.06, 0.07, 0.6))
	overlay.draw_string(font, at + Vector2(0, -1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, C_MUTED)


## The mission's goal on the map (8.5 pass): where to upload, where to get out.
func _draw_goal_markers() -> void:
	var font := _map_font()
	var aired: bool = battle.objective_done() or battle.crowd_broken
	for m in _kind_markers():
		_marker(font, m[0], m[1], m[2])
	_draw_march()
	if not aired and battle.box.x >= 0:
		var at := cam.unproject_position(to_world(battle.box) + Vector3(0, 2.4, 0))
		_marker(font, at, "▣ %s %d/%d" % [_obj("marker", "UPLOAD HERE"), battle.upload, battle.upload_turns], Color(1.0, 0.7, 0.35))
	var exit := ("▼ EXIT" + ("" if aired else _exit_note())).to_upper()
	var way := _exit_at(font)
	drawn_exit = Rect2() if way == Vector2.INF else _marker_layout(font, way, exit)[0]
	if way != Vector2.INF:
		_marker(font, way, exit, C_GOOD if aired else C_MUTED)


var drawn_exit := Rect2()   # where EXIT was written in the last picture (tests read it); empty = there was no room
var _exit_spot := Vector2.INF
var _exit_frame := -1
var _exit_slot := Vector2(0, 0.6)   # along the edge and out from it, in metres
var _exit_stand := []            # where everybody stood when that place was picked


## Where EXIT is written: the middle of the south edge, or the nearest place along it that crosses nobody's ring (Vig, PR #62).
## Once written it stays there while the camera moves, unless a ring comes under it; it looks for the middle again when
## somebody has moved (Vig, PR #63). Vector2.INF: a ring everywhere, so it isn't written in this picture.
func _exit_at(font: Font) -> Vector2:
	if _exit_frame == Engine.get_process_frames():
		return _exit_spot
	_exit_frame = Engine.get_process_frames()
	var rings: Array[Rect2] = []
	var stand := []
	for u in battle.units:
		if not moves.up(u) or not ring_nodes.has(u) or not ring_nodes[u][0].visible:
			continue
		stand.append(u.pos)
		var n: Node3D = ring_nodes[u][0]
		var r := Rect2(cam.unproject_position(n.global_position), Vector2.ZERO)
		for d in [Vector3(0.48, 0, 0), Vector3(-0.48, 0, 0), Vector3(0, 0, 0.48), Vector3(0, 0, -0.48)]:
			r = r.expand(cam.unproject_position(n.global_position + d))
		if u.facing != Vector2i.ZERO:   # the arrow on it
			r = r.expand(cam.unproject_position(n.global_transform * Vector3(0, 0, -0.78)))
		if u.escaped:   # running out right through where it is written: all of them, not only their feet (Vig, PR #64)
			r = r.expand(cam.unproject_position(n.global_position + Vector3(0, 1.95, 0))).grow_individual(10, 0, 10, 0)
		rings.append(r)
	var text := ("▼ EXIT" + ("" if battle.objective_done() or battle.crowd_broken else _exit_note())).to_upper()
	var edge := to_world(Vector2i(Battle.W / 2, Battle.H - 1)) + Vector3(0, 0.05, 0)
	var slots: Array[Vector2] = []
	if stand == _exit_stand:
		slots.append(_exit_slot)
	_exit_stand = stand
	for z in [0.6, 1.3, 2.0]:
		for i in range(Battle.W * 2 - 1):
			slots.append(Vector2((i + 1) / 2 * 0.5 * (1 if i % 2 == 0 else -1), z))
	for slot in slots:
		_exit_spot = cam.unproject_position(edge + Vector3(slot.x, 0, slot.y))
		if not _hits(_marker_layout(font, _exit_spot, text)[0], rings):
			_exit_slot = slot
			return _exit_spot
	_exit_spot = Vector2.INF
	return _exit_spot


func _camera_moving() -> bool:
	return cam_tween != null and cam_tween.is_valid()


func _marker(font: Font, at: Vector2, t: String, col: Color) -> void:
	var m := _marker_layout(font, at, t)
	var r: Rect2 = m[0]
	overlay.draw_rect(r, Color(0.05, 0.06, 0.07, 0.72))
	overlay.draw_string(font, Vector2(r.position.x + 5, r.position.y + 18), m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)


## The last two lines of news, as wide as they are written.
func _news_rect() -> Rect2:
	if log_label == null or log_label.text == "" or not log_label.visible:
		return Rect2()
	var f := log_label.get_theme_font("font")
	var w := 0.0
	for line in log_label.text.split("\n"):
		w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, log_label.get_theme_font_size("font_size")).x)
	return Rect2(log_label.global_position, Vector2(minf(w, log_label.size.x) + 8.0, log_label.size.y))


## Our people's buttons, with the hearts over them.
func _faces_rect() -> Rect2:
	var r := squad_row.get_global_rect()
	return Rect2(r.position - Vector2(0, 28), r.size + Vector2(0, 28))


## Where a map marker's box lands: [Rect2, text]. Off the play area (the camera follows the squad) it's
## pinned to the nearest edge with an arrow. Tags and the coach pill keep clear of these boxes.
func _marker_layout(font: Font, at: Vector2, t: String) -> Array:
	var vp := get_viewport().get_visible_rect().size
	if at.y < TOP_H + 26:
		t = "▲ " + t.trim_prefix("▣ ")
	elif at.y > vp.y - BOTTOM_H - 8:
		t = t if t.begins_with("▼") else "▼ " + t
	at.y = clampf(at.y, TOP_H + 26, vp.y - BOTTOM_H - 8)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	at.x = clampf(at.x, w / 2 + glass + 4, vp.x - _right() - w / 2 - 12)
	var r := Rect2(at.x - w / 2 - 5, at.y - 18, w + 10, 23)
	var faces := _faces_rect().grow(4)   # not on the hearts over our people...
	if r.intersects(faces):
		r.position.y = faces.position.y - r.size.y
	var news := _news_rect().grow(4)     # ...nor on the last two lines of news: beside them, or over them if there's no room
	if news.has_area() and r.intersects(news):
		if news.end.x + r.size.x < vp.x - _right() - 12:
			r.position.x = news.end.x
		else:
			r.position.y = news.position.y - r.size.y
	return [r, t]


## The goal markers' boxes this frame (UPLOAD HERE, EXIT), for layout. Empty outside the mission.
var _marker_cache: Array[Rect2] = []
var _marker_cache_frame := -1


func goal_marker_rects() -> Array[Rect2]:
	# Tags and the coach pill both ask every frame: project the markers once per frame.
	var f := Engine.get_process_frames()
	if f != _marker_cache_frame:
		_marker_cache = _goal_marker_rects_now()
		_marker_cache_frame = f
	return _marker_cache


func _goal_marker_rects_now() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if battle == null or not battle.mission:
		return out
	var font := _map_font()
	var aired: bool = battle.objective_done() or battle.crowd_broken
	for m in _kind_markers():
		out.append(_marker_layout(font, m[0], m[1])[0])
	if not aired and battle.box.x >= 0:
		var at := cam.unproject_position(to_world(battle.box) + Vector3(0, 2.4, 0))
		out.append(_marker_layout(font, at, "▣ %s %d/%d" % [_obj("marker", "UPLOAD HERE"), battle.upload, battle.upload_turns])[0])
	var way := _exit_at(font)
	if way != Vector2.INF:
		out.append(_marker_layout(font, way, ("▼ EXIT" + ("" if aired else _exit_note())).to_upper())[0])
	return out


## Markers for a strike's line and a march's head: [screen position, text, colour] rows.
func _kind_markers() -> Array:
	var out := []
	if battle == null or not battle.mission or battle.objective_done():
		return out
	if battle.kind == "hold" and not battle.pickets.is_empty():
		var mid: Vector2i = battle.pickets[battle.pickets.size() / 2]
		var at := cam.unproject_position(to_world(mid) + Vector3(-0.5, 2.2, 0))
		out.append([at, "✊ %s %d/%d" % [_obj("marker", "HOLD THE LINE"), battle.upload, battle.upload_turns], Color(1.0, 0.82, 0.3)])
	elif battle.kind == "escort" and battle.crowd_pos().x >= 0:
		var at := cam.unproject_position(to_world(battle.crowd_pos()) + Vector3(0, 2.6, 0))
		var why: String = battle.crowd_blocked()
		out.append([at, "⚑ %s %d/%d" % [_obj("marker", "THE MARCH"), battle.crowd_i, battle.crowd_route.size() - 1] + ("" if why == "" else " · STOPPED"), Color(1.0, 0.82, 0.3) if why == "" else C_RED])
	return out


## The march itself: its road as a dotted line, and the crowd as a knot of heads under a banner.
## Drawn in 2D over the board like the rings, so it reads on any phone and costs nothing.
func _draw_march() -> void:
	if battle.kind != "escort" or battle.crowd_route.is_empty():
		return
	var pts := PackedVector2Array()
	for wp in battle.crowd_route:
		pts.append(cam.unproject_position(to_world(wp) + Vector3(0, 0.05, 0)))
	for i in range(pts.size() - 1):
		overlay.draw_dashed_line(pts[i], pts[i + 1], Color(1.0, 0.82, 0.3, 0.55 if i >= battle.crowd_i else 0.2), 3.0, 10.0)
	var here: Vector2i = battle.crowd_pos()
	if here.x < 0:
		return
	var c := to_world(here)
	if painted == null or not painted.march_to(world_root, c, busy):
		_draw_heads(c)
	var why: String = battle.crowd_blocked()
	if why != "":
		var font := _map_font()
		var at := cam.unproject_position(c + Vector3(0, 0, 0.9))
		var w := font.get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		overlay.draw_rect(Rect2(at.x - w / 2 - 5, at.y - 16, w + 10, 22), Color(0.05, 0.06, 0.07, 0.8))
		overlay.draw_string(font, Vector2(at.x - w / 2, at.y), why, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, C_RED)


func _draw_heads(c: Vector3) -> void:
	var heads := [Vector3(-0.3, 0, -0.25), Vector3(0.05, 0, -0.3), Vector3(0.32, 0, -0.18), Vector3(-0.22, 0, 0.08),
		Vector3(0.12, 0, 0.05), Vector3(0.3, 0, 0.22), Vector3(-0.05, 0, 0.3), Vector3(-0.34, 0, 0.3)]
	for i in range(heads.size()):
		var foot := cam.unproject_position(c + heads[i])
		var head := cam.unproject_position(c + heads[i] + Vector3(0, 1.6, 0))
		var tone := Color(0.93, 0.33, 0.24) if i % 3 == 0 else (Color(0.86, 0.8, 0.7) if i % 3 == 1 else Color(0.55, 0.42, 0.34))
		overlay.draw_line(foot, head, Color(0.05, 0.05, 0.06), 9.0)
		overlay.draw_line(foot, head, tone, 6.0)
		overlay.draw_circle(head, 6.5, Color(0.05, 0.05, 0.06))
		overlay.draw_circle(head, 5.0, Color(0.9, 0.78, 0.66))


## Cover on the move range (8.5 pass, veteran: "no cover markers"): a bar on each tile edge that
## faces cover. Thin = half cover (barrels, barriers), thick = full (containers, the box).
func _cover_lines() -> Array:
	var out := []
	if selected == null or busy or battle.side != Battle.US or tool_mode != "":
		return out
	for p in tile_fill:
		if tile_fill[p] != C_MOVE and tile_fill[p] != C_SNEAK and p != selected.pos:
			continue
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var t: int = battle.tile(p + d) if Battle.in_bounds(p + d) else Battle.FLOOR
			if t != Battle.HALF and t != Battle.FULL and t != Battle.BOX:
				continue
			var c := to_world(p) + Vector3(0, _ground(p) + 0.03, 0) + Vector3(d.x, 0, d.y) * 0.40
			var side := Vector3(d.y, 0, -d.x) * 0.28
			out.append([c - side, c + side, Color(0.97, 0.95, 0.88, 0.95), 0.13 if t != Battle.HALF else 0.06])
	return out


## A chalk cross on each tile where a patrol would notice someone sneaking: the torch only says where he looks.
func _spotted_lines() -> Array:
	var out := []
	for p in tile_fill:
		if tile_fill[p] == C_SPOTTED:
			var c := to_world(p) + Vector3(0, _ground(p) + 0.03, 0)
			for d in [Vector3(0.2, 0, 0.2), Vector3(0.2, 0, -0.2)]:
				out.append([c - d, c + d, Color(1.0, 0.36, 0.26, 0.95), 0.06])
	return out


## Smoke: soft grey puffs over each cloud's 3x3, drawn above the grid.
func _draw_smoke() -> void:
	if not battle.mission:
		return
	var t := Time.get_ticks_msec() / 1000.0
	for sm in battle.smokes:
		if sm[0] == smoke_coming:
			continue   # still in the air
		for p in Battle.area3(sm[0]):
			var c := to_world(p) + Vector3(0, _ground(p) + 0.5, 0)
			for k in range(3):
				var o := Vector3(sin(t * 0.7 + k * 2.1 + p.x) * 0.25, 0.2 * k, cos(t * 0.5 + k * 1.7 + p.y) * 0.25)
				var a := cam.unproject_position(c + o)
				var b := cam.unproject_position(c + o + Vector3(0.55, 0, 0))
				overlay.draw_circle(a, a.distance_to(b), Color(C_SMOKE, 0.16))


## The rings under feet are chalk too (scripts/tactics/ground_marks.gd). Redrawn only when what they say changes.
func _update_rings() -> void:
	if battle == null:
		return
	for u in battle.units:
		if not unit_nodes.has(u):
			continue
		if not ring_nodes.has(u):
			ring_nodes[u] = [GroundMarks.node(world_root, 0.5), ""]
			if painted != null:
				ring_nodes[u][0].layers = 0
		var n: MeshInstance3D = ring_nodes[u][0]
		n.visible = moves.up(u) and unit_nodes[u].visible
		if not n.visible:
			continue
		var col: Color = C_RING_US if moves.ours(u) else (C_RING_WAVER if u.wavering else C_RING_REGIME)
		if u == selected:
			col = Color(1.0, 0.93, 0.78)
		var segments := 14 if painted != null and painted.low else 28
		var key := "%s %s %s %d" % [col, u.facing != Vector2i.ZERO, u == selected, segments]
		if ring_nodes[u][1] != key:
			ring_nodes[u][1] = key
			n.mesh = GroundMarks.ring(Color(col, 0.95), u.facing != Vector2i.ZERO, u == selected, segments)
		n.position = unit_nodes[u].global_position + Vector3(0, 0.034, 0)
		if u.facing != Vector2i.ZERO:
			n.rotation.y = atan2(-u.facing.x, -u.facing.y)


## Every guard carries a torch (painted yards): light on the ground where he looks, about as far as a patrol catches someone
## sneaking. It is his facing, not the rule: he also notices whoever is right beside him, behind his back too. The red
## crosses while you sneak (_spotted_lines) are the rule. Out cold, running or on a fake call: no light.
func _update_beams() -> void:
	if battle == null or painted == null:
		return
	for u in battle.units:
		if u.side != Battle.REGIME or not unit_nodes.has(u):
			continue
		var body: Node3D = unit_nodes[u]
		if not beam_nodes.has(u):
			var fresh := MeshInstance3D.new()
			fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fresh.layers = 0  # drawn by beam_batch
			world_root.add_child(fresh)
			beam_nodes[u] = [fresh, Vector3.INF, 0.0, ""]
		var e: Array = beam_nodes[u]
		var n: MeshInstance3D = e[0]
		n.visible = moves.up(u) and body.visible and not moves.stunned(u) and u.busy <= 0 and u.nerve > 0 and battle.stunned <= 0
		if not n.visible:
			continue
		var at := body.global_position
		var yaw := body.rotation.y
		if at.distance_squared_to(e[1]) < 0.0016 and absf(angle_difference(yaw, e[2])) < 0.03 and e[3] == u.state:
			continue
		beam_nodes[u] = [n, at, yaw, u.state]
		n.position = at + Vector3(0, 0.028, 0)
		n.rotation.y = yaw
		var from := to_tile(at)
		var calm: bool = u.state == Battle.PATROL
		n.mesh = PaintedYard.beam(at, yaw, (Battle.HIDDEN_SIGHT if calm else Battle.SEARCH_SIGHT) + 0.6, deg_to_rad(80 if calm else 38),
			func(w: Vector3) -> bool: return _lit(from, to_tile(w)))


func _lit(from: Vector2i, to: Vector2i) -> bool:
	return to == from or (Battle.in_bounds(to) and not battle._blocks(to) and battle.line_of_sight(from, to))


## A tool being aimed: a white outer ring on every guard it would affect.
func _draw_rings() -> void:
	if tool_mode == "":
		return
	for u in _tool_affected():
		if not unit_nodes.has(u) or not u.alive():
			continue
		var outer := PackedVector2Array()
		for i in range(25):
			var a := TAU * i / 24.0
			outer.append(cam.unproject_position(_feet(u) + Vector3(cos(a), 0, sin(a)) * 0.58))
		overlay.draw_polyline(outer, C_TOOL, 2.5, true)


## With a guard tapped: his best hit chance on each of ours standing in his reach.
func _draw_threat_odds() -> void:
	if threat.is_empty():
		return
	var font := _map_font()
	for u in battle.alive_units(Battle.US):
		if threat.shoot.has(u.pos):
			# Beside the ring, not under it, so the bottom row never pushes it under the HUD.
			var at := cam.unproject_position(_feet(u)) + Vector2(24, 7)
			var t := "%d%%" % threat.shoot[u.pos]
			top_overlay.draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, 6, Color.BLACK)
			top_overlay.draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, Color(1.0, 0.5, 0.42))


## Name/HP tags at a fixed screen size. Bunched units used to stack their tags
## into one unreadable blob: now nearer units keep their spot and the rest get
## pushed up, with a thin leader line back to the unit.
var drawn_tags: Array[Rect2] = []   # last frame's tag boxes (tests read them)


func _draw_tags() -> void:
	drawn_tags.clear()
	var font := _map_font()
	var entries := []
	for u in unit_tags:
		if not unit_nodes.has(u) or not unit_nodes[u].visible:
			continue
		var head_up := Vector3(0, 1.95, 0)
		if rigs.has(u):  # cutouts stand up the camera's axis; a downed one lies low
			head_up = cam.global_transform.basis.y * (0.7 if not u.alive() else 2.0)
		var anchor := cam.unproject_position(unit_nodes[u].global_position + head_up)
		# A guard out of the picture who hasn't seen anyone gets no tag: six of them used to pile up along the top edge.
		if u.side != Battle.US and u.state == Battle.PATROL and u != aimed and not get_viewport().get_visible_rect().grow(-10).has_point(anchor):
			continue
		entries.append([u, anchor])
	# The selected unit gets first pick, then nearer units (lower on screen).
	entries.sort_custom(func(a, b):
		if (a[0] == selected) != (b[0] == selected):
			return a[0] == selected
		return a[1].y > b[1].y)
	# The goal markers sit where they sit; tags slide clear of them like they do of each other
	# (Blitzo, build 76: "EXIT (after the upload)" was covered by Mara's tag).
	var markers := goal_marker_rects()
	var placed: Array[Rect2] = markers.duplicate()
	if coach != null and is_instance_valid(coach) and coach.visible:
		placed.append(coach.get_global_rect())   # the pill draws over tags; keep them out from under it
	if log_label.text != "":
		placed.append(_news_rect())
	for hud in [goal_btn, top_label, meter_label, noise, pause_btn, tip_label]:   # nor under what is written along the top
		if hud != null and is_instance_valid(hud) and hud.is_visible_in_tree() and hud.modulate.a > 0.3 and not (hud is Label and hud.text == ""):
			placed.append(hud.get_global_rect())
	var labels := []
	var h := TAG_SIZE + 4.0
	for e in entries:
		var u = e[0]
		var anchor: Vector2 = e[1]
		var text: String = unit_tags[u][0]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x + 8.0
		var r := Rect2(anchor.x - w / 2, maxf(anchor.y - h, TOP_H + 2.0), w, h)
		if _hits(r, placed):
			# Bunched: collapse to initial + hearts, then slide up (or down near the top bar).
			text = unit_tags[u][2]
			w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x + 8.0
			r = Rect2(anchor.x - w / 2, maxf(anchor.y - h, TOP_H + 2.0), w, h)
			if _hits(r, placed):
				r = _place_tag(r, placed, -1)
				if r.position.y < TOP_H + 2.0:
					r = _place_tag(Rect2(anchor.x - w / 2, maxf(anchor.y - h, TOP_H + 2.0), w, h), placed, 1)
		var vw := get_viewport().get_visible_rect().size.x
		var vh := get_viewport().get_visible_rect().size.y
		r = _clamp_tag(r, vw, vh)
		# The clamps can push a tag back onto a neighbour or a marker: slide again, away from the nearer bar.
		for k in range(3):
			if not _hits(r, placed):
				break
			r = _clamp_tag(_place_tag(r, placed, 1 if r.position.y < (TOP_H + vh - BOTTOM_H) / 2.0 else -1), vw, vh)
		placed.append(r.grow_individual(8, 0, 8, 0))   # room beside it: "MARKSMAN ? ?" was two guards (Vig, PR #62)
		drawn_tags.append(r)
		var ring: Color = C_RING_US if u.side == Battle.US else (C_RING_WAVER if u.wavering else C_RING_REGIME)
		var feet := cam.unproject_position(_feet(u))
		if r.end.y < anchor.y - 26.0 or r.position.y > feet.y or absf(r.get_center().x - anchor.x) > r.size.x / 2 + 30.0:   # moved well off them
			var edge := r.end.y if r.end.y < anchor.y else r.position.y
			top_overlay.draw_line(Vector2(clampf(feet.x, r.position.x + 4, r.end.x - 4), edge), feet, Color(ring, 0.85), 2.0, true)
		var base := Vector2(r.position.x + 4, r.end.y - 5)
		labels.append([base, text, unit_tags[u][1]])
	# Draw leader lines first and keep the two font atlases together.
	for label in labels:
		top_overlay.draw_string_outline(font, label[0], label[1], HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, 6, Color(Poster.BLACK, 0.95))
	for label in labels:
		top_overlay.draw_string(font, label[0], label[1], HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, label[2])


## How much of the right side is taken: the card for a tapped guard, or just the margin.
func _right() -> float:
	return side_px + 4.0 + (AIM_W if column.get_child_count() > 0 else 0)


## Never clipped by the screen edge or the button column, nor hidden under the top or bottom bar.
func _clamp_tag(r: Rect2, vw: float, vh: float) -> Rect2:
	r.position.x = clampf(r.position.x, glass, vw - _right() - r.size.x - 6.0)
	r.position.y = clampf(r.position.y, TOP_H + 2.0, vh - BOTTOM_H - r.size.y - 4.0)
	return r


static func _hits(r: Rect2, placed: Array[Rect2]) -> bool:
	for q in placed:
		if r.intersects(q):
			return true
	return false


## Collapsed tag for bunched units: just the name, or a guard's ? or !, plus hearts once someone is hurt.
func _short_tag(u) -> String:
	if u.side != Battle.US:
		return ("W " if u.wavering else "") + (_hearts(u.hp) if u.hp < Battle.MAX_HP or u == aimed else ("?" if u.state == Battle.PATROL else "!"))
	var t: String = _short_name(u)
	return t + (" ◎" if u.overwatch else "")


## White Flag nerve: filled diamonds left of NERVE ("◆◆◇" = one drained). Breaks at none.
static func _nerve_pips(u) -> String:
	return "◆".repeat(maxi(u.nerve, 0)) + "◇".repeat(maxi(Battle.NERVE - maxi(u.nerve, 0), 0))


## Hearts left and lost ("♥♡" = one hit from going down), so a wounded unit reads as wounded.
static func _hearts(hp: int) -> String:
	return "♥".repeat(maxi(hp, 0)) + "♡".repeat(maxi(Battle.MAX_HP - maxi(hp, 0), 0))


static func _pips(n: int, ch: String) -> String:
	return ch.repeat(maxi(n, 0))


func _face(u) -> void:
	if moves.busy(u):
		return   # he is turned to what he is doing
	if u == selected and aimed != null and u.facing == Vector2i.ZERO:
		moves.turn_to(u, to_world(aimed.pos))
		return
	if u.facing != Vector2i.ZERO:   # he looks where the rules say he looks: his body, his ring and his torch agree
		unit_nodes[u].rotation.y = atan2(-u.facing.x, -u.facing.y)
		return
	var foes: Array = battle.enemies_of(u)
	if foes.is_empty():
		return
	var best = foes[0]
	for f in foes:
		if (f.pos - u.pos).length_squared() < (best.pos - u.pos).length_squared():
			best = f
	var d := to_world(best.pos) - to_world(u.pos)
	unit_nodes[u].rotation.y = atan2(d.x, d.z) + PI


# ---------- the end ----------

var resumed_over := false


func _result_button(t: String, cb: Callable) -> Button:
	var b := _hud_button(t.to_upper(), cb)
	FightHud.skin(b, Poster.RED, Poster.CREAM, Poster.BLACK, 4)
	return b


func _show_result() -> void:
	_drop_tip()
	for c in result_buttons.get_children():
		c.queue_free()
	if not battle.mission:
		var w: String = battle.winner()
		PlayStats.log_event("fight_end", {"kind": "skirmish", "won": w == Battle.US, "turns": battle.turn})
		result_title.text = "THE YARD IS OURS" if w == Battle.US else "THE SQUAD IS DOWN"
		result_buttons.add_child(_result_button("Fight again", func(): _new_battle(seed_value + 1)))
		result_buttons.add_child(_result_button("Back to the run", func(): get_tree().change_scene_to_file("res://scenes/game.tscn")))
		result_panel.visible = true
		return
	var r: Dictionary = battle.mission_result()
	if not resumed_over:
		PlayStats.log_event("fight_end", {"kind": "run" if mission_meta.has("state") else "fight now", "aired": r.aired,
			"out": r.out.size(), "hurt": r.hurt.size(), "dead": r.dead.size(), "kills": r.kills, "turns": battle.turn,
			"noise": battle.noise, "alarm": battle.alarm, "surrendered": r.prisoners, "fled": r.fled})
	var lines: Array[String] = []
	if battle.mission_id in ["", "signal_box"]:
		lines.append("The footage aired." if r.aired else "The screens stayed on the regime's channel.")
	else:
		lines.append(_obj("done", "The job is done.").trim_suffix(".") + "." if r.success else "The job wasn't done. %s stays as it was." % mission_name())
	if not r.out.is_empty():
		lines.append("Got out: %s." % ", ".join(r.out))
	if not r.hurt.is_empty():
		lines.append("Carried out: %s." % ", ".join(r.hurt))
	if r.get("rescued", false):
		lines.append("This first time, somebody went back in for them. After this, whoever you leave behind dies.")
	if not r.dead.is_empty():
		lines.append("Didn't make it: %s." % ", ".join(r.dead))
	var counts := []
	if r.kills > 0:
		counts.append("%d killed" % r.kills)
	if r.subdued > 0:
		counts.append("%d subdued" % r.subdued)
	if r.defections > 0:
		counts.append("%d came over" % r.defections)
	if r.prisoners > 0:
		counts.append("%d surrendered" % r.prisoners)
	if r.fled > 0:
		counts.append("%d ran" % r.fled)
	if not counts.is_empty():
		lines.append(", ".join(counts) + ".")
	result_title.text = lines[0].trim_suffix(".").to_upper()
	result_label.text = "\n".join(lines.slice(1))
	result_buttons.add_child(_result_button("Back to the week" if mission_meta.has("state") else "Back to the title", func(): _return_to_run(r)))
	result_panel.visible = true


func _return_to_run(r: Dictionary) -> void:
	if mission_meta.has("state"):
		# The saved fight stays until the week's result is on disk (game.gd _after_resolve): killed now, you're back at this result.
		mission_meta["result"] = r
		Engine.set_meta("mission", mission_meta)
	else:
		Engine.remove_meta("mission")  # a test launch with no run behind it
	get_tree().change_scene_to_file("res://scenes/game.tscn")


# ---------- pause (QoL step 1, Nov 25) ----------
# Leaving the app or pressing back pauses the fight behind a menu. "Save and quit" drops back
# to the title; CONTINUE FIGHT resumes at the saved turn (QoL step 4, scripts/fight_save.gd).

var pause_layer: CanvasLayer


## For REPORT A BUG: the fight's state in one line.
func bug_state() -> String:
	if battle == null:
		return "fight not built"
	var out := "fight turn %d, side %s, mission %s, noise %d, alarm %s, upload %d" % [
		battle.turn, battle.side, str(battle.mission), battle.noise, str(battle.alarm), battle.upload]
	var us := []
	for u in battle.units:
		us.append("%s %s hp%d @%s%s" % [u.side, u.name, u.hp, str(u.pos), " dead" if u.dead else ""])
	return out + " | " + "; ".join(us)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_save_fight()  # now, not deferred: Android may kill the app right after
			_set_paused.call_deferred(true)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back.call_deferred()


## Back: closes the settings sheet first (the fight stays paused), else toggles pause.
func _back() -> void:
	if SettingsSheet.close_open(self):
		return
	_set_paused(pause_layer == null)


## Esc / P toggle the pause menu like Android's back button. It runs while the tree is paused (the fight itself
## doesn't), so the same key also closes the menu; it reads keys in _input so a focused button can't swallow P
## (Blitzo, build 75: P did nothing and a second Esc didn't close the menu).
class _PauseKeys extends Node:
	var fight: Node

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		var k := event as InputEventKey
		if k == null or not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE or k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_P or k.physical_keycode == KEY_P:
			get_viewport().set_input_as_handled()
			fight._back()


## Web (Dec 1): a hidden tab (app switch, lock screen, another tab) saves and pauses, like focus-out on Android.
## Godot's web build doesn't send focus-out for these, so listen to the page's visibilitychange.
func _watch_tab_visibility() -> void:
	if not OS.has_feature("web"):
		return
	_vis_cb = JavaScriptBridge.create_callback(_on_tab_visibility)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _vis_cb)


func _on_tab_visibility(_args: Array) -> void:
	if JavaScriptBridge.eval("document.hidden", true):
		_save_fight()
		_set_paused.call_deferred(true)


func _exit_tree() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED   # only the painted fights ask for smooth edges
	if _vis_cb != null:
		JavaScriptBridge.get_interface("document").removeEventListener("visibilitychange", _vis_cb)
		_vis_cb = null


## Mid-fight save (scripts/fight_save.gd). Only fights a run launched; never under autoplay.
func _save_fight() -> bool:
	if "--autoplay" in OS.get_cmdline_user_args() or battle == null:
		return true
	return FightSave.save(mission_meta, battle)


func _set_paused(on: bool) -> void:
	if "--autoplay" in OS.get_cmdline_user_args() or not is_inside_tree():
		return
	if on and (pause_layer != null or (result_panel and result_panel.visible)):
		return
	fingers.clear()   # their lifts won't reach us while it's paused
	if not on:
		if pause_layer:
			pause_layer.queue_free()
			pause_layer = null
		get_tree().paused = false
		return
	get_tree().paused = true
	if feel:
		feel.settle()
	var kept := _save_fight()
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 20
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var t := _hud_label("PAUSED", 40, C_FG)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	if not kept:
		var note := _hud_label("This turn isn't saved yet. Your phone may be full.", 22, C_FG)
		note.name = "not_kept"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(note)
	var resume := _hud_button("Resume", func(): _set_paused(false))
	resume.custom_minimum_size = Vector2(360, 72)
	box.add_child(resume)
	var settings := _hud_button("Settings", func(): SettingsSheet.open(self))
	settings.custom_minimum_size = Vector2(360, 72)
	box.add_child(settings)
	var run := mission_meta.has("state")
	var quit := _hud_button("Save and quit to title" if run else "Quit to title", _quit_fight)
	quit.name = "quit"
	quit.custom_minimum_size = Vector2(360, 72)
	box.add_child(quit)
	if run:
		# Duff's pick (Nov 26): keep the old way out too. Drops the saved fight; Continue then
		# replays the week from its plan (the run save is from before the week resolved).
		var replan := _hud_button("Quit and replan the week", _replan_week)
		replan.name = "replan"
		replan.custom_minimum_size = Vector2(360, 72)
		box.add_child(replan)
	resume.grab_focus.call_deferred()


func _quit_fight() -> void:
	if not _save_fight():   # Continue on the title picks the fight up at this turn, so it has to be on disk before you leave
		_quit_unsaved_offer()
		return
	_leave_fight()


## The save didn't go through: you stay in the fight and can try again, or leave for the last turn that was saved.
func _quit_unsaved_offer() -> void:
	var quit: Button = pause_layer.find_child("quit", true, false) if pause_layer != null else null
	if quit == null:
		_leave_fight()   # nothing is on screen to answer
		return
	quit.text = "That didn't save. Try again"
	if pause_layer.find_child("quit_anyway", true, false) == null:
		var anyway := _hud_button("Quit to the last saved turn", _leave_fight)
		anyway.name = "quit_anyway"
		anyway.custom_minimum_size = Vector2(360, 72)
		quit.add_sibling(anyway)


func _leave_fight() -> void:
	get_tree().paused = false
	Engine.remove_meta("mission")
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _replan_week() -> void:
	if not FightSave.clear():   # leaving now would bring this fight straight back
		(pause_layer.find_child("replan", true, false) as Button).text = "Couldn't drop the fight. Try again"
		return
	get_tree().paused = false
	Engine.remove_meta("mission")
	get_tree().change_scene_to_file("res://scenes/game.tscn")


# ---------- input ----------

## A step can't be taken back, so the map waits for the finger to lift and asks if it was a tap: one finger, put down and
## lifted in about the same place. A pinch, two fingers landing together, a swipe, a long rest and a touch the phone takes
## back are no order (Vig, Dec 24, 2026: a pinch walked You across the yard). A thumb that was already resting on the glass
## doesn't stop the other hand.
const TAP_SLOP := 30.0    # canvas pixels a thumb may wobble
const TAP_MOST := 1000    # ms; longer is a hand holding the phone
const TOGETHER := 250     # ms; two fingers down within this are one gesture
var fingers := {}         # on the glass, wherever they are: index -> {at, when, order, turn, tile, up}
const NO_TILE := Vector2i(-1, -1)      # out of bounds: a tap there does nothing
const NO_ORDER := Vector2i(-999, -999) # not a tap at all


## Every finger, before the buttons see it: a button keeps its touches to itself, and the other half of a pinch may land on one
## (Codex, Dec 25). It only watches; what the touch does is still up to the button or the map.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		if fingers.has(event.index) and fingers[event.index].at.distance_to(event.position) > TAP_SLOP:
			_no_orders()
	elif event is InputEventScreenTouch and not event.pressed:
		if fingers.has(event.index):
			fingers[event.index].up = true
	elif event is InputEventScreenTouch:
		var now := Time.get_ticks_msec()
		var alone := true
		for i in fingers.keys():
			if i == event.index or fingers[i].up:
				fingers.erase(i)   # gone, or its lift never reached us
				continue
			alone = alone and now - fingers[i].when > TOGETHER
			fingers[i].order = false   # it was here first, so it is resting or half of a pinch
		fingers[event.index] = {"at": event.position, "when": now, "order": alone, "turn": -1, "tile": NO_TILE, "up": false}


## Whatever fingers are down were put down for something else. Called whenever the table changes: a walk, a card opening or closing,
## another person or tool picked, anything spent.
func _no_orders() -> void:
	for f in fingers.values():
		f.order = false


func _taking_orders() -> bool:
	return not busy and battle != null and not battle.is_over() and battle.side == Battle.US


## The tile under a point on the screen; out of bounds when there's none.
func _tile_at(at: Vector2) -> Vector2i:
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	return NO_TILE if absf(d.y) < 0.001 else to_tile(o + d * ((0.3 - o.y) / d.y))


## The tile an order was given on, or NO_ORDER. It's the one that was under the finger when it landed: the camera may still be gliding.
func _ordered_tile(event: InputEvent) -> Vector2i:
	if event is InputEventMouseButton:
		# Godot also makes a click out of every touch: acting on both put a guard's reach away and then walked somebody.
		var real: bool = event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION
		return _tile_at(event.position) if real and _taking_orders() else NO_ORDER
	if not event is InputEventScreenTouch or not fingers.has(event.index):
		return NO_ORDER
	var f: Dictionary = fingers[event.index]
	if event.pressed:
		f.turn = battle.turn if _taking_orders() else -1
		f.tile = _tile_at(event.position)
		return NO_ORDER
	fingers.erase(event.index)
	if not f.order or not _taking_orders() or f.turn != battle.turn or event.canceled \
			or Time.get_ticks_msec() - f.when > TAP_MOST or f.at.distance_to(event.position) > TAP_SLOP:
		return NO_ORDER
	return f.tile


func _unhandled_input(event: InputEvent) -> void:
	var tile := _ordered_tile(event)
	if tile == NO_ORDER:
		return
	if (brief_panel != null and brief_panel.visible) or (regime_panel != null and regime_panel.visible):
		_close_card()   # a tap on the map closes the card; it doesn't also move someone
		return
	if _card_just_closed():
		return  # the rest of a double tap on Go lands here: don't move or deselect anyone (iPhone web, Nov 30)
	_coach_done_soft()
	tap_tile(tile)


func tap_tile(p: Vector2i) -> void:
	if not Battle.in_bounds(p):
		return
	if tool_mode == "smoke" or tool_mode == "flash":
		var ok: bool = battle.can_smoke(selected, p) if tool_mode == "smoke" else battle.can_flash(selected, p)
		if ok:
			tool_at = p
			_refresh()
		return
	if tool_mode != "":
		return
	var u = battle.unit_at(p)
	if u != null and u.side == Battle.US:
		_select(u)
		return
	if u != null and u.side == Battle.REGIME:
		aimed = u
		_refresh()
		return
	if aimed != null:
		aimed = null  # first tap away dismisses the threat view (Advance Wars style)
		_refresh()
		return
	if selected == null:
		return
	if sneaking and battle.sneak_reach(selected).has(p):
		_move_selected(p, true)
	elif not sneaking and battle.reachable(selected, selected.ap).has(p):
		_move_selected(p, false)


func _select(u) -> void:
	if busy or not u.alive():
		return
	if u != selected:
		sneaking = false
		tool_mode = ""
	selected = u
	_refresh()


func _move_selected(p: Vector2i, sneak: bool) -> void:
	var path: Array[Vector2i] = battle.path_to(selected, p)
	var ok: bool = battle.sneak(selected, p) if sneak else battle.move(selected, p)
	if not ok:
		return
	if battle.fox_found and not _tip_seen("fox") and "--autoplay" not in OS.get_cmdline_user_args():
		_show_tip("fox")
	_coach_done()
	sneak_walk = sneak
	sneaking = false
	busy = true
	_refresh()
	var n: Node3D = unit_nodes[selected]
	var tw := create_tween()
	for step in path:
		tw.tween_callback(Sfx.fx.bind("step", -9.0 if sneak else 0.0))  # sneaking is quieter
		tw.tween_property(n, "position", to_world(step) + Vector3(0, _ground(step), 0), STEP_SNEAK if sneak else STEP_RUN)
	await tw.finished
	busy = false
	_refresh()


func _on_sneak_toggle() -> void:
	if busy:
		return
	_coach_done()
	sneaking = not sneaking
	if sneaking:
		aimed = null   # his reach was drawn over the very ground SNEAK is there to show
	_refresh()


func _on_shoot() -> void:
	if busy:
		return
	_coach_done()
	if selected == null or aimed == null:
		return
	var target = aimed
	moves.hold()
	var hit: bool = battle.shoot(selected, target)
	busy = true   # one thing at a time: the next order waits until this shot has been fired (Codex, PR #64)
	_flash(selected, target, hit, true, _settled)


func _on_subdue() -> void:
	if busy:
		return
	var u = selected
	var target = aimed
	moves.hold()
	if battle.subdue(u, target):
		busy = true
		_strike(u, target, "punch", true, true, func():
			_pop(target, "SUBDUED", C_FG)
			_settled())
	else:
		moves.let_all_go()
		_refresh()


## Somebody hits somebody by hand: the arm goes out, and then it lands.
func _strike(from, to, clip: String, hit: bool, last: bool, lands: Callable) -> void:
	moves.turn_to(from, unit_nodes[to].global_position)
	moves.cue(from, clip)
	if hit:
		moves.owed[to] = moves.owed.get(to, 0) + 1
	moves.after(Moves.REACH_S, func():
		if hit:
			Sfx.fx("hurt", -6.0)
			feel.shake(0.2)
			moves.struck(to, last, from)
		if moves.waiting == 0 and not busy:
			moves.let_all_go()
		lands.call()
		_seen())


func _on_persuade() -> void:
	if busy:
		return
	var u = selected
	var target = aimed
	moves.hold()
	var ok: bool = battle.persuade(u, target)
	moves.turn_to(u, to_world(target.pos))
	moves.cue(u, "talk", 1.1)
	_then(Moves.WORK_S, func():
		_pop(target, "JOINS YOU" if ok else "REFUSES", C_GOOD if ok else C_MUTED)
		if ok:
			moves.let_go(target)
			_refresh_units()   # the helmet comes off
			moves.cue(target, "agree"))


func _on_overwatch() -> void:
	if busy:
		return
	battle.overwatch(selected)
	_refresh()


func _on_upload() -> void:
	if busy:
		return
	moves.hold()
	if battle.do_upload(selected):
		moves.turn_to(selected, to_world(battle.box))
		moves.cue(selected, "use")
		_then(Moves.WORK_S, Sfx.fx.bind("static"))
	else:
		moves.let_all_go()
		_refresh()


func _on_stabilize() -> void:
	if busy:
		return
	var who = battle.stabilize_target(selected)
	moves.hold()
	if battle.stabilize(selected):
		moves.turn_to(selected, to_world(who.pos))
		moves.cue(selected, "kneel_work", 1.6)
		_then(Moves.WORK_S, func(): pass)
	else:
		moves.let_all_go()
		_refresh()


func _on_revive() -> void:
	if busy:
		return
	var u = selected
	var up = battle.revive_target(u)
	moves.hold()
	if battle.revive(u) and up != null:
		moves.turn_to(u, to_world(up.pos))
		moves.cue(u, "kneel_work", 1.6)
		_then(Moves.WORK_S, func():
			_pop(up, "BACK UP", C_GOOD)
			moves.let_go(up)
			moves.cue(up, "get_up", 0.0, 1.3))
	else:
		moves.let_all_go()
		_refresh()


func _on_leave() -> void:
	if busy:
		return
	var left_behind: Array = battle.units.filter(func(o): return o.side == Battle.US and o.downed())
	var others: Array = battle.alive_units(Battle.US).filter(func(o): return o != selected)
	if not left_behind.is_empty() and others.is_empty() and not "--autoplay" in OS.get_cmdline_user_args():
		_confirm_leave(left_behind)
		return
	_do_leave()


## "You", "You and Kesh", "You, Mara and Kesh".
static func _and(names: Array) -> String:
	return str(names[0]) if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + str(names[-1])


## 8.5 pass: the last one standing leaving ends the fight and abandons whoever is down. Ask first.
func _confirm_leave(downed: Array) -> void:
	# The brief promises that nobody dies the first time, so this must not say they're lost.
	var fate := "down. This first time, somebody goes back in for them" if battle.rescue else "down and will be left behind"
	_show_card("LEAVE THEM?", ("%s %s " + fate + ". Leaving now ends the fight.") % [
		_and(downed.map(func(o): return o.name)), "is" if downed.size() == 1 and not downed[0].is_you else "are"],
		[["Stay", func(): _close_card()], ["Leave anyway", func(): _close_card(); _do_leave()]])


func _do_leave() -> void:
	if busy:
		return
	var u = selected
	moves.hold()
	if not battle.leave(u):
		moves.let_all_go()
		_refresh()
		return
	# Off down the street, not gone in a blink; nobody else moves until they are away (Codex, PR #64).
	var tw := create_tween()
	tw.tween_property(unit_nodes[u], "position:z", unit_nodes[u].position.z + 2.4, Moves.AWAY_S)
	_then(Moves.AWAY_S, func():
		var left: Array = battle.alive_units(Battle.US)
		selected = left[0] if not left.is_empty() else null)


## A shot the rules have already settled: the gun comes up, and then it is fired. `last_on_target`: nothing else hits them this turn.
func _flash(from, to, hit: bool, last_on_target := true, then := Callable()) -> void:
	_rig_play(from, "shoot", to)
	moves.aim(from, to)
	if hit:
		moves.owed[to] = moves.owed.get(to, 0) + 1
	moves.after(Moves.AIM_S, _shot_lands.bind(from, to, hit, last_on_target, then))


func _shot_lands(from, to, hit: bool, last_on_target: bool, then: Callable) -> void:
	Sfx.fx("guard_shot" if from.side == Battle.REGIME else "shot")
	var a: Vector3 = moves.muzzle(from)
	moves.shoot(from)
	moves.tracer(from, to, hit)
	# Feel: a hit lands (hit-stop, shake, buzz); losing one of ours lands hardest.
	feel.muzzle_smoke(world_root, a)
	if hit:
		moves.struck(to, last_on_target, from)
		get_tree().create_timer(0.18, false).timeout.connect(Sfx.fx.bind("hurt"))
		var down: bool = not to.alive() and last_on_target   # replayed turns: only the shot that downed them
		var ours: bool = to.side == Battle.US
		feel.hit_stop(Feel.STOP_DOWN if down else Feel.STOP_HIT)
		feel.shake((0.75 if down else 0.45) if ours else (0.5 if down else 0.3))
		feel.buzz((160 if down else 70) if ours else 30)
	else:
		feel.shake(0.12)
	if moves.waiting == 0 and not busy:
		moves.let_all_go()   # and whoever lost their nerve over it
	_pop(to, "HIT" if hit else "MISS", Color(1.0, 0.4, 0.3) if hit else C_MUTED)
	if then.is_valid():
		then.call()
	else:
		_seen()
	if painted != null:
		painted.flash(self, a)
		return
	var light := OmniLight3D.new()
	light.position = a
	light.light_color = Color(1.0, 0.75, 0.4)
	light.light_energy = 6.0
	light.omni_range = 5.0
	world_root.add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.25)
	tw.tween_callback(light.queue_free)


const POP_RISE := 0.6

func _pop(at, text: String, col: Color) -> void:
	var b := to_world(at.pos) + Vector3(0, _ground(at.pos) + 1.2, 0)
	var pop := Label3D.new()
	pop.text = text
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.font = Poster.FONT
	pop.font_size = 64
	pop.pixel_size = 0.007
	pop.outline_size = 12
	pop.modulate = col
	pop.position = b + Vector3(0, 1.1, 0)
	for i in 24:   # over somebody at the far wall it went under the top of the screen (Vig, PR #64)
		if cam.unproject_position(pop.position + Vector3(0, POP_RISE + 0.3, 0)).y > TOP_H * 0.5:
			break
		pop.position.y -= 0.15
	world_root.add_child(pop)
	var tw := create_tween()
	tw.tween_property(pop, "position:y", pop.position.y + POP_RISE, 0.9)
	tw.tween_callback(pop.queue_free)


func _on_end_turn() -> void:
	if busy:
		return
	Sfx.fx("type")
	busy = true
	aimed = null
	sneaking = false
	tool_mode = ""
	var before := {}
	for u in battle.units:
		before[u] = u.pos
	var log_start: int = battle.log.size()
	_coach_done()
	moves.hold()
	acting = true
	arrived = false
	battle.end_turn()
	var news: Array = battle.log.slice(log_start)
	moves.let_go_but(battle.units.filter(func(u): return news.any(func(l): return _touches(l, u))))
	_refresh()
	# 8.5 pass (first-timer: "the enemy turn takes your squad apart and you can't see how"): one guard at a time, and what he
	# did where he did it, in the order it happened. Nobody falls before he has got there and fired (animation review, Dec 30).
	# Patrols walk their round together.
	var rounds := create_tween().set_parallel(true)
	var legs := {}
	rounds.tween_interval(0.05)
	for u in battle.units:
		if u.side != Battle.REGIME or not before.has(u) or before[u] == u.pos or not unit_nodes.has(u):
			continue
		var way := _way(before[u], u.pos)
		if u.state == Battle.PATROL and not moves.shown.has(u):
			rounds.tween_subtween(_walk(u, way, PATROL_STEP))
		else:
			legs[u] = way
	await rounds.finished
	for i in news.size():
		await _replay(news[i], news.slice(i + 1), legs)
		_show_news(log_start + i + 1)
		if news[i] == "The alarm sounds":
			_ring_alarm(true)
		elif news[i].begins_with("Reinforcements pour in") or news[i].begins_with("More police come down"):
			arrived = true
			_refresh_units()
	for u in legs.keys():
		await _leg(u, legs)
	while moves.waiting > 0:
		await get_tree().process_frame
	await get_tree().create_timer(0.2, false).timeout
	moves.let_all_go()
	acting = false
	busy = false
	var lines: Array = battle.log.slice(log_start)
	if not lines.is_empty() and not battle.is_over() and not "--autoplay" in OS.get_cmdline_user_args():
		_show_regime_turn(lines)
	if selected == null or not selected.alive():
		var left: Array = battle.alive_units(Battle.US)
		selected = left[0] if not left.is_empty() else null
	_refresh()
	_save_fight()  # checkpoint at the start of each of your turns


## Does this line say something happened to them that has to be seen happening?
func _touches(line: String, u) -> bool:
	if not line.begins_with(u.name + " "):
		return _named(line, u) and (_shot_line(line) or _baton_line(line))
	return ["puts his hands up", "dives for cover", "escapes north", "breaks and runs", " out"].any(func(w): return w in line)


static func _named(line: String, u) -> bool:
	return line.begins_with(u.name + " ") or (" " + u.name + " ") in line


static func _baton_line(line: String) -> bool:
	return " clubs " in line or " swings at " in line


## His walk, once.
func _leg(u, legs: Dictionary) -> void:
	if u != null and legs.has(u):
		var way: Array[Vector2i] = legs[u]
		legs.erase(u)
		await _walk(u, way).finished


## One line of the regime's turn, acted out: whoever it is about gets there first.
func _replay(line: String, later: Array, legs: Dictionary) -> void:
	var who = null
	var whom = null
	for u in battle.units:
		if line.begins_with(u.name + " "):
			who = u
		elif _named(line, u):
			whom = u
	if who == null or not unit_nodes.has(who):
		return
	if _shot_line(line) and whom != null:
		await _leg(who, legs)
		await _leg(whom, legs)
		_flash(who, whom, " hits " in line or " hit " in line, not later.any(func(l): return (_shot_line(l) or _baton_line(l)) and not l.begins_with(whom.name + " ") and _named(l, whom)))
		await get_tree().create_timer(ENEMY_SHOT_GAP, false, false, true).timeout
		await _landed()
	elif _baton_line(line) and whom != null:
		await _leg(who, legs)
		var hit := " clubs " in line
		_strike(who, whom, "swing", hit, not later.any(func(l): return _baton_line(l) and not l.begins_with(whom.name + " ") and _named(l, whom)),
			func(): _pop(whom, "HIT" if hit else "MISS", Color(1.0, 0.4, 0.3) if hit else C_MUTED))
		await get_tree().create_timer(ENEMY_SHOT_GAP, false, false, true).timeout
		await _landed()
	elif "dives for cover" in line:
		moves.let_go(who)
		if legs.has(who):
			moves.cue(who, "dive", maxf(0.6, legs[who].size() * ENEMY_STEP + 0.2))
		await _leg(who, legs)
	elif "puts his hands up" in line or "escapes north" in line or "breaks and runs" in line:
		while moves.waiting > 0:
			await get_tree().process_frame
		await _leg(who, legs)
		moves.let_go(who)
		_seen()


## The pause between two of them runs on the wall clock and a shot on the game's, which a hit slows down: on a slow phone the
## news was a picture ahead of the hit (Vig, PR #64). So wait for the hit itself.
func _landed() -> void:
	while moves.waiting > 0:
		await get_tree().process_frame


## Someone walking tile by tile, boots and all.
func _walk(u, way: Array[Vector2i], step := ENEMY_STEP) -> Tween:
	var tw := create_tween()
	for p in way:
		tw.tween_callback(Sfx.fx.bind("step", -6.0))
		tw.tween_property(unit_nodes[u], "position", to_world(p) + Vector3(0, _ground(p), 0), step)
	return tw


## The way round the cover from `a` to `b`: the rules only say where a guard ended up. Other people don't block it.
func _way(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var from := {a: a}
	var q: Array[Vector2i] = [a]
	while not q.is_empty() and not from.has(b):
		var p: Vector2i = q.pop_front()
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n: Vector2i = p + d
			if Battle.in_bounds(n) and not from.has(n) and battle.tile(n) in [Battle.FLOOR, Battle.HIGH]:
				from[n] = p
				q.append(n)
	var out: Array[Vector2i] = []
	if not from.has(b):
		out.append(b)
		return out
	while b != a:
		out.push_front(b)
		b = from[b]
	return out


## A swing that misses is not a shot (Codex, PR #64).
static func _shot_line(line: String) -> bool:
	if _baton_line(line):
		return false
	for w in [" hits ", " hit ", " misses ", " miss "]:
		if w in line:
			return true
	return false


# ---------- renders ----------

func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(30)
	get_viewport().get_texture().get_image().save_png("res://docs/renders/%s.png" % name)
	print("saved ", name)


func _capture_tactical() -> void:
	await _shot("tactical_start")
	_select(battle.units[1])
	await _shot("tactical_move_range")
	await _move_selected(Vector2i(6, 9), false)
	var g = battle.units[5]  # the depot-yard patrol
	aimed = g
	_refresh()
	await _shot("tactical_aim")
	_on_end_turn()
	await _wait(50)
	await _shot("tactical_regime_turn")
	get_tree().quit()


## Scripted beats of one Signal Box run (seeded), saved as mission_*.png.
func _capture_mission() -> void:
	await _shot("mission_start")
	sneaking = true
	_refresh()
	await _shot("mission_sneak")
	await _move_selected(Vector2i(3, 9), true)
	# Fast-forward a scripted approach so the box and the Wavering guard are in frame.
	var you = battle.units[0]
	sneaking = false
	you.pos = Vector2i(6, 2)
	battle.units[1].pos = Vector2i(8, 2)
	for u in battle.alive_units(Battle.US):
		unit_nodes[u].position = to_world(u.pos) + Vector3(0, _ground(u.pos), 0)
	for g in battle.alive_units(Battle.REGIME):
		if g.wavering:
			g.pos = Vector2i(4, 2)
			unit_nodes[g].position = to_world(g.pos)
			aimed = g
	you.ap = 2
	selected = you
	_refresh()
	await _shot("mission_persuade")
	battle.do_upload(you)
	battle.noise = 7
	battle.alarm = true
	battle.reinforce_in = 1
	_refresh()
	await _shot("mission_upload")
	battle.upload = battle.upload_turns
	for u in battle.alive_units(Battle.US):
		u.escaped = true
	_refresh()
	await _shot("mission_result")
	get_tree().quit()


## Each diversion tool, previewed and then fired: tools_*.png (J1.5).
func _capture_tools() -> void:
	var you = battle.units[0]
	var mara = battle.units[1]
	var kesh = battle.units[2]
	var guards: Array = battle.alive_units(Battle.REGIME)
	# Lights out: Kesh at the junction box.
	_place(kesh, battle.junction + Vector2i(1, 0))
	_place(mara, Vector2i(4, 10))
	_place(you, Vector2i(6, 10))
	_select(kesh)
	_start_tool("lights")
	await _shot("tools_lights_preview")
	_confirm_tool()
	await _shot("tools_lights_dark")
	# Smoke: Mara clouds the gap in front of her.
	_select(mara)
	_start_tool("smoke")
	tap_tile(Vector2i(4, 7))
	await _shot("tools_smoke_preview")
	_confirm_tool()
	await _shot("tools_smoke")
	# Radio: You at the box. Seeded so the call works and "on a fake call" shows.
	_place(you, battle.box + Vector2i(-1, 0))
	you.ap = 2
	battle.legitimacy = 3
	battle.rng.seed = 3
	_select(you)
	_start_tool("radio")
	await _shot("tools_radio_preview")
	_confirm_tool()
	await _shot("tools_radio")
	# Flashbang: the Wavering guard has come over; two guards bunched near him.
	var w = null
	for g in guards:
		if g.wavering:
			w = g
	w.wavering = false
	w.side = Battle.US
	w.defected = true
	w.flash = 1
	w.ap = 2
	_place(w, Vector2i(9, 7))
	var others := guards.filter(func(g): return g != w and g.busy == 0)
	_place(others[0], Vector2i(10, 4))
	_place(others[1], Vector2i(11, 4))
	battle.noise = 6  # so the preview has to warn that this one trips the alarm
	_select(w)
	_start_tool("flash")
	tap_tile(Vector2i(10, 4))
	await _shot("tools_flash_preview")
	_confirm_tool()
	await _shot("tools_flash")
	get_tree().quit()


## White Flag step 1 (Nov 26): nerve pips, the "he breaks" preview, a surrender and a guard
## running. Saved as docs/renders/white_flag/*.png.
func _capture_white_flag() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/renders/white_flag"))
	var you = battle.units[0]
	var mara = battle.units[1]
	var guards: Array = battle.alive_units(Battle.REGIME)
	var g = guards[1]
	await _shot("white_flag/1_nerve_pips")
	# Shaken: his partner went down, then a flashbang. One more hit and he breaks.
	g.nerve = 1
	var spot: Vector2i = g.pos + Vector2i(0, 3)
	for dy in range(1, 4):
		battle.set_tile(g.pos + Vector2i(0, dy), Battle.FLOOR)
	_place(you, spot)
	_place(mara, spot + Vector2i(-2, 0))
	you.ap = 2
	_select(you)
	aimed = g
	_refresh()
	await _shot("white_flag/2_breaks_preview")
	# He breaks with You right there: hands up. Another guard, shaken and alone, runs.
	aimed = null
	battle._shake(g, 1)
	var h = guards[3]
	h.nerve = 1
	battle._shake(h, 1)
	_refresh()
	await _shot("white_flag/3_surrender")
	get_tree().quit()


func _place(u, p: Vector2i) -> void:
	u.pos = p
	unit_nodes[u].position = to_world(p) + Vector3(0, _ground(p), 0)


# ---------- autoplay (-- --autoplay [--loud] [--out DIR]) ----------
# Plays a whole Signal Box mission through the real scene with the balance
# sim's player policy, saving a frame after every unit's turn. Lets Claude
# "watch" a run: frames -> GIF with tools/make_gif.py, log -> log.txt.
# Fails loudly (exit 1) if the mission stalls past MAX_AUTO_TURNS.

## Loaded only when autoplay runs: tools/ is excluded from the Android export, and a const
## preload of it broke this whole scene on the phone (Nov 25 fresh-eyes review).
const MissionBot = preload("res://scripts/tactics/mission_bot.gd")
const MAX_AUTO_TURNS := 30


static func _arg_after(args: PackedStringArray, flag: String, fallback: String) -> String:
	var i := args.find(flag)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else fallback


func _autoplay(loud: bool, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var n := 0
	await _wait(20)
	n = await _auto_frame(out, n)
	while not battle.is_over() and battle.turn <= MAX_AUTO_TURNS:
		for u in battle.alive_units(Battle.US):
			if battle.is_over():
				break
			selected = u
			MissionBot.act(battle, u, loud)
			await _sync_nodes()
			n = await _auto_frame(out, n)
		if battle.is_over():
			break
		await _on_end_turn()
		n = await _auto_frame(out, n)
	_refresh()
	await _wait(20)
	n = await _auto_frame(out, n)
	var stalled: bool = not battle.is_over()
	var f := FileAccess.open(out.path_join("log.txt"), FileAccess.WRITE)
	f.store_line("policy: %s, turns: %d, frames: %d, stalled: %s" % ["loud" if loud else "quiet", battle.turn, n, stalled])
	f.store_line(str(battle.mission_result()) if battle.mission else "winner: " + battle.winner())
	for line in battle.log:
		f.store_line(line)
	f.close()
	print("autoplay: %d frames, %d turns, stalled=%s -> %s" % [n, battle.turn, stalled, out])
	get_tree().quit(1 if stalled else 0)


func _sync_nodes() -> void:
	var tw := create_tween().set_parallel(true)
	for u in battle.units:
		if unit_nodes.has(u):
			tw.tween_property(unit_nodes[u], "position", to_world(u.pos) + Vector3(0, _ground(u.pos), 0), 0.25)
	tw.tween_interval(0.25)
	await tw.finished
	_refresh()


func _auto_frame(out: String, n: int) -> int:
	await _wait(6)
	get_viewport().get_texture().get_image().save_png(out.path_join("f%03d.png" % n))
	return n + 1


# ---------- HD-2D sprite size test (Nov 11, art direction) ----------

const SIZE_TEST_DIR := "res://docs/renders/sprites/size_test"
const SIZE_TEST_HEIGHTS := [64, 96, 128]
const PERSON_HEIGHT := 1.8  # metres, same as the rigs

## Duff's Canva sprite at 64/96/128 px source height, standing on the map at
## the same world height. Two shots: drawn in the 3D world (under the street
## grade) and drawn in 2D above the grade. Saves sprite_size_*.png.
func _capture_sprite_sizes() -> void:
	var us: Array = battle.alive_units(Battle.US)
	var tiles: Array[Vector2i] = []
	for x in range(3, 13):
		var p := Vector2i(x, 10)
		if battle.tile(p) != Battle.HIGH and tiles.size() < 3 and (tiles.is_empty() or x - tiles[-1].x >= 2):
			tiles.append(p)
	var texs: Array[ImageTexture] = []
	for h in SIZE_TEST_HEIGHTS:
		var img := Image.load_from_file(ProjectSettings.globalize_path("%s/duff_%d.png" % [SIZE_TEST_DIR, h]))
		texs.append(ImageTexture.create_from_image(img))
	for i in range(us.size()):
		var u = us[i]
		unit_nodes[u].visible = false
		if i < 3:
			u.pos = tiles[i]
			u.name = "%d px" % SIZE_TEST_HEIGHTS[i]
		else:
			u.pos = Vector2i(1 + i, 13)
		unit_nodes[u].position = to_world(u.pos) + Vector3(0, _ground(u.pos), 0)
	selected = null
	_refresh()
	# 1) In the world, under the grade.
	var world_sprites: Array[Sprite3D] = []
	for i in range(3):
		var sp := Sprite3D.new()
		sp.texture = texs[i]
		sp.pixel_size = PERSON_HEIGHT / float(SIZE_TEST_HEIGHTS[i])
		# Full billboard: the tactical camera looks down steeply, so an upright
		# (Y-only) sprite gets squashed. HD-2D tilts sprites to face the camera.
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED

		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		# Centre the camera-facing quad half a body up the camera's own up axis,
		# so its bottom edge lands on the feet on screen.
		sp.position = to_world(tiles[i]) + cam.global_transform.basis.y * PERSON_HEIGHT * 0.5
		world_root.add_child(sp)
		world_sprites.append(sp)
	await _shot("sprite_size_world")
	# 2) Above the grade (full colour), drawn in 2D at the same screen size.
	for sp in world_sprites:
		sp.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	for i in range(3):
		var feet := cam.unproject_position(to_world(tiles[i]))
		var head := cam.unproject_position(to_world(tiles[i]) + Vector3(0, PERSON_HEIGHT, 0))
		var s := (feet.y - head.y) / float(SIZE_TEST_HEIGHTS[i])
		var sp := Sprite2D.new()
		sp.texture = texs[i]
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(s, s)
		sp.position = feet - Vector2(texs[i].get_width() * s * 0.5, SIZE_TEST_HEIGHTS[i] * s)
		layer.add_child(sp)
	await _shot("sprite_size_overlay")
	print("tiles ", tiles)
	get_tree().quit()


# ---------- HD-2D cutout characters ----------

## Off since Nov 25: the standards want real 3D on a humanoid skeleton, and the Meshy cast does that
## (moves.gd). The cutout code stays for now in case Duff wants the HD-2D look back.
const USE_CUTOUTS := false

## Units without calibrated sprite joints still use their 3D models.
func _rig_spec(u) -> Dictionary:
	if not USE_CUTOUTS:
		return {}
	if u.defected:
		return CutoutRig.DEFECTOR
	if u.side == Battle.REGIME:
		return CutoutRig.GUARD
	if u.is_you or u.name == "You":
		return CutoutRig.DUFF
	if u.name == "Mara":
		return CutoutRig.MARA
	return {}


func _authored_rear_spec(front_spec: Dictionary) -> Dictionary:
	if front_spec == CutoutRig.DUFF:
		return CutoutRig.DUFF_BACK
	if front_spec == CutoutRig.MARA:
		return CutoutRig.MARA_BACK
	return {}


## Keep every cutout on its unit: placed at the feet, sized to a 1.8 m body at
## the camera, facing the nearest foe, walking while its 3D node moves, hit
## when it loses hp, down when it falls, and clipped behind walls.
func _update_rigs() -> void:
	if battle == null or rig_root == null:
		return
	var cam_up := cam.global_transform.basis.y
	_hulls_frame = -1  # wall outlines are rebuilt once, on first use this frame
	for u in battle.units:
		var spec := _rig_spec(u)
		if not unit_nodes.has(u) or spec.is_empty():
			continue
		var n: Node3D = unit_nodes[u]
		var feet := n.global_position
		var seen: Array = rig_seen.get(u, [feet, u.hp])
		var movement: Vector3 = feet - seen[0]
		var moving := movement.length_squared() > 0.0005 * 0.0005
		var rear_spec := _authored_rear_spec(spec)
		if not rear_spec.is_empty() and rigs.has(u):
			var current: CutoutRig = rigs[u]
			var front_spec := spec
			spec = current.spec
			if moving and u.alive() and u.hp >= seen[1] and current.state in ["idle", "walk"]:
				var depth := movement.dot(cam.global_transform.basis.z)
				if absf(depth) > movement.length() * 0.15:
					spec = rear_spec if depth < 0.0 else front_spec
		if rigs.has(u) and rigs[u].spec.texture != spec.texture:
			rig_root.remove_child(rig_clips[u])
			rig_root.remove_child(ghost_clips[u])
			rig_clips[u].queue_free()
			ghost_clips[u].queue_free()
			rigs.erase(u)
		if not rigs.has(u):
			_attach_rig(u, n, spec)
		var rig: CutoutRig = rigs[u]
		var clip: Node2D = rig_clips[u]
		var ghost: CutoutRig = rig_ghosts[u]
		clip.visible = n.visible
		ghost_clips[u].visible = n.visible
		ghost.visible = n.visible  # downed bodies behind cover still show as a silhouette
		if not n.visible:
			continue
		var a := cam.unproject_position(feet)
		var b := cam.unproject_position(feet + cam_up * 1.8)
		var k := a.distance_to(b) / rig.height_px()
		rig.position = a
		rig.scale = Vector2(-k if rig.scale.x < 0 else k, k)
		if not u.alive():
			rig.play("down")
		elif u.hp < seen[1]:
			rig.play("hit")
		elif moving and rig.state != "shoot":
			rig.play("walk")
			var dx := a.x - cam.unproject_position(seen[0]).x
			if absf(dx) > 0.5:
				rig.face(dx > 0.0)
		elif rig.state == "walk":
			rig.play("idle")
		if not moving and rig.state == "idle":
			_rig_face_foe(u, rig)
		rig_seen[u] = [feet, u.hp]
		ghost.position = rig.position
		ghost.scale = rig.scale
		ghost_clips[u].set_meta("unit", u)
		ghost_clips[u].queue_redraw()
		clip.set_meta("unit", u)
		clip.queue_redraw()
	var ordered := rigs.keys()
	ordered.sort_custom(func(a, b):
		return cam.to_local(unit_nodes[a].global_position).z < cam.to_local(unit_nodes[b].global_position).z)
	for index in ordered.size():
		var u = ordered[index]
		rig_root.move_child(ghost_clips[u], index * 2)
		rig_root.move_child(rig_clips[u], index * 2 + 1)


func _attach_rig(u, n: Node3D, spec: Dictionary) -> void:
	# The 3D node stays (tweens, tags and rings follow it); only its meshes hide.
	for vi: VisualInstance3D in n.find_children("*", "VisualInstance3D", true, false):
		vi.visible = false
	var rig := CutoutRig.create(spec)
	var ghost := CutoutRig.silhouette(rig, Color(C_RING_US if u.side == Battle.US else C_RING_REGIME, 0.5))
	var gclip := Node2D.new()
	gclip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	gclip.draw.connect(_draw_ghost_clip.bind(gclip))
	rig_root.add_child(gclip)
	gclip.add_child(ghost)
	rig_ghosts[u] = ghost
	ghost_clips[u] = gclip
	var clip := Node2D.new()
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip.draw.connect(_draw_rig_clip.bind(clip))
	rig_root.add_child(clip)
	clip.add_child(rig)
	rigs[u] = rig
	rig_clips[u] = clip


func _rig_face_foe(u, rig: CutoutRig) -> void:
	var foes: Array = battle.enemies_of(u)
	if foes.is_empty():
		return
	var best = foes[0]
	for f in foes:
		if (f.pos - u.pos).length_squared() < (best.pos - u.pos).length_squared():
			best = f
	_rig_face_point(u, rig, to_world(best.pos))


func _rig_face_point(u, rig: CutoutRig, p: Vector3) -> void:
	var dx := cam.unproject_position(p).x - cam.unproject_position(unit_nodes[u].global_position).x
	if absf(dx) > 2.0:
		rig.face(dx > 0.0)


func _rig_play(u, anim: String, target = null) -> void:
	if not rigs.has(u):
		return
	if target != null:
		_rig_face_point(u, rigs[u], to_world(target.pos))
	rigs[u].play(anim)


## The clip mask: the rig's screen box minus every wall, container or barrier
## standing between it and the camera. clip_children shows the rig only where
## this draws, so a body behind a container is cut off at the container's edge.
func _draw_rig_clip(clip: Node2D) -> void:
	if not clip.has_meta("unit"):
		return
	var u = clip.get_meta("unit")
	var rig: CutoutRig = rigs.get(u)
	if rig == null:
		return
	var hw := rig.height_px() * absf(rig.scale.y) * 0.9
	var box := PackedVector2Array([rig.position + Vector2(-hw, -hw * 1.2), rig.position + Vector2(hw, -hw * 1.2),
		rig.position + Vector2(hw, hw * 0.35), rig.position + Vector2(-hw, hw * 0.35)])
	clip.draw_rect(Rect2(-10, -10, 1, 1), Color.WHITE)
	var visible_parts: Array = [box]
	var uz: float = unit_nodes[u].global_position.z
	var box_rect := Rect2(box[0], box[2] - box[0])
	for hull in _occluder_hulls(uz, box_rect):
		var next: Array = []
		for part in visible_parts:
			next.append_array(_clip_no_holes(part, hull))
		visible_parts = next
	for part in visible_parts:
		if part.size() >= 3:
			clip.draw_colored_polygon(part, Color.WHITE)


## The silhouette shows only on the walls in front of the unit.
func _draw_ghost_clip(gclip: Node2D) -> void:
	if not gclip.has_meta("unit"):
		return
	var u = gclip.get_meta("unit")
	# A parent that draws nothing doesn't clip at all, so always draw a speck off-screen.
	gclip.draw_rect(Rect2(-10, -10, 1, 1), Color.WHITE)
	var rig: CutoutRig = rigs.get(u)
	if rig == null:
		return
	var hw := rig.height_px() * absf(rig.scale.y) * 0.9
	var near := Rect2(rig.position - Vector2(hw, hw * 1.2), Vector2(hw * 2.0, hw * 1.55))
	for hull in _occluder_hulls(unit_nodes[u].global_position.z, near):
		if hull.size() >= 3:
			gclip.draw_colored_polygon(hull, Color.WHITE)


## Screen outlines of the blocking geometry nearer the camera than depth z that
## overlap `near` (a screen rect). All outlines are built once per frame and
## shared by every rig and silhouette, then filtered here.
var _hulls: Array = []   # [world z of the tile's near face, hull, screen rect]
var _hulls_frame := -1

func _occluder_hulls(z: float, near := Rect2()) -> Array:
	var frame := Engine.get_process_frames()
	if _hulls_frame != frame:
		_hulls_frame = frame
		_hulls.clear()
		for y in range(Battle.H):
			for x in range(Battle.W):
				var p := Vector2i(x, y)
				var top := 0.0
				match battle.tile(p):
					Battle.FULL: top = 2.5
					Battle.BOX: top = 2.2
					Battle.HALF: top = 0.95
					_: continue
				var w := to_world(p)
				var pts := PackedVector2Array()
				for cx in [-0.5, 0.5]:
					for cz in [-0.5, 0.5]:
						for cy in [0.0, top]:
							pts.append(cam.unproject_position(w + Vector3(cx, cy, cz)))
				var hull := Geometry2D.convex_hull(pts)
				var r := Rect2(hull[0], Vector2.ZERO)
				for v in hull:
					r = r.expand(v)
				_hulls.append([w.z + 0.45, hull, r])
	var out := []
	for h in _hulls:
		if h[0] > z and (near.size == Vector2.ZERO or near.intersects(h[2])):
			out.append(h[1])
	return out


## a minus b, with no holes: if b sits inside a, split a down b's middle first.
static func _clip_no_holes(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	var res := Geometry2D.clip_polygons(a, b)
	var has_hole := false
	for r in res:
		if Geometry2D.is_polygon_clockwise(r) != Geometry2D.is_polygon_clockwise(a):
			has_hole = true
	if not has_hole:
		return res
	var cx := 0.0
	for v in b:
		cx += v.x
	cx /= b.size()
	var out := []
	for half in [PackedVector2Array([Vector2(-1e5, -1e5), Vector2(cx, -1e5), Vector2(cx, 1e5), Vector2(-1e5, 1e5)]),
			PackedVector2Array([Vector2(cx, -1e5), Vector2(1e5, -1e5), Vector2(1e5, 1e5), Vector2(cx, 1e5)])]:
		for piece in Geometry2D.intersect_polygons(a, half):
			out.append_array(Geometry2D.clip_polygons(piece, b))
	return out


## Cutout check (-- --capture-rig [--out DIR]): the Signal Box start, You tucked
## behind a container (occlusion), and frozen poses for a sheet. Map shots go
## to docs/renders/rig_*.png, pose frames + You's screen spot to DIR.
func _capture_rig(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var you = battle.units[0]
	await _shot("rig_start")
	# Frozen poses where You starts (in the open, in frame).
	var rig: CutoutRig = rigs[you]
	rig.set_process(false)
	var poses := [["idle", 0.0, 0.0], ["walk", 0.0, 0.13], ["walk", 0.0, 0.26], ["walk", 0.0, 0.39],
		["shoot", 0.24, 0.0], ["hit", 0.17, 0.0], ["down", 0.6, 0.0]]
	var i := 0
	var at := Vector2.ZERO
	for ps in poses:
		rig.state = ps[0]
		rig.state_t = ps[1]
		rig.t = ps[2]
		rig._hit_flash = 0.0
		rig._pose(ps[0], ps[1])
		rig.body_root.modulate = Color(0.7, 0.62, 0.62) if ps[0] == "down" else Color.WHITE
		await _wait(6)
		at = rig.position
		get_viewport().get_texture().get_image().save_png("%s/pose_%d_%s.png" % [out_dir, i, ps[0]])
		i += 1
	var f := FileAccess.open(out_dir + "/you.txt", FileAccess.WRITE)
	f.store_string("%d %d %f" % [int(at.x), int(at.y), absf(rig.scale.y)])
	f.close()
	rig.state = "idle"
	rig.set_process(true)
	# Occlusion: behind a container, where the hidden part shows as a silhouette.
	for kind in [[Battle.FULL, "rig_behind_container"]]:
		var spot := Vector2i(-1, -1)
		for y in range(Battle.H - 1, 0, -1):
			for x in range(Battle.W):
				var q := Vector2i(x, y)
				var behind := q + Vector2i(0, -1)
				if spot.x < 0 and battle.tile(q) == kind[0] and battle.tile(behind) == Battle.FLOOR and battle.unit_at(behind) == null:
					spot = behind
		you.pos = spot
		unit_nodes[you].position = to_world(you.pos) + Vector3(0, _ground(you.pos), 0)
		_refresh()
		await _shot(kind[1])
	print("rig poses saved")
	get_tree().quit()


# ---------- first-minute coach (standards/08: teach by doing, 4 words, once) ----------

const STEP_RUN := 0.21        # seconds a tile: about 4.8 m a second, what the run clip covers (0.12 skated)
const STEP_SNEAK := 0.34
const ENEMY_STEP := 0.30      # seconds a tile for a guard on the regime turn
const PATROL_STEP := 0.42     # and on his round: he walks it (at 0.30 the walk clip had to hurry)
const ENEMY_SHOT_GAP := 0.5   # seconds from one of their shots to the next: aim, fire, land
const COACH_FILE := "user://coach.cfg"
var coach: Label
var sneak_walk := false   # the move now playing was a sneak (sneaking resets as it starts)

func _build_coach(ui: CanvasLayer) -> void:
	var cfg := ConfigFile.new()
	cfg.load(COACH_FILE)
	if cfg.get_value("seen", "move", false) or "--autoplay" in OS.get_cmdline_user_args():
		return
	coach = _hud_label("TAP INSIDE THE LINE TO MOVE", 26, Poster.CREAM)
	coach.add_theme_font_override("font", Poster.FONT)
	coach.autowrap_mode = TextServer.AUTOWRAP_OFF
	coach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coach.set_anchors_preset(Control.PRESET_CENTER_TOP)
	coach.grow_horizontal = Control.GROW_DIRECTION_BOTH
	coach.position.y = TOP_H + 6
	# A solid pill, not see-through text (Blitzo, build 75: it read as semi-transparent over the board).
	var pill := FightHud.box(Color(Poster.BLACK, 0.94), Poster.CREAM, 2, 0.08, 6)
	pill.content_margin_left = 22
	pill.content_margin_right = 22
	coach.add_theme_stylebox_override("normal", pill)
	ui.add_child(coach)
	var tw := coach.create_tween().set_loops()
	tw.tween_property(coach, "modulate:a", 0.85, 0.7)
	tw.tween_property(coach, "modulate:a", 1.0, 0.7)


## The coach pill sits low in the middle, over ground nobody stands on yet (at the top it covered a guard). If somebody or
## a goal marker is there, it takes the nearest free spot; while a guard is tapped it is not what matters, and it's gone.
var _coach_looked := 0
var _coach_view := Vector2.ZERO


func _keep_coach_clear() -> void:
	if coach == null or not is_instance_valid(coach) or battle == null:
		return
	coach.visible = aimed == null
	var view := get_viewport().get_visible_rect().size
	if not coach.visible or (Time.get_ticks_msec() - _coach_looked < 150 and view == _coach_view):
		return
	_coach_looked = Time.get_ticks_msec()
	if view == _coach_view and _tip_hides(Rect2(coach.position, coach.size), coach) == 0:
		return
	_coach_view = view
	var home := Vector2((view.x - coach.size.x) / 2.0, view.y - BOTTOM_H - coach.size.y - 8.0)
	coach.position = _clear_spot(coach.size, home, coach)[0]


## Where a box of this size hides the least, and nearest to `home` among those: [where, how much it hides].
func _clear_spot(box: Vector2, home: Vector2, me: Control) -> Array:
	var view := get_viewport().get_visible_rect().size
	var best := home
	var least := _tip_hides(Rect2(home, box), me) as float
	var y := TOP_H + 8.0
	while y < view.y - box.y - 16.0:
		for x in range(20, int(view.x - box.x - 20.0), 40):
			var at := Vector2(x, y)
			var cost := _tip_hides(Rect2(at, box), me) + at.distance_to(home) / 5000.0
			if cost < least:
				least = cost
				best = at
		y += 24.0
	return [best, least]


## The first move teaches it: the hint goes, for good.
func _coach_done() -> void:
	if coach == null:
		return
	coach.queue_free()
	coach = null
	var cfg := ConfigFile.new()
	cfg.load(COACH_FILE)
	cfg.set_value("seen", "move", true)
	cfg.save(COACH_FILE)


## Any tap on the map after the first turn retires the hint too (first-timer: it never went away).
func _coach_done_soft() -> void:
	if coach != null and battle != null and battle.turn > 1:
		_coach_done()


# ---------- cards: mission brief, regime turn, leave check (8.5 pass, Nov 26) ----------

## While a card is up, nothing behind it answers. Vig (Dec 22) tapped beside the first brief: OVERWATCH and LEAVE
## answered through it, and two of the squad had walked out before GO. The shade stops fingers, and where the card
## was it stays a moment longer, for the second half of a double tap on Go. _hold_hud stops the rest (Codex, Dec 22): a finger that was
## already on a button when the card came up, and a keyboard or a controller.
var card_shade: ColorRect


func _hold_hud(hold: bool) -> void:
	for c in hud_layer.get_children():
		if not c is Control or c == card_shade or c == brief_panel:
			continue
		if hold:
			c.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)   # how Godot itself makes a button forget a press
		c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if hold else Control.FOCUS_BEHAVIOR_INHERITED
	var on := get_viewport().gui_get_focus_owner()
	if hold and on != null and hud_layer.is_ancestor_of(on):
		on.release_focus()


func _card_just_closed() -> bool:
	return Time.get_ticks_msec() - card_closed_ms < CARD_TAP_GUARD_MS or Engine.get_process_frames() - card_closed_frame <= CARD_TAP_GUARD_FRAMES


## The card has gone and so has its moment: the fight answers again.
func _lift_shade() -> void:
	if card_shade != null and brief_panel == null and regime_panel == null and not _card_just_closed():
		card_shade.queue_free()
		card_shade = null
		_hold_hud(false)


func _show_card(title: String, body: String, buttons: Array, wide := 640) -> PanelContainer:
	_close_card()
	if card_shade != null:
		card_shade.free()
	card_shade = ColorRect.new()
	card_shade.name = "card_shade"
	card_shade.color = Color(0.0, 0.0, 0.02, 0.35)
	card_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_layer.add_child(card_shade)
	_hold_hud(true)
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := FightHud.box(Poster.CREAM, Poster.BLACK, 5, 0.0, 22)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	p.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(FightHud.words(title.to_upper(), _fs(36), Poster.RED))
	var b := _hud_label(body, 21, Poster.BLACK)
	b.custom_minimum_size = Vector2(wide, 0)
	v.add_child(b)
	log_label.visible = false   # the card says it
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	# Each card acts once, however the tap arrives (click, touch, or both for one tap).
	var fired := [false]
	var once := func(cb: Callable) -> void:
		if fired[0]:
			return
		fired[0] = true
		cb.call()
	for bt in buttons:
		var act: Callable = once.bind(bt[1])
		var btn := _hud_button(str(bt[0]).to_upper(), act)
		FightHud.skin(btn, Poster.RED if bt == buttons[-1] else Poster.BLACK, Poster.CREAM, Poster.BLACK, 4)
		btn.custom_minimum_size = Vector2(200, 64)
		btn.gui_input.connect(_card_touch.bind(btn, act))
		row.add_child(btn)
	# One-button cards (brief, regime turn): a tap anywhere on the card does what the button does.
	if buttons.size() == 1:
		p.gui_input.connect(_card_touch.bind(p, once.bind(buttons[0][1]), true))
	(row.get_child(0) as Button).grab_focus(true)   # Enter presses the card, not what's behind it; no ring until a key is used
	brief_panel = p
	return p


## Touch path for card taps (iPhone Safari, Nov 30, 2026: build 62's brief "Go" did nothing).
## Godot turns only one finger at a time into a mouse click. With a thumb resting on the glass
## (holding the phone sideways) that finger owns the click, so a second finger's tap reaches the
## Button only as a screen touch and Button.pressed never fires. Act on the touch release itself.
## `whole`: the card body, which acts on any tap that lands and lifts on it (touch or mouse).
func _card_touch(ev: InputEvent, ctl: Control, act: Callable, whole := false) -> void:
	var up := false
	if ev is InputEventScreenTouch and not ev.pressed and not ev.canceled:
		up = whole or Rect2(Vector2.ZERO, ctl.size).grow(8).has_point(ev.position)
	elif whole and ev is InputEventMouseButton and not ev.pressed and not ev.canceled and ev.button_index == MOUSE_BUTTON_LEFT:
		up = true
	if up:
		ctl.accept_event()
		act.call()


func _close_card() -> void:
	var card := brief_panel if brief_panel != null else regime_panel
	if card_shade != null and card != null and is_instance_valid(card):
		var was := card.get_global_rect()
		card_shade.color.a = 0.0
		card_shade.set_anchors_preset(Control.PRESET_TOP_LEFT)
		card_shade.position = was.position
		card_shade.size = was.size
	for p in [brief_panel, regime_panel]:
		if p != null and is_instance_valid(p):
			p.queue_free()
			card_closed_ms = Time.get_ticks_msec()
			card_closed_frame = Engine.get_process_frames()
	if log_label != null:
		log_label.visible = true
	brief_panel = null
	regime_panel = null


## What the Signal Box wants, in plain words (first-timer: the goal was never stated in the fight).
func _show_brief() -> void:
	if battle == null or not battle.mission:
		return
	if not battle.mission_id in ["", "signal_box"]:
		var def := mission_def()
		var text := str(def.get("brief", "")) + "\n\n"
		if battle.nonviolent:
			text += "Police here use batons: a hit takes a heart, and at none you are dragged off (arrested, not dead). Stand next to one of yours and they hit less often. Taking a policeman down takes your whole turn. Fire one shot and the rifles come out."
		else:
			text += "Guards marked ? are on patrol and haven't seen you. Sneak and they only spot you from %d tiles, or right next to them behind their backs. Red crosses are the tiles where they'd notice you. " % Battle.HIDDEN_SIGHT \
				+ "A guard who spots you shouts, and shoots next turn. Shots make noise; at %d the alarm brings %d more." % [Battle.NOISE_MAX, battle.reinforcements]
		var kinds := {}
		for g in battle.alive_units(Battle.REGIME):
			if g.kind != "":
				kinds[g.kind] = true
		var notes := {"shield": "Shields: only from behind, or by a steward.", "marksman": "Marksmen hit harder and see further: smoke them.",
			"officer": "Officers never break and steady the men near them.", "rookie": "Rookies are one word from quitting: talk to them."}
		for k in ["shield", "marksman", "officer", "rookie"]:
			if kinds.has(k):
				text += "\n" + notes[k]
		_show_card(mission_name().to_upper(), text, [["Go", func(): _close_card(); cam_goal = Vector3.INF; _frame_camera()]], 700)
		return
	var body := "1. Get one of yours next to the signal box (UPLOAD HERE) and Upload. Two uploads, one per turn, air the footage.\n" \
		+ "2. Then get out: anyone on the south edge (EXIT) can Leave.\n\n" \
		+ "Guards marked ? are on patrol and haven't seen you. Tap Sneak: red crosses are the tiles where they'd notice you (%d tiles in front, 1 behind). " % Battle.HIDDEN_SIGHT \
		+ "A guard who spots you shouts, and shoots next turn. Shots make noise; at %d the alarm brings %d more." % [Battle.NOISE_MAX, battle.reinforcements] \
		+ ("\n\nThis first time, anyone who goes down gets carried home hurt. After this they die." if battle.rescue else "")
	_show_card("THE SIGNAL BOX", body, [["Go", func(): _close_card(); cam_goal = Vector3.INF; _frame_camera()]], 700)


## The comic look's lighting: flat ground under the grid, brighter even light so the toon bands read,
## and the district's own tint (data/city.json) as a light layer over all of it.
func _comic_world() -> void:
	if road_mat:
		road_mat.albedo_texture = null
		road_mat.normal_enabled = false
		road_mat.albedo_color = Color(0.34, 0.36, 0.41)
		road_mat.roughness = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.7, 0.82)
	env.ambient_light_energy = 0.85
	env.fog_density = 0.006
	if moon:
		moon.light_energy = 1.5
		moon.light_color = Color(0.9, 0.93, 1.0)


## Tints the light with the mission's district (a different part of town reads as one at a glance).
func _district_tint() -> void:
	var t: Array = Data.district(str(mission_def().get("district", "rail_yards"))).get("tint", [0.62, 0.7, 0.78])
	var c := Color(float(t[0]), float(t[1]), float(t[2]))
	env.ambient_light_color = Color(0.66, 0.7, 0.82).lerp(c, 0.55)
	if moon:
		moon.light_color = Color(0.9, 0.93, 1.0).lerp(c.lightened(0.3), 0.5)


## The mission's definition (data/missions.json), or {} for the hard-wired Signal Box.
func mission_def() -> Dictionary:
	return Data.mission(battle.mission_id) if battle != null and battle.mission_id != "" else {}


func mission_name() -> String:
	return str(mission_def().get("name", "The Signal Box"))


## A word for this mission's objective ("verb", "marker", "after", "done"...), else the Signal Box's.
func _obj(key: String, fallback: String) -> String:
	return str(mission_def().get("objective", {}).get(key, fallback))


func _exit_note() -> String:
	return " (after the upload)" if battle.mission_id in ["", "signal_box"] else " (after the job)"


## The regime's turn, written down: who moved, who saw whom, who shot whom.
func _show_regime_turn(lines: Array) -> void:
	# One shot can alert several guards and push the sighting off the eight-line card.
	# Fold only consecutive alerts with the same cause. Replay and saves keep the full log.
	var recap: Array[String] = []
	var i := 0
	while i < lines.size():
		var line: String = lines[i]
		i += 1
		var alert := " is alerted: "
		if alert in line:
			var why := line.get_slice(alert, 1)
			var names := [line.get_slice(alert, 0)]
			while i < lines.size() and lines[i].ends_with(alert + why):
				names.append(lines[i].get_slice(alert, 0))
				i += 1
			if names.size() > 1:
				line = _and(names) + " are alerted: " + why
		recap.append(line)
	var keep: Array = recap.slice(maxi(0, recap.size() - 8))
	var p := _show_card("REGIME TURN", "\n".join(keep), [["Your move", func(): _close_card()]], 640)
	brief_panel = null
	regime_panel = p


# ---------- one-time tips (8.5 pass): ?, Wavering, ALARM, nerve ----------

const TIPS := {
	"patrol": "? = on patrol: he hasn't seen you. Tap Sneak and the red crosses show where he'd notice you.",
	"waver": "Wavering: he's close to switching sides. Get %s within %d and Persuade.",
	"alarm": "ALARM: more guards are coming. Finish the upload or get out.",
	"nerve": "◆ = nerve. Hits and fallen partners drain it; at none he runs or gives up.",
	"fox": "A three-eyed fox, sprayed on the steel. Somebody in this yard is on your side.",
}
var tip_seen := {}
var tip_until := 0


func _tips() -> void:
	if battle == null or not battle.mission or "--autoplay" in OS.get_cmdline_user_args():
		return
	var key := ""
	if battle.alarm:
		key = "alarm"
	if key == "" or _tip_seen(key):
		key = ""
		if aimed != null and aimed.wavering:
			# Save the one-time instruction for someone who can actually persuade.
			if selected != null and selected.alive() and (selected.is_you or selected.cls == "talker"):
				key = "waver"
		elif aimed != null and aimed.state == Battle.PATROL:
			key = "patrol"
		elif aimed != null and battle.white_flag:
			key = "nerve"
	if key != "" and not _tip_seen(key):
		_show_tip(key)


func _tip_seen(key: String) -> bool:
	if tip_seen.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(COACH_FILE)
		for k in TIPS:
			tip_seen[k] = cfg.get_value("tips", k, false)
	return tip_seen.get(key, false)


## Use the same operative and range as the Persuade button.
func _persuade_reach() -> int:
	return Battle.PERSUADE_RANGE + (1 if selected.cls == "talker" else 0)


## A tip about a tapped guard belongs to him and to whoever was picked: tap someone else and it goes (Vig, Dec 22: the
## Wavering tip was still up with Kesh picked and another guard tapped).
var _tip_for := []
var _tip_fade: Tween


func _show_tip(key: String) -> void:
	if result_panel != null and result_panel.visible:
		return   # the fight is over: nothing goes over its result, and the tip keeps for next time
	tip_seen[key] = true
	var cfg := ConfigFile.new()
	cfg.load(COACH_FILE)
	cfg.set_value("tips", key, true)
	cfg.save(COACH_FILE)
	if tip_label == null or not is_instance_valid(tip_label):
		tip_label = _hud_label("", 21, C_FG)
		tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_label.add_theme_color_override("font_color", Poster.BLACK)
		tip_label.add_theme_stylebox_override("normal", FightHud.box(Poster.CREAM, Poster.BLACK, 3, 0.0, 8))
		tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(tip_label)
	tip_label.text = TIPS[key]
	if key == "waver":
		tip_label.text = tip_label.text % [selected.name, _persuade_reach()]
	tip_label.visible = true
	tip_label.modulate.a = 1.0
	_tip_for = [selected, aimed] if key in ["waver", "patrol", "nerve"] else []
	_place_tip()
	if _tip_fade != null:
		_tip_fade.kill()   # the last tip's clock would fade this one early
	_tip_fade = create_tween()
	_tip_fade.tween_interval(0.6)
	_tip_fade.tween_callback(_place_tip)   # the camera has settled on whoever was tapped
	_tip_fade.tween_interval(6.4)
	_tip_fade.tween_property(tip_label, "modulate:a", 0.0, 0.6)


## The tip sits in the middle under the top bar unless that hides something: first the guard it is about, with his name and
## nerve over his head, then the shot buttons, then anyone else, the notes along the edges and the log. Then it goes to
## the nearest place that hides the least.
func _place_tip() -> void:
	if tip_label == null or not tip_label.visible:
		return
	var view := get_viewport().get_visible_rect().size
	var size := tip_label.get_theme_font_size("font_size")
	var font := tip_label.get_theme_font("font")
	var pad := tip_label.get_theme_stylebox("normal").get_minimum_size()
	var line := font.get_string_size(tip_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 4.0
	var best := Rect2()
	var least := INF
	for shape in [20.0, 13.0]:   # two lines or so; or a narrow note, where the yard is crowded
		var wide := minf(size * shape, line)
		var box := Vector2(wide, font.get_multiline_string_size(tip_label.text, HORIZONTAL_ALIGNMENT_LEFT, wide, size).y) + pad
		var found := _clear_spot(box, Vector2((view.x - box.x) / 2.0, TOP_H + 8.0), tip_label)
		if found[1] < least:
			least = found[1]
			best = Rect2(found[0], box)
		if least < 1.0:
			break
	tip_label.position = best.position
	tip_label.size = best.size


func _drop_tip() -> void:
	if _tip_fade != null:
		_tip_fade.kill()
	if tip_label != null and is_instance_valid(tip_label):
		tip_label.visible = false


## People walk and the camera follows them while a tip is up: it steps aside again, but only once it hides something.
var _tip_looked := 0


func _keep_tip_clear() -> void:
	if tip_label == null or not is_instance_valid(tip_label) or not tip_label.visible or tip_label.modulate.a < 0.9:
		return
	if not _tip_for.is_empty() and _tip_for != [selected, aimed]:
		_drop_tip()
		return
	if Time.get_ticks_msec() - _tip_looked < 150:
		return
	_tip_looked = Time.get_ticks_msec()
	if _tip_hides(Rect2(tip_label.position, tip_label.size), tip_label) > 0:
		_place_tip()


func _tip_hides(at: Rect2, me: Control = null) -> int:
	var n := 0
	for other in [tip_label, coach]:   # the two of them, off each other
		if other != null and is_instance_valid(other) and other != me and other.visible and other.modulate.a > 0.3 and at.intersects(other.get_global_rect()):
			n += 20
	if aimed != null and at.intersects(_with_tag(aimed)):
		n += 100
	for b in column.get_children():
		if b is Control and b.is_visible_in_tree() and at.intersects(b.get_global_rect()):
			n += 100
	for g in battle.alive_units(Battle.REGIME) + battle.alive_units(Battle.US):
		if at.intersects(_with_tag(g)):
			n += 10
	if at.intersects(squad_row.get_global_rect().grow_individual(4, 34, 4, 16)):   # the faces, and the hearts over them
		n += 40
	for r in goal_marker_rects() + ([goal_btn.get_global_rect(), top_label.get_global_rect(), noise.get_global_rect(), pause_btn.get_global_rect()] as Array[Rect2]):
		if at.intersects(r):
			n += 5
	for a in acts.get_children():
		if a is Control and at.intersects(a.get_global_rect()):
			n += 5
	if log_label.visible and log_label.text != "" and at.intersects(log_label.get_global_rect()):
		n += 1
	return n


## Somebody's body on the screen, and the name over it.
func _with_tag(u) -> Rect2:
	var stands: Vector3 = unit_nodes[u].global_position if unit_nodes.has(u) else to_world(u.pos) + Vector3(0, _ground(u.pos), 0)
	var foot := cam.unproject_position(stands)
	var head := cam.unproject_position(stands + Vector3(0, 1.9, 0))
	return Rect2(foot, Vector2.ZERO).expand(head).grow_individual(40, 60, 70 if u.side == Battle.US and aimed != null else 40, 0)   # his odds are written beside them


## 8.5 pass renders: docs/renders/8_5/ (brief, cover marks + goal markers, regime turn card, a tip).
func _capture_8_5() -> void:
	DirAccess.make_dir_recursive_absolute("res://docs/renders/8_5")
	await _wait(20)
	_show_brief()
	await _shot("8_5/1_brief")
	_close_card()
	await _wait(5)
	await _shot("8_5/2_cover_and_goal")
	aimed = battle.alive_units(Battle.REGIME)[0]
	tip_seen = {"patrol": false, "waver": true, "alarm": true, "nerve": true}
	_show_tip("patrol")
	_refresh()
	await _shot("8_5/3_tip_patrol")
	aimed = null
	_show_regime_turn(["Guard 2 spots Mara (4 tiles, in the open) and shouts", "Guard 3 hears something",
		"Guard 2 takes aim but holds fire", "Guard 3 is alerted: the shout"])
	await _shot("8_5/4_regime_turn")
	get_tree().quit()


## Mascot cameo render: docs/renders/fox/ (the fox on its wall, then You finding it + the tip).
func _capture_fox() -> void:
	DirAccess.make_dir_recursive_absolute("res://docs/renders/fox")
	var old := world_root.get_node_or_null("FoxGraffiti")
	if old:
		old.free()
	battle.place_fox(FOX_FIRST_WALL)
	_build_fox()
	await _wait(20)
	var you = battle.alive_units(Battle.US)[0]
	you.pos = battle.fox + Vector2i(0, 2)
	unit_nodes[you].position = to_world(you.pos) + Vector3(0, _ground(you.pos), 0)
	selected = you
	cam_goal = Vector3.INF
	_frame_camera()
	_refresh()
	await _wait(30)
	await _shot("fox/1_fox_on_the_wall")
	you.pos = battle.fox + Vector2i(1, 1)
	unit_nodes[you].position = to_world(you.pos) + Vector3(0, _ground(you.pos), 0)
	battle.check_fox(you)
	tip_seen = {"fox": false}
	_show_tip("fox")
	_refresh()
	await _wait(10)
	await _shot("fox/2_found_tip")
	get_tree().quit()
