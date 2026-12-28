extends RefCounted
## The automated squad (moved out of tools/mission_sim.gd for NOOT M1, Dec 15, so the campaign
## playthrough bot, the balance table and the drawn autoplay all play missions the same way).
## Two simple player policies against the guard AI:
##   quiet: sneak, take guards down by hand, talk the Wavering one over, shoot only once spotted
##   loud:  walk in and shoot anything worth shooting
## Both use the diversion tools (lights out early, radio from the box, smoke on the run home,
## flash when 2+ guards bunch) unless use_tools is off.

static var use_tools := true
static var white_flag := true

const Battle = preload("res://scripts/tactics/battle.gd")


static func play(params: Dictionary, loud: bool) -> RefCounted:
	var b = Battle.create_mission(params)
	b.white_flag = white_flag
	while not b.is_over():
		for u in b.alive_units(Battle.US):
			act(b, u, loud)
		if b.is_over():
			break
		b.end_turn()
	return b


static func act(b, u, loud: bool) -> void:
	if b.kind == "hold":
		_act_hold(b, u, loud)
		return
	if b.kind == "escort":
		_act_escort(b, u, loud)
		return
	if b.kind == "walk":
		_act_walk(b, u, loud)
		return
	for _step in range(4):
		if not u.alive() or u.ap <= 0:
			return
		if b.stabilize(u):
			continue
		if b.revive(u):
			continue
		if use_tools and _use_tool(b, u):
			continue
		if b.upload >= b.upload_turns or u.defected:
			if b.leave(u):
				return
			if _spotted(b, u):
				var t0 = b._best_target(u)
				if t0 != null and b.chance(u, t0) >= 50 and b.shoot(u, t0):
					continue
			if not _step_toward(b, u, _south_row(), loud):
				return
			continue
		var adj = _adjacent_enemy(b, u)
		if adj != null and b.subdue(u, adj):
			continue
		if _ambush(b, u):
			continue
		var w = _wavering(b, u)
		if w != null and b.persuade(u, w):
			continue
		if b.do_upload(u):
			continue
		if loud and _any_alert(b):
			b.act_unit(u)  # the M4 fight policy: best covered tile, then shoot
			return
		if loud or _spotted(b, u):
			var t = b._best_target(u)
			if t != null and b.chance(u, t) >= 50 and b.shoot(u, t):
				continue
		if b.can_upload(u) == false and b.box != Vector2i(-1, -1) and Battle._cheb(u.pos, b.box) == 1:
			b.overwatch(u)  # waiting on the second upload turn
			return
		if not _step_toward(b, u, _box_ring(b), loud):
			if loud:
				b.overwatch(u)
			return


## What every nonviolent turn starts with: help the fallen, take down or talk over whoever is in reach,
## and (the loud policy only) shoot. Returns true if the unit did something and should look again.
static func _nonviolent_basics(b, u, loud: bool) -> bool:
	if b.stabilize(u) or b.revive(u):
		return true
	var adj = _adjacent_enemy(b, u)
	if adj != null and b.subdue(u, adj):
		return true
	var w = _wavering(b, u)
	if w != null and b.persuade(u, w):
		return true
	if loud:
		var t = b._best_target(u)
		if t != null and b.chance(u, t) >= 50 and b.shoot(u, t):
			return true
	return false


## When the job is done (or lost): get out by the south edge.
static func _go_home(b, u) -> bool:
	if b.leave(u):
		return false
	return _step_toward(b, u, _south_row(), true)


## The strike: get onto the picket line and stay on it.
static func _act_hold(b, u, loud: bool) -> void:
	for _step in range(4):
		if not u.alive() or u.ap <= 0:
			return
		if b.objective_done():
			if not _go_home(b, u):
				return
			continue
		if _nonviolent_basics(b, u, loud):
			continue
		if u.pos in b.pickets:
			return   # holding the line is the job
		var free: Array = b.pickets.filter(func(p): return b.unit_at(p) == null)
		if free.is_empty():
			# The line is full: stand right behind it, arms linked.
			for p in b.pickets:
				for q in Battle.area3(p):
					if b.standable(q) and q.y >= p.y:
						free.append(q)
		if free.is_empty() or u.pos in free or not _step_toward(b, u, free, true):
			return


