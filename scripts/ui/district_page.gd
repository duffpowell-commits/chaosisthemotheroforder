extends Control
## A district's own page, and the city map that leads to it (Dec 22, 2026; Duff: "Build all twelve").
## You go to a place, tap a job there, then tap who goes. What changes from place to place is the paper, the ink and
## how the page is laid out (district_looks.gd). What never changes: the week and what you have (top left), END THE WEEK
## (bottom right), the smaller jobs along the foot, two typefaces (Anton for names, buttons and numbers, Open Sans for
## sentences), red for us and slate for them.
## Pictures: assets/ui/districts, made by tools/districts (see its README). Words: Text.JOBS, data/district_words.json.

const Campaign = preload("res://scripts/sim/campaign.gd")
const Rules = preload("res://scripts/sim/rules.gd")
const RunState = preload("res://scripts/sim/run_state.gd")
const Data = preload("res://scripts/sim/data.gd")
const Text = preload("res://scripts/ui/text.gd")
const Sfx = preload("res://scripts/audio.gd")
const Palette = preload("res://scripts/ui/district_palette.gd")
const Looks = preload("res://scripts/ui/district_looks.gd")
const Ink = preload("res://scripts/ui/ink.gd")
const ANTON := preload("res://assets/fonts/Anton-Regular.ttf")
const ICON := "res://assets/ui/woodcut/icons/display/%s.png"
const ART := "res://assets/ui/districts/%s"
const RED := Palette.RED
const CREAM := Palette.CREAM
const SLATE := Palette.SLATE
const BLACK := Color("121010")
const BLOOD := Color("8c1810")          # red ink that still reads in a sentence on cream
const ICONS := {"aid": "action_aid", "expose": "action_expose", "recruit": "action_recruit", "scavenge": "action_scavenge",
	"listen": "action_listen", "lay_low": "action_lay_low", "diversion": "action_diversion", "see_teodor": "action_see_teodor",
	"signal_box": "tool_radio_call", "strike": "res_people", "confess": "action_see_teodor", "rally": "res_legitimacy",
	"seize": "tool_flashbang", "meet": "res_people", "op": "tool_radio_call", "safehouse": "action_lay_low"}
## Where each district's plate goes on the map picture (tools/districts/shoot_city.gd prints these).
const PLATES := {"brightwater": [0.1653, 0.411], "broadcast_hill": [0.3415, 0.3265], "chapel_hill": [0.1699, 0.7263],
	"continuity_square": [0.4262, 0.5371], "exchange": [0.4138, 0.4279], "foundry_flats": [0.5624, 0.8863],
	"harbor_gate": [0.6143, 0.5652], "kell": [0.6703, 0.4586], "lantern_row": [0.2571, 0.5232], "northgate": [0.6174, 0.3616],
	"rail_yards": [0.4886, 0.731], "saltmarket": [0.3497, 0.6387]}
const PIC := Vector2(1920, 864)
const ANYWHERE := ["scavenge", "lay_low", "safehouse"]   # jobs with no district of their own

var g                       # scripts/ui/game.gd
var s                       # the run
var id := ""                # this district, "" on the map
var pal := {}
var def := {}
var W := 1280.0
var H := 720.0
var L := 24.0               # left edge of what can be touched (clear of a phone's camera hole)
var R := 1256.0
var B := 608.0              # the page proper ends here; the foot (small jobs, END THE WEEK) is below it
var jobs: Array = []        # every job here this week, the likeliest first
var big: Array = []         # the three that get a card of their own
var state := "regime"       # regime / free / occupied
var known := false          # do we know how they feel
var old := false            # we did, but it was weeks ago
var support := 0           # as heard: about right when it isn't exact, -1 when nobody has listened
var exact := false
var sure := false          # it can be called ready, or not: Confirmed, or the rally is already on the page
var mood := ""
var toast: Control
var shape := Vector2i.ZERO   # the canvas this page was laid out for
var hole := Vector2.ZERO     # and what the phone took off its sides then
var misfits: Array[String] = []   # words too long for their box even at the smallest size (tools/district_check.gd)


# ---------- opening it ----------

## The canvas is as wide as the phone, so a long phone shows more of the place instead of black bars. The other screens
## start from 1280x720 and grow the same way (project.godot, stretch aspect "expand"; game.gd _clear puts it back).
static func canvas_for(win: Window, wide: bool) -> Vector2i:
	if not wide:
		return Vector2i(1280, 720)
	var a := clampf(float(win.size.x) / maxf(1.0, win.size.y), 4.0 / 3.0, 2.34)
	if win.size.x <= 64:
		a = 16.0 / 9.0    # no real window to measure (a headless run)
	return Vector2i(roundi(720 * a), 720) if a >= 16.0 / 9.0 else Vector2i(1280, roundi(1280 / a))


static func fit_canvas(win: Window, wide: bool) -> void:
	var base := canvas_for(win, wide)
	if win.content_scale_size != base:
		win.content_scale_size = base


static var hole_px := Vector2.ZERO   # tools/qol_check.gd: a camera hole this many pixels deep on the left, on the right

## What the phone takes off the left and the right (camera hole, rounded corners), in canvas units with a little air. All
## of it: a 50 px hole on an 844 px phone is 92 units, and stopping at 90 left words under it (Codex, Dec 24). Only a
## number no phone has, more than a fifth of the screen, is taken as a mistake.
static func holes(win: Window) -> Vector2:
	var px := hole_px
	if OS.has_feature("mobile") and win.size.x > 0:
		var safe := DisplayServer.get_display_safe_area()
		px = Vector2(safe.position.x, win.size.x - safe.end.x)
	var wide := win.get_visible_rect().size.x
	var out := Vector2.ZERO
	for side in 2:
		if px[side] > 0.0:
			out[side] = minf(px[side] * wide / maxf(1.0, win.size.x) + 8.0, wide * 0.2)
	return out


## How far words and buttons keep from the sides on every other screen: `least`, or past the camera hole. The same on
## both sides, so turning the phone round never puts the hole over a word.
static func edge(win: Window, least: float) -> float:
	var h := holes(win)
	return maxf(least, maxf(h.x, h.y))


