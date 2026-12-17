extends RefCounted
## Screens of the whole game beyond the Rail Yards desk (NOOT M1, Dec 15, 2026): the city planner, the
## pickers for a district / a person / how, event cards, act cards, the Republic's articles, the endings
## and the credits. Static functions over the game Control (`g`, scripts/ui/game.gd), built from its
## paper-and-ink helpers so every screen shares one look. All words and art come from data/*.json and
## scripts/ui/text.gd, so a later art or writing pass swaps them without touching this file.

const Campaign = preload("res://scripts/sim/campaign.gd")
const Data = preload("res://scripts/sim/data.gd")
const Text = preload("res://scripts/ui/text.gd")
const Sfx = preload("res://scripts/audio.gd")
const PlayStats = preload("res://scripts/stats.gd")
const FightSave = preload("res://scripts/fight_save.gd")
const Poster = preload("res://scripts/ui/poster.gd")
const Story = preload("res://scripts/dialogue/story.gd")

const LEGACY_PATH := "user://legacy.cfg"   # what finished runs leave behind (New Game Plus)


## Whatever the run needs next, once the Rail Yards weeks are over.
static func route(g) -> void:
	var s = g.s
	if s.is_over():
		g.show_ending()
		return
	if s.phase == "republic":
		if not s.flags.get("republic_table", false) and Story.has_node("republic_table"):
			s.flags["republic_table"] = true   # the first session: who is at the table, and what's on it
			g._save()
			g._play_scenes([{"node": "republic_table"}], [], func(): republic(g))
			return
		republic(g)
		return
	for act in [2, 3]:
		if s.flags.get("act%d_scene" % act, false):
			act_card(g, act)
			return
	if not s.event.is_empty():
		event(g)
		return
	city(g)


# ---------- the city planner ----------