## The march: walk with it. Marshals ring the head of the march, so any policeman who reaches it has one of
## yours beside him (he can't push into the crowd), and whoever stands in the road gets taken down.
static func _act_escort(b, u, loud: bool) -> void:
	for _step in range(4):
		if not u.alive() or u.ap <= 0:
			return
		if b.objective_done() or b.crowd_broken:
			if not _go_home(b, u):
				return
			continue
		if _nonviolent_basics(b, u, loud):
			continue
		var last: int = b.crowd_route.size() - 1
		var next: Vector2i = b.crowd_route[mini(b.crowd_i + 1, last)]
		# Someone in the road and nobody on him yet: go and stand beside him (the takedown is next turn's two actions).
		var goals: Array = []
		for g in b.alive_units(Battle.REGIME):
			if Battle._cheb(g.pos, next) > 1 and Battle._cheb(g.pos, b.crowd_pos()) > 1:
				continue
			if Battle._cheb(u.pos, g.pos) <= 1 and not b.shield_blocks(u, g):
				return   # already on him: hold here, take him down next turn
			if b.alive_units(Battle.US).any(func(o): return o != u and Battle._cheb(o.pos, g.pos) <= 1 and not b.shield_blocks(o, g)):
				continue
			for q in Battle.area3(g.pos):
				if b.standable(q) and not b.shield_blocks_from(u, g, q) and not q in b.crowd_route:
					goals.append(q)
		if goals.is_empty():
			# The ring around where the march steps next, off the road itself.
			for q in Battle.area3(next):
				if not q in b.crowd_route and (b.standable(q) or q == u.pos):
					goals.append(q)
		if goals.is_empty() or u.pos in goals or not _step_toward(b, u, goals, true):
			return


## Diversion tools, spec §4. Returns true if a tool was used (or the unit
## walked toward the junction box), so act() loops.
static func _use_tool(b, u) -> bool:
	# Flash: 2+ guards bunched within the defector's reach.
	if u.flash > 0:
		var best := Vector2i(-1, -1)
		var most := 1
		for g in b.alive_units(Battle.REGIME):
			for p in Battle.area3(g.pos):
				var n: int = b.flash_targets(p).filter(func(x): return x.stun == 0).size()
				if n > most and b.can_flash(u, p):
					best = p
					most = n
		if best.x >= 0:
			return b.flashbang(u, best)
	# Smoke: on the run home, once a guard can see us, cloud ourselves.
	if (b.upload >= b.upload_turns or u.defected) and _spotted(b, u) and b.can_smoke(u, u.pos):
		return b.smoke(u, u.pos)
	# Radio: You at the box before the upload, guards within 6.
	if b.can_radio(u) and b.upload == 0 and b.radio_chance() > 0:
		var near: bool = b.alive_units(Battle.REGIME).any(func(g): return Battle._cheb(g.pos, u.pos) <= 6)
		if near:
			b.radio(u)
			return true
	# Lights out: early, by the squad member nearest the junction box (not You).
	if Battle.in_bounds(b.junction) and not b.lights_used and b.turn <= 4 and not u.is_you and b.upload == 0 and _lights_runner(b) == u:
		if b.lights_out(u):
			return true
		var ring := []
		for p in Battle.area3(b.junction):
			if p != b.junction and b.standable(p):
				ring.append(p)
		if u.ap >= 1 and _step_toward(b, u, ring, false):
			return true
	return false


static func _lights_runner(b):
	var best = null
	for m in b.alive_units(Battle.US):
		if m.is_you or m.defected:
			continue
		if best == null or Battle._manhattan(m.pos, b.junction) < Battle._manhattan(best.pos, b.junction):
			best = m
	return best


## Close in and take a guard down by hand in the same turn: one move to a tile
## next to him, then Subdue.
static func _ambush(b, u) -> bool:
	if u.ap < Battle.AP_PER_TURN:
		return false
	var r: Dictionary = b.reachable(u, 1)
	for g in b.alive_units(Battle.REGIME):
		for p in r:
			if Battle._cheb(p, g.pos) == 1 and not b.shield_blocks_from(u, g, p) and (b.turn > 3 or not _watched(b, p, g)):
				b.move(u, p)
				return b.subdue(u, g)
	return false


## Would any other patrolling guard see a unit standing on `p`?
static func _watched(b, p: Vector2i, except) -> bool:
	for g in b.alive_units(Battle.REGIME):
		if g != except and g.state == Battle.PATROL and Battle._cheb(g.pos, p) <= b.sight and b.line_of_sight(g.pos, p):
			return true
	return false


## Tiles a patrol will pass close enough to spot a sneaking unit.
static func _danger(b) -> Dictionary:
	var out := {}
	for g in b.alive_units(Battle.REGIME):
		if g.state != Battle.PATROL or g.route.is_empty():
			continue
		var pts: Array = [g.pos]
		for w in g.route:
			var a: Vector2i = pts[pts.size() - 1]
			while a != w:
				a += Vector2i(signi(w.x - a.x), signi(w.y - a.y))
				pts.append(a)
		for c in pts:
			for dx in range(-Battle.HIDDEN_SIGHT, Battle.HIDDEN_SIGHT + 1):
				for dy in range(-Battle.HIDDEN_SIGHT, Battle.HIDDEN_SIGHT + 1):
					out[c + Vector2i(dx, dy)] = true
	return out


