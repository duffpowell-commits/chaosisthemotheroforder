extends Control
## The playable slice (M2-M3): title, district map + week planner, dialogue
## scenes, weekly report, ending. Built in code from the M1 rules; phone-first (big touch targets,
## nothing on hover). Run with `-- --shots` to save screenshots of each screen.

const Config = preload("res://scripts/config.gd")
const Opening = preload("res://scripts/ui/opening.gd")
const RunState = preload("res://scripts/sim/run_state.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")
const Data = preload("res://scripts/sim/data.gd")
const Screens = preload("res://scripts/ui/screens.gd")
const Poster = preload("res://scripts/ui/poster.gd")
const Policies = preload("res://scripts/sim/policies.gd")
const Text = preload("res://scripts/ui/text.gd")
const Dialogue = preload("res://scripts/dialogue/dialogue.gd")
const Story = preload("res://scripts/dialogue/story.gd")
const FightSave = preload("res://scripts/fight_save.gd")
const SavedFile = preload("res://scripts/saved_file.gd")
const Sfx = preload("res://scripts/audio.gd")
const SettingsSheet = preload("res://scripts/ui/settings_sheet.gd")
const PlayStats = preload("res://scripts/stats.gd")
const DistrictPage = preload("res://scripts/ui/district_page.gd")

const SAVE_PATH := "user://run.save"
const RUN_NOT_SAVED := "This run isn't saved yet. Your phone may be full."
const CANT_SAVE := "That didn't save. Try it again."
## The week's half-made plan, saved when the app loses focus or the back button leaves
## the run (QoL step 1, Nov 25). Only kept while its week is still the run's week.
const PLAN_PATH := "user://plan.save"
## Smallest text on a phone screen (1280x720 canvas on a ~6" phone).
const MIN_TEXT := 20

# Palette: dark field-dossier UI, woodcut paper for the propaganda layer.
const C_BG := Color("0e1013")
const C_PANEL := Color("171a1f")
const C_LINE := Color("2c3139")
const C_FG := Color("e7e3da")
const C_MUTED := Color("9b988f")
const C_ACCENT := Color("e2713b")
const C_PAPER := Color("e9e0cc")
const C_INK := Color("1b1714")
const C_RED := Color("c8372d")
const C_GOOD := Color("6fa36b")
# Ledger action picker (Nov 25): darker paper for tiles, stamp red = movement red.
const C_INK_SOFT := Color("4a423a")
const C_STAMP := Color("c8261c")   # poster red (was the dossier's 9e1a14)
const TYPE_FONT := preload("res://assets/fonts/SpecialElite-Regular.ttf")
const SYMBOLS_FONT := preload("res://assets/fonts/symbols_dejavu.ttf")
const ACTION_ICON := "res://assets/ui/woodcut/icons/display/%s.png"  # 128 px copies
const DOSSIER := "res://assets/ui/dossier/%s.png"
const INK_SHADER := preload("res://shaders/ui_ink_stamp.gdshader")
const ROUND_SHADER := preload("res://shaders/ui_round_icon.gdshader")
const OP_FACES := {
	"You": "res://assets/portraits/duff_neutral_warm.png",
	"Mara": "res://assets/portraits/mara_calm_warm.png",
	"Kesh": "res://assets/portraits/kesh_suspicious_warm.png",
	"Teodor": "res://assets/portraits/teodor_guarded_warm.png",
}

var s: RunState
var plan := {}  # operative index -> plan entry
var screen: Control
var backdrop_regime: TextureRect
var backdrop_free: TextureRect
var overlay: Control
var message: Label
# The dialogue scene on screen (M3): its runner, what to call when it ends,
# and the portrait to keep showing through narration.
const PENDING_REPLY := "teodor_reply"
var dlg_runner
var dlg_done: Callable
var dlg_portrait := ""
var dlg_log: Array = []  # lines so far in this scene, shown as a running transcript
var dlg_subject := ""    # whose scene it is, by name
var dlg_tint := Color.WHITE
var on_title := false
var where := ""  # which screen is up, for bug reports
var place := ""       # the district whose page is open ("" = the city map)
var zone := "dorms"   # the side of the Rail Yards being worked, in the weeks before the city opens
var left_from := ""  # the run screen the player backed out of to reach the title


func _ready() -> void:
	get_window().title = Config.TITLE  # browser tab + desktop window (config/name keeps saves)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Sfx.music("music_dossier")
	Sfx.bed("")  # the fight's rain stops at the desk
	var tf: FontFile = TYPE_FONT  # typewriter has no ▼ ✕: borrow the symbols font
	if not tf.fallbacks.has(SYMBOLS_FONT):
		tf.fallbacks = [SYMBOLS_FONT]
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# The Rail Yards street behind everything: regime render fading into the liberated one.
	backdrop_regime = _backdrop("res://assets/ui/backdrop_regime.png")
	backdrop_free = _backdrop("res://assets/ui/backdrop_liberated.png")
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.035, 0.045, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	screen = MarginContainer.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		screen.add_theme_constant_override("margin_" + side, 20)
	add_child(screen)
	_set_backdrop(0.0)
	get_window().size_changed.connect(_reshape)
	var turned := Timer.new()   # turned round, a phone keeps its size and only the camera hole changes sides: nothing announces that
	turned.wait_time = 0.4
	turned.timeout.connect(_look_for_hole)
	add_child(turned)
	turned.start()
	holes = DistrictPage.holes(get_window())
	if "--shots" in OS.get_cmdline_user_args():
		_take_shots.call_deferred()
	elif Engine.has_meta("mission") and Engine.get_meta("mission").has("result"):
		var m: Dictionary = Engine.get_meta("mission")
		Engine.remove_meta("mission")
		_after_mission.call_deferred(m)
	else:
		show_title()


# ---------- screens ----------