static func city(g) -> void:
	var s = g.s
	g.where = "city"
	Sfx.fx("paper")
	g._clear()
	g._set_backdrop(g._liberation())
	var col: VBoxContainer = g._page()
	col.add_child(g._top_bar())
	var body: HBoxContainer = g._hbox(22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	# Left: every district the movement can reach, as case-file cards.
	var left: VBoxContainer = g._vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.05
	body.add_child(left)
	var lhead: HBoxContainer = g._hbox(12)
	left.add_child(lhead)
	lhead.add_child(g._stamp("PORT VARGA", g.C_INK, 24, -2.0))
	lhead.add_child(g._typed("%d of 12 out of their hands" % Campaign.taken(s), 20, g.C_INK_SOFT))
	if s.flags.get("mirror", false):   # New Game Plus: you can see what you're becoming
		var mirror: Label = g._typed("· your hands: %s" % Campaign.hands(s), 20, g.C_STAMP)
		mirror.name = "mirror"
		lhead.add_child(mirror)
	var sc := ScrollContainer.new()
	sc.name = "districts"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(sc)
	var list: VBoxContainer = g._vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	# Districts still theirs come first: that is where the week's work is.
	var ids: Array = Campaign.open_districts(s)
	ids.sort_custom(func(a, b): return (s.districts[a].status == "regime") and not (s.districts[b].status == "regime"))
	for id in ids:
		list.add_child(district_card(g, id))
	# Right: this week's assignments.
	var pcol: VBoxContainer = g._vbox(10)
	pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pcol.size_flags_stretch_ratio = 1.0
	body.add_child(pcol)
	var head: HBoxContainer = g._hbox(12)
	pcol.add_child(head)
	head.add_child(g._stamp("ASSIGNMENTS", g.C_INK, 24, -2.0))
	head.add_child(g._typed("Up to %d jobs. Everyone else rests, or goes on the op (six at most)." % Campaign.max_actions(s), 20, g.C_INK_SOFT, true))
	var note := lesson_note(g)
	if note != null:
		pcol.add_child(note)
	var rsc := ScrollContainer.new()
	rsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pcol.add_child(rsc)
	var rows: VBoxContainer = g._vbox(10)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rsc.add_child(rows)
	var used: int = g.plan.size()
	for i in s.ready_operatives():
		rows.add_child(g._operative_row(i, used))
	for i in range(s.operatives.size()):
		var o: Dictionary = s.operatives[i]
		if not o.dead and o.out_weeks > 0:
			rows.add_child(g._typed("%s: out for %d more week%s" % [o.name, o.out_weeks, "" if o.out_weeks == 1 else "s"], 20, g.C_INK_SOFT))
	g.message = g._typed("", 20, g.C_STAMP)
	g.message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pcol.add_child(g.message)
	pcol.add_child(g._ink_button("END WEEK %d  ▶" % s.week, g._end_week, true))


static func _bar(v: int) -> String:
	var bars := clampi(roundi(v / 10.0), 0, 10)
	return "▮".repeat(bars) + "▯".repeat(10 - bars)


## One district on the planner: mood, support, the regime's grip and eyes, its operation, its person.
static func district_card(g, id: String) -> Control:
	var s = g.s
	var d: Dictionary = s.districts[id]
	var def: Dictionary = Data.district(id)
	var r: Dictionary = Campaign.reading(s, id)
	var card: PanelContainer = g._paper_panel("card" if d.status == "regime" else "manila")
	card.name = "district_" + id
	var col: VBoxContainer = g._vbox(3)
	card.add_child(col)
	var top: HBoxContainer = g._hbox(10)
	col.add_child(top)
	var name_l: Label = g._typed("%s · DISTRICT %d" % [str(def.name).to_upper(), int(def.number)], 22, g.C_INK)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	if d.status == "free":
		top.add_child(g._stamp("FREE", g.C_STAMP, 20, 4.0))
		col.add_child(g._label(str(def.get("free_line", "")), 20, g.C_INK, true))
		return card
	if d.status == "occupied":
		top.add_child(g._stamp("OCCUPIED", g.C_INK, 20, 4.0))
		col.add_child(g._label(str(def.get("cold_line", "")), 20, g.C_INK, true))
		return card
	top.add_child(g._stamp(str(r.certainty).to_upper(), g.C_STAMP if r.certainty == "Rumor" else g.C_INK, 20, 4.0))
	if r.certainty == "Rumor":
		col.add_child(g._label("Mood: %s  ·  Support: ?/100 (Listen to see it)" % r.label, 20, g.C_INK, true))
	else:
		var v := int(d.support) if r.certainty == "Confirmed" else roundi(int(d.support) / 5.0) * 5
		col.add_child(g._label("Mood: %s  ·  Support %s %s%d · Ready at %d" % [r.label, _bar(v), "" if r.certainty == "Confirmed" else "~", v, Campaign.READY_AT], 20, g.C_INK, true))
	var eyes := "unknown" if int(r.attention) < 0 else ("●".repeat(int(r.attention)) if int(r.attention) > 0 else "none")
	col.add_child(g._label("Regime grip %s  ·  Eyes: %s" % [_bar(int(d.control)), eyes], 20, g.C_INK_SOFT, true))
	var op := Campaign.next_op(s, id)
	if op != "":
		col.add_child(g._label("Operation: %s (not run yet). A rally needs it." % str(Data.mission(op).get("name", op)), 20, g.C_INK_SOFT, true))
	elif int(d.support) >= Campaign.READY_AT:
		col.add_child(g._label("Ready. Call the rally.", 20, g.C_STAMP, true))
	var key: String = def.get("key", "")
	if key != "":
		col.add_child(g._label("%s: %s" % [str(Data.recruit(key).get("name", key)), recruit_status(s, key)], 20, g.C_INK_SOFT, true))
	return card


static func recruit_status(s, id: String) -> String:
	var r: Dictionary = Campaign.rec(s, id)
	match str(r.get("state", "")):
		"unmet":
			return "you haven't met"
		"met":
			return "met, not with you yet" + (" (you know their secret)" if Campaign.knows(s, id) else "")
		"ally":
			var how: String = {"trust": "trusts you", "leverage": "under your thumb", "lie": "believes your promise"}.get(str(r.path), "with you")
			var strain: int = Campaign.strain_of(s, id)
			return "with you (%s)%s" % [how, "" if strain <= 0 else " · %s" % Campaign.strain_word(strain)]
		_:
			return "gone"


# ---------- pickers: where, who, how ----------

static func pick_target(g, entry: Dictionary) -> void:
	var s = g.s
	var a: String = entry.action
	var spec: Dictionary = Campaign.ACTIONS.get(a, {})
	if spec.get("zone", false):
		var box: VBoxContainer = g._overlay_box(str(Text.action_info(a, true).get("zone", "Where?")))
		for id in Campaign.targets(s, a):
			var d: Dictionary = s.districts[id]
			var r: Dictionary = Campaign.reading(s, id)
			var title: String = Data.district(id).name
			var desc := "%s (%s)" % [r.label, r.certainty]
			if a == "op":
				var def: Dictionary = Data.mission(Campaign.next_op(s, id))
				title = "%s · %s" % [str(def.get("name", "")), title]
				desc = "About %d guards this week. %s leads it; up to %d go, whoever isn't on another job." % [
					Campaign.mission_guards(s, id, def), str(s.operatives[int(entry.op)].name), Campaign.SQUAD_MAX]
				if bool(def.get("final", false)):
					# The rule, always shown (never the hidden number): Ready or occupier.
					desc += " This is the takeover: if %s isn't Ready once the march has landed (Support %d, the march adds %d), you hold it as an occupier, and the Ledger calls that a coup." % [
						str(Data.district(id).name), Campaign.READY_AT, int(def.get("reward", {}).get("support", 15))]
			elif a == "rally" and int(d.control) > Campaign.RALLY_CONTROL:
				desc += " · No operation behind it yet: it will be crushed."
			elif a == "seize":
				desc += " · Taken by force. It stays cold, and it goes in the Ledger."
			box.add_child(g._card_button(title, desc, func(): _after_zone(g, entry, id)))
		box.add_child(g._overlay_cancel())
		return
	if spec.get("who", false):
		var box: VBoxContainer = g._overlay_box("Who?")
		var pool: Array = Campaign.meetable(s) if a == "meet" else Campaign.confessable(s)
		for id in pool:
			var c: Dictionary = Data.recruit(id)
			var title := "%s · %s" % [str(c.name), str(Data.district(c.home).get("name", ""))]
			var desc := "%s (%s)" % [str(c.get("line", "")), recruit_status(s, id)]
			if a == "meet" and Campaign.is_ally(s, id):   # an uneasy ally: an hour of listening eases it
				title = "Sit down with %s" % str(c.get("short", c.name))
				desc = "%s is %s. Won't stand for: %s. An hour of listening takes the edge off." % [str(c.get("short", c.name)),
					Campaign.strain_word(Campaign.strain_of(s, id)), ", ".join((c.get("breaks_with", []) as Array).map(func(m): return str(Data.row("ledger", "methods", str(m)).get("title", m))))]
			box.add_child(g._card_button(title, desc, func(): _after_who(g, entry, id)))
		box.add_child(g._overlay_cancel())
		return
	g._commit(entry, "")


static func _after_zone(g, entry: Dictionary, id: String) -> void:
	g._close_overlay()
	entry.zone = id
	if entry.action == "expose" and g.s.act >= 2:
		var box: VBoxContainer = g._overlay_box("How?")
		for c in Text.EXPOSE_CHOICES:
			box.add_child(g._card_button(c.title, c.desc, func(): g._commit(entry, c.id)))
		box.add_child(g._overlay_cancel())
		return
	g._commit(entry, "")


static func _after_who(g, entry: Dictionary, id: String) -> void:
	g._close_overlay()
	entry.who = id
	var s = g.s
	var talk_node: String = "talk" if id == "teodor" else id + "_talk"
	if entry.action == "meet" and Campaign.rec(s, id).state == "met" and not Story.has_node(talk_node):
		var name: String = Data.recruit(id).get("name", id)
		var box: VBoxContainer = g._overlay_box("How do you come at %s?" % name)
		for c in Text.MEET_CHOICES:
			if c.get("needs_secret", false) and not Campaign.knows(s, id):
				continue
			var desc: String = c.desc
			if c.id == "honest":
				# No hidden math: say whether the honest way would work today, and what it takes.
				desc += " " + ("They've seen enough: they'd say yes." if Campaign.trust_ok(s, id) else "Not yet. It takes: %s." % Campaign.trust_hint(id))
			box.add_child(g._card_button(c.title, desc, func(): g._commit(entry, c.id)))
		box.add_child(g._overlay_cancel())
		return
	g._commit(entry, "")


# ---------- event cards ----------

static func event(g) -> void:
	var s = g.s
	var e: Dictionary = s.event
	g.where = "event " + str(e.get("id", ""))
	Sfx.fx("paper")
	g._clear()
	g._set_backdrop(g._liberation())
	var col: VBoxContainer = g._page()
	var head: HBoxContainer = g._hbox(16)
	col.add_child(head)
	head.add_child(g._stamp({"seat": "THE COALITION", "coalition": "THE COALITION", "offer": "AN OFFER", "debt": "THE BILL", "regime": "THEIR MOVE", "cast": "ONE OF YOURS"}.get(str(e.get("kind", "")), "INCOMING"), g.C_STAMP, 30, -2.0))
	head.add_child(g._typed("WEEK %d · %s" % [s.week, str(e.get("who", "")).to_upper()], 20, g.C_INK_SOFT))
	var sheet: PanelContainer = g._paper_panel("card")
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sheet)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(sc)
	var box: VBoxContainer = g._vbox(12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	box.add_child(g._typed(str(e.get("title", "")).to_upper(), 30, g.C_INK, true))
	box.add_child(g._label(str(e.get("text", "")), 22, g.C_INK, true))
	for o in e.get("options", []):
		var b: Button = g._button("▶  " + str(o.label), func(): _event_chosen(g, str(o.id)), 0)
		b.name = "opt_" + str(o.id)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g._paper_button(b, "manila")
		box.add_child(b)


static func _event_chosen(g, option_id: String) -> void:
	var s = g.s
	var before: int = (s.flags.get("event_lines", []) as Array).size()
	Campaign.choose_event(s, option_id)
	g._save()
	var lines: Array = (s.flags.get("event_lines", []) as Array).slice(before)
	if lines.is_empty():
		route(g)
		return
	var box: VBoxContainer = g._overlay_box("What came of it")
	for line in lines:
		box.add_child(g._label(str(line), 22, g.C_INK, true))
	var ok: Button = g._ink_button("CONTINUE  ▶", func(): g._close_overlay(); route(g), true)
	box.add_child(ok)


# ---------- act cards ----------

static func act_card(g, act: int) -> void:
	var s = g.s
	g.where = "act %d" % act
	Sfx.fx("paper")
	g._clear()
	var info: Dictionary = Data.table("city").get("acts", {}).get(str(act), {})
	var holder := _art_page(g, "res://assets/ui/story/%s.jpg" % ("still_coalition" if act == 2 else "still_phones"), 0.55)
	var box: VBoxContainer = g._vbox(14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 90
	box.offset_right = -90
	holder.add_child(box)
	box.add_child(g._stamp("ACT %d" % act, g.C_STAMP, 34, -3.0))
	box.add_child(g._typed(str(info.get("title", "")).to_upper(), 56, g.C_FG))
	box.add_child(g._label(str(info.get("line", "")), 24, g.C_FG, true))
	var what := "Six more districts are open. People with money, pulpits and old uniforms want a word. Four jobs a week now." if act == 2 \
		else "Two districts left: Kell, and Continuity Square. Take the Square and the government falls. Then you have to write the next one."
	box.add_child(g._label(what, 22, g.C_PAPER, true))
	var go: Button = g._ink_button("CONTINUE  ▶", func():
		s.flags.erase("act%d_scene" % act)
		g._save()
		var scene := "coalition_table" if act == 2 else "the_last_two"
		if Story.has_node(scene):   # the act opens on a scene: who is at the table, and what each of them wants
			g._play_scenes([{"node": scene}], [], func(): route(g))
		else:
			route(g), true)
	go.name = "act_continue"
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.custom_minimum_size.x = 300
	box.add_child(go)


## A full-screen picture with a dark wash over it; returns the Control to put the screen's content in.
static func _art_page(g, art: String, wash: float) -> Control:
	for side in ["left", "right", "top", "bottom"]:
		g.screen.add_theme_constant_override("margin_" + side, 0)
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.screen.add_child(holder)
	var bg := ColorRect.new()
	bg.color = Color("0b0c0f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(bg)
	if ResourceLoader.exists(art):
		var t := TextureRect.new()
		t.name = "art"
		t.texture = load(art)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(t)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.04, wash)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shade)
	return holder


# ---------- Act 3: the Republic ----------

static func stability_word(v: int) -> String:
	return Campaign.stability_band(v)


static func republic(g) -> void:
	var s = g.s
	var step: Dictionary = Campaign.republic_step(s)
	if step.kind == "done":
		g.show_ending()
		return
	g.where = "republic"
	Sfx.fx("paper")
	g._clear()
	g._set_backdrop(1.0)
	var col: VBoxContainer = g._page()
	var head: HBoxContainer = g._hbox(16)
	col.add_child(head)
	var n_articles: int = (Data.table("constitution").get("articles", []) as Array).size()
	head.add_child(g._stamp("THE REPUBLIC", g.C_STAMP, 30, -2.0))
	var sub: Label = g._typed(("ARTICLE %d OF %d" % [s.article_i + 1, n_articles]) if step.kind == "article" else "BETWEEN ARTICLES", 20, g.C_INK_SOFT)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sub)
	head.add_child(g._chip("THE COALITION IS %s" % stability_word(s.stability).to_upper(), "good" if s.stability >= 50 else "heat"))
	var sheet: PanelContainer = g._paper_panel("card")
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sheet)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(sc)
	var box: VBoxContainer = g._vbox(10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	var options: Array = []
	if step.kind == "article":
		var art: Dictionary = step.article
		box.add_child(g._typed(str(art.title).to_upper(), 28, g.C_INK, true))
		box.add_child(g._label(str(art.question), 24, g.C_STAMP, true))
		if s.article_i == 0:
			box.add_child(g._label(str(Data.table("constitution").get("preamble", "")), 20, g.C_INK_SOFT, true))
		var owed: Array[String] = []
		for f in s.promises:
			if s.promises[f] == "made":
				owed.append(str(Data.recruit(f).get("faction", f)).trim_prefix("The ").trim_prefix("the "))
		if not owed.is_empty():
			box.add_child(g._label("Your word is out to: %s." % ", ".join(owed), 20, g.C_INK_SOFT, true))
		options = step.options
	else:
		var e: Dictionary = step.event
		box.add_child(g._typed(str(e.title).to_upper(), 28, g.C_INK, true))
		box.add_child(g._label(str(e.text), 22, g.C_INK, true))
		options = e.options
	for o in options:
		var title: String = str(o.get("title", o.get("label", "")))
		var text: String = str(o.get("text", ""))
		if o.has("locked"):
			text = str(o.locked)
		var b: Button = g._card_button(title, text, func(): _republic_chosen(g, str(o.id))) if text != "" \
			else g._button("▶  " + title, func(): _republic_chosen(g, str(o.id)), 0)
		b.name = "opt_" + str(o.id)
		if text == "":
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g._paper_button(b, "manila")
		b.disabled = o.has("locked")
		box.add_child(b)


static func _republic_chosen(g, option_id: String) -> void:
	var s = g.s
	Campaign.republic_choose(s, option_id)
	g._save()
	var next := func():
		if s.is_over():
			g.show_ending()
		else:
			republic(g)
	var lines: Array = s.flags.get("republic_lines", [])
	if lines.is_empty():
		next.call()
		return
	# What came of it: the article's own consequence, then anyone whose promise it kept or broke.
	var box: VBoxContainer = g._overlay_box("What came of it")
	box.name = "republic_result"
	for line in lines:
		box.add_child(g._label(str(line), 22, g.C_INK, true))
	var ok: Button = g._ink_button("CONTINUE  ▶", func(): g._close_overlay(); next.call(), true)
	ok.name = "republic_continue"
	box.add_child(ok)


# ---------- endings and credits ----------

static func ending(g) -> void:
	var s = g.s
	g.where = "ending"
	Sfx.fx("paper")
	g._clear()
	var e: Dictionary = Data.row("endings", "endings", s.ending)
	g._set_backdrop(float(e.get("grade", 0.5)))
	var holder := _art_page(g, str(e.get("art", "")), 0.42)
	# Words on a dark band down the left; the picture keeps the right.
	var band := ColorRect.new()
	band.color = Color(0.03, 0.03, 0.04, 0.86)
	band.anchor_right = 0.56
	band.anchor_bottom = 1.0
	holder.add_child(band)
	var margin := MarginContainer.new()
	margin.anchor_right = 0.56
	margin.anchor_bottom = 1.0
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	holder.add_child(margin)
	var col: VBoxContainer = g._vbox(10)
	margin.add_child(col)
	col.add_child(g._stamp("CASE CLOSED · WEEK %d" % s.week, g.C_STAMP, 24, -3.0))
	col.add_child(g._typed(str(e.get("title", s.ending)).to_upper(), 40, g.C_FG, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var body: VBoxContainer = g._vbox(10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(body)
	body.add_child(g._label(str(e.get("text", "")), 21, g.C_FG, true))
	var lines: Array[String] = Campaign.ledger_lines(s)
	if not lines.is_empty():
		body.add_child(g._typed("THE LEDGER READS:", 20, g.C_ACCENT))
		for line in lines:
			body.add_child(g._label("— " + line, 20, g.C_PAPER, true))
	else:
		body.add_child(g._typed("THE LEDGER IS EMPTY. NOBODY WILL BELIEVE THAT.", 20, g.C_ACCENT, true))
	# The people, the powers and anything else the city remembers (M5): one line each, read back.
	for part in [["THE PEOPLE:", Campaign.people_lines(s), "people"], ["WHAT YOU SIGNED:", Campaign.power_lines(s), "powers"],
			["THE CITY REMEMBERS:", Campaign.mark_lines(s), "marks"]]:
		if (part[1] as Array).is_empty():
			continue
		var head: Label = g._typed(str(part[0]), 20, g.C_ACCENT)
		head.name = "reads_" + str(part[2])
		body.add_child(head)
		for line in part[1]:
			body.add_child(g._label("— " + str(line), 20, g.C_PAPER, true))
	var econ := Campaign.economy(s)
	var facts := "%d weeks  ·  %d of 12 districts free, %d held by force  ·  %d operations, %d won  ·  Legitimacy %d" % [
		s.weeks_played, Campaign.count_status(s, "free"), Campaign.count_status(s, "occupied"), s.missions_played, s.missions_won, s.legitimacy]
	if econ != "":
		facts += "  ·  The economy that came out of it: %s" % {"cooperative": "cooperative", "social": "social-democratic", "command": "run from one ministry", "market": "open to the highest bidder"}.get(econ, econ)
	body.add_child(g._label(facts, 20, g.C_MUTED, true))
	holder.add_child(standing_row(g))
	var go: Button = g._ink_button("CREDITS  ▶", func(): credits(g), true)
	go.name = "to_credits"
	go.custom_minimum_size.x = 280
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(go)
	if FileAccess.file_exists(g.SAVE_PATH):   # first time this ending shows: the run is over, the save goes
		PlayStats.log_event("run_end", {"ending": s.ending, "week": s.week, "legitimacy": s.legitimacy, "kills": s.kills,
			"taken": Campaign.taken(s), "ledger": s.ledger.size(), "difficulty": s.difficulty, "ngp": s.ngp})
		remember_run(s)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.SAVE_PATH))
		FightSave.clear()


## Who is still standing, along the foot of the picture. The helmet rule (the movement shows faces, the regime
## never does) is turned on you here: in an ending where you became them, or once you put your own guards in
## visors, your people are drawn faceless and unnamed.
static func standing_row(g) -> Control:
	var s = g.s
	var visors: bool = Campaign.visors(s)
	var people: Array = Campaign.standing(s).slice(0, 8)
	var wrap := VBoxContainer.new()
	wrap.name = "standing"
	wrap.anchor_left = 0.58
	wrap.anchor_right = 1.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.offset_top = -176
	wrap.offset_bottom = -14
	wrap.offset_right = -18
	wrap.add_theme_constant_override("separation", 6)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if people.is_empty():
		return wrap
	var cap: Label = g._typed("AT THE DOORS, IN VISORS" if visors else "STILL STANDING", 18, g.C_FG)
	cap.name = "standing_caption"
	wrap.add_child(cap)
	var row: HBoxContainer = g._hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(row)
	for i in range(people.size()):
		var p: Dictionary = people[i]
		var frame := PanelContainer.new()
		frame.custom_minimum_size = Vector2(58, 58)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("0b0c0f")
		sb.border_color = Poster.CREAM if not visors else Color("3a3d44")
		sb.set_border_width_all(2)
		frame.add_theme_stylebox_override("panel", sb)
		row.add_child(frame)
		if visors:
			frame.name = "visor_%d" % i
			# A helmet, front on: a dark dome with one cold strip of light across where the eyes would be.
			var glint := ColorRect.new()
			glint.color = Color(0.62, 0.7, 0.78, 0.85)
			glint.custom_minimum_size = Vector2(38, 7)
			glint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			glint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(glint)
		else:
			frame.name = "face_%d" % i
			var face: String = g.face_of(str(p.name))
			var pic := TextureRect.new()
			pic.texture = load(face if face != "" else g.ACTION_ICON % "res_people")
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if face != "":
				pic.modulate = g._tint_for(str(p.name))
			frame.add_child(pic)
	# Faces have names. Visors don't: that is the point of a visor.
	var names: Label = g._label("%d of them. You can't tell which is which." % people.size() if visors \
		else ", ".join(people.map(func(p): return str(p.name))), 20, g.C_PAPER, true)
	names.name = "standing_names"
	wrap.add_child(names)
	return wrap


static func credits(g) -> void:
	var s = g.s
	g.where = "credits"
	g._clear()
	var holder := _art_page(g, "res://assets/ui/story/title_poster.jpg", 0.78)
	var col: VBoxContainer = g._vbox(6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 120
	col.offset_right = -120
	holder.add_child(col)
	for row in Data.table("endings").get("credits", []):
		if str(row[1]) == "":
			var big: Label = g._typed(str(row[0]), 30 if col.get_child_count() == 0 else 22, g.C_FG, true)
			big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(big)
		else:
			var l: Label = g._label("%s:  %s" % [str(row[0]), str(row[1])], 20, g.C_PAPER, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)
	col.add_child(g._spacer(10))
	var row_b: HBoxContainer = g._hbox(16)
	row_b.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row_b)
	var again: Button = g._ink_button("NEW GAME PLUS  ▶", func(): new_game(g), true)
	again.name = "new_game_plus"
	again.custom_minimum_size.x = 340
	row_b.add_child(again)
	var title: Button = g._ink_button("TITLE", g.show_title, false)
	title.custom_minimum_size.x = 200
	title.add_theme_color_override("font_color", g.C_PAPER)
	row_b.add_child(title)


# ---------- what a finished run leaves behind (New Game Plus) ----------

static func legacy() -> Dictionary:
	var c := ConfigFile.new()
	c.load(LEGACY_PATH)
	return {"runs": int(c.get_value("legacy", "runs", 0)), "endings": c.get_value("legacy", "endings", []),
		"last": str(c.get_value("legacy", "last", "")), "last_ledger": c.get_value("legacy", "last_ledger", []),
		"last_people": c.get_value("legacy", "last_people", {})}


static func remember_run(s) -> void:
	var c := ConfigFile.new()
	c.load(LEGACY_PATH)
	c.set_value("legacy", "runs", int(c.get_value("legacy", "runs", 0)) + 1)
	var seen: Array = c.get_value("legacy", "endings", [])
	if not s.ending in seen:
		seen.append(s.ending)
	c.set_value("legacy", "endings", seen)
	c.set_value("legacy", "last", s.ending)
	c.set_value("legacy", "last_ledger", s.ledger.map(func(e): return str(e.id)))
	var people := {}
	for cc in Data.cast():
		if cc.get("kind", "") == "key":
			people[str(cc.id)] = Campaign.fate(s, str(cc.id))
	c.set_value("legacy", "last_people", people)
	c.save(LEGACY_PATH)


## New Game Plus perks: for having finished at all, a stash, better ears and the mirror (you see what you are
## becoming, which a first run hides until the ending); more for runs and endings seen.
static func perks_for(leg: Dictionary) -> Array:
	var out := []
	if int(leg.runs) >= 1:
		out.append("stash")
		out.append("hindsight")
		out.append("mirror")
	if int(leg.runs) >= 2 or (leg.endings as Array).size() >= 2:
		out.append("veteran")
	if (leg.endings as Array).size() >= 4:
		out.append("bolt_hole")
	return out


## One line on how the last run ended, for the New Game Plus creator: the ending, the stamps, who was lost.
static func last_time(leg: Dictionary) -> String:
	if int(leg.runs) == 0 or str(leg.last) == "":
		return ""
	var title := str(Data.row("endings", "endings", str(leg.last)).get("title", leg.last))
	var stamps: Array = (leg.last_ledger as Array).map(func(id): return str(Data.row("ledger", "methods", str(id)).get("title", id)))
	var gone: Array = []
	var people: Dictionary = leg.get("last_people", {})
	for id in people:
		if str(people[id]) in ["walked", "sold", "betrayed", "found_out", "fell"]:
			gone.append(str(Data.recruit(str(id)).get("short", id)))
	var line := "Last time: %s." % title
	line += " The Ledger was empty." if stamps.is_empty() else " The Ledger read %s." % ", ".join(stamps)
	if not gone.is_empty():
		line += " You lost %s." % ", ".join(gone)
	return line


## The endings seen so far (from the title, once a run has finished): seen ones by name and picture, the rest dark.
static func endings_seen(g) -> void:
	var leg := legacy()
	var rows: Array = Data.rows("endings", "endings")
	var seen: Array = leg.endings
	var box: VBoxContainer = g._overlay_box("Endings seen: %d of %d" % [rows.filter(func(e): return str(e.id) in seen).size(), rows.size()])
	box.name = "endings_seen"
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 380
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	for e in rows:
		var known: bool = str(e.id) in seen
		var cell: VBoxContainer = g._vbox(4)
		cell.name = ("seen_" if known else "unseen_") + str(e.id)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(280, 120)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if ResourceLoader.exists(str(e.art)):
			pic.texture = load(str(e.art))
		pic.modulate = Color.WHITE if known else Color(0.05, 0.05, 0.06)
		cell.add_child(pic)
		cell.add_child(g._typed(str(e.title).to_upper() if known else "NOT YET", 20, g.C_INK if known else g.C_INK_SOFT, true))
		grid.add_child(cell)
	box.add_child(g._overlay_cancel())


# ---------- new game ----------

## NEW GAME: the character creator. Who you are (Duff is the default), what you lost, what you're good at,
## and how hard the regime plays. Every row has a default, so BEGIN works on the first tap.
static func new_game(g) -> void:
	var leg := legacy()
	var o: Dictionary = g.new_opts
	var hero: Dictionary = o.get("hero", {})
	if not hero.has("look"):
		hero = {"look": "duff", "loss": "claim", "cls": "talker"}
	o = {"difficulty": str(o.get("difficulty", "standard")), "hero": hero}
	g.new_opts = o
	g.where = "creator"
	g._clear()
	g.on_title = false
	for side in ["left", "right", "top", "bottom"]:
		g.screen.add_theme_constant_override("margin_" + side, 0)
	var root := Control.new()
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.screen.add_child(root)
	root.add_child(Poster.rays(Poster.CREAM, Poster.CREAM_DARK, Vector2(0.12, 0.2)))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	root.add_child(margin)
	var col: VBoxContainer = g._vbox(8)
	margin.add_child(col)
	var head: HBoxContainer = g._hbox(14)
	col.add_child(head)
	head.add_child(Poster.band("Who are you?" if int(leg.runs) == 0 else "New Game Plus · run %d" % (int(leg.runs) + 1), 34))
	var sub_l: Label = g._label("Tap to change. Everything has a default." if int(leg.runs) == 0 else "You start with what the last run taught you: a stash, better ears%s, and you can see what you're becoming." % (", an old hand" if "veteran" in perks_for(leg) else ""), 20, Poster.BLACK, true)
	sub_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sub_l)
	if last_time(leg) != "":
		var last_l: Label = g._label(last_time(leg), 20, Poster.BLACK, true)
		last_l.name = "last_time"
		col.add_child(last_l)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var body: VBoxContainer = g._vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(body)
	var classes: Dictionary = Data.table("cast").get("classes", {})
	var class_rows := []
	for id in classes:
		class_rows.append({"id": id, "title": classes[id].title, "line": classes[id].line})
	var diff_rows := []
	for id in ["story", "standard", "brutal"]:
		diff_rows.append({"id": id, "title": Text.DIFFICULTY[id].title, "line": Text.DIFFICULTY[id].line})
	_creator_row(g, body, "Your face", Text.LOOKS, "look", str(hero.look))
	_creator_row(g, body, "What you lost", Text.LOSSES, "loss", str(hero.loss))
	_creator_row(g, body, "What you're good at", class_rows, "cls", str(hero.cls))
	_creator_row(g, body, "How hard they play", diff_rows, "difficulty", str(o.difficulty))
	var foot: HBoxContainer = g._hbox(14)
	col.add_child(foot)
	var back: Button = g._ink_button("BACK", g.show_title, false)
	back.custom_minimum_size.x = 160
	foot.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var go: Button = g._ink_button("BEGIN  ▶", func(): _start(g), true)
	go.name = "begin"
	go.custom_minimum_size.x = 300
	foot.add_child(go)


## One row of the creator: a label and its choices as blocks; the chosen one is inked red and shows its line.
static func _creator_row(g, parent: VBoxContainer, label: String, options: Array, key: String, chosen: String) -> void:
	var row: HBoxContainer = g._hbox(10)
	parent.add_child(row)
	var l: Label = Poster.title(label, 22, Poster.BLACK, Color(0, 0, 0, 0))
	l.custom_minimum_size.x = 210
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	row.add_child(flow)
	var line := ""
	for opt in options:
		var on: bool = str(opt.id) == chosen
		var b: Button = g._button(str(opt.title), func(): _creator_pick(g, key, str(opt.id)), 0)
		b.name = "%s_%s" % [key, opt.id]
		b.custom_minimum_size = Vector2(150, 60)
		Poster.button(b, on, 24)
		flow.add_child(b)
		if on:
			line = str(opt.line) + ("  " + str(opt.gift) if opt.has("gift") else "")
	if line != "":
		var hint: Label = g._label(line, 20, Poster.BLACK, true)
		hint.custom_minimum_size.y = 28
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 220)
		pad.add_child(hint)
		parent.add_child(pad)