static func open(game, district: String, rustle := true) -> void:
	if rustle:
		Sfx.fx("paper")
	game.place = district
	game.where = "city" if district == "" else ("district" if game.in_yards() else "district " + district)
	game._clear()
	for side in ["left", "right", "top", "bottom"]:
		game.screen.add_theme_constant_override("margin_" + side, 0)
	fit_canvas(game.get_window(), true)
	var p: Control = load("res://scripts/ui/district_page.gd").new()
	p.name = "page"
	p.g = game
	p.s = game.s
	p.id = district
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	game.screen.add_child(p)
	p._build()
	if not game.run_kept:
		game.message.text = game.RUN_NOT_SAVED


func _measure() -> void:
	var v := g.get_viewport_rect().size as Vector2
	W = v.x
	H = v.y
	hole = holes(g.get_window())   # keep clear of the camera hole and the rounded corners
	L = maxf(24.0, hole.x)
	R = W - maxf(24.0, hole.y)
	B = H - 112.0


func _build() -> void:
	_measure()
	shape = g.get_window().content_scale_size
	if id == "":
		_map()
		return
	pal = (Palette.PALETTE[id] as Dictionary).duplicate()
	for k in pal:
		if pal[k] is String:
			pal[k] = Color(pal[k])
	def = Data.district(id)
	_read()
	_backdrop()
	_top()
	Looks.draw(self)
	_foot()


## How this place stands, as far as you know it.
func _read() -> void:
	var r: Dictionary
	if g.in_yards():
		r = Rules.heard(s, g.zone)
	else:
		r = Campaign.heard(s, id)
		state = str(s.districts[id].status)
	mood = str(r.label)
	known = r.certainty != "Rumor"
	old = r.old
	exact = r.certainty == "Confirmed"
	sure = r.sure
	support = int(r.support)
	jobs = jobs_here(g, id)
	big = jobs.slice(0, 3)


# ---------- the jobs ----------

## Every job this district offers this week, the likeliest first. id "" gives the ones that belong nowhere.
static func jobs_here(game, district: String) -> Array:
	var run = game.s
	var acts: Array = Campaign.available_actions(run)
	var out := []
	var first: Array
	if district == "":
		for a in ANYWHERE:
			if a in acts:
				out.append(_job(game, a, "", ""))
		return out
	if game.in_yards():
		first = ["rally", "strike", "signal_box", "aid", "see_teodor", "listen", "expose", "recruit", "diversion", "confess", "scavenge", "lay_low", "seize"]
		for a in first:
			if a in acts:
				out.append(_job(game, a, game.zone if Rules.ACTIONS[a].zone else "", ""))
		return out
	var d: Dictionary = run.districts[district]
	var loose: bool = int(d.control) <= Campaign.RALLY_CONTROL
	var heard: bool = int(d.certainty) > 0 or run.flags.get("hindsight", false)
	first = (["rally"] if loose else []) + (["aid", "op"] if heard else ["aid", "listen"]) + ["meet", "op", "expose", "listen", "recruit", "diversion", "confess", "rally", "seize"]
	var done := {}
	for a in first:
		if done.has(a) or not a in acts:
			continue
		done[a] = true
		if Campaign.ACTIONS[a].get("who", false):
			for who in (Campaign.meetable(run) if a == "meet" else Campaign.confessable(run)):
				if str(Data.recruit(who).get("home", "")) == district:
					out.append(_job(game, a, "", who))
		elif district in Campaign.targets(run, a):
			out.append(_job(game, a, district, ""))
	return out


static func _job(game, a: String, zone: String, who: String) -> Dictionary:
	var run = game.s
	var w: Dictionary = Text.JOBS[a]
	var j := {"action": a, "zone": zone, "person": who, "key": a + ("_" + who if who != "" else ""), "icon": ICONS.get(a, "res_people"),
		"title": str(w.title), "short": str(w.short), "fx": str(w.fx), "say": str(w.say), "note": "", "cost": "", "short_of": "", "movers": [], "ops": []}
	if who != "":
		var c: Dictionary = Data.recruit(who)
		var nm := str(c.get("short", c.get("name", who)))
		j.title = j.title.replace("%s", nm)
		j.say = str(j.say).replace("%s", str(c.get("name", nm)))
		if a == "meet":
			j.short = nm
			if Campaign.is_ally(run, who):
				j.title = "Sit down with " + nm
				j.fx = "Takes the edge off"
				j.say = "%s is %s. An hour of listening helps. Won't stand for: %s." % [nm, Campaign.strain_word(Campaign.strain_of(run, who)),
					", ".join((c.get("breaks_with", []) as Array).map(func(m): return str(Data.row("ledger", "methods", str(m)).get("title", m)).to_lower()))]
			else:
				j.say = "%s %s" % [str(c.get("line", "")), str(j.say)]
				j.fx = "You haven't met"
				if Campaign.rec(run, who).get("state", "") == "met":
					j.fx = "Met. Not with you yet" if not Campaign.trust_ok(run, who) else "Met. Ready to hear it"
					j.say += " You've met." + (" You know what they hide." if Campaign.knows(run, who) else "")
	if a == "op":
		var m: Dictionary = Data.mission(Campaign.next_op(run, zone))
		j.title = str(m.get("name", "The operation"))
		var guards := Campaign.mission_guards(run, zone, m)
		j.fx = "A real fight\nAbout %d guards" % guards
		j.say = "About %d guards this week. Whoever you pick leads it, and up to %d go: anyone without another job." % [guards, Campaign.SQUAD_MAX]
		if bool(m.get("final", false)):   # the rule, always said (never the hidden number): Ready or occupier
			j.say += " This is the takeover. If they aren't ready once the march has landed (%d, and the march adds %d), you hold it as an occupier, and the Ledger calls that a coup." % [
				Campaign.READY_AT, int(m.get("reward", {}).get("support", 15))]
		else:
			j.say += " Win it and their hold here breaks, so a rally can work."
	elif a == "confess" and who == "":   # the yards weeks: there is only Teodor
		j.title = j.title.replace("%s", "Teodor")
	elif a == "rally" and zone == "":
		match Rules.rally_ending(run):
			"occupiers":
				j.fx = "Yours, but by force"
				j.say = "Too many died to get here. As it stands they'd fill the yards, and you'd hold them as an occupier. That goes in the Ledger."
			"":
				j.fx = "It would be crushed"
				j.say = "As it stands, the rally gets broken up. " + ("They've seen the footage, but not enough people trust you yet. Raise Legitimacy, or have Teodor call the strike." if run.broadcast_aired \
					else "Nobody has seen proof. Air the footage from the Signal Box first.")
			_:
				j.fx = "The yards go free"
				j.say = "They're ready, and they've seen the footage. Fill the yards."
	elif a == "signal_box":
		j.say = "Get in, air the raid footage, get out. Whoever you pick leads it, and up to %d go: anyone without another job." % Campaign.SQUAD_MAX
	elif a == "rally" and zone != "" and int(run.districts[zone].control) > Campaign.RALLY_CONTROL:
		j.fx = "It would be crushed"
		j.say = "They still hold this place tight. Run the operation here first, or the rally gets broken up."
	elif a == "rally":
		j.say = "Fill the streets, and this place is free."
	elif a == "recruit" and zone != "" and not game.in_yards() and Campaign.sentiment_state(int(run.districts[zone].support)) in ["Sympathetic", "Ready"] and int(run.districts[zone].certainty) > 0:
		j.fx = "+2 of us, +1 heat"
	if a in ["meet", "see_teodor", "confess"]:
		j.say = str(j.say) + " Whoever goes sets it up. You do the talking."
	for e in game.plan.values():
		if e.action == a and str(e.get("zone", "")) == zone and str(e.get("who", "")) == who:
			j.ops.append(int(e.op))
	_money(game, j)
	var home := zone if run.districts.has(zone) else (str(Data.recruit(who).get("home", "")) if who != "" else ("rail_yards" if game.in_yards() else ""))
	if home != "" and not (who != "" and Campaign.is_ally(run, who)):
		j.note = str(Data.table("district_words").get(home, {}).get(a, ""))
	return j