func show_title() -> void:
	if where != "" and where != "title":
		left_from = where  # Settings (and REPORT A BUG) only open from the title
	where = "title"
	_clear()
	on_title = true
	# A propaganda poster (NOOT M3): sunburst, the woodcut print, the title in block capitals, block buttons.
	for side in ["left", "right", "top", "bottom"]:
		screen.add_theme_constant_override("margin_" + side, 0)
	var root := Control.new()
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.add_child(root)
	root.add_child(Poster.rays(Poster.BLACK, Color("1d1a19"), Vector2(0.76, 0.58)))
	var art := TextureRect.new()
	art.name = "poster_art"
	if ResourceLoader.exists("res://assets/ui/story/title_poster.jpg"):
		art.texture = load("res://assets/ui/story/title_poster.jpg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.anchor_left = 0.5
	art.anchor_right = 1.0
	art.anchor_bottom = 1.0
	art.offset_left = 24
	art.offset_top = 28
	art.offset_right = -28
	art.offset_bottom = -42
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(art)
	var edge := ReferenceRect.new()
	edge.border_color = Poster.CREAM
	edge.border_width = 6.0
	edge.editor_only = false
	edge.anchor_left = 0.5
	edge.anchor_right = 1.0
	edge.anchor_bottom = 1.0
	edge.offset_left = 24
	edge.offset_top = 28
	edge.offset_right = -28
	edge.offset_bottom = -42
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(edge)
	var tape := Poster.stripes(14.0, Poster.BLACK, Poster.RED)
	tape.anchor_top = 1.0
	tape.anchor_bottom = 1.0
	tape.anchor_right = 1.0
	tape.offset_top = -14
	root.add_child(tape)
	var box := _vbox(10)
	box.anchor_right = 0.5
	box.anchor_bottom = 1.0
	keep_clear(box, 36, ["left"])
	box.offset_top = 22
	box.offset_right = 10
	box.offset_bottom = -22
	root.add_child(box)
	var words := Config.TITLE.to_upper().split(" ")
	var lines := "\n".join([" ".join(words.slice(0, 2)), " ".join(words.slice(2, 3)), " ".join(words.slice(3))]).strip_edges()
	var big := Poster.title(lines, 92, Poster.CREAM, Poster.RED)
	box.add_child(big)
	var place := Poster.band("Port Varga, Caldera · it starts in the Rail Yards", 24, Poster.RED, Poster.CREAM)
	place.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(place)
	var pitch := _label("Twelve districts. One government that doesn't let up. Then the hard part.", 20, Poster.CREAM, true)
	pitch.name = "pitch"
	box.add_child(pitch)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 10)
	box.add_child(row)
	# Playable in 10 s (standards/08): one tap drops you into the Signal Box fight. A run's
	# weeks come after, from New game.
	var fight := _ink_button("FIGHT NOW  ▶", _fight_now, true)
	fight.custom_minimum_size.x = 250
	row.add_child(fight)
	for pair in ([["CONTINUE FIGHT" if FightSave.exists() else "CONTINUE", _continue_run]] if _has_save() else []) + [["NEW GAME", func(): Screens.new_game(self)]]:
		var b := _ink_button(pair[0], pair[1], false)
		b.custom_minimum_size.x = 250 if pair[0] == "CONTINUE FIGHT" else 190
		row.add_child(b)
	var gear := _ink_button("SETTINGS", func(): SettingsSheet.open(self, show_title), false)
	gear.custom_minimum_size.x = 190
	row.add_child(gear)
	if int(Screens.legacy().runs) > 0:   # once a run has finished: which endings you've seen
		var seen := _ink_button("ENDINGS", func(): Screens.endings_seen(self), false)
		seen.name = "endings_button"
		seen.custom_minimum_size.x = 190
		row.add_child(seen)
	var foot := _label("The movement shows faces. The regime never does.  ·  %s" % Config.version_label(), 18, Poster.CREAM_DARK, true)
	foot.name = "version"
	box.add_child(foot)
	if save_note != "":
		box.add_child(_label(save_note, 20, Poster.CREAM_DARK, true))
	title_parts = [box, big, pitch]
	_fit_title()


## Big text, a second row of buttons or a save note can need more room than the page has: the name gives it up a step at
## a time, then the line under it goes. Every button, the save note and the version always stay. Again when the window changes.
var title_parts := []   # [the column, the name, the line under it]


func _fit_title() -> void:
	var mine := title_parts
	var big: Label = mine[1]
	mine[2].visible = true
	for step in [92, 84, 76, 68, 60, 52, 44, 36, 0, 28]:
		if step == 0:
			mine[2].visible = false
		else:
			big.add_theme_font_size_override("font_size", step)
			big.add_theme_constant_override("line_spacing", -step / 8)
		await get_tree().process_frame   # wrapped lines only know their height once they have been laid out
		if mine != title_parts or not is_instance_valid(big) or not mine[0].is_inside_tree():
			return
		if mine[0].get_combined_minimum_size().y <= screen.size.y - 44.0:
			return


## Quick launch: the Signal Box with the core four and no run behind it (the result screen
## then returns here). Same squad the captures and autoplay use.
func _fight_now() -> void:
	Engine.set_meta("mission", {"params": {"mission": "signal_box", "guards": 5, "legitimacy": 1, "seed": randi() % 1000, "squad": [
		{"name": "You", "op": 0, "is_you": true, "cls": "talker"}, {"name": "Mara", "op": 1, "is_you": false, "cls": "medic"},
		{"name": "Kesh", "op": 2, "is_you": false, "cls": "scout"}, {"name": "Teodor", "op": 3, "is_you": false, "cls": "steward"}]}})
	get_tree().change_scene_to_file("res://scenes/tactical.tscn")


func show_district() -> void:
	if s.phase != "yards":
		Screens.route(self)   # the city, an event card, an act card, the Republic or the ending
		return
	DistrictPage.open(self, "rail_yards")


func show_report() -> void:
	where = "report"
	Sfx.fx("paper")
	_clear()
	_set_backdrop(_liberation())
	var col := _page()
	col.add_theme_constant_override("separation", 8)
	var head := _hbox(16)
	col.add_child(head)
	head.add_child(_stamp("WEEK %d · REPORT" % (s.week - (0 if s.is_over() else 1)), C_STAMP, 30, -2.0))
	head.add_child(_typed(("FILE 07 · RAIL YARDS CELL" if in_yards() else "PORT VARGA · ACT %d" % s.act) + " · WHAT THEY SAY / WHAT HAPPENED", 20, C_INK_SOFT))
	if s.prisoners > 0:   # White Flag: always in view, even when the week's lines scroll
		head.add_child(_stamp("PRISONERS · %d HELD" % s.prisoners, C_INK, 24, 2.0))
	col.add_child(Screens.ledger_row(self))   # every shortcut so far, as stamps (the ending reads them back)
	# A busy week's report scrolls; the button forward stays on screen.
	var rsc := ScrollContainer.new()
	rsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(rsc)
	var row := _hbox(26)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rsc.add_child(row)
	# State TV: a torn clipping, regime red masthead.
	var tv := _paper_panel("card")
	var tvc := _vbox(10)
	tv.add_child(tvc)
	var slug := _panel(C_STAMP)
	slug.add_child(_label("CONTINUITY NEWS 24", 22, C_PAPER))
	tvc.add_child(slug)
	var bulletin := Text.regime_bulletin(s) if in_yards() else Text.city_bulletin(s)
	# The lead story goes on the studio screen of the woodcut TV set.
	# The woodcut TV set, live from the studio; the bulletin reads out under it.
	var live := CenterContainer.new()
	live.add_child(_stamp("● LIVE · DISTRICT 7" if in_yards() else "● LIVE · PORT VARGA", C_STAMP, 22, -3.0))
	tvc.add_child(_framed("res://assets/ui/woodcut/report_frame_cn24.png", Rect2(0.205, 0.30, 0.59, 0.45), live, 200))
	for line in bulletin:
		tvc.add_child(_label(line, 20, C_INK, true))
	# The scroll range uses the unrotated height. Keep both bottom corners inside the paper margin.
	row.add_child(_on_desk(tv, "report_tv", true, 0.8))
	# Pirate radio: what actually happened, typed on a manila sheet.
	var radio := _paper_panel("manila")
	var rc := _vbox(3)
	radio.add_child(rc)
	rc.add_child(_stamp("UNBROKEN RADIO", C_STAMP, 24, -3.0))
	var onair := CenterContainer.new()
	onair.add_child(_stamp("● ON AIR", C_STAMP, 22, -4.0))
	rc.add_child(_framed("res://assets/ui/woodcut/report_frame_unbroken.png", Rect2(0.334, 0.276, 0.36, 0.42), onair, 185))
	rc.add_child(_typed("what really happened", 20, C_INK))
	if s.report.is_empty():
		rc.add_child(_typed("A quiet week. Nobody moved.", 22, C_INK, true))
	for line in s.report:
		rc.add_child(_typed("— " + line, 22, C_INK, true))
	row.add_child(_on_desk(radio, "report_radio", true, 0.8))
	var next_label := "PLAN WEEK %d  ▶" % s.week
	if s.is_over():
		next_label = "SEE THE ENDING  ▶"
	elif s.phase == "republic":
		next_label = "THE REPUBLIC  ▶"
	col.add_child(_ink_button(next_label, _dismiss_report, true))


func _dismiss_report() -> void:
	if s.flags.erase(PENDING_REPLY):
		_put_run()
	if s.is_over():
		show_ending()
	else:
		_start_planning()


