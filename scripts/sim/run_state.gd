extends RefCounted
## Everything about one run, as plain data. No scenes, no UI: the rules read and write this, saves serialize it.
## The first six weeks are the Rail Yards (scripts/sim/rules.gd, phase "yards"); after that the same state
## carries the whole city (scripts/sim/campaign.gd: phases "city", "republic", "over").

const MAX_WEEKS := 6
## Save format. Bumped to 2 for No One Owns Tomorrow (Dec 15, 2026): older saves are set aside, never loaded.
const SAVE_VERSION := 2

var run_seed := 0
var week := 1

# Resources (docs/slice-spec.md §3)
var cash := 4
var supplies := 4
var parts := 0
var legitimacy := 0

## Operatives, including you at index 0.
## Each: {name, is_you, is_teodor, out_weeks (0 = ready), dead}
var operatives: Array = []

var heat := 1
var heat_gained := 0        # heat added this week (a quiet week cools down)

## Zones: sentiment 0-100, regime attention this week, intel certainty
## (0 rumor, 1 likely, 2 confirmed), aid runs delivered there.
var zones := {
	"dorms": {"sentiment": 25, "attention": 0, "certainty": 0, "aid_runs": 0, "listens": 0},
	"depot": {"sentiment": 25, "attention": 0, "certainty": 0, "aid_runs": 0, "listens": 0},
}

## Teodor (docs/slice-spec.md §7).
## state: "unmet", "met", "ally", "lost". path: "", "trust", "leverage", "lie".
var teodor := {
	"state": "unmet", "path": "", "loyalty": "", "knows_skim": false,
	"lied": false, "confessed": false, "betrayed": false, "strike_used": false,
}

var strike_weeks := 0          # weeks of strike effect left
var diversion_zone := ""       # zone the regime was pulled toward this week
var broadcast_aired := false
var kills := 0
var prisoners := 0             # White Flag: guards held after surrendering (choices come later)
var surrenders := 0            # guards who gave up, all run (its own stat, not "got out")
var ending := ""               # empty until the run ends
var report: Array[String] = []  # this week's report lines

# ---------- the whole game (NOOT; scripts/sim/campaign.gd) ----------
var phase := "yards"           # "yards", "city", "republic" (drafting the constitution), "over"
var act := 1
var difficulty := "standard"   # "story", "standard", "brutal"
var ngp := 0                   # New Game Plus runs behind this one
var perks: Array = []          # New Game Plus perks in force
var hero := {"name": "You", "look": "duff", "loss": "", "cls": "talker"}
var districts := {}            # id -> {support, control, heat, attention, certainty, status, aid_runs, listens, exposes, ops_done, open, diverted}
var recruits := {}             # key recruit id -> {state, path, loyalty, knows, lied, lied_week, confessed, betrayed}
var ledger: Array = []         # every shortcut taken: [{id, week, note}]
var corruption := 0            # hidden; the ending reads it
var powers := {}               # foreign power id -> {deals: [], strings, reneged}
var promises := {}             # faction (key recruit id) -> "made", "refused", "kept", "broken"
var articles := {}             # constitution article id -> option id
var article_i := 0
var stability := 50
var bolt_holes := 1            # a safehouse the regime doesn't know: survives one raid at Heat 9
var lay_lows := 0
var turned := 0                # guards who came over or gave up, all run (Reyk counts them)
var yards_outcome := ""        # how the Rail Yards weeks ended (a Rules.ENDINGS id)
var flags := {}                # one-off story and tutorial flags
var event := {}                # the event card waiting for an answer ({} = none)
var events_done: Array = []
var missions_played := 0
var missions_won := 0
var weeks_played := 0

var rng := RandomNumberGenerator.new()