## What a job costs, and who could still be sent. Moving someone here gives back what the job they had was going to cost,
## so "not enough" is only true when nobody can be moved to pay for it. `movers`: the only people who could go, when
## what's left won't pay for a fresh pair of hands.
static func _money(game, j: Dictionary) -> void:
	var run = game.s
	var cost: Dictionary = game.cost_of(j.action)
	var left := {}
	var bits: Array[String] = []
	for k in ["cash", "supplies", "parts"]:
		left[k] = int(run.get(k))
		for e in game.plan.values():
			left[k] -= int(game.cost_of(e.action).get(k, 0))
		if int(cost.get(k, 0)) > 0:
			bits.append("%d %s" % [int(cost[k]), k])
			if left[k] < int(cost[k]):
				j.short_of = k
	j.cost = " and ".join(bits)
	if j.short_of == "":
		return
	for e in game.plan.values():
		if not int(e.op) in j.ops and left.keys().all(func(k): return left[k] + int(game.cost_of(e.action).get(k, 0)) >= int(cost.get(k, 0))):
			j.movers.append(int(e.op))


## The warning that goes with it, "" when there is nothing to warn about. On the card only a dead end is worth saying.
func short_line(j: Dictionary, on_card: bool) -> String:
	if j.short_of == "" or (on_card and not (j.movers.is_empty() and j.ops.is_empty())):
		return ""
	if not j.movers.is_empty():
		return "Only %s can go, by leaving the job they have." % " or ".join(j.movers.map(func(i): return str(s.operatives[i].name)))
	return "Not enough %s" % j.short_of + (" to send anyone else." if not j.ops.is_empty() else ("" if on_card else "."))


## The line under a job's name: what it does and what it costs.
func fx_line(j: Dictionary) -> String:
	var t := str(j.fx)
	if j.cost != "":
		t += "\nCosts " + str(j.cost)
	return t


# ---------- pieces every page is made of ----------

func ink(par: Node = self) -> Ink:
	var k := Ink.new()
	par.add_child(k)
	return k


func at(pos: Vector2, rot: float, par: Node = self) -> Control:
	var c := Control.new()
	c.position = pos
	c.rotation_degrees = rot
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	par.add_child(c)
	return c


## Words in a box, as large as asked (times the TEXT SIZE setting) or as large as fits.
func words(par: Node, t: String, size: int, col: Color, r: Rect2, o := {}) -> Label:
	var head: bool = o.get("head", false)
	var font: Font = ANTON
	if not head:
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = 0.4
		font = f
	elif o.has("spread"):
		var f := FontVariation.new()
		f.base_font = ANTON
		f.spacing_glyph = o.spread
		font = f
	var wrap: bool = o.get("wrap", not head)
	var least: int = o.get("tiny", 18)   # nothing you have to read is smaller; `tiny` is for scenery (a flyer's strips)
	var gap := -4 if not head else -8
	var sz: int = maxi(least, g._fs(size))
	while true:
		var m := font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x if wrap else -1.0, sz)
		var lines := roundi(m.y / font.get_height(sz))
		var longest := 0.0
		for word in t.replace("\n", " ").split(" "):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x)
		var tall := m.y + (lines - 1) * gap - (font.get_height(sz) * 0.24 if head else 0.0)
		if (m.x if not wrap else longest) <= r.size.x and tall <= r.size.y + 1.0:
			break
		if sz <= least:
			if not o.has("tiny"):
				misfits.append("'%s' (%d px, %d of %d wide, %d of %d tall)" % [t.left(40).replace("\n", " / "), sz, int(m.x if not wrap else longest), int(r.size.x), int(tall), int(r.size.y)])
			break
		sz -= 1
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", gap)
	if o.has("edge"):
		l.add_theme_constant_override("outline_size", 9)
		l.add_theme_color_override("font_outline_color", o.edge)
	if o.has("tiny"):
		l.set_meta("scenery", true)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = o.get("align", HORIZONTAL_ALIGNMENT_LEFT)
	l.vertical_alignment = o.get("valign", VERTICAL_ALIGNMENT_CENTER if head else VERTICAL_ALIGNMENT_TOP)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	par.add_child(l)
	l.position = r.position
	l.size = r.size
	l.text = t   # last: the box is its real width by now, so the lines break where they were measured
	if l.size.y > r.size.y and head:   # Anton stands tall in its line: keep it on the box's middle
		l.position.y -= (l.size.y - r.size.y) / 2.0
	return l


func head(par: Node, t: String, size: int, col: Color, r: Rect2, o := {}) -> Label:
	o["head"] = true
	return words(par, t.to_upper(), size, col, r, o)


