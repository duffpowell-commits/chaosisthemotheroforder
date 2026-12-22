extends RefCounted
## The twelve looks: what each district prints its jobs on and how its page is laid out (Dec 22, 2026).
## Each function draws one page with the pieces in district_page.gd (`p`). Every page has the same parts: the name and
## number, a line about the place, how they feel, ten things that count support, a line of facts, and three job cards
## with a frame for who goes. Laid out for 1280x720 and up: p.L, p.R and p.B are the edges to work from.

const RED := Color("c8261c")
const CREAM := Color("efe4c8")
const BLOOD := Color("8c1810")
const BLACK := Color("121010")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const MID := VERTICAL_ALIGNMENT_CENTER

## Which part of the picture stays on a screen shorter than the picture (0 its left edge, 1 its right).
const FOCUS := {"rail_yards": 0.35, "saltmarket": 0.2, "lantern_row": 0.5, "harbor_gate": 0.3, "foundry_flats": 0.25, "chapel_hill": 0.25,
	"brightwater": 0.5, "exchange": 0.2, "northgate": 0.4, "broadcast_hill": 0.3, "kell": 0.3, "continuity_square": 0.25}


static func draw(p) -> void:
	match p.id:
		"rail_yards": rail_yards(p)
		"saltmarket": saltmarket(p)
		"lantern_row": lantern_row(p)
		"harbor_gate": harbor_gate(p)
		"foundry_flats": foundry_flats(p)
		"chapel_hill": chapel_hill(p)
		"brightwater": brightwater(p)
		"exchange": exchange(p)
		"northgate": northgate(p)
		"broadcast_hill": broadcast_hill(p)
		"kell": kell(p)
		"continuity_square": continuity_square(p)


## The name without its "The", for a sign.
static func sign_name(p) -> String:
	return str(p.def.name).trim_prefix("The ")


static func number(p) -> String:
	return str(int(p.def.number))


## What the page says about the place: its own line, or what became of it.
static func about(p) -> String:
	if p.state == "free":
		return str(p.def.get("free_line", ""))
	if p.state == "occupied":
		return str(p.def.get("cold_line", ""))
	return str(p.def.get("blurb", ""))


## Once a place has changed hands there is nothing to count: a stamp says whose it is.
static func settled(p, r: Rect2, rot := -4.0) -> bool:
	if p.state == "regime":
		return false
	var c: Control = p.at(r.position, rot)
	c.name = "settled"
	var k = p.ink(c)
	k.box(Rect2(Vector2.ZERO, r.size), RED if p.state == "free" else BLACK, CREAM, 5.0)
	k.box(Rect2(8, 8, r.size.x - 16, r.size.y - 16), Color.TRANSPARENT, CREAM, 2.0)
	p.head(c, "Free" if p.state == "free" else "Held by force", 46, CREAM, Rect2(12, 6, r.size.x - 24, r.size.y - 12), {"align": CENTER})
	return true


