extends RefCounted
## Tactical core (docs/slice-spec.md §9, M4): a turn-based skirmish as plain
## data. No scenes: the tactical scene reads and drives this, tests run it headless.
##
## Grid: W x H tiles. Crates are half cover, containers full cover; neither can
## be stood on. Gantry tiles are high ground and walkable.
## Each unit: 2 AP, 2 HP. Move = 1 AP per 4 tiles. Shoot = 1 AP, a hit does 1.
## Hit chance: 65 base, half cover -20, full -40, high ground +10, flanking +20,
## clamped 5-95. Cover only counts on the side facing the shooter.
##
## Mission mode (M5, the Signal Box): the same rules plus noise, an alarm with
## reinforcements, the signal box upload, extraction from the south edge,
## Sneak / Subdue / Overwatch / Stabilize / Persuade, and permadeath.
##
## Diversion tools (J1.5, docs/diversion-tools-spec.md): Smoke, Lights out,
## fake Radio call, defector Flashbang. Abstract game actions only: the game
## shows effect and cost, never how the real thing works.

const W := 14
const H := 14

const FLOOR := 0
const HALF := 1
const FULL := 2
const HIGH := 3
const BOX := 4  # the signal box: blocks like a container, upload from next to it

const US := "us"
const REGIME := "regime"

const PATROL := "patrol"
const ALERT := "alert"
const RETREAT := "retreat"

const AP_PER_TURN := 2
const MAX_HP := 2
const TILES_PER_AP := 4
const BASE_HIT := 65
const SIGHT := 9  # Chebyshev tiles a patrolling guard can spot you from
const TURN_LIMIT := 40

const MISSION_SIGHT := 7    # guards see less far in the dark depot yard
const HIDDEN_SIGHT := 2     # a sneaking unit is only spotted this close
const NOISE_MAX := 10
const NOISE_SHOT := 3
const NOISE_SUBDUE := 1
const NOISE_RADIUS := 3     # tiles of hearing per point of noise made
const REINFORCE_DELAY := 2
const REINFORCEMENTS := 3
const UPLOAD_TURNS := 2
const BLEED_TURNS := 2
const PERSUADE_RANGE := 3
const NOISE_SHOUT := 2      # a guard who spots you yells for the others
const BROADCAST_STUN := 1   # regime turns the guards lose watching the footage air

## Loud-play fix (Nov 26): your opening shot catches patrolling guards off guard. Each one it wakes spends
## his next turn diving for cover instead of shooting back (XCOM-style). Subdues, shouts and other noise don't.
const CAUGHT_OFF_GUARD := true
## 8.5 pass (Nov 26, first-timer review: "the quiet route looks like the trap"): a guard who was
## on patrol when the regime turn began spots and shouts, takes cover or closes in, but holds
## fire until next turn. Guards only shoot a hidden (sneaking) unit they can actually spot.
const FIRST_CONTACT := true
const SEARCH_SIGHT := 4     # an alerted guard can aim at a sneaking unit this close (patrols: HIDDEN_SIGHT)
# White Flag step 1 (Nov 26, Duff: "Build it (lights don't drain)"): guards have nerve. A hit, a
# partner within PARTNER_RANGE going down / subdued / coming over, a flashbang and the broadcast
# each drain 1. At 0 he breaks: surrenders if one of yours is within SURRENDER_RANGE and in sight,
# else runs north and stops shooting. Lights out drains nothing (it hits nearly every guard at
# once and pushed quiet 3 v 4 survival to 87%; without it it stays 66%, in Duff's 60-70%).
const WHITE_FLAG := true
const NERVE := 3
const SURRENDER_RANGE := 3
const PARTNER_RANGE := 4
const EXTRA_GUARDS := 1    # J1.5 rebalance: the depot posts one more guard than the run's count
## Studio mascot cameo (docs/MASCOT.md; Duff kept the art Nov 26): a three-eyed fox sprayed on the
## south face of one container block. Rare, flavour only: it never changes a shot, a sight line or noise.
const FOX_CHANCE := 35       # % of Signal Box fights the fox is on a wall
const FOX_WALLS := [Vector2i(2, 9), Vector2i(9, 7), Vector2i(6, 12), Vector2i(1, 4), Vector2i(2, 1)]  # left tile of a 2-wide block
const JUNCTION := 5         # the floodlight junction box: blocks movement, not sight
const JUNCTION_POS := Vector2i(0, 8)
const SMOKE_CHARGES := 1
const SMOKE_RANGE := 5
const SMOKE_TURNS := 2      # regime turns the cloud lasts
const SMOKE_PENALTY := 30   # to hit a unit standing in smoke
const NOISE_SMOKE := 2
const DARK_TURNS := 3
const DARK_ROWS := 6        # rows 0..6: the box's half of the yard, under the floodlight
const NOISE_LIGHTS := 1
const RADIO_BASE := 30
const RADIO_PER_LEGIT := 10
const RADIO_CAP := 85
const RADIO_GUARDS := 2
const BUSY_TURNS := 2
const NOISE_RADIO_FAIL := 3
const FLASH_RANGE := 4
const FLASH_STUN := 1
const NOISE_FLASH := 4

# ---- Fights at full depth (NOOT M2, Dec 15, 2026). All of it is switched on by `deep`, which every real
# mission sets; bare test yards and the old skirmish keep the M4 rules.
# Facing: a unit faces the way it last moved or fired. A patrol doesn't see what is behind him (unless it
# is right next to him), and a shot into someone's back is easier.
const REAR_BONUS := 15
# Height: climbing onto high ground costs an extra step; shooting up at it is harder; you see further from it.
const UPHILL_PENALTY := 10
const HIGH_SIGHT := 2
const CLIMB_COST := 2
# Classes (data/cast.json "classes"): what each one does that the others can't.
const TALKER_BONUS := 15      # persuade chance; a talker also reaches one tile further
const MEDIC_REACH := 2        # stabilize from this far; a medic also gets one person back up per mission
const SCOUT_SNEAK := 6        # tiles a scout sneaks (everyone else: TILES_PER_AP)
const SCOUT_HIDDEN_SIGHT := 1 # a patrol spots a sneaking scout only from here
const SHOOTER_BONUS := 15
const STEWARD_HP := 3
# Regime kinds, and who answers them: shield (scout or steward: get behind him, or take him by hand),
# marksman (smoke, or a shooter), officer (a shooter: nobody near him loses their nerve), rookie (a talker).
const SHIELD_FRONT := 30      # off a shot into a riot shield's front
const MARKSMAN_BONUS := 15
const ROOKIE_NERVE := 2
# Nonviolent missions (strike = "hold", march = "escort"): the police press with batons, not rifles,
# until someone on your side fires. A baton takes a hit point; at 0 you are dragged off (arrested, not dead).
const BATON_HIT := 70
const LINKED_ARMS := 25       # off a baton swing at someone with one of yours next to them
const CROWD_MORALE := 3
## Walking somebody out ("walk", the printer's street): she is slow and unarmed, what she carries costs whoever has it one
## action a turn, and a line of police comes down the street behind you, a row at a time. Nobody can shoot a line like that.
const WATER := 6            # a canal: nobody walks on it, everybody sees across it, and it hides nobody
const ASSET_PACE := 3       # tiles per action for someone you are walking out (everyone else: TILES_PER_AP)
const LINE_PACE := 1        # rows the line comes down after every regime turn
const LINE_RUN := 2         # ...once the alarm has gone
const MARSHAL_RANGE := 3      # the march only moves with one of yours this close


class Unit:
	var name := ""
	var side := ""
	var pos := Vector2i.ZERO
	var hp := MAX_HP
	var ap := AP_PER_TURN
	var state := ALERT
	var route: Array = []
	var route_i := 0
	var escaped := false
	# Mission mode
	var is_you := false
	var op := -1             # index into the run's operatives (-1 = not one of ours)
	var wavering := false
	var defected := false
	var hidden := false      # moved by Sneak and hasn't been loud since
	var overwatch := false
	var subdued := false
	var bleed := 0           # your turns left before a downed squadmate dies
	var stabilized := false
	var dead := false
	var nerve := NERVE       # White Flag: at 0 he breaks (runs, or surrenders if you're close)
	var surrendered := false # hands up: out of the fight, a prisoner (hp 0, not a kill)
	var calm := false        # was on patrol when your turn began (CAUGHT_OFF_GUARD)
	var startled := false    # woken by your gunfire this turn: dives for cover next regime turn
	# Diversion tools (J1.5)
	var busy := 0            # regime turns chasing a fake radio call
	var stun := 0            # regime turns lost to a flashbang
	var flash := 0           # flashbangs carried (a defector brings 1)
	var check := Vector2i(-1, -1)  # where a guard walks to look (the junction box)
	# Fights at full depth (M2)
	var cls := ""            # squad class: talker, medic, scout, shooter, steward ("" = none)
	var kind := ""           # regime kind: "" (plain guard), shield, marksman, officer, rookie
	var facing := Vector2i.ZERO  # ZERO = facing doesn't apply to this unit
	var revives := 0         # a medic's one "get them back up"
	var cuffed := false      # beaten down with a baton and dragged off: arrested, never dead
	var asset := false       # the one being walked out: no gun, no orders to give
	var carries := false     # carrying what she won't leave behind: one action fewer a turn

	func alive() -> bool:
		return hp > 0 and not escaped

	func downed() -> bool:
		return hp <= 0 and not dead and not escaped