func pic(par: Node, n: String, r: Rect2, tint := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(n if n.begins_with("res://") else ICON % n)
	if not n.begins_with("res://"):
		t.material = g._round_mat()   # the woodcut icons are cut round
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = tint
	par.add_child(t)
	t.position = r.position
	t.size = r.size
	return t


## Somebody's face, cut in this page's ink; a big initial for the ones nobody has drawn.
func face(par: Node, op: int, r: Rect2, paper := CREAM, line := BLACK, w := 4.0) -> void:
	var o: Dictionary = s.operatives[op]
	var k := ink(par)
	k.box(r, paper)
	var src: String = g.face_of(str(o.name))
	var cut := ART % ("faces/%s.png" % src.get_file().get_basename())
	if src != "" and ResourceLoader.exists(cut):
		pic(par, cut, r, BLACK)
	else:
		head(par, str(o.name).left(1), int(r.size.y * 0.62), BLACK, r, {"align": HORIZONTAL_ALIGNMENT_CENTER})
	var e := ink(par)
	e.box(r, Color.TRANSPARENT, line, w)


## Who goes on this job: an empty frame that asks, or their faces.
func who(par: Node, j: Dictionary, r: Rect2, col: Color, paper := CREAM) -> void:
	var a := minf(r.size.x, r.size.y)
	var named := r.size.y >= r.size.x + 20.0
	var sq := Rect2(r.position + Vector2((r.size.x - a) / 2.0, 0 if named else (r.size.y - a) / 2.0), Vector2(a, a))
	if (j.ops as Array).is_empty():
		var k := ink(par)
		k.box(sq, Color(paper, 0.55))
		var n := 5
		for i in n:   # dashes round the frame
			var t := (i + 0.18) / n
			var u := (i + 0.82) / n
			for e in [[Vector2(t, 0), Vector2(u, 0)], [Vector2(t, 1), Vector2(u, 1)], [Vector2(0, t), Vector2(0, u)], [Vector2(1, t), Vector2(1, u)]]:
				k.seg(sq.position + e[0] * a, sq.position + e[1] * a, col, 3.0)
		var c := sq.get_center()
		var up := a * 0.12 if a >= 60.0 else 0.0
		k.seg(c - Vector2(a * 0.15, up), c + Vector2(a * 0.15, -up), col, 5.0)
		k.seg(c - Vector2(0, a * 0.15 + up), c + Vector2(0, a * 0.15 - up), col, 5.0)
		if a >= 60.0:
			head(par, "Who?", 20, col, Rect2(sq.position + Vector2(0, a - 30), Vector2(a, 26)), {"align": HORIZONTAL_ALIGNMENT_CENTER})
		return
	var many := (j.ops as Array).size()
	var f := a if many == 1 else a * 0.72
	for i in mini(many, 3):
		var off := Vector2.ZERO if many == 1 else Vector2(1, 1) * ((a - f) * i / maxf(1.0, mini(many, 3) - 1.0))
		face(par, j.ops[i], Rect2(sq.position + off, Vector2(f, f)), CREAM, RED, 5.0)
	if named:
		var nm: String = str(s.operatives[j.ops[0]].name) if many == 1 else "%d go" % many
		head(par, nm, 21, col, Rect2(Vector2(r.position.x - 8, sq.end.y + 1), Vector2(r.size.x + 16, 26)), {"align": HORIZONTAL_ALIGNMENT_CENTER})


## A button with nothing of its own to show: the page draws what it looks like.
func tap(par: Node, r: Rect2, nm: String, said: String, cb: Callable, rot := 0.0) -> Button:
	var b := Button.new()
	b.name = nm
	b.tooltip_text = said
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	par.add_child(b)
	b.position = r.position
	b.size = r.size
	b.pivot_offset = r.size / 2.0
	b.rotation_degrees = rot
	b.pressed.connect(cb)
	b.button_down.connect(func(): b.scale = Vector2(0.97, 0.97))
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	return b


## One of the three big jobs. `frame(ink, size, job)` draws what it is printed on; `o` says where things go on it.
func card(i: int, r: Rect2, rot: float, frame: Callable, o: Dictionary) -> Button:
	if i >= big.size():
		return null
	var j: Dictionary = big[i]
	var b := tap(self, r, "job_" + str(j.key), str(j.title), func(): sheet(j), rot)
	frame.call(ink(b), r.size, j)
	var col: Color = o.get("col", pal.ink)
	var al: int = o.get("align", HORIZONTAL_ALIGNMENT_LEFT)
	if o.has("icon"):
		pic(b, j.icon, o.icon)
	if o.has("name"):
		head(b, j.title, o.get("name_size", 30), o.get("name_col", col), o.name, {"align": al, "wrap": true})
	if o.has("fx"):
		var warn := short_line(j, true)
		words(b, fx_line(j) if warn == "" else "%s\n%s" % [j.fx, warn], o.get("fx_size", 20), o.get("fx_col", BLOOD), o.fx, {"align": al, "valign": o.get("fx_valign", VERTICAL_ALIGNMENT_TOP)})
	if o.has("note") and j.note != "":
		words(b, j.note, o.get("note_size", 19), o.get("note_col", col), o.note, {"align": al})
	if o.has("who"):
		who(b, j, o.who, o.get("who_col", col), o.get("who_paper", CREAM))
	return b


## Where things go on a card that is wider than it is tall, and on one that is taller than it is wide.
func lying(sz: Vector2, left := 0.0, right := 0.0) -> Dictionary:
	var x := left + 116.0
	var w := sz.x - x - right - 118.0
	return {"icon": Rect2(left + 14, sz.y / 2 - 45, 90, 90), "name": Rect2(x, 8, w, 42), "fx": Rect2(x, 52, w, 54), "note": Rect2(x, 108, w, sz.y - 112),
		"who": Rect2(sz.x - right - 106, 10, 92, sz.y - 20)}


## Ten things in a row that say how many of them are with you. `one(ink, centre, i, lit)` draws each. Lit ones are ours;
## a red line stands where they're ready. Unknown until you listen.
func meter(par: Node, from: Vector2, step: Vector2, one: Callable, mark := 26.0) -> void:
	var k := ink(par)
	for i in 10:
		one.call(k, from + step * i, i, known and support >= (i + 1) * 10)
	var m := from + step * 5.5
	var across := step.orthogonal().normalized() * mark
	k.seg(m - across, m + across, RED, 5.0)


## What the row of ten means, in words.
func count_line() -> String:
	if not known:
		return "That's old news. Listen again." if old else "Nobody knows. Listen in."
	var n := "%s%d of 100." % ["" if exact else "~", support]
	if support < Campaign.READY_AT:
		return n + " Ready at %d." % Campaign.READY_AT
	return n + (" Ready." if sure else " Can't be sure.")   # heard, not confirmed: one in five of these is wrong, and next week's listen is no surer


## Patrols, the operation still to run, the person who could bring the place: one short paragraph.
func facts() -> String:
	var out: Array[String] = []
	var eyes := int(Rules.reading(s, g.zone).attention) if g.in_yards() else int(Campaign.reading(s, id).attention)
	out.append("Patrols: %s." % ("unknown" if eyes < 0 else ("none" if eyes == 0 else str(eyes))))
	if g.in_yards():
		if not s.broadcast_aired:
			out.append("The raid footage hasn't aired.")
		out.append({"unmet": "You haven't met the foreman.", "met": "Teodor isn't with you yet.", "ally": "Teodor's with you."}.get(str(s.teodor.state), "Teodor's gone."))
		return " ".join(out)
	var op := Campaign.next_op(s, id)
	if op != "":
		out.append("To do: %s, then a rally." % str(Data.mission(op).get("name", op)))
	elif not sure:
		out.append("Their hold is broken.")   # what's left to do depends on something you'd have to listen for
	elif support < Campaign.READY_AT:
		out.append("Their hold is broken. Win people over, then rally.")
	else:
		out.append("Call the rally.")
	return " ".join(out)


## Their name for how a place feels about you.
func mood_line() -> String:
	return Text.mood_line(mood, sure or not known)


## The note that goes with this week, pinned to the page. False when there is none.
func lesson(r: Rect2) -> bool:
	var n: String = Campaign.lesson(s)
	if n == "" or not Text.LESSONS.has(n):
		return false
	var c := at(r.position, 0)
	c.name = "lesson"
	var k := ink(c)
	k.box(Rect2(7, 8, r.size.x, r.size.y), Color(BLACK, 0.6))
	k.box(Rect2(Vector2.ZERO, r.size), CREAM, RED, 5.0)
	var note: Dictionary = Text.note(s, n)
	# Whoever wrote it, beside it. Nobody signs a note once they're gone.
	var from := 16.0
	for i in s.operatives.size():
		if str(s.operatives[i].name) == str(note.get("by", "")) and not s.operatives[i].dead:
			face(c, i, Rect2(11, 12, 50, 50), CREAM, RED, 3.0)
			from = 70.0
	head(c, str(note.title), 24, RED, Rect2(from, 8, r.size.x - from - 14, 32))
	words(c, str(note.text), 20, BLACK, Rect2(from, 39, r.size.x - from - 10, r.size.y - 45))
	return true


# ---------- what never changes ----------

func _backdrop() -> void:
	var under := ColorRect.new()
	under.color = pal.sky
	under.size = Vector2(W, H)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)
	var k := maxf(W / PIC.x, H / PIC.y)
	var sz := PIC * k
	var t := pic(self, ART % ("%s_%s.webp" % [id, "free" if state == "free" else "theirs"]), Rect2(Vector2((W - sz.x) * float(Looks.FOCUS.get(id, 0.3)), (H - sz.y) / 2.0), sz))
	t.name = "place"
	if state == "occupied":   # the same fences and the same guards. They're yours now.
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/district_held.gdshader")
		t.material = m