static func _creator_pick(g, key: String, id: String) -> void:
	if key == "difficulty":
		g.new_opts["difficulty"] = id
	else:
		g.new_opts["hero"][key] = id
	new_game(g)


static func _start(g) -> void:
	var leg := legacy()
	g.new_opts["ngp"] = int(leg.runs)
	g.new_opts["perks"] = perks_for(leg)
	g._new_run(true)


# ---------- lessons, the Ledger row, story stills ----------

## The note pinned over this week's assignments: the one idea the game is teaching now (null when none).
static func lesson_note(g) -> Control:
	var id: String = Campaign.lesson(g.s)
	if id == "" or not Text.LESSONS.has(id):
		return null
	var note: PanelContainer = Poster.card(Poster.CREAM, Poster.RED)
	note.name = "lesson"
	var v: VBoxContainer = g._vbox(2)
	note.add_child(v)
	v.add_child(Poster.title(str(Text.LESSONS[id].title), 22, Poster.RED, Color(0, 0, 0, 0)))
	v.add_child(g._label(str(Text.LESSONS[id].text), 20, Poster.BLACK, true))
	return note


## The Ledger on the weekly report: one stamp per shortcut taken so far. Corruption itself stays hidden.
static func ledger_row(g) -> Control:
	var s = g.s
	var row := HFlowContainer.new()
	row.name = "ledger"
	row.add_theme_constant_override("h_separation", 10)
	if s.flags.get("mirror", false):   # New Game Plus: the word the ending would use, shown as you go
		var mirror: Label = g._typed("YOUR HANDS: %s ·" % Campaign.hands(s).to_upper(), 20, g.C_STAMP)
		mirror.name = "mirror"
		row.add_child(mirror)
	row.add_child(g._typed("THE LEDGER:", 20, g.C_INK_SOFT))
	if s.ledger.is_empty():
		row.add_child(g._typed("nothing in it. Yet.", 20, g.C_INK_SOFT))
		return row
	var i := 0
	for e in s.ledger:
		var m: Dictionary = Data.row("ledger", "methods", str(e.id))
		var st: Control = g._stamp(str(m.get("title", e.id)), g.C_STAMP, 20, -3.0 + 2.0 * (i % 4))
		st.tooltip_text = str(m.get("tempts", ""))
		row.add_child(st)
		i += 1
	return row