var tiles := PackedInt32Array()
var units: Array = []
var rng := RandomNumberGenerator.new()
var side := US
var turn := 1
var log: Array[String] = []

var mission := false
var sight := SIGHT
var noise := 0
var alarm := false
var reinforce_in := 0       # turns until reinforcements arrive (0 = none coming)
var stunned := 0            # regime turns the guards spend staring at the broadcast
var upload := 0
var last_upload_turn := 0
var box := Vector2i(-1, -1)
var legitimacy := 0
var kills := 0
var defections := 0
var smoke_left := SMOKE_CHARGES
var smokes: Array = []      # [[centre: Vector2i, regime turns left: int]]
var dark := 0               # turns the floodlit half stays dark
var lights_used := false
var radio_used := false
var white_flag := WHITE_FLAG  # missions only; fight saves from before it resume with it on (mission_sim "nowf" turns it off)
var prisoners := 0          # guards who surrendered
var fled := 0               # guards who broke and ran
var fox := Vector2i(-1, -1)  # left tile of the container block the fox is sprayed on (-1 = none this fight)
var fox_found := false
var fresh: Array = []       # 8.5 pass: guards on patrol when this regime turn began; they don't shoot it
# Data-driven missions (NOOT M1, Dec 15): everything a mission definition (data/missions.json) can change.
var mission_id := ""        # "" = the legacy hard-wired Signal Box
var junction := JUNCTION_POS  # the floodlight junction box on this map ((-1, -1) = none)
## The first fight of a new game (Campaign.mission_params): whoever is left behind is carried out hurt, not dead.
## It changes what the result says, never a shot, a guard or a die.
var rescue := false
var upload_turns := UPLOAD_TURNS  # separate turns of work the objective needs
var reinforcements := REINFORCEMENTS
var reinforce_delay := REINFORCE_DELAY
var obj := {}               # words for the objective: {noun, start, done} (empty = the signal box's own lines)
var deep := false           # M2 rules on (facing, height, classes, kinds)
var kind := "upload"        # "upload" (work the objective), "hold" (strike), "escort" (march)
var nonviolent := false     # batons until someone of yours fires
var shots_fired := false    # one of yours fired in a nonviolent mission (the Ledger's "first shot")
var pickets: Array = []     # hold: the tiles of the picket line
var hold_need := 3          # hold: how many of them must be manned at the end of your turn
var crowd_route: Array = [] # escort: the march's tiles, first to last
var crowd_i := 0
var crowd_morale := CROWD_MORALE
var crowd_broken := false
var wave_n := 0              # nonviolent missions: police who arrive at the end of every regime turn...
var wave_until := 0         # ...up to and including this turn
var wave_pct := 0           # ...each wave with this chance of one more (the balance knob)
var line_y := -99           # walk: the row the police line stands on; everyone of yours on it or north of it has been taken (-99 = no line)
var load_at := Vector2i(-1, -1)  # walk: where the load lies if whoever had it went down
var load_out := false       # walk: it got off the map
var lost := false           # walk: the one you came for won't be leaving
var baton_hit := BATON_HIT  # a mission can make its police hit harder or softer (balance knob)


# ---------- setup ----------

func setup_empty(seed_value: int) -> void:
	rng.seed = seed_value
	tiles.resize(W * H)
	tiles.fill(FLOOR)
	units.clear()
	side = US
	turn = 1


## The Rail Yards skirmish: the street from the render test plus the depot
## yard. '.' floor, 'h' crate, 'F' container, 'G' gantry. North (row 0) is
## the regime's way out; the squad comes in from the south.
const STREET := [
	"..............",
	"..FF......FF..",
	"..........h...",
	"....h.........",
	".FF.....GGG...",
	"......h.......",
	"...h.....FF...",
	".........FF...",
	"..FF...h......",
	"..FF..........",
	"......GG...h..",
	".h............",
	"......FF....h.",
	"..............",
]


static func create_skirmish(seed_value: int) -> RefCounted:
	var b = load("res://scripts/tactics/battle.gd").new()
	b.setup_empty(seed_value)
	for y in range(H):
		for x in range(W):
			var c: String = STREET[y][x]
			b.set_tile(Vector2i(x, y), {"h": HALF, "F": FULL, "G": HIGH}.get(c, FLOOR))
	b.add_unit("You", US, Vector2i(3, 13))
	b.add_unit("Mara", US, Vector2i(7, 13))
	b.add_unit("Kesh", US, Vector2i(11, 13))
	var routes := [
		[Vector2i(1, 2), Vector2i(7, 2)],
		[Vector2i(12, 3), Vector2i(12, 7)],
		[Vector2i(5, 6), Vector2i(8, 6)],
		[Vector2i(9, 0), Vector2i(4, 0)],
	]
	for i in range(routes.size()):
		var g = b.add_unit("Guard %d" % (i + 1), REGIME, routes[i][0])
		g.route = routes[i]
	return b


## The Signal Box (spec §9). `params`: {guards, legitimacy, squad: [{name, op,
## is_you}], seed}. The box sits at the north end of the depot yard; the squad
## comes in from the south edge and leaves the same way.
const BOX_POS := Vector2i(7, 1)
const GUARD_ROUTES := [
	[Vector2i(1, 2), Vector2i(7, 2)],
	[Vector2i(12, 3), Vector2i(12, 7)],
	[Vector2i(5, 6), Vector2i(8, 6)],
	[Vector2i(9, 0), Vector2i(4, 0)],
	[Vector2i(10, 5), Vector2i(13, 5)],  # J1.5: 5th guard, east yard. Tuned so the squad gets out ~64% (Duff: 60-70% survival)
	[Vector2i(1, 6), Vector2i(1, 10)],
	[Vector2i(10, 9), Vector2i(13, 9)],
	[Vector2i(8, 8), Vector2i(12, 8)],
]
const SQUAD_XS := [3, 7, 11, 1, 5, 9]


static func create_mission(params: Dictionary) -> RefCounted:
	var mid := str(params.get("mission", ""))
	if mid != "":
		var def: Dictionary = load("res://scripts/sim/data.gd").mission(mid)
		if not def.is_empty():
			return create_from_def(def, params)
	var b = create_skirmish(int(params.get("seed", 1)))
	b.units.clear()
	b.mission = true
	b.sight = MISSION_SIGHT
	b.legitimacy = int(params.get("legitimacy", 0))
	b.box = BOX_POS
	b.set_tile(BOX_POS, BOX)
	b.set_tile(JUNCTION_POS, JUNCTION)
	var squad: Array = params.get("squad", [{"name": "You", "op": 0, "is_you": true}])
	for i in range(mini(squad.size(), SQUAD_XS.size())):
		var m: Dictionary = squad[i]
		var u = b.add_unit(str(m.name), US, Vector2i(SQUAD_XS[i], H - 1))
		u.op = int(m.get("op", -1))
		u.is_you = bool(m.get("is_you", false))
		b._enlist(u, str(m.get("cls", "")))
	b.deep = true
	var n := clampi(int(params.get("guards", 4)) + EXTRA_GUARDS, 1, GUARD_ROUTES.size())
	var waver: int = b.rng.randi_range(0, n - 1)
	for i in range(n):
		var g = b.add_unit("Guard %d" % (i + 1), REGIME, GUARD_ROUTES[i][0])
		g.route = GUARD_ROUTES[i]
		g.wavering = i == waver
		b._post(g, "")
	b.white_flag = WHITE_FLAG
	# Its own RNG off the seed, so the fox never shifts the fight's dice.
	var fr := RandomNumberGenerator.new()
	fr.seed = int(params.get("seed", 1)) * 7919 + 17
	if fr.randi_range(1, 100) <= FOX_CHANCE:
		b.place_fox(fr.randi_range(0, FOX_WALLS.size() - 1))
	b._mark_calm()
	return b