func _top() -> void:
	var bar := at(Vector2(L, 16), 0)
	bar.name = "top_bar"
	var k := ink(bar)
	k.box(Rect2(0, 0, 146, 52), RED, BLACK, 4.0, 8.0)
	head(bar, "Week %d%s" % [s.week, " / %d" % RunState.MAX_WEEKS if g.in_yards() else ""], 28, CREAM, Rect2(10, 2, 136, 48), {"align": HORIZONTAL_ALIGNMENT_CENTER})
	var x := 168.0
	for r in [["res_heat", s.heat], ["res_cash", s.cash], ["res_supplies", s.supplies], ["res_parts", s.parts], ["res_legitimacy", s.legitimacy]]:
		k.box(Rect2(x, 0, 48, 52), CREAM, BLACK, 4.0)
		pic(bar, r[0], Rect2(x + 4, 6, 40, 40))
		var hot: bool = r[0] == "res_heat" and int(r[1]) >= 7
		head(bar, str(r[1]), 27, CREAM if not hot else Color("ff8a78"), Rect2(x + 53, 2, 34, 48), {"edge": BLACK})
		x += 88.0 if W >= 1420.0 else 78.0
	var ask := tap(bar, Rect2(168, -6, x - 168 - 6, 64), "what_you_have", "What you have", _explain)
	ask.set_meta("wide", true)