static func create(seed_value: int) -> RefCounted:
	var s = load("res://scripts/sim/run_state.gd").new()
	s.run_seed = seed_value
	s.rng.seed = seed_value
	s.operatives = [
		{"name": "You", "is_you": true, "is_teodor": false, "out_weeks": 0, "dead": false},
		{"name": "Mara", "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false},
		{"name": "Kesh", "is_you": false, "is_teodor": false, "out_weeks": 0, "dead": false},
	]
	return s


func ready_operatives() -> Array:
	var out := []
	for i in range(operatives.size()):
		var o: Dictionary = operatives[i]
		if not o.dead and o.out_weeks == 0:
			out.append(i)
	return out


func is_over() -> bool:
	return ending != ""


func to_dict() -> Dictionary:
	return {
		"v": SAVE_VERSION,
		"run_seed": run_seed, "week": week, "cash": cash, "supplies": supplies, "parts": parts,
		"legitimacy": legitimacy, "operatives": operatives.duplicate(true), "heat": heat, "heat_gained": heat_gained,
		"zones": zones.duplicate(true), "teodor": teodor.duplicate(true),
		"strike_weeks": strike_weeks, "diversion_zone": diversion_zone,
		"broadcast_aired": broadcast_aired, "kills": kills, "ending": ending,
		"prisoners": prisoners, "surrenders": surrenders,
		"rng_state": rng.state,
		"phase": phase, "act": act, "difficulty": difficulty, "ngp": ngp, "perks": perks.duplicate(true),
		"hero": hero.duplicate(true), "districts": districts.duplicate(true), "recruits": recruits.duplicate(true),
		"ledger": ledger.duplicate(true), "corruption": corruption, "powers": powers.duplicate(true),
		"promises": promises.duplicate(true), "articles": articles.duplicate(true), "article_i": article_i,
		"stability": stability, "bolt_holes": bolt_holes, "lay_lows": lay_lows, "turned": turned,
		"yards_outcome": yards_outcome, "flags": flags.duplicate(true), "event": event.duplicate(true),
		"events_done": events_done.duplicate(true), "missions_played": missions_played,
		"missions_won": missions_won, "weeks_played": weeks_played, "report": Array(report),
	}


## The run as save-file text. The RNG state is a 64-bit number, which JSON would round (it keeps 53 bits):
## it is written as text so a loaded run rolls exactly the dice the saved one would have.
func to_json() -> String:
	var d := to_dict()
	d["rng_state"] = str(rng.state)
	return JSON.stringify(d)


## A run from save-file text, or null if the text isn't a save of this version.
static func from_json(text: String) -> RefCounted:
	var j := JSON.new()
	if j.parse(text) != OK or not (j.data is Dictionary) or int(j.data.get("v", 0)) != SAVE_VERSION:
		return null
	var d: Dictionary = load("res://scripts/sim/data.gd").fix_ints(j.data)
	for key in ["run_seed", "week", "operatives", "zones", "teodor", "rng_state"]:
		if not d.has(key):
			return null
	return from_dict(d)


static func from_dict(d: Dictionary) -> RefCounted:
	var s = load("res://scripts/sim/run_state.gd").new()
	for key in ["run_seed", "week", "cash", "supplies", "parts", "legitimacy", "heat", "heat_gained",
			"strike_weeks", "diversion_zone", "broadcast_aired", "kills", "ending"]:
		s.set(key, d[key])
	s.prisoners = int(d.get("prisoners", 0))   # saves from before White Flag have none
	s.surrenders = int(d.get("surrenders", 0))
	s.operatives = d.operatives.duplicate(true)
	s.zones = d.zones.duplicate(true)
	s.teodor = d.teodor.duplicate(true)
	s.rng.seed = d.run_seed
	s.rng.state = int(d.rng_state)   # text in a save file (see to_json), a number in a live dict
	# The whole-game fields: anything a save lacks keeps its default (a Rail Yards-only dict still loads).
	for key in ["phase", "act", "difficulty", "ngp", "corruption", "article_i", "stability", "bolt_holes",
			"lay_lows", "turned", "yards_outcome", "missions_played", "missions_won", "weeks_played"]:
		if d.has(key):
			s.set(key, d[key])
	for key in ["perks", "ledger", "events_done", "hero", "districts", "recruits", "powers", "promises",
			"articles", "flags", "event"]:
		if d.has(key):
			s.set(key, d[key].duplicate(true))
	s.report.assign(d.get("report", []))
	return s