## A mission built from its definition (data/missions.json; format in docs/DATA_FORMATS.md).
## Map legend: '.' floor, 'h' half cover, 'F' full cover, 'G' high ground, 'B' the objective
## (blocks like a container, worked from next to it), 'J' the floodlight junction box.
## The squad enters on `spawns` and leaves by the south edge, as in the Signal Box.
static func create_from_def(def: Dictionary, params: Dictionary) -> RefCounted:
	var b = load("res://scripts/tactics/battle.gd").new()
	b.setup_empty(int(params.get("seed", 1)))
	b.mission = true
	b.mission_id = str(def.get("id", ""))
	b.sight = int(def.get("sight", MISSION_SIGHT))
	b.legitimacy = int(params.get("legitimacy", 0))
	b.junction = Vector2i(-1, -1)
	var rows: Array = def.get("map", [])
	for y in range(mini(H, rows.size())):
		var row := str(rows[y])
		for x in range(mini(W, row.length())):
			var p := Vector2i(x, y)
			match row[x]:
				"h": b.set_tile(p, HALF)
				"F": b.set_tile(p, FULL)
				"G": b.set_tile(p, HIGH)
				"B":
					b.set_tile(p, BOX)
					b.box = p
				"J":
					b.set_tile(p, JUNCTION)
					b.junction = p
				"~": b.set_tile(p, WATER)
	b.upload_turns = int(def.get("work_turns", UPLOAD_TURNS))
	b.reinforcements = int(def.get("reinforcements", REINFORCEMENTS))
	b.reinforce_delay = int(def.get("reinforce_delay", REINFORCE_DELAY))
	b.obj = def.get("objective", {})
	b.rescue = bool(params.get("rescue", false))
	var squad: Array = params.get("squad", [{"name": "You", "op": 0, "is_you": true}])
	var spawns: Array = def.get("spawns", [])
	for i in range(mini(squad.size(), spawns.size())):
		var m: Dictionary = squad[i]
		var u = b.add_unit(str(m.name), US, _v(spawns[i]))
		u.op = int(m.get("op", -1))
		u.is_you = bool(m.get("is_you", false))
		b._enlist(u, str(m.get("cls", "")))
		u.hp = clampi(int(m.get("hp", u.hp)), 1, u.hp)   # somebody who was hurt earlier tonight
	b.deep = true
	b.kind = str(def.get("kind", "upload"))
	if b.kind == "walk":
		var who: Dictionary = def.get("asset", {})
		var a = b.add_unit(str(who.get("name", "The printer")), US, _v(who.get("at", [6, 1])))
		a.facing = Vector2i.DOWN
		a.asset = true
		a.carries = true
		a.ap = b.ap_full(a)
		b.line_y = int(params.get("line_from", def.get("line_from", -2)))
	b.nonviolent = b.kind in ["hold", "escort"]
	b.pickets = (def.get("pickets", []) as Array).map(func(w): return _v(w))
	b.hold_need = int(def.get("hold_need", 3))
	b.crowd_route = (def.get("crowd", []) as Array).map(func(w): return _v(w))
	b.wave_n = int(params.get("wave_n", def.get("wave_n", 0)))
	b.wave_until = int(def.get("wave_until", 0))
	b.baton_hit = int(params.get("baton", def.get("baton", BATON_HIT)))
	b.hold_need = int(params.get("hold_need", b.hold_need))
	if b.kind != "upload":
		b.upload_turns = int(params.get("work_turns", def.get("work_turns", 4 if b.kind == "hold" else 1)))   # a walk is one: she's out
	var kinds: Array = def.get("kinds", [])
	var routes: Array = def.get("routes", [])
	var n := int(params.get("guards", int(def.get("guards", 4)))) + int(def.get("extra", 0))
	var extra_pct := int(params.get("extra_pct", def.get("extra_pct", 0)))   # balance knob: a chance of one more guard
	if b.nonviolent:
		b.wave_pct = extra_pct   # at a strike or a march the knob is on the waves, not the first line
	elif extra_pct > 0 and b.rng.randi_range(1, 100) <= extra_pct:
		n += 1
	n = clampi(n, 1, routes.size())
	var waver: int = b.rng.randi_range(0, n - 1)
	for i in range(n):
		var route: Array = (routes[i] as Array).map(func(w): return _v(w))
		var k := str(kinds[i]) if i < kinds.size() else ""
		var g = b.add_unit("%s %d" % [k.capitalize() if k != "" else "Guard", i + 1], REGIME, route[0])
		g.route = route
		g.wavering = i == waver
		b._post(g, k)
		if b.nonviolent:
			g.state = ALERT   # a police line doesn't patrol: it knows exactly where you are
	b.white_flag = WHITE_FLAG
	if def.has("fox_walls"):
		var fr := RandomNumberGenerator.new()
		fr.seed = int(params.get("seed", 1)) * 7919 + 17
		if fr.randi_range(1, 100) <= FOX_CHANCE:
			b.place_fox(fr.randi_range(0, FOX_WALLS.size() - 1))
	b._mark_calm()
	return b