func _explain() -> void:
	var box := plain_sheet("What you have")
	for r in [["res_heat", "Heat %d of 9: %s" % [s.heat, Text.heat_label(s.heat).to_lower()], "How badly they want you. At 9 they come. Lay low to cool it."],
			["res_cash", "Cash %d" % s.cash, "Posters and signal fires cost it."], ["res_supplies", "Supplies %d" % s.supplies, "Food and medicine. Feeding people takes 2."],
			["res_parts", "Parts %d" % s.parts, "A bolt hole takes 2."], ["res_legitimacy", "Legitimacy %d" % s.legitimacy, "Why anyone should listen to you. The endings remember it."]]:
		var row: HBoxContainer = g._hbox(14)
		box.add_child(row)
		var h := Control.new()
		h.custom_minimum_size = Vector2(60, 60)
		row.add_child(h)
		pic(h, r[0], Rect2(0, 0, 60, 60))
		var l: Label = g._label("%s. %s" % [r[1], r[2]], 22, BLACK, true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	box.add_child(block("Back", g._close_overlay, false))


## One job per ready person, up to the weekly cap. Injuries and losses can leave fewer hands.
func _job_limit() -> int:
	return mini(Campaign.max_actions(s), s.ready_operatives().size())


## The foot of every page: back to the map, the smaller jobs, END THE WEEK.
func _foot() -> void:
	var x := L
	if not g.in_yards():
		if id != "":
			foot_button(Rect2(x, H - 96, 112, 80), "to_map", "The city", "", func(): open(g, ""), true)
			x += 124.0
	var rest: Array = jobs.slice(3) if id != "" else jobs
	var room := R - 300.0 - x
	var step := minf(126.0, room / maxf(1.0, rest.size()))
	for j in rest:
		foot_button(Rect2(x, H - 96, step - 8, 80), "job_" + str(j.key), str(j.short), str(j.icon), func(): sheet(j), false, j)
		x += step
	var end := Button.new()
	end.name = "end_week"
	end.text = "END THE WEEK"
	g.Poster.button(end, true, 34)
	end.focus_mode = Control.FOCUS_NONE
	add_child(end)
	end.position = Vector2(R - 286, H - 100)
	end.size = Vector2(286, 84)
	end.pressed.connect(g._end_week)
	var n: int = g.plan.size()
	var limit := _job_limit()
	var count := "%d of %d jobs set" % [n, limit] if n > 0 else ("Nobody has a job yet" if limit else "Nobody available")
	head(end, count, 18, CREAM, Rect2(8, 50, 262, 24), {"align": HORIZONTAL_ALIGNMENT_CENTER})
	for st in ["normal", "hover", "pressed", "focus"]:
		(end.get_theme_stylebox(st) as StyleBoxFlat).content_margin_bottom = 34
		(end.get_theme_stylebox(st) as StyleBoxFlat).content_margin_top = 0
	# What went wrong, if something did (game.gd writes g.message).
	toast = at(Vector2(R - 520, H - 164), 0)
	toast.name = "toast"
	ink(toast).box(Rect2(0, 0, 520, 52), BLACK, RED, 4.0)
	g.message = words(toast, "", 21, CREAM, Rect2(14, 6, 492, 40), {"valign": VERTICAL_ALIGNMENT_CENTER})
	toast.visible = false


func foot_button(r: Rect2, nm: String, label: String, icon: String, cb: Callable, solid := false, j := {}) -> Button:
	var b := tap(self, r, nm, label, cb)
	var k := ink(b)
	k.box(Rect2(5, 6, r.size.x, r.size.y), Color(BLACK, 0.55))
	k.box(Rect2(Vector2.ZERO, r.size), BLACK if solid else CREAM, CREAM if solid else BLACK, 3.0)
	if solid:
		for i in 5:   # a little city
			var h: float = [20, 32, 26, 38, 22][i]
			k.box(Rect2(r.size.x / 2 - 38 + i * 15.5, 48 - h, 13, h), CREAM if i != 3 else RED)
		head(b, label, 20, CREAM, Rect2(2, 50, r.size.x - 4, 28), {"align": HORIZONTAL_ALIGNMENT_CENTER})
		return b
	if j.has("ops") and not (j.ops as Array).is_empty():
		var n := mini(2, (j.ops as Array).size())
		for i in n:
			face(b, j.ops[i], Rect2(r.size.x / 2 - 23 * n + i * 46, 4, 46, 46), CREAM, RED, 4.0)
	else:
		pic(b, icon, Rect2(r.size.x / 2 - 23, 4, 46, 46))
	head(b, label, 20, BLACK, Rect2(2, 50, r.size.x - 4, 28), {"align": HORIZONTAL_ALIGNMENT_CENTER})
	return b


func _process(_dt: float) -> void:
	if toast != null and g.message != null and is_instance_valid(g.message):
		toast.visible = g.message.text != ""


# ---------- the job sheet: what it is, and who goes ----------

## A poster sheet over the page; returns the box to fill. A tap beside it closes it.
func plain_sheet(title: String) -> VBoxContainer:
	return poster_box(g, title)


static func poster_box(game, title: String) -> VBoxContainer:
	game._close_overlay()
	game.overlay = Control.new()
	game.overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	game.add_child(game.overlay)
	_dim(game)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.overlay.add_child(center)
	var p: PanelContainer = game.Poster.card(CREAM, BLACK)
	var room: Vector2 = game.get_viewport_rect().size
	p.custom_minimum_size = Vector2(minf(room.x - 48, 940), 0)
	center.add_child(p)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	var box: VBoxContainer = game._vbox(12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var t: Label = game.Poster.title(title, game._fs(34), BLACK, Color(0, 0, 0, 0), true)
	box.add_child(t)
	var most := room.y - 90.0
	scroll.custom_minimum_size.y = most
	var fit := func():   # again whenever a line wraps: measured once, before the width was known, a short sheet stayed tall
		if is_instance_valid(scroll):
			scroll.custom_minimum_size.y = minf(most, box.get_combined_minimum_size().y + 4)
	box.minimum_size_changed.connect(fit)
	fit.call_deferred()
	return box


static func _dim(game) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev.is_canceled():
			return   # the phone took the touch back
		if (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
				or (ev is InputEventScreenTouch and not ev.pressed):
			game._close_overlay())
	game.overlay.add_child(dim)


func block(text: String, cb: Callable, filled := true) -> Button:
	return poster_button(g, text, cb, filled)


static func poster_button(game, text: String, cb: Callable, filled := true, size := 28) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.custom_minimum_size = Vector2(150, 68)
	game.Poster.button(b, filled, game._fs(size))
	b.pressed.connect(cb)
	return b


## A choice on a poster sheet: a name and a line about it.
static func poster_choice(game, title: String, desc: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 92)
	b.tooltip_text = title
	b.pressed.connect(cb)
	game.Poster.button(b, false, 24)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [["left", 18], ["right", 22], ["top", 8], ["bottom", 14]]:
		pad.add_theme_constant_override("margin_" + side[0], side[1])
	b.add_child(pad)
	var v: VBoxContainer = game._vbox(0)
	pad.add_child(v)
	v.add_child(game.Poster.title(title, game._fs(25), BLACK, Color(0, 0, 0, 0), true))
	v.add_child(game._label(desc, 20, BLOOD, true))
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game._mouse_through(pad)
	var fit := func(): b.custom_minimum_size.y = maxf(92.0, pad.get_combined_minimum_size().y)
	pad.minimum_size_changed.connect(fit)
	fit.call_deferred()
	return b


## What this job is, and everyone who could do it. Tap a face and they're going.
func sheet(j: Dictionary) -> void:
	g._close_overlay()
	Sfx.fx("paper", -6.0)
	var o := Control.new()
	o.name = "who_goes"
	o.set_meta("job", [j.key, j.zone])   # which job this sheet is for (tools/district_check.gd)
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.overlay = o
	g.add_child(o)
	_dim(g)
	var m := Rect2(maxf(L, (W - 1300) / 2), 28, minf(R - L, 1300), minf(H - 56, 760))
	m.position.y = (H - m.size.y) / 2
	var paper := Control.new()
	paper.position = m.position
	paper.size = m.size
	paper.mouse_filter = Control.MOUSE_FILTER_STOP
	o.add_child(paper)
	var accent: Color = pal.get("accent", RED)
	var k := ink(paper)
	k.box(Rect2(Vector2(10, 12), m.size), Color(BLACK, 0.7))
	k.box(Rect2(Vector2.ZERO, m.size), CREAM, BLACK, 5.0)
	k.box(Rect2(0, 0, 400, m.size.y), accent, BLACK, 5.0)
	# Left: the job.
	k.disc(Vector2(200, 82), 64, CREAM, BLACK, 5.0)
	pic(paper, j.icon, Rect2(152, 34, 96, 96))
	var on := BLACK if accent.get_luminance() > 0.16 else CREAM
	head(paper, j.title, 44, on, Rect2(20, 150, 360, 84), {"align": HORIZONTAL_ALIGNMENT_CENTER, "wrap": true})
	k.box(Rect2(20, 242, 360, m.size.y - 242 - 98), CREAM, BLACK, 4.0)
	var warn := short_line(j, false)
	var line := str(j.fx).trim_suffix(".") + "." + (" Costs %s." % j.cost if j.cost != "" else "") + (" " + warn if warn != "" else "")
	line = line.replace("\n", ". ")
	var top := words(paper, line, 21, BLOOD, Rect2(36, 254, 328, 84))
	var y := 254.0 + top.get_line_count() * (top.get_line_height() - 2) + 10
	words(paper, j.say, 20, BLACK, Rect2(36, y, 328, m.size.y - y - 108))
	var back := block("Back", g._close_overlay, false)
	back.name = "back"
	paper.add_child(back)
	back.position = Vector2(20, m.size.y - 86)
	back.size = Vector2(360, 70)
	# Right: who.
	var used: int = g.plan.size()
	var most: int = _job_limit()
	head(paper, "Who goes?" if j.action not in ["op", "signal_box"] else "Who leads it?", 40, BLACK, Rect2(424, 14, 420, 56))
	var left: int = most - used
	var status := "%d left to give this week." % left if left > 0 else "All jobs set. Tap to move or undo."
	words(paper, "One job each. " + status if most > 0 else "Nobody is available this week.", 20, BLACK, Rect2(424, 70, m.size.x - 448, 30))
	var sc := ScrollContainer.new()
	sc.position = Vector2(420, 106)
	sc.size = Vector2(m.size.x - 436, m.size.y - 122)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(sc)
	var ready: Array = s.ready_operatives()
	var people := ready.duplicate()
	for i in s.operatives.size():
		if not i in ready and not s.operatives[i].dead and int(s.operatives[i].out_weeks) > 0:
			people.append(i)
	# A small cell gets big faces; twelve people still fit, in rows that scroll.
	var most_across := maxi(3, int(sc.size.x / 200.0))
	var cols := clampi(people.size(), 3, most_across)
	var rows := ceili(people.size() / float(cols))
	var tw := (sc.size.x - 14.0) / cols
	var th := clampf((sc.size.y - 6.0) / rows, 200.0, 330.0)
	var field := Control.new()
	field.custom_minimum_size = Vector2(tw * cols, th * ceilf(people.size() / float(cols)))
	sc.add_child(field)
	for n in people.size():
		var i: int = people[n]
		var who_: Dictionary = s.operatives[i]
		var here: bool = i in j.ops
		var hurt: bool = not i in ready
		var busy: bool = g.plan.has(i) and not here
		var full: bool = left <= 0 and not g.plan.has(i)
		var r := Rect2((n % cols) * tw + 4, (n / cols) * th + 4, tw - 10, th - 10)
		var b := tap(field, r, "who_%d" % i, str(who_.name), func(): _send(j, i, here))
		var q := ink(b)
		q.box(Rect2(5, 6, r.size.x - 4, r.size.y - 4), Color(BLACK, 0.45))
		q.box(Rect2(0, 0, r.size.x - 4, r.size.y - 4), RED if here else Color("fbf6e6"), BLACK, 4.0)
		var a := clampf(minf(th - 108.0, r.size.x - 24.0), 96.0, 210.0) if rows == 1 or th > 230.0 else 96.0
		face(b, i, Rect2(10, 10, a, a), CREAM, BLACK, 3.0)
		var ink_c := CREAM if here else BLACK
		head(b, str(who_.name), 25, ink_c, Rect2(8, a + 12, r.size.x - 20, 30))
		var cls: String = Campaign.cls_of(s, i)
		var sub: String = "Going. Tap to undo" if here else ("Out %d more week%s" % [who_.out_weeks, "" if int(who_.out_weeks) == 1 else "s"] if hurt \
			else ("On: " + g.entry_label(g.plan[i]).get_slice(" · ", 0) if busy else ("No jobs left" if full else (cls.capitalize() if cls != "" else "Free"))))
		var beside: bool = r.size.x - a > 100.0   # room next to the face for a word
		if busy and not beside:
			sub += ". Tap to move"
		words(b, sub, 18, ink_c if here else (BLOOD if busy or hurt else BLACK), Rect2(8, a + 40, r.size.x - 20, r.size.y - a - 46))
		if busy and beside:
			words(b, "Tap to move", 18, BLACK, Rect2(a + 16, 12, r.size.x - a - 26, 60))
		b.disabled = hurt or full
		if b.disabled:
			b.modulate = Color(1, 1, 1, 0.5)


func _send(j: Dictionary, op: int, off: bool) -> void:
	g._close_overlay()
	if off:
		var fewer: Dictionary = g.plan.duplicate()
		fewer.erase(op)
		g._change_plan(fewer)
		return
	var e := {"action": j.action, "op": op, "zone": j.zone, "choice": "", "who": j.person}
	if g.in_yards():
		e.erase("who")
		g._commit(e, "")
	elif j.person != "":
		g.Screens._after_who(g, e, j.person)
	elif j.zone != "":
		g.Screens._after_zone(g, e, j.zone)
	else:
		g._commit(e, "")


# ---------- the city map ----------

func _map() -> void:
	pal = {"accent": Color("d9c79a"), "paper": CREAM, "ink": BLACK, "sky": Color("e9dcbd")}
	jobs = jobs_here(g, "")
	var under := ColorRect.new()
	under.color = pal.sky
	under.size = Vector2(W, H)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)
	var pw := 316.0 if W < 1420 else 360.0
	var px := R - pw
	# Every plate has to clear the list on the right, so on a short screen the picture slides left under it.
	var k := maxf(720.0, minf(H, (px - 10.0) / 0.645)) / PIC.y if H <= 760.0 else (px + 90.0) / 0.72 / PIC.x
	k = maxf(k, 720.0 / PIC.y)
	var sz := PIC * k
	var from := Vector2(minf(0.0, px - 52.0 - PLATES.kell[0] * sz.x), H - sz.y)
	var t := pic(self, ART % "city_open.webp", Rect2(from, sz))
	t.name = "city"
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/district_map.gdshader")
	for n in ["theirs", "free"]:
		m.set_shader_parameter(n, load(ART % ("city_%s.webp" % n)))
	m.set_shader_parameter("ids", load(ART % "city_id.png"))
	var st := PackedFloat32Array([0.0])
	for d in Data.districts():
		var q: Dictionary = s.districts[d.id]
		st.append(2.0 if q.status == "free" else (3.0 if q.status == "occupied" else (0.0 if q.open else 1.0)))
	while st.size() < 16:
		st.append(0.0)
	m.set_shader_parameter("state", st)
	t.material = m
	for d in Data.districts():
		_plate(d, from + Vector2(PLATES[d.id][0], PLATES[d.id][1]) * sz)
	_top()
	head(self, "%d of 12 out of their hands" % Campaign.taken(s) + ("  ·  your hands: %s" % Campaign.hands(s) if s.flags.get("mirror", false) else ""), 22, CREAM, Rect2(L + 624, 18, px - L - 636, 48), {"edge": BLACK}).name = "taken" if not s.flags.get("mirror", false) else "mirror"
	_roster(Rect2(px, 16, pw, B - 22))
	lesson(Rect2(L, 78, minf(720.0, px - L - 24), 144 if W >= 1420 else 158))
	_foot()


func _plate(d: Dictionary, at_: Vector2) -> void:
	var q: Dictionary = s.districts[d.id]
	var nm := str(d.name).to_upper().trim_prefix("THE ")
	var live: bool = q.open or q.status != "regime"
	var fs := 21 if live else 18
	var w := ANTON.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
	var hot: bool = g.plan.values().any(func(e): return str(e.get("zone", "")) == d.id or (str(e.get("who", "")) != "" and str(Data.recruit(e.who).get("home", "")) == d.id))
	var bg := BLACK
	var fg := Color("9fc3ea")
	if q.status == "free":
		bg = RED
		fg = CREAM
	elif q.status == "occupied":
		bg = Color("5c120c")
		fg = CREAM
	elif q.open:
		bg = CREAM
		fg = BLACK
	var tall := 62.0
	at_.x = maxf(at_.x, maxf(w, 64.0) / 2 + 6)
	var c: Control
	if live:
		c = tap(self, Rect2(at_.x - maxf(w, 64.0) / 2, at_.y - 24, maxf(w, 64.0), tall), "go_" + str(d.id), str(d.name), func(): open(g, d.id))
	else:
		c = at(Vector2(at_.x - w / 2, at_.y - 24), 0)
		c.name = "shut_" + str(d.id)
	var k := ink(c)
	var h := 34.0 if live else 28.0
	k.box(Rect2(0, 8, maxf(w, 64.0) if live else w, h), bg, BLACK if live else Color("9fc3ea", 0.7), 3.0 if live else 1.5)
	head(c, nm, fs, fg, Rect2(0, 8, maxf(w, 64.0) if live else w, h), {"align": HORIZONTAL_ALIGNMENT_CENTER})
	if live and q.status == "regime":
		var bw := maxf(w, 64.0)
		k.box(Rect2(0, 42, bw, 11), BLACK)
		var r: Dictionary = Campaign.heard(s, d.id)
		if r.certainty != "Rumor":
			var v := int(r.support)
			k.box(Rect2(2, 44, (bw - 4) * v / 100.0, 7), RED if r.sure else Color(RED, 0.55))   # paler when it's only what was heard
			k.seg(Vector2(2 + (bw - 4) * 0.61, 41), Vector2(2 + (bw - 4) * 0.61, 54), CREAM, 2.0)
	if hot:
		k.disc(Vector2(maxf(w, 64.0) - 2, 8), 9, RED, CREAM, 3.0)


## Everyone in the cell and what they're on. Tap someone with a job to change it.
func _roster(r: Rect2) -> void:
	var c := at(r.position, 0)
	c.name = "roster"
	var k := ink(c)
	k.box(Rect2(8, 9, r.size.x, r.size.y), Color(BLACK, 0.55))
	k.box(Rect2(Vector2.ZERO, r.size), CREAM, BLACK, 5.0)
	k.box(Rect2(0, 0, r.size.x, 58), BLACK)
	head(c, "Your people", 30, CREAM, Rect2(16, 4, r.size.x - 150, 50))
	head(c, "%d / %d jobs" % [g.plan.size(), _job_limit()], 21, Color("f0b428"), Rect2(r.size.x - 126, 4, 110, 50), {"align": HORIZONTAL_ALIGNMENT_RIGHT})
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 64)
	sc.size = Vector2(r.size.x - 14, r.size.y - 70)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c.add_child(sc)
	var alive := range(s.operatives.size()).filter(func(i): return not s.operatives[i].dead)
	var f := Control.new()
	var rh := 80.0
	f.custom_minimum_size = Vector2(sc.size.x - 12, rh * alive.size())
	sc.add_child(f)
	for n in alive.size():
		var i: int = alive[n]
		var o: Dictionary = s.operatives[i]
		var hurt: bool = int(o.out_weeks) > 0
		var e: Dictionary = g.plan.get(i, {})
		var b := tap(f, Rect2(0, n * rh, sc.size.x - 14, rh - 4), "person_%d" % i, str(o.name), func(): _person(i))
		b.disabled = hurt
		var q := ink(b)
		q.box(Rect2(0, 0, sc.size.x - 14, rh - 6), Color("fbf6e6") if not e.is_empty() else Color(BLACK, 0.06))
		face(b, i, Rect2(4, 9, 56, 56), CREAM, RED if not e.is_empty() else BLACK, 3.0)
		head(b, str(o.name), 23, BLACK, Rect2(68, 2, sc.size.x - 90, 28))
		words(b, "Out %d more week%s" % [o.out_weeks, "" if int(o.out_weeks) == 1 else "s"] if hurt else (g.entry_label(e) if not e.is_empty() else "Nothing yet"), 18,
			BLOOD if hurt or not e.is_empty() else Color(BLACK, 0.7), Rect2(68, 28, sc.size.x - 86, 48))
		if hurt:
			b.modulate = Color(1, 1, 1, 0.6)


func _person(i: int) -> void:
	var e: Dictionary = g.plan.get(i, {})
	if e.is_empty():
		g.message.text = "Tap a place on the map to find %s a job." % ("yourself" if s.operatives[i].is_you else str(s.operatives[i].name))
		return
	sheet(_job(g, str(e.action), str(e.get("zone", "")), str(e.get("who", ""))))