func _pending_scene() -> Dictionary:
	var pending: Dictionary = s.flags.get(PENDING_REPLY, {})
	if not pending.is_empty():
		var scene: int = pending.get("scene", 0)
		if scene < pending.nodes.size() and where == "dialogue " + pending.nodes[scene]:
			return pending
	return {}


## A dialogue scene (docs/slice-spec.md §11.4): portrait, speaker, line, then
## either Continue or the choices. Calls on_done(vars) when the scene ends.
func show_dialogue(node: String, on_done: Callable, skippable := false) -> void:
	where = "dialogue " + node
	dlg_skippable = skippable
	dlg_runner = Dialogue.Runner.new(Story.load_nodes(), Story.context_for(s, Story.who_of(node)))
	if node == "talk":
		dlg_runner.ctx.wait_for_aid = not Story.waiting_meeting(s, plan.values()).is_empty()
	dlg_runner.start(node)
	dlg_done = on_done
	dlg_portrait = ""
	dlg_subject = ""
	dlg_tint = Color.WHITE
	dlg_log.clear()
	# Restore the validated transcript without replaying any campaign actions.
	var pending := _pending_scene()
	if not pending.is_empty():
		for i in range(pending.line):
			var old: Dictionary = dlg_runner.next()
			_set_subject(old.speaker)
			dlg_log.append({"speaker": old.speaker, "text": old.text})
	_dialogue_step()


var dlg_skippable := false   # the first weeks' scenes: SKIP beside CONTINUE

## Who set the meeting up, when it wasn't you ("" otherwise). Vig, Dec 22: Mara was sent and the page said AGENT: YOU.
var dlg_with := ""


func _set_subject(speaker: String) -> void:
	if speaker != "" and speaker != "YOU" and _portrait_for(speaker) != "":
		dlg_portrait = _portrait_for(speaker)
		dlg_subject = Text.SPEAKERS.get(speaker, speaker.capitalize())
		dlg_tint = _tint_for(speaker)


func _finish_dialogue(runner) -> void:
	var pending := _pending_scene()
	if not pending.is_empty():
		pending.scene = pending.get("scene", 0) + 1
		pending.line = 0
		_put_run()
	dlg_with = ""
	dlg_runner = null
	dlg_done.call(runner.vars)


func _dialogue_step() -> void:
	var ev: Dictionary = dlg_runner.next()
	if ev.type == "end":
		_finish_dialogue(dlg_runner)
		return
	var pending := _pending_scene()
	if not pending.is_empty() and pending.line != dlg_log.size():
		pending.line = dlg_log.size()
		_put_run()
	_clear()
	_set_backdrop(_liberation())
	var col := _page()
	var speaker: String = ev.get("speaker", "")
	_set_subject(speaker)
	var row := _hbox(26)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	# Left: the subject's photo taped to the file, name typed under it.
	if dlg_portrait != "" and ResourceLoader.exists(dlg_portrait):
		var left := _vbox(6)
		var shot := _polaroid(load(dlg_portrait), Vector2(270, 270), -2.5)
		shot.modulate = dlg_tint   # a recoloured stand-in until this person has a portrait of their own
		left.add_child(shot)
		var who := dlg_subject.to_upper() if dlg_subject != "" else dlg_portrait.get_file().get_slice("_", 0).to_upper()
		left.add_child(_typed("SUBJECT: " + who, 20, C_INK_SOFT))
		left.add_child(_spacer(10))
		var me := _hbox(10)
		me.add_child(_polaroid(load(face_of("You")), Vector2(110, 110), 3.0))
		var in_room := _typed("TALKING:\nYOU" + ("\n%s GOT YOU IN" % dlg_with.to_upper() if dlg_with not in ["", "You"] else ""), 20, C_INK_SOFT)
		in_room.name = "in_room"
		me.add_child(in_room)
		left.add_child(me)
		row.add_child(left)
	# Right: the transcript card.
	var talk := _paper_panel("card")
	talk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tc := _vbox(12)
	talk.add_child(tc)
	row.add_child(_on_desk(talk, "transcript", true))
	tc.add_child(_typed("TRANSCRIPT · WEEK %d" % s.week, 20, C_INK_SOFT))
	# Earlier lines of the scene stay on the card, faded, newest last.
	var keep := 4 if ev.type == "line" else 2
	for old in dlg_log.slice(maxi(0, dlg_log.size() - keep)):
		var who_old: String = old.speaker
		var t_old: String = old.text if who_old == "" else Text.SPEAKERS.get(who_old, who_old.capitalize()).to_upper() + ": " + old.text
		var lo := _typed(t_old, 20, Color(C_INK_SOFT, 0.75), true)
		tc.add_child(lo)
	if ev.type == "line":
		dlg_log.append({"speaker": speaker, "text": ev.text})
		if speaker == "":
			tc.add_child(_typed(ev.text, 22, C_INK, true))
		else:
			tc.add_child(_typed(Text.SPEAKERS.get(speaker, speaker.capitalize()).to_upper() + ":", 22, C_STAMP))
			tc.add_child(_label(ev.text, 26, C_INK, true))
		var go := _ink_button("CONTINUE  ▶", _dialogue_step, true)
		go.size_flags_horizontal = Control.SIZE_SHRINK_END
		go.custom_minimum_size = Vector2(300, 72)
		if dlg_skippable:
			var foot := _hbox(14)
			foot.alignment = BoxContainer.ALIGNMENT_END
			var skip := _ink_button("SKIP", func(): _finish_dialogue(dlg_runner), false)
			skip.name = "skip"
			skip.custom_minimum_size = Vector2(150, 72)
			foot.add_child(skip)
			foot.add_child(go)
			col.add_child(foot)
		else:
			col.add_child(go)
	else:
		tc.add_child(_typed("WHAT DO YOU SAY?", 22, C_STAMP))
		for o in ev.options:
			var b := _button("▶  " + o.text, func():
				dlg_runner.choose(o.index)
				_dialogue_step(), 0)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 64)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_paper_button(b, "manila")
			tc.add_child(b)


## The painted portrait that fits the moment: Teodor's face follows where he
## stands with you; cold (regime) light while the district is cold, warm once it turns.
func _portrait_for(speaker: String) -> String:
	if not Story.PORTRAITS.has(speaker):
		return Story.portrait(speaker)   # the other key recruits: their stand-in from data/cast.json
	var tone := "warm" if _liberation() >= 0.35 else "cold"
	var mood := ""
	match speaker:
		"TEODOR":
			var t: Dictionary = s.teodor
			mood = "betrayed" if t.state == "lost" else ("resolved" if t.state == "ally" and t.path == "trust" else "guarded")
		"MARA":
			mood = "worried" if s.heat >= 5 else "calm"
		"KESH":
			mood = "scared" if s.heat >= 5 else "suspicious"
	var path := "res://assets/portraits/%s_%s_%s.png" % [speaker.to_lower(), mood, tone]
	return path if ResourceLoader.exists(path) else Story.PORTRAITS[speaker]
## Skips to the end of the scenes on screen, taking the first choice each time (screenshots only).
func _dialogue_finish_fast() -> void:
	while dlg_runner != null:
		var r = dlg_runner
		var ev: Dictionary = r.next()
		if ev.type == "choices":
			r.choose(ev.options[0].index)
		elif ev.type == "end":
			_finish_dialogue(r)  # may start another scene