static func off(pts: Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(q + by)
	return out


# ---------- 7 · The Rail Yards: a stack of containers on the crane's hook. Support is wagons, loaded or not. ----------

static func rail_yards(p) -> void:
	var ink: Color = p.pal.ink
	var rust: Color = p.pal.accent
	var pap: Color = Color("ece6d6")
	# The name, stencilled on the end of a container.
	var c: Control = p.at(Vector2(p.L, 86), 0)
	var k = p.ink(c)
	k.box(Rect2(0, 0, 520, 104), rust, ink, 5.0)
	for i in 20:
		k.seg(Vector2(14 + i * 26, 8), Vector2(14 + i * 26, 96), Color(ink, 0.22), 6.0)
	p.head(c, "The " + sign_name(p), 70, pap, Rect2(18, 6, 400, 92))
	p.head(c, number(p), 70, ink, Rect2(420, 6, 86, 92), {"align": CENTER})
	var y := 196.0
	if p.g.in_yards():   # two sides of the yards: pick the one you're working
		for i in 2:
			var z: String = p.Rules.ZONES[i]
			var on: bool = p.g.zone == z
			var b: Button = p.tap(p, Rect2(p.L + i * 262, y, 258, 62), "zone_" + z, p.Text.ZONE_NAMES[z], func(): p.g.zone = z; p.g.show_district())
			var q = p.ink(b)
			q.box(Rect2(0, 0, 258, 56), pap if on else Color(ink, 0.9), ink, 4.0)
			if on:
				q.box(Rect2(0, 50, 258, 8), RED)
			p.head(b, str(p.Text.ZONE_NAMES[z]).trim_prefix("The "), 27, ink if on else Color(pap, 0.85), Rect2(8, 2, 242, 50), {"align": CENTER})
		y += 62.0
	var tall := (178.0 if p.g.in_yards() else 206.0) if p.state == "regime" else 90.0
	var box: Control = p.at(Vector2(p.L, y), 0)
	p.ink(box).box(Rect2(0, 0, 520, tall), pap, ink, 4.0)
	if p.g.in_yards():
		_feel(p, box, Rect2(16, 8, 488, 34), RED, ink)
	else:
		p.words(box, about(p), 20, ink, Rect2(16, 8, 488, 78))
	if p.state == "regime":
		var top := 74.0 if p.g.in_yards() else 122.0
		if not p.g.in_yards():
			_feel(p, box, Rect2(16, 86, 488, 32), RED, ink)
		p.meter(box, Vector2(38, top + 16), Vector2(49.5, 0), func(q, at: Vector2, _i: int, lit: bool):
			q.box(Rect2(at.x - 21, at.y - 14, 42, 22), rust if lit else pap, ink, 3.0)
			for s in [-12.0, 12.0]:
				q.disc(at + Vector2(s, 13), 5, ink)
			if lit:
				q.box(Rect2(at.x - 17, at.y - 23, 34, 9), ink))
		p.words(box, p.facts(), 19, ink, Rect2(16, top + 44, 488, tall - top - 48))
	settled(p, Rect2(p.L + 40, y + 120, 380, 100))
	if p.g.in_yards():
		p.lesson(Rect2(p.L, y + 188, 520, p.B - y - 194))
	# The stack.
	var w := minf(680.0, p.R - p.L - 566.0)
	var x: float = p.R - w
	var h: float = (p.B - 20.0) / 3.0 - 12.0
	var n: int = p.big.size()
	var rig = p.ink()
	for s in ([0.2, 0.8] if n > 0 else []):
		rig.seg(Vector2(x + w * 0.5, 0), Vector2(x + w * s, 24), ink, 6.0)
	for i in n:
		var col: Color = [rust, Color("dcd5c2"), Color("8e9c93")][i]
		var o: Dictionary = p.lying(Vector2(w, h), 26, 26)
		o.fx_col = ink
		o.col = ink
		p.card(i, Rect2(x + [0, -14, 6][i], 22 + i * (h + 12), w, h), 0, func(q, sz: Vector2, _j):
			q.box(Rect2(8, 10, sz.x, sz.y), Color(ink, 0.45))
			q.box(Rect2(Vector2.ZERO, sz), col, ink, 5.0)
			for a in int(sz.x / 24):
				q.seg(Vector2(22 + a * 24, 8), Vector2(22 + a * 24, sz.y - 8), Color(ink, 0.10), 5.0)
			for a in [0.0, sz.x - 18]:
				for b in [0.0, sz.y - 18]:
					q.box(Rect2(a, b, 18, 18), ink)
			q.disc(o.icon.get_center(), 50, pap, ink, 4.0), o)


## How they feel, on one line with the number beside it.
static func _feel(p, par: Control, r: Rect2, mood: Color, col: Color) -> void:
	p.head(par, p.mood_line(), 25, mood, Rect2(r.position, Vector2(r.size.x * 0.41, r.size.y)))
	p.words(par, p.count_line(), 18, col, Rect2(r.position + Vector2(r.size.x * 0.41, 2), Vector2(r.size.x * 0.59, r.size.y - 2)), {"align": RIGHT, "valign": MID})


# ---------- 4 · Saltmarket: a stall. Jobs are price tags off the awning. Support is weights on the counter. ----------

static func saltmarket(p) -> void:
	var ink: Color = p.pal.ink
	var pap := Color("f7ead0")
	var oc: Color = p.pal.accent
	var w := 632.0
	var x: float = p.R - w
	var k = p.ink()
	k.box(Rect2(x, 50, w, p.B - 50 if not p.big.is_empty() else 290.0), pap, ink, 5.0)
	var n := 12
	var sw := w / n
	for i in n:
		var c := oc if i % 2 == 0 else Color("fbf3e0")
		var q := PackedVector2Array([Vector2(x + i * sw, -6), Vector2(x + (i + 1) * sw, -6), Vector2(x + (i + 1) * sw, 58)])
		for a in range(1, 8):
			q.append(Vector2(x + (i + 0.5) * sw + cos(PI * a / 8) * sw / 2, 58 + sin(PI * a / 8) * 22))
		q.append(Vector2(x + i * sw, 58))
		k.poly(q, c, ink, 3.5)
	p.head(p, sign_name(p), 68, ink, Rect2(x + 24, 82, 460, 76))
	p.head(p, number(p), 68, RED, Rect2(x + w - 110, 82, 86, 76), {"align": RIGHT})
	p.words(p, about(p), 20, ink, Rect2(x + 26, 156, w - 52, 54))
	if not settled(p, Rect2(x + 130, 228, 370, 100)):
		p.head(p, p.mood_line(), 22, RED, Rect2(x + 26, 214, 166, 36))
		p.meter(p, Vector2(x + 220, 232), Vector2(42, 0), func(q, at: Vector2, _i: int, lit: bool):
			q.disc(at, 15, oc if lit else pap, ink, 3.5)
			if lit:
				q.disc(at - Vector2(0, 0), 5, ink))
		p.words(p, p.count_line() + " " + p.facts(), 18, ink, Rect2(x + 26, 256, w - 52, 48))
	if p.big.is_empty():
		return
	k.seg(Vector2(x + 14, 312), Vector2(x + w - 14, 312), ink, 7.0)
	var h: float = p.B - 338.0
	for i in p.big.size():
		var rot: float = [-1.8, 1.2, -0.9][i]
		var o := {"icon": Rect2(14, 34, 58, 58), "name": Rect2(76, 30, 112, 66), "name_size": 25, "fx": Rect2(10, 100, 178, 54), "fx_size": 19, "align": CENTER,
			"note": Rect2(12, 154, 100, h - 160), "note_size": 17, "who": Rect2(118, 156, 68, h - 164)}
		var tx: float = x + 14 + i * 206.0
		k.seg(Vector2(tx + 99, 342), Vector2(tx + 99, 312), ink, 3.0)
		p.card(i, Rect2(tx, 328, 198, h), rot, func(q, sz: Vector2, _j):
			var cut := [Vector2(24, 0), Vector2(sz.x - 24, 0), Vector2(sz.x, 24), Vector2(sz.x, sz.y), Vector2(0, sz.y), Vector2(0, 24)]
			q.poly(off(cut, Vector2(6, 7)), Color(ink, 0.35))
			q.poly(off(cut, Vector2.ZERO), Color("fffaf0"), ink, 5.0)
			q.disc(Vector2(sz.x / 2, 17), 8, oc, ink, 3.0)
			q.seg(Vector2(12, 98), Vector2(sz.x - 12, 98), ink, 2.0), o)


# ---------- 9 · Lantern Row: a wall. Jobs are flyers with tear-off strips. Support is lanterns lit. ----------

static func lantern_row(p) -> void:
	var ink: Color = p.pal.ink
	var am: Color = p.pal.accent
	var pp := Color("efe4c8")
	var t: Control = p.at(Vector2(p.L - 4, 232), -5.0)
	var k = p.ink(t)
	k.poly([Vector2(-70, -8), Vector2(424, -2), Vector2(430, 88), Vector2(-70, 94)], RED, ink, 5.0)
	p.head(t, sign_name(p), 68, pp, Rect2(6, 0, 412, 88))
	k.poly([Vector2(-70, 94), Vector2(404, 91), Vector2(400, 190), Vector2(-70, 194)], ink)
	p.words(t, about(p), 20, pp, Rect2(8, 100, 384, 86))
	p.head(t, number(p), 68, am, Rect2(436, 0, 60, 88), {"edge": ink})
	if not settled(p, Rect2(p.L + 40, 470, 360, 96), -5.0):
		var s = p.ink()
		var y0 := 462.0
		var curve := func(px: float) -> float: return y0 + sin(PI * clampf((px + 10) / 540.0, 0, 1)) * 30
		var pts := PackedVector2Array()
		for i in 28:
			pts.append(Vector2(-10 + i * 20, curve.call(-10 + i * 20)))
		s.path(pts, ink, 4.0)
		for i in 10:
			var qx: float = p.L + 16 + i * 49.0
			var q := Vector2(qx, curve.call(qx) + 28)
			var lit: bool = p.known and p.support >= (i + 1) * 10
			s.seg(q - Vector2(0, 28), q, ink, 3.0)
			if i == 5:
				s.disc(q, 26, Color.TRANSPARENT, RED, 5.0, 1.18)
			s.disc(q, 18, am if lit else Color("3a2f70"), ink, 4.0, 1.18)
			s.box(Rect2(q.x - 8, q.y - 26, 16, 7), ink)
			s.box(Rect2(q.x - 8, q.y + 19, 16, 7), ink)
		var y: float = p.B - 66
		s.poly([Vector2(-10, y - 4), Vector2(540, y - 10), Vector2(534, y + 62), Vector2(-10, y + 66)], ink)
		p.head(p, p.mood_line(), 24, am, Rect2(p.L, y - 4, 170, 34))
		p.words(p, p.count_line() + " " + p.facts(), 18, pp, Rect2(p.L + 184, y - 7, 340, 72))
	var x0: float = p.R - 640.0
	var tear := func(sz: Vector2, strips: int, sy: float, gone: Array, col: Color, q) -> void:
		q.poly([Vector2(8, 10), Vector2(sz.x + 8, 10), Vector2(sz.x + 8, sz.y + 6), Vector2(8, sz.y + 6)], Color(ink, 0.55))
		q.poly([Vector2(0, 0), Vector2(sz.x, 3), Vector2(sz.x - 2, sz.y), Vector2(2, sz.y - 2)], col, ink, 4.0)
		q.seg(Vector2(4, sy), Vector2(sz.x - 4, sy), ink, 2.0)
		for a in strips:
			var sx := sz.x / strips * a
			if a in gone:
				q.box(Rect2(sx + 1, sy, sz.x / strips - 1, sz.y - sy + 5), Color("1b1436"))
			elif a > 0:
				q.seg(Vector2(sx, sy), Vector2(sx, sz.y - 2), ink, 2.0)
	var tall: float = p.B - 236.0
	for i in p.big.size():
		var word: String = str(p.big[i].short)
		if i < 2:
			var sz := Vector2(290, tall)
			var o := {"icon": Rect2(16, 14, 84, 84), "name": Rect2(108, 12, 172, 88), "name_size": 32, "fx": Rect2(16, 104, 160, 80), "note": Rect2(16, tall - 154, 160, 84), "who": Rect2(186, 106, 92, 116)}
			var b: Button = p.card(i, Rect2(x0 + [0, 330][i], [36, 14][i], sz.x, sz.y), [-3.0, 2.4][i], func(q, s2: Vector2, _j):
				tear.call(s2, 7, s2.y - 72, [5] if i == 0 else [1, 4], pp if i == 0 else am, q), o)
			_strips(p, b, word, sz, 7, sz.y - 72, [5] if i == 0 else [1, 4], ink)
		else:
			var sz := Vector2(560, 178)
			var o := {"icon": Rect2(14, 12, 96, 96), "name": Rect2(122, 8, 310, 46), "name_size": 32, "fx": Rect2(122, 54, 310, 50), "who": Rect2(448, 8, 96, 112)}
			var b: Button = p.card(i, Rect2(x0 + 60, p.B - 190, sz.x, sz.y), -1.4, func(q, s2: Vector2, _j):
				tear.call(s2, 11, s2.y - 52, [8], pp, q), o)
			_strips(p, b, word, sz, 11, sz.y - 52, [8], ink)


static func _strips(p, b: Control, word: String, sz: Vector2, n: int, sy: float, gone: Array, ink: Color) -> void:
	for a in n:
		if a in gone:
			continue
		var h := sz.y - sy
		var c: Control = p.at(Vector2(sz.x / n * (a + 1), sy), 90, b)
		p.head(c, word, 17, ink, Rect2(2, 0, h - 4, sz.x / n), {"align": CENTER, "tiny": 11})


# ---------- 2 · Harbor Gate: the ferry's hull carries the name. Jobs are baggage labels. Support is portholes lit. ----------

static func harbor_gate(p) -> void:
	var ink: Color = p.pal.ink
	var sea: Color = p.pal.accent
	var pap := Color("f4f1e2")
	var top: float = 330.0 if p.H < 800 else p.B - 280.0
	var k = p.ink()
	# The hull, cut off by the edge of the page.
	k.poly([Vector2(-20, top), Vector2(616, top - 26), Vector2(584, top + 90), Vector2(520, p.B + 6), Vector2(-20, p.B + 6)], ink, pap, 5.0)
	k.poly([Vector2(-20, top + 8), Vector2(608, top - 16), Vector2(604, top - 2), Vector2(-20, top + 22)], RED)
	var n: Control = p.at(Vector2(p.L, top + 18), -2.2)
	p.head(n, sign_name(p), 82, pap, Rect2(0, 0, 440, 96))
	p.head(n, number(p), 82, sea, Rect2(452, 0, 70, 96))
	if not settled(p, Rect2(p.L + 60, top + 130, 360, 100), -2.2):
		p.meter(p, Vector2(p.L + 26, top + 144), Vector2(48, -1.4), func(q, at: Vector2, _i: int, lit: bool):
			q.disc(at, 19, p.pal.glow if lit else Color("16393d"), pap, 4.0)
			q.seg(at - Vector2(18, 0), at + Vector2(18, 0), pap, 2.0))
		p.head(p, p.mood_line(), 25, p.pal.glow, Rect2(p.L, top + 172, 210, 34))
		p.words(p, p.count_line() + " " + p.facts(), 18, pap, Rect2(p.L, top + 206, 480, p.B - top - 208))
	# A docket about the place, pinned over the water.
	var d: Control = p.at(Vector2(p.L, 88), 0)
	p.ink(d).box(Rect2(0, 0, 420, 100), pap, ink, 4.0)
	p.words(d, about(p), 20, ink, Rect2(14, 8, 392, 86))
	var w := 600.0
	var h: float = (p.B - 24.0) / 3.0 - 14.0
	for i in p.big.size():
		var o: Dictionary = p.lying(Vector2(w, h), 62, 0)
		o.icon = Rect2(74, h / 2 - 43, 86, 86)
		p.card(i, Rect2(p.R - w + [-10, 6, -4][i], 20 + i * (h + 14), w, h), [-0.8, 0.7, -0.5][i], func(q, sz: Vector2, _j):
			var tag := [Vector2(54, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(54, sz.y), Vector2(0, sz.y * 0.68), Vector2(0, sz.y * 0.32)]
			q.poly(off(tag, Vector2(6, 8)), Color(ink, 0.4))
			q.path([Vector2(-60, sz.y * 0.2), Vector2(-20, sz.y * 0.62), Vector2(30, sz.y / 2)], ink, 4.0)
			q.poly(off(tag, Vector2.ZERO), [pap, Color("cfe6df"), pap][i], ink, 5.0)
			q.disc(Vector2(30, sz.y / 2), 11, RED, ink, 3.0)
			q.disc(Vector2(30, sz.y / 2), 5, ink)
			for a in 3:   # customs has already been at it
				q.seg(Vector2(sz.x - 170 + a * 9, sz.y - 8), Vector2(sz.x - 130 + a * 9, sz.y - 40), Color(sea, 0.45), 4.0), o)


# ---------- 11 · Foundry Flats: the time clock. Jobs are punch cards in the rack. Support is holes punched. ----------

static func foundry_flats(p) -> void:
	var ink: Color = p.pal.ink
	var hot: Color = p.pal.accent
	var pap := Color("f3dcae")
	var c: Control = p.at(Vector2(p.L, 86), 0)
	var k = p.ink(c)
	k.box(Rect2(0, 0, 540, 112), ink, hot, 4.0)
	for q in [Vector2(14, 14), Vector2(526, 14), Vector2(14, 98), Vector2(526, 98)]:
		k.disc(q, 5, hot)
	p.head(c, sign_name(p), 70, hot, Rect2(28, 8, 390, 96))
	p.head(c, number(p), 70, CREAM, Rect2(426, 8, 90, 96), {"align": CENTER})
	var b: Control = p.at(Vector2(p.L, 206), 0)
	var tall := 230.0 if p.state == "regime" else 96.0
	p.ink(b).box(Rect2(0, 0, 540, tall), pap, ink, 4.0)
	p.words(b, about(p), 20, ink, Rect2(16, 8, 508, 56))
	if not settled(p, Rect2(p.L + 80, 330, 380, 100)):
		p.ink(b).seg(Vector2(0, 70), Vector2(540, 70), ink, 2.0)
		_feel(p, b, Rect2(16, 74, 508, 38), RED, ink)
		p.meter(b, Vector2(42, 142), Vector2(50.5, 0), func(q, at: Vector2, i: int, lit: bool):
			q.box(Rect2(at.x - 21, at.y - 22, 42, 44), Color("e2c48c"), ink, 2.0)
			if lit:
				q.box(Rect2(at.x - 8, at.y - 15, 16, 30), Color("b8400e"), ink, 3.0)
				q.box(Rect2(at.x - 4, at.y - 11, 8, 22), hot)
			else:
				q.seg(at - Vector2(0, 9), at + Vector2(0, 9), Color(ink, 0.5), 3.0))
		p.words(b, p.facts(), 19, ink, Rect2(16, 176, 508, 50))
	if p.big.is_empty():   # nothing left to do here: the picture has the page
		return
	# The rack: three cards standing in their slots.
	var w := 206.0
	var x: float = p.R - 3 * (w + 10) + 10
	var h: float = p.B - 40.0
	var rack = p.ink()
	rack.box(Rect2(x - 18, 60, 3 * (w + 10) + 26, p.B - 60), ink, hot, 4.0)
	for i in p.big.size():
		var o := {"who": Rect2(14, 44, 104, 130), "icon": Rect2(126, 46, 68, 68), "name": Rect2(12, 180, w - 24, 78), "name_size": 32, "fx": Rect2(12, 262, w - 24, 78), "note": Rect2(12, 346, w - 24, 72)}
		p.card(i, Rect2(x + i * (w + 10), [18, 30, 12][i], w, h), 0, func(q, sz: Vector2, j):
			q.poly([Vector2(16, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y), Vector2(0, 16)], [pap, Color("eec98e"), pap][i], ink, 4.0)
			q.box(Rect2(0, 6, sz.x, 32), Color(BLOOD, 0.0), Color.TRANSPARENT)
			q.seg(Vector2(8, 38), Vector2(sz.x - 8, 38), BLOOD, 3.0)
			for a in 6:
				q.seg(Vector2(8, 344 + a * 26), Vector2(sz.x - 8, 344 + a * 26), Color(BLOOD, 0.35), 1.5)
			for a in 5:   # this week's punches
				q.box(Rect2(130 + a * 13, 128, 8, 20), ink if a < 5 - i else Color(ink, 0.18)), o)
	for i in p.big.size():
		p.head(p, "Card %d" % (i + 1), 19, BLOOD, Rect2(x + i * (w + 10) + 20, [20, 32, 14][i], w - 40, 32), {"align": CENTER})
	var lip = p.ink()   # the front of the rack, over the feet of the cards
	lip.box(Rect2(x - 18, p.B - 34, 3 * (w + 10) + 26, 36), ink, hot, 4.0)
	for i in 3:
		lip.box(Rect2(x + i * (w + 10) + w / 2 - 34, p.B - 26, 68, 20), hot)
		p.head(p, "Slot %s" % "ABC"[i], 16, ink, Rect2(x + i * (w + 10) + w / 2 - 34, p.B - 27, 68, 22), {"align": CENTER, "tiny": 14})


# ---------- 5 · Chapel Hill: three lancet windows. The name is on the hymn board. Support is candles lit. ----------

static func chapel_hill(p) -> void:
	var ink: Color = p.pal.ink
	var rose: Color = p.pal.accent
	var pap := Color("fbf4e6")
	var glow: Color = p.pal.glow
	var wood := Color("5a2f3c")
	var c: Control = p.at(Vector2(p.L, 88), 0)
	var k = p.ink(c)
	var tall := 384.0 if p.state == "regime" else 214.0
	k.poly([Vector2(0, 26), Vector2(230, 0), Vector2(460, 26), Vector2(460, tall), Vector2(0, tall)], wood, ink, 5.0)
	k.box(Rect2(14, 40, 340, 72), pap, ink, 3.0)
	k.box(Rect2(362, 40, 84, 72), pap, ink, 3.0)
	p.head(c, sign_name(p), 52, ink, Rect2(24, 40, 320, 72))
	p.head(c, number(p), 58, RED, Rect2(362, 40, 84, 72), {"align": CENTER})
	k.box(Rect2(14, 120, 432, 86), pap, ink, 3.0)
	p.words(c, about(p), 19, ink, Rect2(24, 124, 412, 78))
	if not settled(p, Rect2(p.L + 40, 340, 370, 100)):
		k.box(Rect2(14, 214, 432, 40), pap, ink, 3.0)
		_feel(p, c, Rect2(24, 215, 412, 38), RED, ink)
		k.box(Rect2(14, 322, 432, 50), pap, ink, 3.0)
		p.words(c, p.facts(), 18, ink, Rect2(24, 323, 412, 49), {"valign": MID})
		p.meter(c, Vector2(38, 289), Vector2(42.6, 0), func(q, at: Vector2, i: int, lit: bool):
			var h := 24.0 - (i * 7) % 5 * 2.0
			q.box(Rect2(at.x - 6, at.y + 26 - h, 12, h), pap, ink, 2.0)
			if lit:
				q.poly([at + Vector2(0, 26 - h - 21), at + Vector2(7, 26 - h - 7), at + Vector2(0, 26 - h - 1), at + Vector2(-7, 26 - h - 7)], glow, ink, 2.0), 28.0)
	var w := 212.0
	var x: float = p.R - 3 * (w + 10) + 10
	var h: float = p.B - 16.0
	for i in p.big.size():
		var o := {"icon": Rect2(w / 2 - 42, 62, 84, 84), "name": Rect2(16, 178, w - 32, 72), "name_size": 30, "fx": Rect2(16, 254, w - 32, 78), "align": CENTER, "note": Rect2(18, 334, w - 36, 60),
			"who": Rect2(w / 2 - 52, h - 162, 104, 132)}
		p.card(i, Rect2(x + i * (w + 10), 12, w, h), 0, func(q, sz: Vector2, _j):
			q.lancet(Rect2(Vector2.ZERO, sz), ink, pap, 4.0, 0.30)
			q.lancet(Rect2(8, 10, sz.x - 16, sz.y - 18), [rose, Color("6f9aa8"), Color("8a7bb8")][i], ink, 3.0, 0.30)
			var mid := Vector2(sz.x / 2, 104)
			for a in 12:   # the lead between the panes
				q.seg(mid + Vector2.from_angle(TAU * a / 12) * 52, mid + Vector2.from_angle(TAU * a / 12) * 66, ink, 3.0)
			q.disc(mid, 66, Color.TRANSPARENT, ink, 3.0)
			q.disc(mid, 52, pap, ink, 4.0)
			q.box(Rect2(12, 174, sz.x - 24, sz.y - 186), pap, ink, 4.0), o)


# ---------- 12 · Brightwater: a residents' notice, everything centred and very polite. Support is doors opened. ----------

static func brightwater(p) -> void:
	var ink: Color = p.pal.ink
	var gr := Color("2f6b45")
	var wh := Color("fbfaf3")
	var mx: float = p.W / 2.0
	var nx := mx - 400.0
	var k = p.ink()
	var tall := 238.0 if p.state == "regime" else 150.0
	k.box(Rect2(nx, 82, 800, tall), wh, gr, 3.0)
	k.box(Rect2(nx + 8, 90, 784, tall - 16), Color.TRANSPARENT, gr, 1.5)
	p.head(p, str(p.def.name), 46, ink, Rect2(nx + 30, 92, 740, 60), {"align": CENTER, "spread": 7})
	p.head(p, number(p), 46, RED, Rect2(nx + 704, 92, 76, 60), {"align": CENTER})
	k.seg(Vector2(mx - 60, 154), Vector2(mx + 60, 154), gr, 2.0)
	p.words(p, about(p), 19, ink, Rect2(nx + 40, 160, 720, 54), {"align": CENTER})
	if not settled(p, Rect2(mx - 190, 258, 380, 96), 0.0):
		p.meter(p, Vector2(mx - 198, 240), Vector2(44, 0), func(q, at: Vector2, _i: int, lit: bool):
			var x := at.x - 20
			var y := at.y - 21
			q.poly([Vector2(x + 4, y + 16), Vector2(x + 20, y), Vector2(x + 36, y + 16), Vector2(x + 36, y + 42), Vector2(x + 4, y + 42)], gr if lit else wh, ink, 3.0)
			q.box(Rect2(x + 15, y + 22, 10, 20), RED if lit else ink))
		p.head(p, p.mood_line(), 23, RED, Rect2(nx + 12, 222, 166, 40), {"align": RIGHT})
		p.words(p, p.count_line(), 17, ink, Rect2(mx + 226, 215, 160, 52), {"valign": MID})
		p.words(p, p.facts(), 18, ink, Rect2(nx + 30, 272, 740, 40), {"align": CENTER, "valign": MID})
	var cw := minf(400.0, (p.R - p.L - 40.0) / 3.0)
	var h := 218.0
	var x0: float = mx - (cw * 3 + 40) / 2.0
	for i in p.big.size():
		var o := {"name": Rect2(14, 36, cw - 28, 40), "name_size": 27, "fx": Rect2(16, 86, cw - 130, 54), "note": Rect2(16, 146, cw - 130, 64), "who": Rect2(cw - 110, 88, 90, 118), "col": ink}
		var b: Button = p.card(i, Rect2(x0 + i * (cw + 20), p.B - h - 4, cw, h), 0, func(q, sz: Vector2, _j):
			q.box(Rect2(0, 0, sz.x, sz.y), wh, gr, 3.0)
			q.box(Rect2(7, 7, sz.x - 14, sz.y - 14), Color.TRANSPARENT, gr, 1.5)
			q.disc(Vector2(sz.x / 2, 0), 38, wh, gr, 3.0)
			q.seg(Vector2(sz.x / 2 - 30, 80), Vector2(sz.x / 2 + 30, 80), gr, 2.0), o)
		p.pic(b, p.big[i].icon, Rect2(cw / 2 - 31, -31, 62, 62))
		(b.get_child(1) as Label).horizontal_alignment = CENTER


# ---------- 1 · The Exchange: the quote board. Jobs are listed, support is a chart that has to close above the line. ----------

static func exchange(p) -> void:
	var ink: Color = p.pal.ink
	var up: Color = p.pal.glow
	var pap := Color("eef0f6")
	var c: Control = p.at(Vector2(p.L, 88), 0)
	var k = p.ink(c)
	var tall := 372.0 if p.state == "regime" else 188.0
	k.box(Rect2(0, 0, 500, tall), ink, up, 3.0)
	p.head(c, "The " + sign_name(p), 58, pap, Rect2(20, 4, 380, 84))
	p.head(c, number(p), 58, up, Rect2(410, 4, 74, 84), {"align": RIGHT})
	k.seg(Vector2(16, 88), Vector2(484, 88), up, 2.0)
	p.words(c, about(p), 19, pap, Rect2(20, 96, 460, 78))
	if not settled(p, Rect2(p.L + 60, 310, 380, 100)):
		_feel(p, c, Rect2(20, 172, 462, 34), up, pap)
		k.seg(Vector2(20, 318), Vector2(480, 318), pap, 2.0)
		var ready_y := 318.0 - 6.1 * 10.0
		k.seg(Vector2(20, ready_y), Vector2(480, ready_y), RED, 3.0)
		p.head(c, "Ready", 16, Color("ff7a6a"), Rect2(20, ready_y - 26, 60, 24))
		for i in 10:
			var on: bool = p.known and p.support >= (i + 1) * 10
			var h := (i + 1) * 10.0
			var bx := 26.0 + i * 46.0
			if on:
				k.box(Rect2(bx, 318 - h, 32, h), up)
			else:
				k.box(Rect2(bx, 318 - h, 32, h), Color(up, 0.08), Color(up, 0.55), 2.0)
		p.words(c, p.facts(), 17, pap, Rect2(20, 322, 460, 49))
	if p.big.is_empty():   # nothing left to do here: the picture has the page
		return
	var w := minf(760.0, p.R - p.L - 566.0)
	var x: float = p.R - w
	var b = p.ink()
	b.box(Rect2(x, 16, w, p.B - 16), ink, up, 4.0)
	for r in [["Order", 122.0, 200.0], ["Trader", w - 126.0, 100.0]]:
		p.head(p, r[0], 20, Color(up, 0.9), Rect2(x + r[1], 20, r[2], 32))
	p.head(p, "Open", 20, Color("ff7a6a"), Rect2(x + 20, 20, 90, 32))
	var h: float = (p.B - 62.0) / 3.0
	for i in p.big.size():
		var o := {"icon": Rect2(18, h / 2 - 44, 88, 88), "name": Rect2(122, 8, w - 260, 44), "name_size": 32, "name_col": pap, "fx": Rect2(122, 54, w - 260, 54), "fx_col": up, "note": Rect2(122, h - 58, w - 260, 50), "note_col": Color(pap, 0.75),
			"who": Rect2(w - 126, 12, 96, h - 26), "who_col": pap, "who_paper": Color("2a3240")}
		p.card(i, Rect2(x, 54 + i * h, w, h), 0, func(q, sz: Vector2, _j):
			if i % 2 == 0:
				q.box(Rect2(6, 4, sz.x - 12, sz.y - 8), Color("1b2230"))
			q.seg(Vector2(12, 0), Vector2(sz.x - 12, 0), Color(up, 0.5), 2.0)
			q.poly([Vector2(sz.x - 158, sz.y / 2 + 9), Vector2(sz.x - 136, sz.y / 2 + 9), Vector2(sz.x - 147, sz.y / 2 - 11)], up), o)


# ---------- 3 · Northgate: the line-up wall. Jobs are booking boards with a mugshot over each. Support is visors handed in. ----------

static func northgate(p) -> void:
	var ink: Color = p.pal.ink
	var pap := Color("eef3f8")
	var sl := Color("455c75")
	var w := 206.0 if p.W > 1400 else 194.0
	var x: float = p.R - 3 * (w + 14) + 14
	var k = p.ink()
	if not p.big.is_empty():
		k.box(Rect2(x - 58, 12, p.R - x + 74, p.B - 16), pap, ink, 4.0)
	for i in (9 if not p.big.is_empty() else 0):   # how tall is trouble
		var y: float = 34.0 + i * (p.B - 70.0) / 8.0
		k.seg(Vector2(x - 56, y), Vector2(p.R + 14, y), sl, 3.0 if i % 2 == 0 else 1.5)
		if i % 2 == 0:
			p.head(p, str(200 - i * 10), 18, sl, Rect2(x - 54, y + 1, 44, 22))
	var c: Control = p.at(Vector2(p.L, 88), 0)
	var q0 = p.ink(c)
	q0.box(Rect2(0, 0, 470, 92), sl, ink, 5.0)
	q0.box(Rect2(8, 8, 454, 76), Color.TRANSPARENT, pap, 2.5)
	p.head(c, sign_name(p), 62, pap, Rect2(24, 4, 330, 84))
	p.head(c, number(p), 62, Color("ffb3aa"), Rect2(370, 4, 80, 84), {"align": CENTER})
	var tall := 250.0 if p.state == "regime" else 92.0
	q0.box(Rect2(0, 100, 470, tall), pap, ink, 4.0)
	p.words(c, about(p), 19, ink, Rect2(16, 106, 438, 72))
	if not settled(p, Rect2(p.L + 40, 320, 380, 100)):
		_feel(p, c, Rect2(16, 178, 438, 36), RED, ink)
		p.meter(c, Vector2(34, 250), Vector2(44.6, 0), func(q, at: Vector2, _i: int, lit: bool):
			var dome := PackedVector2Array()   # a visor: off and ours, or down and theirs
			for a in 11:
				dome.append(at + Vector2(-cos(PI * a / 10) * 18, -sin(PI * a / 10) * 21 + 3))
			dome.append(at + Vector2(18, 16))
			dome.append(at + Vector2(-18, 16))
			q.poly(dome, RED if lit else sl, ink, 3.0)
			if lit:
				q.poly([at + Vector2(-20, -14), at + Vector2(14, -25), at + Vector2(18, -16), at + Vector2(-16, -5)], pap, ink, 2.5)
			else:
				q.box(Rect2(at.x - 14, at.y - 6, 28, 12), ink))
		p.words(c, p.facts(), 18, ink, Rect2(16, 282, 438, 62))
	var hs := [52.0, 14.0, 70.0]
	for i in p.big.size():
		var top: float = 40.0 + hs[i] * 0.6
		var h: float = p.B - 22.0 - top
		var o := {"who": Rect2(w / 2 - 60, 6, 120, 146), "name": Rect2(10, 168, w - 20, 80), "name_size": 29, "name_col": pap, "fx": Rect2(10, 256, w - 20, 80), "fx_col": Color("ffb3aa"), "align": CENTER,
			"note": Rect2(12, 340, w - 24, 50), "note_col": Color(pap, 0.85), "note_size": 17, "icon": Rect2(w - 62, h - 66, 54, 54)}
		p.card(i, Rect2(x + i * (w + 14), top, w, h), 0, func(q, sz: Vector2, _j):
			for a in [-1.0, 1.0]:
				q.seg(Vector2(sz.x / 2 + a * 60, 120), Vector2(sz.x / 2 + a * 82, 164), ink, 3.0)
			q.box(Rect2(6, 170, sz.x, sz.y - 168), Color(ink, 0.35))
			q.box(Rect2(0, 162, sz.x, sz.y - 162), ink, pap, 3.0)
			q.seg(Vector2(14, 250), Vector2(sz.x - 14, 250), Color(pap, 0.5), 2.0), o)


# ---------- 8 · Broadcast Hill: three sets, all on. Support is signal, bar by bar. ----------

static func broadcast_hill(p) -> void:
	var ink: Color = p.pal.ink
	var teal: Color = p.pal.accent
	var pap := Color("fdf0e6")
	# The name runs along the bottom like a news caption.
	var y: float = p.B - 122.0
	var k = p.ink()
	k.poly([Vector2(-10, y), Vector2(556, y), Vector2(532, y + 78), Vector2(-10, y + 78)], ink)
	k.box(Rect2(-10, y + 78, 542, 44), RED)
	p.head(p, sign_name(p), 60, pap, Rect2(p.L, y, 416, 78))
	p.head(p, number(p), 60, Color("ffd23e"), Rect2(p.L + 420, y, 70, 78), {"align": CENTER})
	if p.state == "regime":
		p.head(p, p.mood_line(), 22, pap, Rect2(p.L, y + 80, 170, 40))
		p.words(p, p.count_line(), 18, pap, Rect2(p.L + 176, y + 80, 320, 40), {"valign": MID})
	var a: Control = p.at(Vector2(p.L, 88), 0)
	p.ink(a).box(Rect2(0, 0, 430, 104 if p.state == "regime" else 90), pap, ink, 4.0)
	p.words(a, about(p), 19, ink, Rect2(14, 8, 402, 90))
	if not settled(p, Rect2(p.L + 40, 300, 380, 100)):
		var m: Control = p.at(Vector2(p.L, y - 186), 0)
		var q = p.ink(m)
		q.box(Rect2(0, 0, 430, 176), pap, ink, 4.0)
		for i in 10:
			var on: bool = p.known and p.support >= (i + 1) * 10
			var h := 16.0 + i * 8.6
			q.box(Rect2(18 + i * 40.0, 112 - h, 30, h), teal if on else pap, ink, 3.0)
		q.seg(Vector2(18 + 6 * 40 - 5, 16), Vector2(18 + 6 * 40 - 5, 120), RED, 5.0)
		p.head(m, "Signal", 22, ink, Rect2(18, 10, 120, 30))
		p.words(m, p.facts(), 18, ink, Rect2(16, 120, 398, 52))
	var w := 314.0
	var h: float = (p.B - 40.0) / 2.0
	var x: float = p.R - 2 * w - 14
	var at := [Rect2(x + (w + 14) / 2, 30, w, h - 14), Rect2(x, 30 + h, w, h), Rect2(x + w + 14, 30 + h, w, h)]
	var set_col := [teal, Color("e8a23c"), Color("b8506a")]
	for i in p.big.size():
		var r: Rect2 = at[i]
		var o := {"icon": Rect2(24, 22, 64, 64), "name": Rect2(94, 20, 112, 68), "name_size": 26, "fx": Rect2(24, 92, 180, 66), "note": Rect2(24, 160, 180, r.size.y - 200), "note_size": 17, "who": Rect2(w - 98, 26, 80, 106)}
		p.card(i, r, 0, func(q, sz: Vector2, _j):
			if i == 0:
				for s in [-1.0, 1.0]:
					q.seg(Vector2(sz.x / 2 + s * 10, 2), Vector2(sz.x / 2 + s * 62, -34), ink, 5.0)
					q.disc(Vector2(sz.x / 2 + s * 62, -34), 6, RED)
			q.box(Rect2(8, 9, sz.x, sz.y), Color(ink, 0.4))
			q.box(Rect2(Vector2.ZERO, sz), set_col[i], ink, 5.0)
			var scr := Rect2(14, 12, 200, sz.y - 46)
			var pts := PackedVector2Array()   # a bulging screen
			for c in [[scr.position, Vector2(1, 1)], [Vector2(scr.end.x, scr.position.y), Vector2(-1, 1)], [scr.end, Vector2(-1, -1)], [Vector2(scr.position.x, scr.end.y), Vector2(1, -1)]]:
				var o1: Vector2 = c[0] + Vector2(c[1].x * 16, 0)
				var o2: Vector2 = c[0] + Vector2(0, c[1].y * 16)
				pts.append_array([o2, c[0] + c[1] * 5.0, o1] if c[1].x * c[1].y > 0 else [o1, c[0] + c[1] * 5.0, o2])
			q.poly(pts, pap, ink, 4.0)
			for s in 7:
				q.seg(Vector2(20, 30 + s * (sz.y - 80) / 7.0), Vector2(208, 30 + s * (sz.y - 80) / 7.0), Color(teal, 0.16), 5.0)
			for s in 2:   # the two knobs nobody has turned in years
				q.disc(Vector2(sz.x - 76 + s * 40, sz.y - 52), 13, pap, ink, 3.0)
				q.seg(Vector2(sz.x - 76 + s * 40, sz.y - 52), Vector2(sz.x - 76 + s * 40 + 7, sz.y - 60), ink, 3.0)
			for s in 5:
				q.seg(Vector2(24 + s * 11, sz.y - 22), Vector2(24 + s * 11, sz.y - 10), ink, 4.0), o)


# ---------- 10 · Kell: case files in the hatch. Support is a tally scratched in the wall. ----------

static func kell(p) -> void:
	var ink: Color = p.pal.ink
	var pap := Color("e6e6de")
	var yel: Color = p.pal.accent
	var c: Control = p.at(Vector2(p.L, 88), 0)
	var k = p.ink(c)
	var tall := 398.0 if p.state == "regime" else 236.0
	k.box(Rect2(0, 0, 440, tall), Color("bcbcb4"), ink, 5.0)
	p.head(c, sign_name(p), 118, Color(pap, 0.9), Rect2(22, 6, 260, 132))   # cut into the concrete: light under, ink over
	p.head(c, sign_name(p), 118, ink, Rect2(18, 2, 260, 132))
	p.head(c, number(p), 84, RED, Rect2(310, 14, 112, 112), {"align": RIGHT})
	p.words(c, about(p), 19, ink, Rect2(18, 138, 404, 76))
	if not settled(p, Rect2(p.L + 40, 350, 360, 100)):
		_feel(p, c, Rect2(18, 216, 404, 36), BLOOD, ink)
		p.meter(c, Vector2(52, 292), Vector2(36, 0), func(q, at: Vector2, i: int, lit: bool):
			var g := 26.0 if i >= 5 else 0.0   # two bundles of five
			var x := at.x + g
			var col := RED if lit else Color(ink, 0.32)
			if i % 5 < 4:
				q.path([Vector2(x - 2, at.y - 27), Vector2(x + 2, at.y), Vector2(x - 1, at.y + 27)], col, 8.0 if lit else 5.0)
			else:
				q.seg(Vector2(x - 158, at.y + 18), Vector2(x - 14, at.y - 20), col, 8.0 if lit else 5.0), 0.0)
		k.seg(Vector2(52 + 36 * 5.5 + 26 - 4, 262), Vector2(52 + 36 * 5.5 + 26 - 4, 322), BLOOD, 5.0)
		p.words(c, p.facts(), 18, ink, Rect2(18, 334, 404, 58))
	if p.big.is_empty():   # nothing left to do here: the picture has the page
		return
	var w := minf(700.0, p.R - p.L - 582.0)
	var x: float = p.R - w
	var h: float = (p.B - 16.0) / 3.0
	var bars = p.ink()
	bars.box(Rect2(x - 14, 0, w + 24, p.B), Color("2a2a28"), ink, 5.0)
	for i in p.big.size():
		var tab: float = [0.0, 0.31, 0.62][i] * w
		var sz := Vector2(w - 14, h - 6)
		var o := {"icon": Rect2(18, 52, 84, 84), "name": Rect2(tab + 16, 1, w * 0.36 - 16, 42), "name_size": 29, "name_col": ink, "fx": Rect2(122, 52, sz.x - 250, 54), "note": Rect2(122, 110, sz.x - 250, h - 124), "who": Rect2(sz.x - 116, 50, 96, h - 66)}
		p.card(i, Rect2(x, 8 + i * h, sz.x, sz.y), 0, func(q, s2: Vector2, _j):
			var body := [Vector2(0, 42), Vector2(tab + 4, 42), Vector2(tab + 14, 0), Vector2(tab + w * 0.36 + 8, 0), Vector2(minf(tab + w * 0.36 + 20, s2.x), 42), Vector2(s2.x, 42), Vector2(s2.x, s2.y), Vector2(0, s2.y)]
			q.poly(off(body, Vector2.ZERO), [Color("d9d0ae"), Color("cdc7b0"), Color("d9d0ae")][i], ink, 4.0)
			q.box(Rect2(10, 48, s2.x - 20, s2.y - 56), Color("f2efe0"))
			for a in 4:   # what they didn't want you to read
				q.box(Rect2(s2.x - 300 + a * 43, s2.y - 26, 34, 11), Color(ink, 0.85)), o)
	var front = p.ink()
	for a in 2:
		front.box(Rect2([x - 12, p.R - 4][a], 0, 12, p.B), ink, Color("6a6a64"), 2.0)
	front.box(Rect2(x - 14, p.B - 8, w + 24, 10), yel, ink, 2.0)


# ---------- 6 · Continuity Square: three banners off the ministry's front. Support is people standing. ----------

static func continuity_square(p) -> void:
	var ink: Color = p.pal.ink
	var pap := Color("f6ebc8")
	var gold: Color = p.pal.accent
	var c: Control = p.at(Vector2(p.L, 88), 0)
	var k = p.ink(c)
	k.box(Rect2(0, 0, 520, 16), gold, ink, 4.0)
	k.box(Rect2(10, 16, 500, 106), pap, ink, 4.0)
	k.box(Rect2(0, 122, 520, 16), gold, ink, 4.0)
	p.head(c, "Continuity", 50, ink, Rect2(28, 14, 370, 60), {"spread": 8})
	p.head(c, "Square", 50, ink, Rect2(28, 64, 370, 60), {"spread": 8})
	p.head(c, number(p), 88, RED, Rect2(400, 18, 96, 102), {"align": CENTER})
	var tall := 236.0 if p.state == "regime" else 92.0
	k.box(Rect2(10, 144, 500, tall), pap, ink, 4.0)
	p.words(c, about(p), 19, ink, Rect2(26, 145, 468, 75))
	if not settled(p, Rect2(p.L + 70, 350, 380, 100)):
		_feel(p, c, Rect2(26, 218, 468, 36), RED, ink)
		p.meter(c, Vector2(46, 296), Vector2(47.5, 0), func(q, at: Vector2, i: int, lit: bool):
			var col := RED if lit else Color(ink, 0.22)
			q.disc(at + Vector2(0, -18), 8, col, ink if lit else Color.TRANSPARENT, 2.0)
			q.poly([at + Vector2(-10, -7), at + Vector2(10, -7), at + Vector2(8, 26), at + Vector2(-8, 26)], col, ink if lit else Color.TRANSPARENT, 2.0)
			if lit:   # up on their feet with a fist in the air
				q.seg(at + Vector2(9, -5), at + Vector2(17, -28), ink, 8.0)
				q.seg(at + Vector2(9, -5), at + Vector2(17, -28), RED, 5.0), 34.0)
		p.words(c, p.facts(), 18, ink, Rect2(26, 326, 468, 50))
	if p.big.is_empty():   # nothing left to do here: the picture has the page
		return
	var w := 202.0
	var x: float = p.R - 3 * (w + 14) + 10
	var pole = p.ink()
	pole.box(Rect2(x - 22, 10, p.R - x + 26, 13), gold, ink, 4.0)
	var h: float = p.B - 16.0
	for i in p.big.size():
		var o := {"icon": Rect2(w / 2 - 44, 30, 88, 88), "name": Rect2(14, 132, w - 28, 76), "name_size": 33, "name_col": pap, "fx": Rect2(14, 212, w - 28, 80), "fx_col": pap, "align": CENTER, "note": Rect2(16, 292, w - 32, 74), "note_col": Color(pap, 0.85),
			"who": Rect2(w / 2 - 50, 372, 100, 126), "who_col": pap, "who_paper": Color("33475c")}
		p.card(i, Rect2(x + i * (w + 14), 16, w, h), 0, func(q, sz: Vector2, j):
			var cloth := Color("455c75") if (j.ops as Array).is_empty() else Color("a51d15")   # theirs, until you send someone
			var cut := [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(sz.x / 2, sz.y - 44), Vector2(0, sz.y)]
			q.poly(off(cut, Vector2(8, 8)), Color(ink, 0.35))
			q.poly(off(cut, Vector2.ZERO), cloth, ink, 5.0)
			q.path([Vector2(12, 6), Vector2(12, sz.y - 24)], gold, 3.0)
			q.path([Vector2(sz.x - 12, 6), Vector2(sz.x - 12, sz.y - 24)], gold, 3.0)
			q.disc(Vector2(sz.x / 2, 74), 52, pap, gold, 5.0), o)