## Shows each queued story still once (its picture and one line), then calls `done`.
static func play_stills(g, done: Callable) -> void:
	var s = g.s
	var q: Array = s.flags.get("stills", [])
	while not q.is_empty() and not Text.STILLS.has(q[0]):
		q.pop_front()
	if q.is_empty():
		s.flags.erase("stills")
		done.call()
		return
	var id: String = q.pop_front()
	s.flags["stills"] = q
	var info: Dictionary = Text.STILLS[id]
	g.where = "still " + id
	g._clear()
	var holder := _art_page(g, str(info.art), 0.12)
	var cap := ColorRect.new()
	cap.color = Color(Poster.BLACK, 0.88)
	cap.anchor_top = 1.0
	cap.anchor_bottom = 1.0
	cap.anchor_right = 1.0
	cap.offset_top = -132
	holder.add_child(cap)
	var row: HBoxContainer = g._hbox(18)
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.anchor_right = 1.0
	row.offset_top = -120
	row.offset_bottom = -12
	row.offset_left = 28
	row.offset_right = -28
	holder.add_child(row)
	var line: Label = g._label(str(info.line), 24, Poster.CREAM, true)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	var go: Button = g._ink_button("CONTINUE  ▶", func(): play_stills(g, done), true)
	go.name = "still_continue"
	go.custom_minimum_size.x = 280
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(go)