func show_ending() -> void:
	if not Data.row("endings", "endings", s.ending).is_empty():
		Screens.ending(self)   # the whole game's endings (data/endings.json): art, the Ledger's lines, credits
		return
	where = "ending"
	Sfx.fx("paper")
	_clear()
	var e: Dictionary = Text.ENDINGS[s.ending]
	_set_backdrop(e.grade)
	var box := _vbox(16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	screen.add_child(box)
	box.add_child(_stamp("CASE CLOSED", C_STAMP, 26, -4.0))
	box.add_child(_typed(e.title.to_upper(), 48, C_FG))
	box.add_child(_label(e.text, 21, C_FG, true))
	box.add_child(_spacer(6))
	box.add_child(_label("Week %d  ·  Legitimacy %d  ·  Kills %d  ·  Broadcast %s  ·  Teodor: %s" % [
		mini(s.week, RunState.MAX_WEEKS), s.legitimacy, s.kills, "aired" if s.broadcast_aired else "never aired",
		_teodor_status()], 17, C_MUTED, true))
	var again := _ink_button("NEW RUN  ▶", _new_run.bind(true), true)
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	again.custom_minimum_size.x = 280
	box.add_child(again)
	if SavedFile.has(SAVE_PATH) and SavedFile.drop(SAVE_PATH):   # first time this ending shows (the save goes now)
		PlayStats.log_event("run_end", {"ending": s.ending, "week": s.week, "legitimacy": s.legitimacy, "kills": s.kills})


# ---------- flow ----------

## with_opening: the NEW RUN buttons play "Two Cuts" first (skippable). Scripts and fallbacks call it bare.
func _new_run(with_opening := false) -> void:
	unpaid_json = ""   # a run left mid-dream is not written over a different run
	s = Campaign.new_run(int(Time.get_unix_time_from_system()) % 1000000, new_opts)
	plan.clear()
	if _save():   # saved before the opening: leaving mid-way, Continue lands on week 1
		FightSave.clear()
	PlayStats.log_event("run_start", {"seed": s.run_seed})
	if with_opening:
		_play_opening()
	else:
		show_district()


var opening: Control   # "Two Cuts" while it plays (scripts/ui/opening.gd)
var new_opts := {}     # what NEW GAME chose: {difficulty, hero, ngp, perks} (Screens.new_game fills it)


func _play_opening() -> void:
	_clear()
	opening = Opening.new()
	opening.name = "opening"
	add_child(opening)
	opening.finished.connect(func(skipped: bool):
		PlayStats.log_event("opening", {"skipped": skipped, "at": snappedf(opening.t, 0.1)})
		opening.queue_free()
		opening = null
		Sfx.music("music_dossier")
		_open_week())


## True when a run save from this version is on disk. A save from an older build (or a broken file) is set
## aside as run.save.old the first time it is seen: never loaded, never a crash (scope: "old saves don't have to load").
func _has_save() -> bool:
	if not SavedFile.has(SAVE_PATH):
		return false
	var text = SavedFile.text(SAVE_PATH)
	if text == null:
		save_note = "Your saved run can't be read right now. Restart the game to try again before you start a new one."
		return false
	if RunState.from_json(text) != null:
		return true
	_set_old_save_aside()
	return false


func _set_old_save_aside() -> void:
	save_note = "A save from an older build was set aside. This build starts fresh."
	if SavedFile.empties:
		save_note = "This browser has a save from an older build. This build can't use it, and a new game replaces it."
		return   # a browser trips over a renamed file: it stays where it is, never loaded, until a new run takes its place
	var dir := DirAccess.open("user://")
	if dir != null:
		if dir.file_exists("run.save.old"):
			dir.remove("run.save.old")
		dir.rename("run.save", "run.save.old")
	SavedFile.drop(PLAN_PATH)
	FightSave.clear()


var save_note := ""   # what the title says about a save it can't offer


func _continue_run() -> void:
	unpaid_json = ""   # a run left mid-dream is not written over a different run
	if not _has_save():
		show_title()
		return
	var text = SavedFile.text(SAVE_PATH)
	s = RunState.from_json(text) if text != null else null
	if s == null:
		_has_save()   # says why, and sets an older build's save aside
		show_title()
		return
	run_kept = true
	# Left mid-fight: straight back into the Signal Box at the saved turn (QoL step 4).
	var fight := FightSave.load_for(s.run_seed, s.week)
	if not fight.is_empty() and not s.is_over():
		var at = RunState.from_dict(_fix_ints(fight.run))
		Engine.set_meta("mission", {"state": at, "entries": fight.entries,
			"teodor_before": fight.teodor_before, "params": fight.params, "resume": fight.battle})
		get_tree().change_scene_to_file("res://scenes/tactical.tscn")
		return
	# A resolved week resumes only its outstanding story, never the paid plan.
	var pending = s.flags.get(PENDING_REPLY)
	if Story.valid_reply(s, pending):
		plan.clear()
		var beats: Array = pending.nodes.slice(pending.get("scene", 0)).map(func(n): return {"node": n})
		Screens.play_stills(self, func(): _play_scenes(beats, [], show_report))
		return
	if s.flags.erase(PENDING_REPLY):
		_put_run()  # discard only the malformed marker, preserving any current plan
	_load_plan()
	if s.is_over():
		show_ending()
	elif plan.is_empty():
		_open_week()   # left in the middle of a week's scene: it plays again from the top
	else:
		show_district()


func _start_planning() -> void:
	plan.clear()
	place = ""   # a new week starts on the map
	_open_week()


## What a week opens with: the first weeks' scenes if any are left to see (Story.week_scenes), then the page.
func _open_week() -> void:
	var talks := Story.week_scenes(s)
	if talks.is_empty():
		show_district()
		return
	var node: String = talks[0]
	show_dialogue(node, func(_vars):
		Story.saw(s, node)
		_put_run()
		_open_week(), true)


## `sure`: the player has said they mean to let the week go by with nobody on a job. END THE WEEK sits where CONTINUE
## was a second before, and one tap too many used to spend a week in silence (found playing the first weeks, Dec 31, 2026).
func _end_week(sure := false) -> void:
	var entries := plan.values()
	if entries.is_empty() and not sure and not s.ready_operatives().is_empty() and s.event.is_empty():
		_ask_empty_week()
		return
	var err := Campaign.validate(s, entries)
	if err != "":
		message.text = err
		return
	# Teodor's scenes play first: what you say in them decides the plan's choice.
	_play_scenes(Story.pre_scenes(s, entries) if in_yards() else Story.city_pre_scenes(s, entries), entries, func(): _resolve(entries, true))


func _ask_empty_week() -> void:
	var box := DistrictPage.poster_box(self, "Nobody's got a job")
	overlay.name = "empty_week"
	var says := _hbox(18)
	box.add_child(says)
	if s.operatives.any(func(o): return o.name == "Kesh" and not o.dead):   # he counts everybody
		var shot := _polaroid(load(face_of("Kesh")), Vector2(110, 110), -2.0)
		says.add_child(shot)
	var ask := _label("Are we resting or hiding?", 28, Poster.BLACK, true)
	ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	says.add_child(ask)
	var row := _hbox(14)
	box.add_child(row)
	for b in [["Give out jobs", _close_overlay, true], ["Let the week go", func(): _close_overlay(); _end_week(true), false]]:
		var btn: Button = DistrictPage.poster_button(self, b[0], b[1], b[2])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(btn)


## with_story: the UI passes true so the night-before dream can play (scripts call it bare and go straight on).
func _resolve(entries: Array, with_story := false) -> void:
	var before: Dictionary = s.teodor.duplicate(true)
	before["_yards"] = in_yards()   # Teodor's after-scenes belong to the Rail Yards weeks
	before["_recruits"] = Story.recruits_before(s)
	# FightSave already carries this snapshot. Older fights already gave the reply.
	if with_story and Story.waiting_meeting(s, entries).get("choice") == "honest":
		before["_answer_teodor"] = true
	if not Campaign.mission_entry(s, entries).is_empty():
		# Pay and run diversions, play the mission, finish the week after. Until the fight opens (and saves its own
		# checkpoint) the run save stays this unpaid week: review round 2 (Codex, Dec 18) left the app during the
		# dream, Continued, and paid the week twice (supplies 4 -> 2 -> 0).
		unpaid_json = s.to_json()
		Campaign.begin_resolve(s, entries)
		if not s.is_over():
			Engine.set_meta("mission", {"state": s, "entries": entries, "teodor_before": before,
				"params": Campaign.mission_params(s, entries)})
			_save_plan()  # "Quit and replan the week" brings this plan back, not an older half of it
			var go := func(_vars = {}):
				unpaid_json = ""
				get_tree().change_scene_to_file("res://scenes/tactical.tscn")
			if with_story and in_yards() and not _dream_seen():
				_mark_dream_seen()   # once per run, whether you sleep or stay up (chapter1.dlg "dream")
				show_dialogue("dream", go)
			else:
				go.call()
			return
	else:
		Campaign.resolve_week(s, entries)
	_after_resolve(entries, before)


## The run as it was before this week was paid for, while the dream plays between paying and the fight ("" otherwise).
## _save writes this instead of the half-resolved run, so Continue replays the week from its plan, paid once.
var unpaid_json := ""


const STORY_SEEN := "user://story.cfg"   # one-off scenes already played, per run seed (not in the run save)


## True once a run on this phone has been taught as far as the third week: New Game then offers to leave the teaching out.
func knows_yards() -> bool:
	var c := ConfigFile.new()
	c.load(STORY_SEEN)
	return bool(c.get_value("taught", "yards", false))


func _mark_taught() -> void:
	var c := ConfigFile.new()
	c.load(STORY_SEEN)
	if not bool(c.get_value("taught", "yards", false)):
		c.set_value("taught", "yards", true)
		c.save(STORY_SEEN)


func _dream_seen() -> bool:
	var c := ConfigFile.new()
	c.load(STORY_SEEN)
	return bool(c.get_value("dream", str(s.run_seed), false))


func _mark_dream_seen() -> void:
	var c := ConfigFile.new()
	c.load(STORY_SEEN)
	c.set_value("dream", str(s.run_seed), true)
	c.save(STORY_SEEN)


## Back from the Signal Box with its result: finish the week it interrupted.
func _after_mission(m: Dictionary) -> void:
	s = m.state
	Campaign.finish_resolve(s, m.entries, m.result)
	_after_resolve(m.entries, m.teodor_before)


func _after_resolve(entries: Array, before: Dictionary) -> void:
	plan.clear()
	if s.flags.get("tutorial", false) and (s.week > 3 or s.phase != "yards"):
		_mark_taught()
	# Rules moves to the next week unless the run ended mid-week (week six's end does move it on).
	var done_week: int = maxi(1, s.week - 1) if (not s.is_over() or s.ending == "window_closes") else s.week
	PlayStats.log_event("week_done", {"week": done_week, "heat": s.heat, "cash": s.cash,
		"legitimacy": s.legitimacy, "ops": s.operatives.size(), "actions": entries.map(func(e): return e.action)})
	var beats: Array = []
	if before.get("_yards", true):
		beats = Story.post_beats(before, s.teodor, entries).map(func(n): return {"node": n})
	else:
		beats = Story.city_post_beats(before.get("_recruits", {}), s, entries).map(func(n): return {"node": n})
	for node in Campaign.take_scenes(s):   # Act 3: Kell opening, the Square falling
		if Story.has_node(str(node)):
			beats.append({"node": str(node)})
	var answer := Story.teodor_answer(s) if before.get("_answer_teodor", false) else ""
	if answer != "":
		beats.push_front({"node": answer})
		s.flags[PENDING_REPLY] = {"nodes": beats.map(func(b): return b.node), "line": 0}
	if _save():
		FightSave.clear()   # only now: until the week's result is on disk, the saved fight is the way back to it
	# Story stills first (the picture of what just happened), then the scenes, then the report.
	Screens.play_stills(self, func(): _play_scenes(beats, [], show_report))


## Plays scenes one after another, then calls `done`. A scene tied to a plan
## entry writes its `choice` into that entry.
func _play_scenes(scenes: Array, entries: Array, done: Callable) -> void:
	if scenes.is_empty():
		done.call()
		return
	var scene: Dictionary = scenes.pop_front()
	# The talks are yours whoever was sent (every one is written for You), so the page says who got you in the room.
	dlg_with = str(s.operatives[int(entries[scene.entry].op)].name) if scene.has("entry") else ""
	show_dialogue(scene.node, func(vars: Dictionary):
		if scene.has("entry") and vars.has("choice"):
			entries[scene.entry].choice = str(vars.choice)
		_play_scenes(scenes, entries, done))


var told_unsaved := false
var run_kept := true   # false while the run in play isn't the one on disk


## The run, then its plan. If the run can't be written, the plan and the fight on disk are left alone: they belong to the run
## that is still there, and Continue goes back to all three. False if the run isn't on disk.
func _save() -> bool:
	if _put_run():
		_put_plan()   # if this one fails, what's left on disk is another run's or another week's plan, and _load_plan turns it down
	return run_kept


## Keeps the half-made plan for this week (empty plan = no file). False if the old one is still there. A run that isn't on disk
## yet goes in first: the plan would sit beside another week's run. Either way the plan is written once, so the answer is the disk's.
func _save_plan() -> bool:
	if not run_kept and s != null and not _put_run():
		return false
	return _put_plan()


func _put_run() -> bool:
	var was_kept := run_kept
	run_kept = SavedFile.put(SAVE_PATH, (unpaid_json if unpaid_json != "" else s.to_json()).to_utf8_buffer())
	if run_kept and not was_kept:
		FightSave.clear()   # it belonged to the run this one has just replaced
	return run_kept


func _put_plan() -> bool:
	if plan.is_empty() or s == null:
		return SavedFile.drop(PLAN_PATH)
	# Resolution follows insertion order. JSON's default key sorting changes who goes first.
	return SavedFile.put(PLAN_PATH, JSON.stringify({"run": s.run_seed, "week": s.week, "plan": plan}, "", false).to_utf8_buffer())


## Only this run's plan for this week. One left behind by another run, or written before a plan said whose it was, isn't used.
func _load_plan() -> void:
	plan.clear()
	if not SavedFile.has(PLAN_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	if d is Dictionary and int(d.get("run", -1)) == s.run_seed and int(d.get("week", -1)) == s.week and d.get("plan") is Dictionary:
		var ready: Array = s.ready_operatives()
		for k in d.plan:
			var e = _fix_ints(d.plan[k])
			if e is Dictionary and (Text.ACTIONS.has(e.get("action", "")) or Text.CITY_ACTIONS.has(e.get("action", ""))) and int(k) in ready:
				plan[int(k)] = e


## Phone lifecycle (standards: focus-out saves, back button goes back, deferred).
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if s != null and not s.is_over():
				_save()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back.call_deferred()


## For REPORT A BUG: where the run is, so a report needs no questions back.
func bug_state() -> String:
	var out := "screen %s" % where
	if where == "title" and left_from != "":
		out += " (came from %s)" % left_from
	if overlay:
		out += " + picker"
	if s != null:
		out += " | week %d, heat %d, cash %d, supplies %d, parts %d, legit %d, ops %d, planned %d" % [
			s.week, s.heat, s.cash, s.supplies, s.parts, s.legitimacy, s.operatives.size(), plan.size()]
		if s.ending != "":
			out += ", ending " + s.ending
	return out


## Back: closes the action picker, else leaves the run for the title (saved), else quits.
func _go_back() -> void:
	if SettingsSheet.close_open(self):
		return
	if opening != null:
		opening.skip()   # back during "Two Cuts" skips it (the run is already saved on week 1)
		return
	if overlay:
		_close_overlay()
	elif on_title:
		get_tree().quit()
	else:
		if s != null and not s.is_over() and not _save() and not told_unsaved:
			told_unsaved = true   # you stay once, to try again; a second Back leaves for the last saved run
			show_district()
			return
		told_unsaved = false
		show_title()


## JSON turns every number into a float; the rules expect ints.
func _fix_ints(v):
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _fix_ints(v[k])
		return out
	if v is Array:
		return v.map(func(x): return _fix_ints(x))
	if v is float and v == floor(v):
		return int(v)
	return v


# ---------- picking an action ----------

## Effect chip: green +good, red heat with the flame icon, red-outlined bad,
## ink cost tag with the resource icon, ink-outlined info. Colour is never the
## only cue (icon or outline style too; standards colour rule).
func _chip(text: String, kind: String, icon := "") -> PanelContainer:
	if kind == "heat":
		icon = "res_heat"
	var p := PanelContainer.new()
	var fg: Color
	if kind in ["good", "heat", "cost"]:
		# Label-maker tape: tinted strip, raised pale letters.
		var tb := StyleBoxTexture.new()
		tb.texture = load(DOSSIER % "tape_label")
		tb.texture_margin_left = 6
		tb.texture_margin_right = 6
		tb.texture_margin_top = 4
		tb.texture_margin_bottom = 4
		tb.modulate_color = {"good": Color("2e6a34"), "heat": Color("a8261d"), "cost": Color("2a2622")}[kind]
		tb.content_margin_left = 10 if icon == "" else 5
		tb.content_margin_right = 11
		tb.content_margin_top = 1
		tb.content_margin_bottom = 1
		p.add_theme_stylebox_override("panel", tb)
		fg = Color("f3efe4")
	else:
		# Typed note boxed in pen: red for a downside, ink for plain info.
		fg = C_STAMP if kind == "bad" else C_INK
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(fg, 0.8)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		p.add_theme_stylebox_override("panel", sb)
	var h := _hbox(5)
	p.add_child(h)
	if icon != "":
		var t := TextureRect.new()
		t.texture = load(ACTION_ICON % icon)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(24, 24)
		t.material = _round_mat()
		h.add_child(t)
	var l := _label(text, 20, fg)
	if kind in ["good", "heat", "cost"]:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
	else:
		l.add_theme_font_override("font", TYPE_FONT)
	h.add_child(l)
	return p


## A photo in a white instant-print frame, tilted, with tape across the top.
## Returns a plain holder so containers keep the tilt.
func _polaroid(tex: Texture2D, pic_size: Vector2, tilt: float) -> Control:
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f4f1ea")
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(2, 3)
	frame.add_theme_stylebox_override("panel", sb)
	var fsize := pic_size + Vector2(10, 22)
	frame.size = fsize
	frame.position = Vector2(4, 6)
	frame.pivot_offset = fsize / 2.0
	frame.rotation_degrees = tilt
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents = true
	pic.position = Vector2(5, 5)
	pic.size = pic_size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(pic)
	var tape := _fastener("tape")
	tape.position = Vector2(fsize.x / 2.0 - 26, -9)
	frame.add_child(tape)
	var holder := Control.new()
	holder.custom_minimum_size = fsize + Vector2(8, 10)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(frame)
	return holder


## What holds a card to the page: a paper clip, a strip of masking tape or a staple.
func _fastener(kind: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(DOSSIER % {"clip": "clip", "tape": "tape_mask", "staple": "staple"}[kind])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = {"clip": Vector2(16, 42), "tape": Vector2(54, 18), "staple": Vector2(34, 10)}[kind]
	return t


## A rubber stamp: typewriter caps in a rough box, tilted. Wrapped in a plain
## Control because containers reset their children's rotation.
func _stamp(text: String, col: Color, size: int, tilt: float) -> Control:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Poster.FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.0)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 0
	l.add_theme_stylebox_override("normal", sb)
	var m := ShaderMaterial.new()
	m.shader = INK_SHADER
	m.set_shader_parameter("ink", load(DOSSIER % "ink_noise"))
	l.material = m
	# Measure with the font itself: a Label outside the tree reports a stale minimum size.
	var tf: Font = Poster.FONT
	var sz := Vector2(tf.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 22,
		tf.get_height(size) + 2)
	var holder := Control.new()
	holder.custom_minimum_size = sz + Vector2(6, 8)
	holder.add_child(l)
	l.size = sz
	l.position = Vector2(3, 4)
	l.pivot_offset = sz / 2.0
	l.rotation_degrees = tilt
	return holder


func _mouse_through(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_mouse_through(c)


## Lays a card on the desk: a soft shadow under it, a paper clip on top, and a
## small crooked tilt that's the same every time for the same action. The holder
## takes the grid slot because containers reset a child's rotation.
func _on_desk(card: Control, key: String, fill_v := false, max_tilt := 3.5) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = card.get_combined_minimum_size()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fill_v:
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Panels size from their content: keep the slot as big as the card wants.
	card.minimum_size_changed.connect(func(): holder.custom_minimum_size = card.get_combined_minimum_size())
	var tilt := (float(absi(key.hash()) % 100) / 100.0 - 0.5) * 2.0 * max_tilt
	var shadow := Panel.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.1, 0.07, 0.04, 0.32)
	ssb.set_corner_radius_all(4)
	shadow.add_theme_stylebox_override("panel", ssb)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in [shadow, card]:
		holder.add_child(c)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.rotation_degrees = tilt
	# Scatter: nudge each card off the grid a few pixels, same every time.
	var jx := float((absi(key.hash()) / 7) % 13 - 6)
	var jy := float((absi(key.hash()) / 13) % 7 - 3)
	for side in ["offset_left", "offset_right"]:
		card.set(side, card.get(side) + jx)
	for side in ["offset_top", "offset_bottom"]:
		card.set(side, card.get(side) + jy)
	shadow.offset_left = 3 + jx
	shadow.offset_top = 5 + jy
	shadow.offset_right = 4 + jx
	shadow.offset_bottom = 6 + jy
	holder.resized.connect(func():
		card.pivot_offset = card.size / 2.0
		shadow.pivot_offset = shadow.size / 2.0)
	var hsh := absi(key.hash())
	var kind: String = ["clip", "tape", "staple"][hsh % 3]
	var f := _fastener(kind)
	match kind:
		"clip":
			f.position = Vector2(16 + hsh % 24, -9)
			f.rotation_degrees = -6.0
		"tape":
			f.pivot_offset = f.size / 2.0
			f.position = Vector2(4, 6) - f.size / 2.0
			f.rotation_degrees = -40.0 + float(hsh % 10)
		"staple":
			f.position = Vector2(12, 8)
			f.rotation_degrees = -20.0 + float(hsh % 12)
	# On the holder, not the card: a container card would stretch it to fill.
	holder.add_child(f)
	return holder


## Behind every dossier page: the graffiti wall, then a dog-eared stack of carried
## sheets, each a little crooked (Duff, Nov 25: "too boring", "more worn ... often carried").
func _wall_and_sheets(parent: Control) -> void:
	var wall := TextureRect.new()
	wall.texture = load(DOSSIER % ("wall" if ResourceLoader.exists(DOSSIER % "wall") else "desk"))
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wall.set_anchors_preset(Control.PRESET_FULL_RECT)
	wall.modulate = Color(0.7, 0.68, 0.66)
	parent.add_child(wall)
	# [inset x, inset y, tilt, shade]: the back sheets peek out under the top one.
	for sh in [[54.0, 24.0, 2.4, 0.72], [48.0, 18.0, -1.8, 0.84], [42.0, 12.0, -0.6, 1.0]]:
		var sheet := TextureRect.new()
		sheet.texture = load(DOSSIER % "sheet")
		sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sheet.stretch_mode = TextureRect.STRETCH_SCALE
		sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
		sheet.offset_left = sh[0]
		sheet.offset_top = sh[1]
		sheet.offset_right = -sh[0]
		sheet.offset_bottom = -sh[1]
		sheet.rotation_degrees = sh[2]
		sheet.modulate = Color(sh[3], sh[3] * 0.98, sh[3] * 0.94)
		sheet.flip_h = sh[2] > 0.0
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.resized.connect(func(): sheet.pivot_offset = sheet.size / 2.0)
		parent.add_child(sheet)

## A full-screen dossier page: the desk, the torn sheet, and a column inside it.
## Used by the planner, report and dialogue screens (Duff, Nov 25: "Dossier look everywhere").
func _page() -> VBoxContainer:
	for side in ["left", "right", "top", "bottom"]:
		screen.add_theme_constant_override("margin_" + side, 0)
	var page := Control.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_child(page)
	_wall_and_sheets(page)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	keep_clear(margin, 58)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	page.add_child(margin)
	var col := _vbox(14)
	margin.add_child(col)
	return col


## A woodcut frame with something written into its blank screen (the TV studio or
## the phone in the report). `screen` is the blank area as fractions of the image.
func _framed(tex_path: String, screen: Rect2, inner: Control, height: int) -> AspectRatioContainer:
	var tex: Texture2D = load(tex_path)
	var arc := AspectRatioContainer.new()
	arc.ratio = float(tex.get_width()) / tex.get_height()
	arc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arc.custom_minimum_size = Vector2(0, height)
	var box := Control.new()
	arc.add_child(box)
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(t)
	var m := MarginContainer.new()
	m.anchor_left = screen.position.x
	m.anchor_top = screen.position.y
	m.anchor_right = screen.end.x
	m.anchor_bottom = screen.end.y
	m.clip_contents = true
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 6)
	box.add_child(m)
	m.add_child(inner)
	return arc


## Typewriter text (Special Elite), never under MIN_TEXT.
func _typed(text: String, size: int, col: Color, wrap := false) -> Label:
	var l := _label(text, size, col, wrap)
	# Poster type (M3): headlines are set in the poster face; small print stays on the typewriter.
	l.add_theme_font_override("font", Poster.FONT if size >= 24 else TYPE_FONT)
	return l


## A sheet of card or manila paper to put content on (pair with _on_desk for the tilt).
func _paper_panel(kind: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxTexture.new()
	sb.texture = load(DOSSIER % kind)
	sb.set_texture_margin_all(26)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 18
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	return p


## Restyles a Button as paper (card or manila) with ink text.
func _paper_button(b: Button, kind: String) -> void:
	var tex: Texture2D = load(DOSSIER % kind)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.set_texture_margin_all(10)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		sb.modulate_color = Color(0.86, 0.84, 0.8) if st == "pressed" else (Color(0.8, 0.78, 0.74, 0.7) if st == "disabled" else (Color(1, 0.97, 0.93) if st in ["hover", "focus"] else Color.WHITE))
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, C_INK)
	b.add_theme_color_override("font_disabled_color", C_INK_SOFT)
	b.add_theme_font_override("font", TYPE_FONT)


## An ink-stamp button in typewriter caps: outlined red (filled = red ink pad with
## paper letters, for the screen's main action).
func _ink_button(text: String, cb: Callable, filled: bool) -> Button:
	var b := _button(text, cb, 0)
	b.custom_minimum_size = Vector2(0, 72)
	Poster.button(b, filled, 28 if filled else 26)   # a printed block: flat ink, heavy capitals, a hard edge
	return b


func _round_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROUND_SHADER
	return m


func _commit(entry: Dictionary, choice: String) -> void:
	_close_overlay()
	entry.choice = choice
	var trial := plan.duplicate()
	trial[entry.op] = entry
	var err := Campaign.validate(s, trial.values())
	if err != "":
		show_district()
		message.text = err
		return
	_change_plan(trial)


## Takes on a changed plan once it is on disk (a killed app says no goodbye). If it can't be saved, the plan stays as it was, so
## the page shows what is really kept and the same tap can be tried again.
func _change_plan(changed: Dictionary) -> void:
	var was := plan
	plan = changed
	var kept := _save_plan()
	if not kept:
		plan = was
	show_district()
	if not kept:
		message.text = CANT_SAVE


# ---------- widgets ----------

func _teodor_status() -> String:
	var t: Dictionary = s.teodor
	match t.state:
		"unmet":
			return "you haven't met"
		"met":
			return "met, not with you yet" + (" (you know about the skimming)" if t.knows_skim else "")
		"ally":
			return "with you (%s)" % {"trust": "trusts you", "leverage": "blackmailed", "lie": "believes your promise"}[t.path]
		_:
			return "gone"


var holes := Vector2.ZERO   # what the phone took off the left and the right when the page was last laid out


func _look_for_hole() -> void:
	if not DistrictPage.holes(get_window()).is_equal_approx(holes):
		_reshape()


## The district pages fill the window, so they are laid out again when it changes shape. Every other page stretches by
## itself; its sides are measured again, and the title is fitted again.
func _reshape() -> void:
	holes = DistrictPage.holes(get_window())
	if opening != null:
		opening.clear_hole()
	for c in get_tree().get_nodes_in_group("keep_clear"):
		if is_ancestor_of(c) and (c != screen or screen.get_theme_constant("margin_left") > 0):   # a page that fills the glass set it to 0
			keep_clear(c, c.get_meta("keep_clear")[0], c.get_meta("keep_clear")[1])
	if on_title:
		_fit_title()
	var page := screen.get_node_or_null("page")
	if page == null or page.shape == DistrictPage.canvas_for(get_window(), true) and page.hole.is_equal_approx(holes):
		return
	_close_overlay()
	DistrictPage.open(self, page.id, false)


## A cast member's portrait: Yours follows the look you chose; recruits use their stand-in.
func face_of(name: String) -> String:
	if name == "You" and s != null:
		for look in Text.LOOKS:
			if look.id == str(s.hero.get("look", "duff")):
				return look.portrait
	if OP_FACES.has(name):
		return OP_FACES[name]
	for c in Data.cast():
		if (c.name == name or c.get("short", "") == name) and str(c.get("portrait", "")) != "":
			return str(c.portrait)
	return ""


## The recolour for a stand-in portrait (white for the painted cast).
func _tint_for(speaker_or_name: String) -> Color:
	for c in Data.cast():
		if str(c.get("short", c.name)).to_upper() == speaker_or_name.to_upper() or c.name == speaker_or_name:
			if str(c.get("portrait", "")).get_file().begins_with(str(c.id) + "_"):   # their own picture, not somebody else's
				return Color.WHITE
			if c.get("kind", "") in ["key", "cast"] and c.id != "teodor":
				var t: Array = c.get("tint", [1, 1, 1])
				return Color(float(t[0]), float(t[1]), float(t[2]))
	return Color.WHITE


## The Rail Yards weeks (the two-zone planner) or the city.
func in_yards() -> bool:
	return s == null or s.phase == "yards"


func cost_of(a: String) -> Dictionary:
	return Rules.ACTIONS.get(a, Campaign.ACTIONS.get(a, {"cash": 0, "supplies": 0})) if in_yards() else Campaign.ACTIONS.get(a, {"cash": 0, "supplies": 0, "parts": 0})


func zone_name(z: String) -> String:
	return str(Text.ZONE_NAMES.get(z, Data.district(z).get("name", z)))


## A planned job in a few words, for its row on the assignments list.
func entry_label(e: Dictionary) -> String:
	var who_name := str(Data.recruit(e.who).get("short", Data.recruit(e.who).get("name", e.who))) if e.get("who", "") != "" else ("Teodor" if e.action == "confess" else "")   # a yards plan names nobody: there is only him
	var txt: String = str(Text.JOBS.get(e.action, {"title": e.action}).title).replace("%s", who_name)
	if e.action == "op":
		txt = str(Data.mission(Campaign.next_op(s, e.zone)).get("name", "The operation"))
	if e.get("zone", "") != "":
		txt += " · " + zone_name(e.zone)
	if e.get("who", "") != "" and Campaign.is_ally(s, e.who) and e.action == "meet":
		txt = "Sit down with " + who_name
	var how: String = {"honest": "the truth", "blackmail": "leverage", "lie": "a promise", "around": "small talk", "fabricate": "forged"}.get(e.get("choice", ""), "")
	if how != "":
		txt += " · " + how
	return txt


func _overlay_box(title: String) -> VBoxContainer:
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	# A tap outside the sheet is a Cancel (Blitzo, build 75: "Recruit where?" stayed open). Every caller adds Cancel.
	dim.gui_input.connect(func(ev: InputEvent):
		if ev.is_canceled():
			return   # the phone took the touch back
		if (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
				or (ev is InputEventScreenTouch and not ev.pressed):
			_close_overlay())
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE   # let taps beside the sheet reach the dim
	overlay.add_child(center)
	# Dossier look (8.5 pass, Nov 26): the zone/choice question is a sheet on the desk, not a grey box.
	var p := _paper_panel("sheet")
	p.custom_minimum_size = Vector2(min(get_viewport_rect().size.x - 40, 980), 0)
	center.add_child(p)
	var scroll := ScrollContainer.new()
	var max_h: float = min(get_viewport_rect().size.y - 60, 640)
	scroll.custom_minimum_size = Vector2(0, max_h)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	var box := _vbox(10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(_typed(title.to_upper(), 26, C_INK, true))
	# Once the callers have filled it: the sheet is only as tall as its contents (no dead blank half), up to max_h.
	(func():
		if is_instance_valid(scroll):
			scroll.custom_minimum_size.y = min(max_h, box.get_combined_minimum_size().y + 4)).call_deferred()
	return box


func _overlay_cancel() -> Button:
	var b := _button("Cancel", _close_overlay, 0)
	b.add_theme_font_override("font", TYPE_FONT)
	_paper_button(b, "manila")
	return b


func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null


func _card_button(title: String, desc: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = title + "\n" + desc
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(440, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", TYPE_FONT)
	b.add_theme_font_size_override("font_size", _fs(22))
	_paper_button(b, "card")
	b.pressed.connect(cb)
	return b


func _button(text: String, cb: Callable, min_w: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 72)   # thumb-sized on a phone (standards/06)
	b.add_theme_font_size_override("font_size", _fs(24))
	b.pressed.connect(cb)
	return b


## A font size scaled by the TEXT SIZE setting (plain size when Settings isn't loaded, e.g. tests).
func _fs(size: int) -> int:
	var st := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
	return st.fs(size) if st else size


func _label(text: String, font_size: int, col: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", _fs(maxi(font_size, MIN_TEXT)))
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _panel(bg: Color, border := Color(0, 0, 0, 0), width := 0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _vbox(sep: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


func _hbox(sep: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## `least` pixels in from the side, or clear of the phone's camera hole.
func edge(least: float) -> float:
	return DistrictPage.edge(get_window(), least)


## Keeps this clear of the camera hole on these sides, and again whenever the window changes: a container's margins, or
## anything else's offsets.
func keep_clear(c: Control, least: float, sides := ["left", "right"]) -> void:
	c.set_meta("keep_clear", [least, sides])
	c.add_to_group("keep_clear")
	var e := edge(least)
	for side in sides:
		if c is MarginContainer:
			c.add_theme_constant_override("margin_" + side, ceili(e))
		else:
			c.set("offset_" + side, e if side == "left" else -e)


func _clear() -> void:
	_close_overlay()
	DistrictPage.fit_canvas(get_window(), false)
	on_title = false
	keep_clear(screen, 20)
	for side in ["top", "bottom"]:
		screen.add_theme_constant_override("margin_" + side, 20)
	for c in screen.get_children():
		screen.remove_child(c)
		c.queue_free()


func _backdrop(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(t)
	return t


## How liberated the district feels: drives the street behind the UI.
func _liberation() -> float:
	if not in_yards():
		return clampf(Campaign.taken(s) / 10.0, 0.0, 1.0)
	var avg := (int(s.zones.dorms.sentiment) + int(s.zones.depot.sentiment)) / 2.0
	return clampf((avg - 25.0) / 40.0, 0.0, 1.0)


func _set_backdrop(t: float) -> void:
	backdrop_free.modulate.a = t


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 22
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("232830")
	normal.border_color = C_LINE
	normal.set_border_width_all(1)
	normal.set_content_margin_all(12)
	var hover := normal.duplicate()
	hover.bg_color = Color("2e343e")
	var pressed := normal.duplicate()
	pressed.bg_color = C_ACCENT.darkened(0.4)
	var disabled := normal.duplicate()
	disabled.bg_color = Color("16191d")
	for st in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled], ["focus", hover]]:
		th.set_stylebox(st[0], "Button", st[1])
	th.set_color("font_color", "Button", C_FG)
	th.set_color("font_disabled_color", "Button", C_MUTED.darkened(0.3))
	th.set_font_size("font_size", "Button", 22)
	return th


# ---------- screenshots for review (-- --shots) ----------

func _take_shots() -> void:
	var dir := "res://docs/renders/ui"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	show_title()
	await _snap(dir + "/1_title.png")
	s = RunState.create(11)
	Rules.start_week(s)
	plan.clear()
	for e in Policies.careful_plan(s):
		plan[e.op] = e
	show_district()
	await _snap(dir + "/2_district.png")
	var page := screen.get_node("page")
	page.sheet(page.jobs[0])
	await _snap(dir + "/3_who_goes.png")
	_close_overlay()
	_end_week()
	if dlg_runner != null:
		_dialogue_step()  # past Teodor's first line, onto the scene proper
	await _snap(dir + "/4_dialogue.png")
	_dialogue_finish_fast()
	await _snap(dir + "/5_report.png")
	# White Flag (Nov 26): the Prisoners row after a Signal Box where two guards gave up.
	var keep: Dictionary = s.to_dict()
	var keep_report: Array[String] = s.report.duplicate()
	Rules.apply_mission(s, {"op": 0, "action": "signal_box", "zone": "", "choice": ""}, {"aired": true, "kills": 0,
		"defections": 0, "dead": [], "hurt": [], "out": ["You"], "prisoners": 2})
	show_report()
	await _snap("res://docs/renders/white_flag/5_report_prisoners.png")
	s = RunState.from_dict(keep)
	s.report = keep_report
	while not s.is_over():
		Rules.resolve_week(s, Policies.careful_plan(s))
	show_ending()
	await _snap(dir + "/6_ending.png")
	get_tree().quit()


func _snap(path: String) -> void:
	for i in range(4):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