static func _v(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


## One of yours takes the field with a class.
func _enlist(u: Unit, cls: String) -> void:
	u.cls = cls
	u.facing = Vector2i.UP
	if cls == "steward":
		u.hp = STEWARD_HP
	if cls == "medic":
		u.revives = 1


## A guard takes his post as a kind, facing down his route.
func _post(g: Unit, kind: String) -> void:
	g.kind = kind
	g.facing = Vector2i.DOWN
	if g.route.size() > 1:
		g.facing = dir_to(g.route[0], g.route[1])
	match kind:
		"rookie":
			g.nerve = ROOKIE_NERVE
			g.wavering = true
		"officer":
			g.wavering = false


## Actions a turn: two, and one fewer for whoever carries the load.
func ap_full(u: Unit) -> int:
	return AP_PER_TURN - (1 if u.carries else 0)


## Tiles one action is good for.
func pace(u: Unit) -> int:
	return ASSET_PACE if u.asset else TILES_PER_AP


func max_hp(u: Unit) -> int:
	return STEWARD_HP if u.cls == "steward" else MAX_HP


## The one compass direction from a toward b (the longer axis wins; a tie goes north-south).
static func dir_to(a: Vector2i, b: Vector2i) -> Vector2i:
	var d := b - a
	if d == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(d.x) > absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


## Is `from` behind this unit (in the half of the board at his back)?
func behind(u: Unit, from: Vector2i) -> bool:
	if not deep or u.facing == Vector2i.ZERO:
		return false
	var d := from - u.pos
	return d.x * u.facing.x + d.y * u.facing.y < 0


func _face(u: Unit, toward: Vector2i) -> void:
	if deep and u.facing != Vector2i.ZERO and toward != u.pos:
		u.facing = dir_to(u.pos, toward)


## Puts the fox on FOX_WALLS[i] (tactical.gd forces it the first time a player ever fights).
func place_fox(i: int) -> void:
	var wall: Vector2i = FOX_WALLS[clampi(i, 0, FOX_WALLS.size() - 1)]
	for x in 2:   # only where the Signal Box's containers stand: on another map it hung in the air
		if tile(wall + Vector2i(x, 0)) != FULL or tile(wall + Vector2i(x, 1)) != FLOOR:
			return
	fox = wall
	fox_found = false


## True once, the first time one of ours stands right in front of the fox (the row south of it).
func check_fox(u) -> bool:
	if fox.x < 0 or fox_found or u.side != US:
		return false
	if u.pos.y == fox.y + 1 and u.pos.x >= fox.x - 1 and u.pos.x <= fox.x + 2:
		fox_found = true
		log.append("Someone sprayed a three-eyed fox on the container. It watches %s go by." % u.name)
		return true
	return false


## Mid-fight save (scripts/fight_save.gd): every script variable of the Battle and its Units,
## plus the RNG's seed and state so the regime plays on exactly as it would have.
func to_dict() -> Dictionary:
	var d := _vars(self)
	d.erase("rng")
	d.erase("units")
	d["rng_seed"] = rng.seed
	d["rng_state"] = rng.state
	d["units"] = units.map(func(u): return _vars(u))
	return d


static func from_dict(d: Dictionary) -> RefCounted:
	var b = load("res://scripts/tactics/battle.gd").new()
	for k in d:
		if k in ["units", "rng_seed", "rng_state"]:
			continue
		_put(b, k, d[k])
	b.rng.seed = int(d.get("rng_seed", 1))
	b.rng.state = int(d.get("rng_state", 0))
	b.units.clear()
	for ud in d.get("units", []):
		var u := Unit.new()
		for k in ud:
			_put(u, k, ud[k])
		b.units.append(u)
	return b


static func _vars(o: Object) -> Dictionary:
	var d := {}
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = o.get(p.name)
			d[p.name] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	return d


## Typed arrays (log: Array[String]) won't take a plain Array: fill them in place.
static func _put(o: Object, k: String, v) -> void:
	var cur = o.get(k)
	if cur is Array and v is Array:
		cur.assign(v)
	elif typeof(cur) == typeof(v) or cur == null:
		o.set(k, v)


## A whole skirmish with both sides on the simple policy. For tests and the sim.
static func play_auto(seed_value: int) -> RefCounted:
	var b = create_skirmish(seed_value)
	while b.winner() == "" and b.turn <= TURN_LIMIT:
		for u in b.alive_units(US):
			b.act_unit(u)
		b.end_turn()
	return b


func set_tile(p: Vector2i, kind: int) -> void:
	tiles[p.y * W + p.x] = kind


func tile(p: Vector2i) -> int:
	return tiles[p.y * W + p.x]


func add_unit(unit_name: String, unit_side: String, p: Vector2i) -> Unit:
	var u := Unit.new()
	u.name = unit_name
	u.side = unit_side
	u.pos = p
	u.state = PATROL if unit_side == REGIME else ALERT
	units.append(u)
	return u


# ---------- queries ----------

static func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H


static func clamp_chance(c: int) -> int:
	return clampi(c, 5, 95)


func unit_at(p: Vector2i) -> Unit:
	for u in units:
		if u.alive() and u.pos == p:
			return u
	return null


func alive_units(which: String) -> Array:
	return units.filter(func(u): return u.side == which and u.alive())


func enemies_of(u: Unit) -> Array:
	return alive_units(REGIME if u.side == US else US)


func standable(p: Vector2i) -> bool:
	return in_bounds(p) and (tile(p) == FLOOR or tile(p) == HIGH) and unit_at(p) == null and p != crowd_pos()


## Containers and the signal box block sight and give full cover.
func _blocks(p: Vector2i) -> bool:
	return tile(p) == FULL or tile(p) == BOX


## Tiles reachable with `ap` action points: {Vector2i: steps}. 4-way steps,
## cover and units block. Excludes the unit's own tile.
func reachable(u: Unit, ap: int) -> Dictionary:
	return _reach(u, pace(u) * mini(ap, u.ap))


## Tiles within `limit` steps. Climbing onto high ground costs CLIMB_COST steps (deep rules).
func _reach(u: Unit, limit: int) -> Dictionary:
	var dist := {u.pos: 0}
	var queue: Array[Vector2i] = [u.pos]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if dist[p] >= limit:
			continue
		for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n: Vector2i = p + d
			if not standable(n):
				continue
			var step := CLIMB_COST if deep and tile(n) == HIGH and tile(p) != HIGH else 1
			var nd: int = dist[p] + step
			if nd > limit or (dist.has(n) and dist[n] <= nd):
				continue
			dist[n] = nd
			queue.append(n)
	dist.erase(u.pos)
	return dist


## Where this unit can sneak to: a scout goes further.
## Which patrols would notice `u` sneaking on `p`, going by where they stand and look right now. Asks the same can_spot
## they use, so scouts, smoke, the dark, high ground and "one tile behind his back" all come out right.
func sneak_spotters(u: Unit, p: Vector2i) -> Array:
	var was_at := u.pos
	var was_hidden := u.hidden
	u.pos = p
	u.hidden = true
	var out: Array = alive_units(REGIME).filter(func(g): return g.state == PATROL and g.nerve > 0 and g.stun <= 0 and g.busy <= 0 and can_spot(g.pos, u, g))
	u.pos = was_at
	u.hidden = was_hidden
	return out


func sneak_reach(u: Unit) -> Dictionary:
	if u.asset or u.ap < ap_full(u):
		return {}   # she only ever walks one way, and it is quiet (move)
	return _reach(u, SCOUT_SNEAK if deep and u.cls == "scout" else TILES_PER_AP)


## Step-by-step path to `dest` (for the scene to animate). Empty if unreachable.
func path_to(u: Unit, dest: Vector2i) -> Array[Vector2i]:
	var parent := {u.pos: u.pos}
	var queue: Array[Vector2i] = [u.pos]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if p == dest:
			break
		for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n: Vector2i = p + d
			if not parent.has(n) and standable(n):
				parent[n] = p
				queue.append(n)
	var out: Array[Vector2i] = []
	if not parent.has(dest):
		return out
	var at := dest
	while at != u.pos:
		out.push_front(at)
		at = parent[at]
	return out


## Containers block sight; crates don't. Cover right next to either end
## doesn't block (you lean out from it, and you shoot at what's behind it).
func line_of_sight(a: Vector2i, b: Vector2i) -> bool:
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var p := a
	while p != b:
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
		if p == b:
			break
		if in_smoke(p):
			return false  # smoke: nothing is seen or hit through the cloud
		if _cheb(p, a) <= 1 or _cheb(p, b) <= 1:
			continue
		if _blocks(p):
			return false
	return true


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## Best cover at `target` on the side facing `shooter`: FLOOR (none), HALF or FULL.
func cover_against(target: Vector2i, shooter: Vector2i) -> int:
	var best := FLOOR
	var sx := signi(shooter.x - target.x)
	var sy := signi(shooter.y - target.y)
	for n in [Vector2i(target.x + sx, target.y), Vector2i(target.x, target.y + sy)]:
		if n == target or not in_bounds(n):
			continue
		var t := tile(n)
		if t == FULL or t == BOX:
			best = FULL
		elif t == HALF and best != FULL:
			best = HALF
	return best


func _has_any_cover(p: Vector2i) -> bool:
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var n: Vector2i = p + d
		if in_bounds(n) and tile(n) != FLOOR and tile(n) != HIGH and tile(n) != JUNCTION and tile(n) != WATER:
			return true
	return false


## Hit chance in percent for a shot from `from` at `to`. 0 if there's no line of sight.
func chance_from(from: Vector2i, to: Vector2i) -> int:
	if from == to or not line_of_sight(from, to):
		return 0
	var c := BASE_HIT
	match cover_against(to, from):
		HALF:
			c -= 20
		FULL:
			c -= 40
		_:
			if _has_any_cover(to):
				c += 20  # flanked: they're behind cover, but not from this side
	if tile(from) == HIGH and tile(to) != HIGH:
		c += 10
	if in_smoke(to):
		c -= SMOKE_PENALTY  # firing blind at where you last saw them
	return clamp_chance(c)


func chance(shooter: Unit, target: Unit) -> int:
	var c := chance_from(shooter.pos, target.pos)
	if c <= 0 or not deep:
		return c
	for part in shot_parts(shooter, target):
		c += int(part[1])
	return clamp_chance(c)


## What changes this shot beyond the tiles it crosses, as [label, +/- percent] rows (for the preview:
## no hidden math). Cover, flank, smoke and plain high ground are already in chance_from.
func shot_parts(shooter: Unit, target: Unit) -> Array:
	var out := []
	if not deep:
		return out
	if tile(target.pos) == HIGH and tile(shooter.pos) != HIGH:
		out.append(["uphill", -UPHILL_PENALTY])
	if behind(target, shooter.pos):
		out.append(["from behind", REAR_BONUS])
	elif target.kind == "shield":
		out.append(["riot shield", -SHIELD_FRONT])
	if shooter.cls == "shooter":
		out.append(["shooter", SHOOTER_BONUS])
	if shooter.kind == "marksman":
		out.append(["marksman", MARKSMAN_BONUS])
	return out


## What a guard can do on his next turn, for "threat on tap". Mirrors _fight:
## he moves up to 2 AP, or moves 1 AP and shoots (only at 15%+).
## {"move": {tile: true}, "shoot": {tile: best hit %}}. Shoot covers every
## floor/high tile he could fire on, empty or not, so you can plan around it.
const AI_MIN_SHOT := 15

func threat(g: Unit) -> Dictionary:
	var keep := g.ap
	g.ap = AP_PER_TURN
	var move_to := reachable(g, AP_PER_TURN)
	var from: Array = reachable(g, 1).keys()
	g.ap = keep
	from.append(g.pos)
	var shoot := {}
	for y in range(H):
		for x in range(W):
			var p := Vector2i(x, y)
			if p == g.pos or not (tile(p) == FLOOR or tile(p) == HIGH):
				continue
			var best := 0
			for q in from:
				best = maxi(best, chance_from(q, p))
			if best >= AI_MIN_SHOT:
				shoot[p] = best
	var mv := {}
	for p in move_to:
		mv[p] = true
	return {"move": mv, "shoot": shoot}


## Shot preview for the Shoot button: {"chance", "result" ("down"/"wounded"), "noise"}.
func shot_preview(u: Unit, target: Unit) -> Dictionary:
	return {
		"chance": chance(u, target),
		"result": "down" if target.hp <= 1 else "wounded",
		"noise": NOISE_SHOT if mission and u.side == US and not nonviolent else 0,
		"parts": shot_parts(u, target),
		"first_shot": nonviolent and not shots_fired and u.side == US,
	}


func winner() -> String:
	if mission:
		return ""
	if alive_units(US).is_empty():
		return REGIME
	if alive_units(REGIME).is_empty():
		return US
	return ""


# ---------- actions ----------

func move(u: Unit, dest: Vector2i) -> bool:
	var r := reachable(u, u.ap)
	if not r.has(dest):
		return false
	u.ap -= ceili(float(r[dest]) / pace(u))
	_face(u, dest)
	u.pos = dest
	u.hidden = u.asset   # thirty years of night shifts: patrols notice her as late as they would a sneaker
	if u.side == REGIME:
		_trigger_overwatch(u)
	check_fox(u)
	return true


## Returns true on a hit. Shooting (and being shot at) alerts every guard.
func shoot(u: Unit, target: Unit) -> bool:
	var c := chance(u, target)
	if not u.alive() or u.asset or u.ap < 1 or c <= 0 or not target.alive():
		return false
	u.ap -= 1
	return _fire(u, target, c)


func _fire(u: Unit, target: Unit, c: int) -> bool:
	u.hidden = false
	_face(u, target.pos)
	if nonviolent and u.side == US and not shots_fired:
		shots_fired = true
		crowd_morale -= 1
		log.append("%s %s the first shot. The batons go away and the rifles come out" % [u.name, _verb(u, "fires")])
	if u.side == US and side == US:
		for g in alive_units(REGIME):
			g.startled = g.startled or g.state == PATROL   # caught off guard by your opening shot
	alert_all("%s %s" % [u.name, _verb(u, "fires")])
	if u.side == US:
		add_noise(NOISE_SHOT, u.pos)
	var hit := rng.randi_range(1, 100) <= c
	if hit:
		target.hp -= 1
		log.append("%s %s %s (%d%%)%s" % [u.name, _verb(u, "hits"), target.name, c, ", down" if target.hp <= 0 else ""])
		if target.side == REGIME and target.hp > 0:
			_shake(target, 1)   # may break him; a surrender sets hp 0 but isn't a kill (fresh-eyes, Nov 26)
		if target.hp <= 0 and mission and not target.surrendered:
			if target.side == REGIME:
				kills += 1
				_unflee(target)
				_shake_near(target.pos, 1)
			else:
				target.bleed = BLEED_TURNS
				_drop_load(target)
	else:
		log.append("%s %s %s (%d%%)" % [u.name, _verb(u, "misses"), target.name, c])
	return hit


# ---------- mission actions ----------

## One silent move of up to 4 tiles for both AP. Patrols only spot a sneaking
## unit from HIDDEN_SIGHT tiles away.
func sneak(u: Unit, dest: Vector2i) -> bool:
	if not mission or u.ap < ap_full(u) or not sneak_reach(u).has(dest):
		return false
	u.ap = 0
	_face(u, dest)
	u.pos = dest
	u.hidden = true
	check_fox(u)
	return true


func can_subdue(u: Unit, target: Unit) -> bool:
	return mission and u.alive() and not u.asset and target != null and u.ap >= subdue_cost(u, target) and target.alive() \
		and target.side != u.side and _cheb(u.pos, target.pos) == 1 and not shield_blocks(u, target)


## Taking a guard down by hand is one action, as it always was. At a strike or a march it is a wrestling
## match with a policeman braced in a line: the whole turn (both actions), unless he's stunned.
func subdue_cost(_u: Unit, target: Unit) -> int:
	if not deep or not nonviolent or target == null or target.stun > 0:
		return 1
	return AP_PER_TURN


## Facing and the takedown (deep rules). A riot shield covers everything but his back: come from behind him,
## send a steward (who takes anyone from anywhere), or stun him first.
func shield_blocks(u: Unit, target: Unit) -> bool:
	return shield_blocks_from(u, target, u.pos)


## Non-lethal takedown from an adjacent tile. Always works; it's close and quiet.
func subdue(u: Unit, target: Unit) -> bool:
	if not can_subdue(u, target):
		return false
	u.ap -= subdue_cost(u, target)
	target.hp = 0
	target.subdued = true
	_unflee(target)
	log.append("%s %s %s" % [u.name, _verb(u, "subdues"), target.name])
	_shake_near(target.pos, 1)
	add_noise(NOISE_SUBDUE, target.pos)
	return true


## Spend the rest of the turn watching: the first guard that moves where this
## unit can see it draws a shot.
func overwatch(u: Unit) -> bool:
	if not mission or not u.alive() or u.asset or u.ap < 1:
		return false
	u.ap = 0
	u.overwatch = true
	log.append("%s %s on overwatch" % [u.name, _verb(u, "is")])
	return true


func _trigger_overwatch(g: Unit) -> void:
	for w in alive_units(US):
		if not g.alive():
			return
		if not w.overwatch or _cheb(w.pos, g.pos) > sight:
			continue
		var c := chance(w, g)
		if c > 0:
			w.overwatch = false
			log.append("%s %s" % [w.name, _verb(w, "reacts")])
			_fire(w, g, c)


func can_upload(u: Unit) -> bool:
	return mission and u.alive() and box.x >= 0 and u.ap >= 1 and upload < upload_turns \
		and last_upload_turn != turn and _cheb(u.pos, box) == 1


## Work the signal box. Two separate turns of it and the footage airs; every
## screen in the district lights up and every guard knows where you are.
func do_upload(u: Unit) -> bool:
	if not can_upload(u):
		return false
	u.ap -= 1
	upload += 1
	last_upload_turn = turn
	if upload < upload_turns:
		log.append("%s %s %s" % [u.name, _verb(u, "starts"), str(obj.get("start", "the upload"))])
		return true
	log.append(str(obj.get("done", "The footage is on every screen in the district")))
	alert_all("the broadcast")
	stunned = BROADCAST_STUN
	for g in alive_units(REGIME):
		_shake(g, 1)
	return true


func stabilize_target(u: Unit) -> Unit:
	if not mission or not u.alive() or u.ap < 1:
		return null
	var reach := MEDIC_REACH if deep and u.cls == "medic" else 1
	for o in units:
		if o.side == US and o.downed() and not o.stabilized and _cheb(u.pos, o.pos) <= reach:
			return o
	return null


## Would that shield stop `u` if `u` stood on `from`? (The bot picks which side to come at him from.)
func shield_blocks_from(u: Unit, target: Unit, from: Vector2i) -> bool:
	if not deep or u.cls == "steward" or target.stun > 0 or target.facing == Vector2i.ZERO or target.side != REGIME:
		return false
	var d := from - target.pos
	var dot := d.x * target.facing.x + d.y * target.facing.y
	return target.kind == "shield" and dot >= 0   # a shield covers everything but his back


## A medic's once-a-mission: someone down and stable next to them gets back up on 1 HP (no moves this turn).
func revive_target(u: Unit) -> Unit:
	if not mission or not u.alive() or u.ap < 1 or u.revives <= 0:
		return null
	for o in units:
		if o.side == US and o.downed() and o.stabilized and not o.cuffed and _cheb(u.pos, o.pos) <= 1:
			return o
	return null


func revive(u: Unit) -> bool:
	var o := revive_target(u)
	if o == null:
		return false
	u.ap -= 1
	u.revives -= 1
	o.hp = 1
	o.ap = 0
	o.stabilized = false
	o.bleed = 0
	log.append("%s %s %s back on their feet" % [u.name, _verb(u, "gets"), o.name])
	return true


func stabilize(u: Unit) -> bool:
	var o := stabilize_target(u)
	if o == null:
		return false
	u.ap -= 1
	o.stabilized = true
	log.append("%s %s %s" % [u.name, _verb(u, "stabilizes"), o.name])
	return true


func can_leave(u: Unit) -> bool:
	return mission and u.alive() and u.pos.y == H - 1


## Off the south edge and out of the mission.
func leave(u: Unit) -> bool:
	if not can_leave(u):
		return false
	u.ap = 0
	u.escaped = true
	log.append("%s %s out%s" % [u.name, _verb(u, "gets"), " with %s" % obj.get("load", "it") if u.carries else ""])
	if u.carries:
		load_out = true
	if u.asset:
		upload = upload_turns
		log.append(str(obj.get("done", "She's out")))
	return true


## Hand it over: anyone next to whoever has it (or to where it fell) can take it for one action. Smoke-free, no dice.
func can_take_load(u: Unit) -> bool:
	return kind == "walk" and u.alive() and not u.carries and u.ap >= 1 and _load_from(u) != Vector2i(-1, -1)


func _load_from(u: Unit) -> Vector2i:
	if load_at.x >= 0 and _cheb(u.pos, load_at) <= 1:
		return load_at
	for o in alive_units(US):
		if o.carries and _cheb(o.pos, u.pos) <= 1:
			return o.pos
	return Vector2i(-1, -1)


func take_load(u: Unit) -> bool:
	if not can_take_load(u):
		return false
	u.ap -= 1
	for o in alive_units(US):
		o.carries = false
	load_at = Vector2i(-1, -1)
	u.carries = true
	log.append("%s %s %s" % [u.name, _verb(u, "takes"), obj.get("load", "it")])
	return true


func _drop_load(u: Unit) -> void:
	if u.carries:
		u.carries = false
		load_at = u.pos


## The row the line will stand on when their turn is over: anyone of yours still on it, or behind it, is taken.
func line_next() -> int:
	return line_y + (LINE_RUN if alarm else LINE_PACE)


## The line comes down the street. It takes whoever it reaches, without a shot: shields in front, vans behind.
func _sweep() -> void:
	if kind != "walk":
		return
	line_y = line_next()
	for g in alive_units(REGIME):
		if g.pos.y <= line_y:
			g.escaped = true   # he falls in with the line
	for u in units:
		if u.side == US and not u.escaped and not u.cuffed and u.pos.y <= line_y:
			_drop_load(u)
			u.hp = 0
			u.cuffed = true
			u.stabilized = true
			log.append("The line reaches %s" % u.name)
	if load_at.x >= 0 and load_at.y <= line_y:
		load_at = Vector2i(-1, -1)
		log.append("The line has %s" % obj.get("load", "it"))
	for u in units:
		if u.asset and not u.escaped and (u.cuffed or u.dead):
			lost = true


func persuade_chance(u: Unit = null) -> int:
	return clamp_chance(40 + 10 * legitimacy + (TALKER_BONUS if deep and u != null and u.cls == "talker" else 0))


## You can always try; so can any talker (who is better at it, from a tile further).
func can_persuade(u: Unit, target: Unit) -> bool:
	var talker := deep and u.cls == "talker"
	return mission and (u.is_you or talker) and u.alive() and u.ap >= 1 and target != null and target.alive() \
		and target.side == REGIME and target.wavering and _cheb(u.pos, target.pos) <= PERSUADE_RANGE + (1 if talker else 0) \
		and line_of_sight(u.pos, target.pos)


## Talk a Wavering guard over. One try: if it fails, they stop wavering.
func persuade(u: Unit, target: Unit) -> bool:
	if not can_persuade(u, target):
		return false
	u.ap -= 1
	var c := persuade_chance(u)
	target.wavering = false
	if rng.randi_range(1, 100) <= c:
		target.side = US
		target.defected = true
		target.state = ALERT
		target.ap = 0
		target.route = []
		target.flash = 1
		defections += 1
		_unflee(target)
		target.nerve = NERVE   # steady again, on our side
		target.kind = ""
		target.facing = Vector2i.ZERO
		log.append("%s takes his helmet off and joins you (%d%%)" % [target.name, c])
		_shake_near(target.pos, 1)
		return true
	target.state = ALERT
	log.append("%s won't listen (%d%%)" % [target.name, c])
	return false


# ---------- diversion tools (J1.5) ----------

func in_smoke(p: Vector2i) -> bool:
	for sm in smokes:
		if _cheb(p, sm[0]) <= 1:
			return true
	return false


static func area3(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := c + Vector2i(dx, dy)
			if in_bounds(p):
				out.append(p)
	return out


func can_smoke(u: Unit, at: Vector2i) -> bool:
	return mission and u.alive() and u.side == US and u.ap >= 1 and smoke_left > 0 \
		and in_bounds(at) and _cheb(u.pos, at) <= SMOKE_RANGE and (at == u.pos or line_of_sight(u.pos, at))


## Smoke flare: a 3x3 cloud for 2 regime turns. Loud enough that every guard
## who can see the cloud comes to look.
func smoke(u: Unit, at: Vector2i) -> bool:
	if not can_smoke(u, at):
		return false
	u.ap -= 1
	smoke_left -= 1
	u.hidden = false
	var seen := []
	for g in alive_units(REGIME):
		if _cheb(g.pos, at) <= sight and line_of_sight(g.pos, at):
			seen.append(g)
	smokes.append([at, SMOKE_TURNS])
	log.append("%s %s a smoke flare" % [u.name, _verb(u, "pops")])
	for g in seen:
		if g.state == PATROL:
			g.state = ALERT
			log.append("%s sees the smoke" % g.name)
	add_noise(NOISE_SMOKE, at)
	return true


func can_lights_out(u: Unit) -> bool:
	return mission and u.alive() and u.side == US and u.ap >= 1 and not lights_used \
		and in_bounds(junction) and _cheb(u.pos, junction) == 1 and tile(junction) == JUNCTION


## Kill the floodlight: the box's half of the yard goes dark for 3 turns.
## The nearest patrol walks over to see what happened to the junction box.
func lights_out(u: Unit) -> bool:
	if not can_lights_out(u):
		return false
	u.ap -= 1
	lights_used = true
	dark = DARK_TURNS
	log.append("The floodlight dies. The north yard goes black")
	var near := lights_checker()
	if near != null:
		near.check = junction
		log.append("%s goes to check the junction box" % near.name)
	add_noise(NOISE_LIGHTS, u.pos)
	return true


func radio_chance() -> int:
	return 0 if alarm else mini(RADIO_CAP, RADIO_BASE + RADIO_PER_LEGIT * legitimacy)


func can_radio(u: Unit) -> bool:
	return mission and u.alive() and u.is_you and box.x >= 0 and u.ap >= 1 and not radio_used and _cheb(u.pos, box) == 1


## Who a successful call would send away: the guards nearest You who aren't
## already busy, stunned or Wavering.
func radio_targets(u: Unit) -> Array:
	# Not the Wavering one: he's the guard you're trying to talk over (J1.5 review).
	var gs: Array = alive_units(REGIME).filter(func(g): return g.busy == 0 and g.stun == 0 and not g.wavering)
	gs.sort_custom(func(a, b): return _manhattan(a.pos, u.pos) < _manhattan(b.pos, u.pos))
	return gs.slice(0, RADIO_GUARDS)


## Fake radio call from the box: "trouble at the far gate". Works or backfires.
## Nobody believes a call once the alarm is ringing (0%).
func radio(u: Unit) -> bool:
	if not can_radio(u):
		return false
	u.ap -= 1
	radio_used = true
	var c := radio_chance()
	if rng.randi_range(1, 100) <= c:
		for g in radio_targets(u):
			g.busy = BUSY_TURNS
			g.check = Vector2i(-1, -1)
			log.append("%s answers the call and heads out" % g.name)
		return true
	log.append("They hear a stranger on their channel (%d%%)" % c)
	alert_all("the radio")
	add_noise(NOISE_RADIO_FAIL, u.pos)
	return false


## A guard on a wild goose chase walks for the nearer side edge; when the
## chase is over he comes back on alert.
func _chase_radio(u: Unit) -> void:
	var edge_x := 0 if u.pos.x < W / 2 else W - 1
	var best := u.pos
	for p in reachable(u, AP_PER_TURN):
		if absi(p.x - edge_x) < absi(best.x - edge_x):
			best = p
	if best != u.pos:
		move(u, best)
	u.busy -= 1
	if u.busy == 0 and u.alive():
		u.state = ALERT
		log.append("%s realises it was a fake and comes back" % u.name)


func can_flash(u: Unit, at: Vector2i) -> bool:
	return mission and u.alive() and u.side == US and u.flash > 0 and u.ap >= 1 \
		and in_bounds(at) and _cheb(u.pos, at) <= FLASH_RANGE and line_of_sight(u.pos, at)


func flash_targets(at: Vector2i) -> Array:
	return alive_units(REGIME).filter(func(g): return _cheb(g.pos, at) <= 1)


## The defector's flashbang: guards within 1 tile of the blast lose their next turn.
func flashbang(u: Unit, at: Vector2i) -> bool:
	if not can_flash(u, at):
		return false
	u.ap -= 1
	u.flash -= 1
	u.hidden = false
	log.append("%s throws a flashbang" % u.name)
	for g in flash_targets(at):
		g.stun = FLASH_STUN
		g.state = ALERT
		log.append("%s is stunned" % g.name)
		_shake(g, 1)
	add_noise(NOISE_FLASH, at)
	return true


## Would `n` more noise sound the alarm? For previews: no hidden math.
func trips_alarm(n: int) -> bool:
	return mission and not alarm and n > 0 and noise + n >= NOISE_MAX


## The guard who'd walk over to check the junction box after lights out.
func lights_checker() -> Unit:
	var near: Unit = null
	for g in alive_units(REGIME):
		if g.state == PATROL and (near == null or _manhattan(g.pos, junction) < _manhattan(near.pos, junction)):
			near = g
	return near


## Mission noise. Wakes patrols within NOISE_RADIUS tiles per point; at 10 the
## alarm sounds and reinforcements come REINFORCE_DELAY turns later.
func add_noise(n: int, at: Vector2i) -> void:
	if not mission or n <= 0 or nonviolent:
		return
	noise = mini(NOISE_MAX, noise + n)
	for g in alive_units(REGIME):
		if g.state == PATROL and _cheb(g.pos, at) <= n * NOISE_RADIUS:
			g.state = ALERT
			fresh.erase(g)   # first contact is the spotter's grace; guards running to a shout come ready
			log.append("%s hears something" % g.name)
	if noise >= NOISE_MAX and not alarm:
		alarm = true
		if kind == "walk":
			log.append("The line breaks into a run")
		else:
			reinforce_in = reinforce_delay
		log.append("The alarm sounds")
		alert_all("the alarm")


func _reinforce(count := -1) -> void:
	var want := reinforcements if count < 0 else count
	var n := 0
	for x in [7, 2, 12, 5, 9, 0, 13]:
		if n >= want:
			break
		var p := Vector2i(x, 0)
		if not standable(p):
			continue
		var g := add_unit("Riot %d" % (units.filter(func(x): return x.name.begins_with("Riot")).size() + 1), REGIME, p)
		g.state = ALERT
		g.ap = 0
		if deep:
			g.facing = Vector2i.DOWN
		n += 1
	log.append("Reinforcements pour in from the north" if count < 0 else "More police come down from the north")


func is_over() -> bool:
	if mission:
		return alive_units(US).is_empty() or turn > TURN_LIMIT
	return winner() != ""


## What happened, for the run. Call once the mission is over. Downed squadmates
## left behind die; stabilized ones are carried out if anyone got out.
func mission_result() -> Dictionary:
	var anyone_out := false
	for u in units:
		if u.side == US and u.escaped:
			anyone_out = true
	var dead: Array = []
	var hurt: Array = []
	var out: Array = []
	var subdued := 0
	var rescued := false
	var left := []   # who the regime has when it's over: taken by the line, or down where nobody could carry them
	for u in units:
		if u.side == US and not u.defected and not u.escaped and (u.cuffed or not (u.stabilized and anyone_out)):
			left.append(u.name)
	for u in units:
		if u.subdued:
			subdued += 1
		if u.side != US or u.defected:
			continue
		if u.escaped:
			out.append(u.name)
		elif u.cuffed and not u.dead:
			hurt.append(u.name)   # dragged off and booked: weeks lost, not a life
		elif u.dead or not (u.stabilized and anyone_out):
			if rescue:
				rescued = true
				hurt.append(u.name)
			else:
				dead.append(u.name)
		else:
			hurt.append(u.name)
	return {"aired": upload >= upload_turns, "success": objective_done(), "mission": mission_id,
		"first_shot": shots_fired, "kind": kind,
		"kills": kills, "defections": defections,
		"subdued": subdued, "dead": dead, "hurt": hurt, "out": out,
		"you_dead": dead.has(_you_name()), "rescued": rescued, "prisoners": prisoners, "fled": fled,
		"radio_used": radio_used, "turns": turn, "left": left, "load_out": load_out, "alarm": alarm}


## "You" takes the plain verb: "You hit", "Mara hits".
static func _verb(u: Unit, third: String) -> String:
	if u.name != "You":
		return third
	return {"is": "are", "hits": "hit", "misses": "miss", "gets": "get", "takes": "take", "passes": "pass"}.get(third, third.trim_suffix("s"))


func _you_name() -> String:
	for u in units:
		if u.is_you:
			return u.name
	return ""


func alert_all(why: String) -> void:
	for g in alive_units(REGIME):
		if g.state == PATROL:
			g.state = ALERT
			log.append("%s is alerted: %s" % [g.name, why])


func end_turn() -> void:
	if mission:
		for u in units:
			if u.side == US and u.downed() and not u.stabilized:
				u.bleed -= 1
				if u.bleed <= 0:
					u.dead = true
					log.append("%s %s out" % [u.name, _verb(u, "passes" if rescue else "bleeds")])
		_objective_tick()
	side = REGIME
	fresh = alive_units(REGIME).filter(func(g): return mission and FIRST_CONTACT and g.state == PATROL)
	for g in alive_units(REGIME):
		g.ap = AP_PER_TURN
	# Caught off guard: whoever your turn startled out of a patrol spends this turn diving for cover.
	var startled := alive_units(REGIME).filter(func(g): return mission and CAUGHT_OFF_GUARD and g.calm and g.state == ALERT and g.startled and g.busy == 0 and g.nerve > 0)
	if stunned > 0:
		stunned -= 1
		log.append("Every guard stares at the screens")
	else:
		for g in alive_units(REGIME):
			if g.stun > 0:
				g.stun -= 1
				log.append("%s is still reeling" % g.name)
				continue
			if g in startled:
				_dive_for_cover(g)
				continue
			act_unit(g)
	for sm in smokes:
		sm[1] -= 1
	smokes = smokes.filter(func(sm): return sm[1] > 0)
	if dark > 0:
		dark -= 1
		if dark == 0:
			log.append("The floodlight comes back on")
	if mission and reinforce_in > 0:
		reinforce_in -= 1
		if reinforce_in == 0:
			_reinforce()
	if mission and nonviolent:
		_crowd_pressure()
		if turn <= wave_until and not objective_done():
			var more := wave_n + (1 if wave_pct > 0 and rng.randi_range(1, 100) <= wave_pct else 0)
			if more > 0:
				_reinforce(more)
	_sweep()
	fresh = []
	side = US
	for u in alive_units(US):
		u.ap = ap_full(u)
		u.overwatch = false
	_mark_calm()
	turn += 1


## White Flag: drain a guard's nerve; at 0 he breaks.
func _shake(g: Unit, n: int) -> void:
	if not white_flag or not mission or g.side != REGIME or not g.alive() or g.nerve <= 0 or g.kind == "officer":
		return
	g.nerve -= n
	if g.nerve > 0:
		return
	if _would_surrender(g):
		g.surrendered = true
		g.hp = 0
		prisoners += 1
		log.append("%s drops his rifle and puts his hands up" % g.name)
	else:
		g.state = RETREAT
		fled += 1
		log.append("%s breaks and runs" % g.name)


## A runner who is downed, subdued or talked over before he gets away counts as that, not as "ran".
func _unflee(g: Unit) -> void:
	if g.nerve <= 0 and not g.surrendered and fled > 0:
		fled -= 1


func _shake_near(at: Vector2i, n: int) -> void:
	for g in alive_units(REGIME):
		if _cheb(g.pos, at) <= PARTNER_RANGE and not _steadied(g):
			_shake(g, n)


## An officer close by keeps a man's nerve from going when a partner falls (take the officer out first).
func _steadied(g: Unit) -> bool:
	for o in alive_units(REGIME):
		if o != g and o.kind == "officer" and _cheb(o.pos, g.pos) <= PARTNER_RANGE:
			return true
	return false


## One of yours close enough, and in sight, to take his surrender.
func _would_surrender(g: Unit) -> bool:
	for e in alive_units(US):
		if _cheb(e.pos, g.pos) <= SURRENDER_RANGE and line_of_sight(e.pos, g.pos):
			return true
	return false


## For the Shoot preview: how many guards a hit would break (him, or his partners if it downs him).
func breaks_on_hit(target: Unit) -> int:
	if not white_flag or not mission or target.side != REGIME:
		return 0
	if target.hp > 1:
		return 1 if target.nerve == 1 else 0
	var n := 0
	for g in alive_units(REGIME):
		if g != target and g.nerve == 1 and _cheb(g.pos, target.pos) <= PARTNER_RANGE:
			n += 1
	return n


## Would a shot now go loud on guards still on patrol? (The shoot button warns when you're outnumbered.)
func goes_loud() -> bool:
	return mission and alive_units(REGIME).any(func(g): return g.state == PATROL)


func _mark_calm() -> void:
	for g in alive_units(REGIME):
		g.calm = g.state == PATROL
		g.startled = false


## A startled guard's turn: the most sheltered tile within one move, no shots.
func _dive_for_cover(g: Unit) -> void:
	var best := g.pos
	var best_e := _exposure(g, g.pos)
	var r := reachable(g, 1)
	for p in r:
		var e := _exposure(g, p)
		if e < best_e:
			best = p
			best_e = e
	if best != g.pos:
		move(g, best)
	log.append("%s is caught off guard and dives for cover" % g.name)


# ---------- objectives beyond "work the box": the strike and the march (M2) ----------

func objective_done() -> bool:
	return upload >= upload_turns and not crowd_broken


## Where the march stands ((-1, -1) when this isn't a march).
func crowd_pos() -> Vector2i:
	if kind != "escort" or crowd_route.is_empty() or crowd_broken:
		return Vector2i(-1, -1)
	return crowd_route[mini(crowd_i, crowd_route.size() - 1)]


func picket_count() -> int:
	var n := 0
	for u in alive_units(US):
		if u.pos in pickets:
			n += 1
	return n


## Your turn ends: a manned picket line holds another turn; a march with a clear road walks on.
func _objective_tick() -> void:
	if upload >= upload_turns or crowd_broken:
		return
	if kind == "hold":
		if picket_count() >= hold_need:
			upload += 1
			if upload >= upload_turns:
				log.append(str(obj.get("done", "The line held")))
			else:
				log.append("The line holds (%d/%d)" % [upload, upload_turns])
			# A line that won't move is hard to stand in front of: the rookies feel it first.
			for g in alive_units(REGIME):
				if g.kind == "rookie":
					_shake(g, 1)
		else:
			log.append("The line is too thin to hold (%d of %d places manned)" % [picket_count(), hold_need])
	elif kind == "escort":
		var why := crowd_blocked()
		if why != "":
			log.append("The march stops: %s" % why)
			return
		crowd_i += 1
		if crowd_i >= crowd_route.size() - 1:
			upload = upload_turns
			log.append(str(obj.get("done", "The march arrives")))
		else:
			log.append("The march moves up (%d/%d)" % [crowd_i, crowd_route.size() - 1])


## Why the march can't take its next step ("" = it can). No hidden math: the scene shows this line.
func crowd_blocked() -> String:
	if kind != "escort" or crowd_i >= crowd_route.size() - 1:
		return ""
	var next: Vector2i = crowd_route[crowd_i + 1]
	for g in alive_units(REGIME):
		if _cheb(g.pos, next) <= 1:
			return "%s is in the road" % g.name
	var here := crowd_pos()
	if not alive_units(US).any(func(u): return _cheb(u.pos, here) <= MARSHAL_RANGE):
		return "nobody of yours is close enough to lead it"
	var blocker := unit_at(next)
	if blocker != null:
		return "%s is standing where it needs to go" % blocker.name
	return ""


## The regime's turn ends: police right up against the march frighten it. At 0 it breaks and runs.
func _crowd_pressure() -> void:
	if kind != "escort" or crowd_broken or upload >= upload_turns:
		return
	var pushers := crowd_pushers()
	if not pushers.is_empty():
		crowd_morale -= 1
		log.append("%s pushes into the march with nobody in his way (%d more and it breaks)" % [pushers[0].name, maxi(0, crowd_morale)])
	if crowd_morale <= 0:
		crowd_broken = true
		log.append("The march breaks and runs")
		# A broken march is a street full of people to arrest: vans close both ends and everyone of yours
		# still on it is booked (weeks lost, not lives). Getting out means getting the march there.
		log.append("Vans pull across both ends of the street. Everyone still on it is booked")
		for u in alive_units(US):
			u.hp = 0
			u.cuffed = true
			u.stabilized = true


## Police right up against the march with none of yours next to them. Stand beside a policeman and he
## has you to deal with instead: that is the whole job of a marshal.
func crowd_pushers() -> Array:
	var here := crowd_pos()
	if here.x < 0:
		return []
	var out := []
	for g in alive_units(REGIME):
		if _cheb(g.pos, here) > 1 or g.stun > 0:
			continue
		var engaged := false
		for u in alive_units(US):
			if _cheb(u.pos, g.pos) <= 1:
				engaged = true
		if not engaged:
			out.append(g)
	return out


func baton_chance(g: Unit, target: Unit) -> int:
	var c := baton_hit
	for o in alive_units(US):
		if o != target and _cheb(o.pos, target.pos) <= 1:
			c -= LINKED_ARMS   # linked arms
			break
	if in_smoke(target.pos):
		c -= SMOKE_PENALTY
	return clamp_chance(c)


## A baton swing at someone next to him. A hit takes a hit point; at 0 they are dragged off, alive.
func baton(g: Unit, target: Unit) -> bool:
	if g.ap < 1 or not target.alive() or _cheb(g.pos, target.pos) != 1:
		return false
	g.ap = 0   # a swing is the rest of his turn
	_face(g, target.pos)
	var c := baton_chance(g, target)
	if rng.randi_range(1, 100) <= c:
		target.hp -= 1
		if target.hp <= 0:
			target.cuffed = true
			target.stabilized = true
			log.append("%s clubs %s down and drags them off (%d%%)" % [g.name, target.name, c])
		else:
			log.append("%s clubs %s (%d%%)" % [g.name, target.name, c])
		return true
	log.append("%s swings at %s and misses (%d%%)" % [g.name, target.name, c])
	return false


## A policeman's turn at a strike or a march: close on the line (or the head of the march) and swing.
func _press(u: Unit) -> void:
	var goals: Array = []
	if kind == "hold":
		for o in alive_units(US):
			if o.pos in pickets:
				goals.append(o.pos)
		if goals.is_empty():
			goals = pickets.duplicate()
	else:
		for o in alive_units(US):
			goals.append(o.pos)
		if crowd_pos().x >= 0:
			goals.append(crowd_pos())
	while u.ap > 0 and u.alive():
		var near: Unit = null
		for o in alive_units(US):
			if _cheb(u.pos, o.pos) == 1 and (near == null or o.hp < near.hp):
				near = o
		if near != null:
			baton(u, near)
			continue
		if goals.is_empty():
			return
		var best := u.pos
		var best_d := _goal_dist(u.pos, goals)
		for p in reachable(u, 1):
			var d := _goal_dist(p, goals)
			if d < best_d:
				best = p
				best_d = d
		if best == u.pos or not move(u, best):
			return


static func _goal_dist(p: Vector2i, goals: Array) -> int:
	var best := 999
	for g in goals:
		best = mini(best, _manhattan(p, g))
	return best


# ---------- AI (both sides use it; the player normally drives US) ----------

func act_unit(u: Unit) -> void:
	if not u.alive():
		return
	if u.side == REGIME and mission and white_flag and u.nerve <= 0:
		u.state = RETREAT   # broken: whatever flashed, radioed or shouted at him, he keeps running (fresh-eyes)
		_retreat(u)
		return
	if u.side == REGIME and u.busy > 0:
		_chase_radio(u)
		return
	if u.side == REGIME and nonviolent and not shots_fired:
		_press(u)
		return
	if u.side == REGIME:
		if u.state == PATROL:
			_patrol(u)
			return
		if u.hp == 1 and u.state == ALERT and alive_units(REGIME).size() <= alive_units(US).size():
			u.state = RETREAT
			log.append("%s falls back" % u.name)
		if u.state == RETREAT:
			_retreat(u)
			return
	_fight(u)


func _sees_enemy(u: Unit) -> bool:
	if u.busy > 0:
		return false
	for e in enemies_of(u):
		if can_spot(u.pos, e, u):
			return true
	return false


## Could a guard at `from` spot `e`? Sneaking or dark: only up close. Smoke: never.
## With `watcher` (the guard himself, standing at `from`): a patrol doesn't see behind his back unless you
## are right next to him, sees further from high ground, and a sneaking scout has to be closer still.
func can_spot(from: Vector2i, e: Unit, watcher: Unit = null) -> bool:
	if in_smoke(from) or in_smoke(e.pos):
		return false
	var hid := SCOUT_HIDDEN_SIGHT if deep and e.cls == "scout" else HIDDEN_SIGHT
	var r := hid if e.hidden else sight + (HIGH_SIGHT if deep and tile(from) == HIGH else 0) \
		+ (HIGH_SIGHT if watcher != null and watcher.kind == "marksman" else 0)
	if dark > 0 and (from.y <= DARK_ROWS or e.pos.y <= DARK_ROWS):
		r = mini(r, HIDDEN_SIGHT)
	var d := _cheb(from, e.pos)
	if watcher != null and watcher.state == PATROL and d > 1 and behind(watcher, e.pos):
		return false
	return d <= r and line_of_sight(from, e.pos)


## Skirmish: one sighting alerts everyone. Mission: the guard shouts, which
## is noise; only guards in earshot react, and it pushes toward the alarm.
func _spotted_by(u: Unit) -> void:
	if not mission:
		alert_all("%s spots you" % u.name)
		return
	u.state = ALERT
	var seen: Array = enemies_of(u).filter(func(e): return can_spot(u.pos, e, u))
	var why := ""
	if not seen.is_empty():
		var e: Unit = seen[0]
		for o in seen:
			if _cheb(u.pos, o.pos) < _cheb(u.pos, e.pos):
				e = o
		var d := _cheb(u.pos, e.pos)
		if e.hidden:
			why = "%s (%d tiles: too close to stay hidden)" % [e.name, d]
		elif dark > 0 and (u.pos.y <= DARK_ROWS or e.pos.y <= DARK_ROWS):
			why = "%s (%d tiles, in the dark)" % [e.name, d]
		else:
			why = "%s (%d tiles, in the open)" % [e.name, d]
		for o in seen:
			o.hidden = false   # seen is seen: the others know where to aim now
	log.append("%s spots %s and shouts" % [u.name, why if why != "" else "you"])
	add_noise(NOISE_SHOUT, u.pos)


func _patrol(u: Unit) -> void:
	if _sees_enemy(u):
		_spotted_by(u)
		_fight(u)
		return
	var goal: Vector2i = u.route[u.route_i]
	if u.check.x >= 0:
		if _cheb(u.pos, u.check) <= 1:
			log.append("%s checks the junction box" % u.name)
			u.check = Vector2i(-1, -1)
		else:
			goal = u.check
	if u.check.x < 0 and u.pos == goal:
		u.route_i = (u.route_i + 1) % u.route.size()
		goal = u.route[u.route_i]
	var best := u.pos
	var best_d := _manhattan(u.pos, goal)
	var r := reachable(u, 1)
	for p in r:
		var d := _manhattan(p, goal)
		if d < best_d:
			best = p
			best_d = d
	if best != u.pos:
		move(u, best)
	if u.alive() and _sees_enemy(u):
		_spotted_by(u)
		_fight(u)


## Fighting withdrawal: one move toward the north edge (row 0), then a shot
## if there's a decent one, else keep running. Reaching row 0 = out of the fight.
func _retreat(u: Unit) -> void:
	while u.ap > 0 and u.pos.y > 0:
		var best := u.pos
		for p in reachable(u, 1):
			if p.y < best.y or (p.y == best.y and _exposure(u, p) < _exposure(u, best)):
				best = p
		if best == u.pos or not move(u, best):
			break
		if not u.alive():
			return
		if u.ap > 0 and u.pos.y > 0 and u.nerve > 0:
			var t := _best_target(u)
			if t != null and chance(u, t) >= 40:
				shoot(u, t)
	if u.pos.y == 0:
		u.escaped = true
		log.append("%s escapes north" % u.name)


func _fight(u: Unit) -> void:
	var foes := enemies_of(u)
	if foes.is_empty():
		return
	# 1. Pick the best tile within one move: good shot, low exposure.
	var here := _spot_score(u, u.pos)
	var best := u.pos
	var best_score := here
	var r := reachable(u, 1)
	for p in r:
		var s := _spot_score(u, p)
		if s > best_score + 0.001:
			best = p
			best_score = s
	if _best_attack(u, best) == 0:
		# No shot from anywhere close: advance on the nearest foe instead.
		best = _advance_tile(u, r, foes)
	if best != u.pos and u.ap > 0:
		move(u, best)
	if not u.alive():
		return
	if deep and u.side == REGIME:
		var near := _nearest_unit(u.pos, foes)
		if near != null:
			_face(u, near.pos)   # a guard who knows you're there turns to look
	# 2. Spend what's left on shots (not on first contact: he only just saw you).
	if u in fresh:
		if _best_target(u) != null:
			log.append("%s takes aim but holds fire" % u.name)
		return
	while u.ap > 0:
		var t := _best_target(u)
		if t == null or chance(u, t) < 15:
			break
		shoot(u, t)


## Highest hit chance; ties go to the more wounded target.
func _best_target(u: Unit) -> Unit:
	var t: Unit = null
	var tc := 0
	for f in enemies_of(u):
		if not _can_target(u, f):
			continue
		var c := chance(u, f)
		if c > tc or (c == tc and t != null and f.hp < t.hp):
			t = f
			tc = c
	return t


## A guard can't aim at a sneaking unit he can't see (mission only).
func _can_target(u: Unit, f: Unit, from := Vector2i(-99, -99)) -> bool:
	if not mission or u.side != REGIME or not f.hidden:
		return true
	var at := u.pos if from.x == -99 else from
	if u.state != PATROL and not in_smoke(at) and not in_smoke(f.pos):
		# A guard who's looking for you finds a sneaker further out than a bored patrol does.
		return _cheb(at, f.pos) <= SEARCH_SIGHT and line_of_sight(at, f.pos)
	return can_spot(at, f)


func _spot_score(u: Unit, p: Vector2i) -> float:
	return _best_attack(u, p) - 0.6 * _exposure(u, p)


func _best_attack(u: Unit, p: Vector2i) -> int:
	var best := 0
	for f in enemies_of(u):
		if not _can_target(u, f, p):
			continue
		best = maxi(best, chance_from(p, f.pos))
	return best


func _exposure(u: Unit, p: Vector2i) -> int:
	var worst := 0
	for f in enemies_of(u):
		worst = maxi(worst, chance_from(f.pos, p))
	return worst


func _advance_tile(u: Unit, r: Dictionary, foes: Array) -> Vector2i:
	var best := u.pos
	var best_d := _nearest(u.pos, foes)
	for p in r:
		var d := _nearest(p, foes)
		if d < best_d or (d == best_d and best != u.pos and _exposure(u, p) < _exposure(u, best)):
			best = p
			best_d = d
	return best


static func _nearest_unit(p: Vector2i, foes: Array) -> Unit:
	var best: Unit = null
	for f in foes:
		if best == null or _manhattan(p, f.pos) < _manhattan(p, best.pos):
			best = f
	return best


static func _nearest(p: Vector2i, foes: Array) -> int:
	var best := 999
	for f in foes:
		best = mini(best, _manhattan(p, f.pos))
	return best


static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