static func _any_alert(b) -> bool:
	return b.alive_units(Battle.REGIME).any(func(g): return g.state != Battle.PATROL)


static func _spotted(b, u) -> bool:
	for g in b.alive_units(Battle.REGIME):
		if g.state != Battle.PATROL and b.chance(g, u) > 0:
			return true
	return false


static func _adjacent_enemy(b, u):
	for g in b.alive_units(Battle.REGIME):
		if b.can_subdue(u, g):
			return g
	return null


static func _wavering(b, u):
	for g in b.alive_units(Battle.REGIME):
		if b.can_persuade(u, g):
			return g
	return null


static func _box_ring(b) -> Array:
	var out := []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var p: Vector2i = b.box + Vector2i(dx, dy)
			if p != b.box and Battle.in_bounds(p) and (b.tile(p) == Battle.FLOOR or b.tile(p) == Battle.HIGH):
				out.append(p)
	return out


static func _south_row() -> Array:
	var out := []
	for x in range(Battle.W):
		out.append(Vector2i(x, Battle.H - 1))
	return out


## Walking distance to the nearest goal tile, ignoring units.
static func _field(b, goals: Array) -> Dictionary:
	var dist := {}
	var queue: Array = []
	for g in goals:
		dist[g] = 0
		queue.append(g)
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var q: Vector2i = p + d
			if dist.has(q) or not Battle.in_bounds(q):
				continue
			if b.tile(q) != Battle.FLOOR and b.tile(q) != Battle.HIGH:
				continue
			dist[q] = dist[p] + 1
			queue.append(q)
	return dist


## Sneak if nobody's onto us yet and we have the full turn, else a normal move.
static func _step_toward(b, u, goals: Array, loud: bool) -> bool:
	var field := _field(b, goals)
	var here: int = field.get(u.pos, 999)
	if here == 0:
		return false
	var quiet: bool = not loud and not b.alarm and u.ap >= Battle.AP_PER_TURN and not _spotted(b, u)
	var danger := _danger(b) if quiet and b.turn <= 3 else {}
	var best: Vector2i = u.pos
	var best_d := here + (6 if danger.has(u.pos) else 0)
	for p in (b.sneak_reach(u) if quiet else b.reachable(u, 1)):
		var d: int = field.get(p, 999) + (6 if danger.has(p) else 0)
		if d < best_d or (d == best_d and best != u.pos and b._exposure(u, p) < b._exposure(u, best)):
			best = p
			best_d = d
	if best == u.pos:
		return false
	return b.sneak(u, best) if quiet else b.move(u, best)


## The printer's street: she walks for the south edge whenever nobody can shoot her on the way, the others go ahead of her
## and take the patrols down by hand. Whoever has a clear run leaves once she has.
static func _act_walk(b, u, loud: bool) -> void:
	for _step in range(4):
		if not u.alive() or u.ap <= 0:
			return
		if b.stabilize(u) or b.revive(u):
			continue
		if b.load_at.x >= 0 and b.take_load(u):
			continue
		var her = null
		for o in b.alive_units(Battle.US):
			if o.asset:
				her = o
		if u.asset or her == null:
			if b.leave(u):
				return
		if u.asset:
			if not _walk_on(b, u):
				return
			continue
		var adj = _adjacent_enemy(b, u)
		if adj != null and b.subdue(u, adj):
			continue
		if _ambush(b, u):
			continue
		var w = _wavering(b, u)
		if w != null and b.persuade(u, w):
			continue
		if loud or _spotted(b, u) or (her != null and _spotted(b, her)):
			var t = b._best_target(u)
			if t != null and b.chance(u, t) >= 45 and b.shoot(u, t):
				continue
		var goals := _south_row()
		if her != null and u.pos.y > her.pos.y + 5 and u.pos.y > b.line_next() + 1:
			return   # far enough ahead of her: wait
		if not _step_toward(b, u, goals, loud or u.pos.y <= b.line_next()):
			return


## Her step: the reachable tile nearest the way out that no patrol would notice her on; the line leaves her no choice.
static func _walk_on(b, u) -> bool:
	var field := _field(b, _south_row())
	var best: Vector2i = u.pos
	var best_v := 999.0
	for p in b.reachable(u, u.ap).keys() + [u.pos]:
		var v := float(field.get(p, 999))
		if not b.sneak_spotters(u, p).is_empty():
			v += 7.0
		for g in b.alive_units(Battle.REGIME):
			if g.state != Battle.PATROL:
				v += b.chance_from(g.pos, p) / 20.0
		if p.y <= b.line_next():
			v += 100.0
		if v < best_v:
			best = p
			best_v = v
	return best != u.pos and b.move(u, best)
