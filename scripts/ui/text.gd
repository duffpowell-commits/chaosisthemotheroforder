extends RefCounted
## Player-facing text for the slice UI: action cards, choices, bulletins, endings.

const ACTIONS := {
	"aid": {"title": "Aid run", "desc": "Food and medicine. Support +10. Quiet unless it fails.", "zone": "Deliver where?"},
	"expose": {"title": "Expose", "desc": "Posters and leaflets. Support +8, Legitimacy +1. Heat +1.", "zone": "Paper which walls?"},
	"recruit": {"title": "Recruit", "desc": "Find new hands. +1 operative, +2 if the zone is Sympathetic. Heat +1.", "zone": "Recruit where?"},
	"scavenge": {"title": "Scavenge", "desc": "Scrapyards: cash, supplies or parts. Small risk of being stopped."},
	"listen": {"title": "Listen", "desc": "Sit in the bars and stairwells. Confirms what a zone really thinks.", "zone": "Listen where?"},
	"lay_low": {"title": "Lay low", "desc": "Keep the cell quiet. Heat −3."},
	"see_teodor": {"title": "See Teodor", "desc": "The dock foreman at the Freight Depot. What you say to him matters."},
	"diversion": {"title": "Signal Fire", "desc": "Fake a protest to pull the regime's eyes elsewhere. Fails get people arrested.", "zone": "Stage the decoy where?"},
	"strike": {"title": "Call the strike", "desc": "Teodor stops the cranes. Depot +20, regime attention −1 for 2 weeks. Heat +2."},
	"signal_box": {"title": "Signal box op", "desc": "Lead a squad into the depot, air the raid footage, get out. Everyone free this week goes with you."},
	"confess": {"title": "Tell Teodor the truth", "desc": "There was never a plan for Kell. He might stay. He might not."},
	"rally": {"title": "Call the rally", "desc": "Both zones are Ready. Fill the Rail Yards. Without proof, it gets crushed."},
	"seize": {"title": "Seize the district", "desc": "Take the Rail Yards by force. Fast. You will hold it like an occupier."},
}

## The ledger look of the action picker (Nov 25, Duff picked "All six"): one short
## line per action plus effect chips, so the numbers read at a glance. Chip kinds:
## good (green, +), heat (red, flame icon), bad (red outline), info (ink outline).
## Costs come from Rules.ACTIONS, not from here. Keep in sync with ACTIONS above.
const ACTION_CARDS := {
	"aid": {"line": "Food and medicine. Quiet unless it fails.", "fx": [["+10 Support", "good"]]},
	"expose": {"line": "Posters and leaflets.", "fx": [["+8 Support", "good"], ["+1 Legitimacy", "good"], ["+1 Heat", "heat"]]},
	"recruit": {"line": "Find new hands.", "fx": [["+1 operative", "good"], ["+2 if Sympathetic", "good"], ["+1 Heat", "heat"]]},
	"scavenge": {"line": "Scrapyards. You might get stopped.", "fx": [["+cash, supplies or parts", "good"]]},
	"listen": {"line": "Bars and stairwells.", "fx": [["Confirms a zone's mood", "info"]]},
	"lay_low": {"line": "Keep the cell quiet.", "fx": [["−3 Heat", "good"]]},
	"diversion": {"line": "A fake protest pulls patrols away.", "fx": [["Moves 2 patrols", "good"], ["+1 Heat", "heat"], ["Fail: arrested", "bad"]]},
	"see_teodor": {"line": "The dock foreman at the Freight Depot. What you say to him matters.", "fx": []},
	"strike": {"line": "Teodor stops the cranes.", "fx": [["+20 Depot", "good"], ["−1 patrols, 2 weeks", "good"], ["+2 Heat", "heat"]]},
	"confess": {"line": "There was never a plan for Kell.", "fx": [["He might walk", "bad"]]},
	"signal_box": {"line": "Air the raid footage, get out.", "fx": [["Everyone free goes", "info"]]},
	"rally": {"line": "Both zones are Ready. Fill the Rail Yards.", "fx": [["No proof: crushed", "bad"]]},
	"seize": {"line": "Take the Rail Yards by force.", "fx": [["You hold it like an occupier", "bad"]]},
}

## Plan actions that ask "how?" before they're committed. The Signal Box used to
## (quiet or loud); since M5 you decide that in the mission itself.
const CHOICES := {}

## Display names for dialogue speakers.
const SPEAKERS := {"YOU": "You", "TEODOR": "Teodor", "MARA": "Mara", "KESH": "Kesh", "ANCHOR": "The Anchor"}

const ZONE_NAMES := {"dorms": "The Dormitories", "depot": "The Freight Depot"}

const HEAT_LEVELS := [
	[9, "FOUND"], [7, "Targeted raids"], [5, "Stop-and-search"], [3, "Patrols"], [0, "Quiet"],
]

const ENDINGS := {
	"district_turns": {
		"title": "The District Turns",
		"text": "They came out of the dormitories with the footage still playing on the station screens. Nobody fired. By morning the patrol cars were gone and the stalls were back. The Continuity Government called it a misunderstanding. Nobody in the Rail Yards believed them anymore.",
		"grade": 1.0,
	},
	"yards_silent": {
		"title": "The Yards Go Silent",
		"text": "The cranes stood still for nine days. No cargo left Port Varga. Teodor stood on a container and read the names of the disappeared, and the dock repeated every one. The yards belong to the people who work them now. Holding them will be harder than taking them.",
		"grade": 1.0,
	},
	"occupiers": {
		"title": "Occupiers",
		"text": "You hold the Rail Yards. The people inside their doors watch you the way they watched the police. State TV plays your men on a loop. You won the street and lost the argument. The district stays cold.",
		"grade": 0.35,
	},
	"captured": {
		"title": "Captured",
		"text": "They came at four in the morning. The interview room has no windows. Somewhere above you the cell is still working: the posters, the aid runs, the names. Whatever you built is walking on without you now.",
		"grade": 0.15,
	},
	"window_closes": {
		"title": "The Window Closes",
		"text": "Week six ended and the riot vans came in a column. The permit office closed for review. New cameras went up on every corner. The posters came down. Nobody was shot, and nothing changed, and everyone remembers that you tried.",
		"grade": 0.0,
	},
}


## The regime's spin on the week for the state TV bulletin.
static func regime_bulletin(s) -> Array[String]:
	var lines: Array[String] = []
	var avg := (int(s.zones.dorms.sentiment) + int(s.zones.depot.sentiment)) / 2
	if s.broadcast_aired:
		lines.append("The Ministry warns that doctored footage is circulating. Citizens should report anyone sharing it.")
	if s.heat >= 7:
		lines.append("Security forces have identified the leaders of the extremist cell. Arrests are imminent.")
	elif s.heat >= 4:
		lines.append("Patrols are reinforced in District 7 after extremist activity.")
	if avg >= 50:
		lines.append("A small number of agitators disrupted the Rail Yards. Most residents reject them.")
	else:
		lines.append("Calm continues in District 7. The Public Order Notice remains in force for your protection.")
	lines.append("The Harbor Exchange closed at a record high.")
	return lines


static func heat_label(heat: int) -> String:
	for pair in HEAT_LEVELS:
		if heat >= pair[0]:
			return pair[1]
	return "Quiet"


# ---------- the whole city (NOOT M1) ----------

## City-phase wording for the action picker. Anything not here falls back to ACTIONS / ACTION_CARDS above.
const CITY_ACTIONS := {
	"aid": {"title": "Aid run", "desc": "Food and medicine into a district. Support +10.", "zone": "Deliver where?"},
	"expose": {"title": "Expose", "desc": "Show a district what the regime did there. Support +8, Legitimacy +1. Heat +1.", "zone": "Paper which walls?"},
	"recruit": {"title": "Recruit", "desc": "Find new hands. +1 operative, +2 if the district is Sympathetic. Heat +1.", "zone": "Recruit where?"},
	"listen": {"title": "Listen", "desc": "Bars, stairwells, bus stops. Confirms what a district really thinks. Twice, and you learn what its people hide.", "zone": "Listen where?"},
	"diversion": {"title": "Signal Fire", "desc": "A fake protest pulls the regime's eyes into one district and off the others.", "zone": "Stage the decoy where?"},
	"meet": {"title": "See someone", "desc": "The people who could bring a district with them. What you say to them goes in the Ledger."},
	"confess": {"title": "Tell them the truth", "desc": "The promise you made was never real. They might stay. They might not."},
	"op": {"title": "Run the operation", "desc": "Lead a squad into the district's hard target. Everyone free this week goes.", "zone": "Which operation?"},
	"rally": {"title": "Call the rally", "desc": "The district is Ready. Fill its streets and it's free. Without an operation behind it, it gets crushed.", "zone": "Rally where?"},
	"seize": {"title": "Seize the district", "desc": "Take it by force, now, ready or not. You will hold it like an occupier.", "zone": "Seize where?"},
	"safehouse": {"title": "Set up a bolt hole", "desc": "A flat nobody knows. If they come for you at Heat 9, they come for the wrong door. Once."},
}

const CITY_CARDS := {
	"aid": {"line": "Food and medicine. Quiet unless it fails.", "fx": [["+10 Support", "good"]]},
	"expose": {"line": "Posters, leaflets, the truth with a staple in it.", "fx": [["+8 Support", "good"], ["+1 Legitimacy", "good"], ["+1 Heat", "heat"]]},
	"recruit": {"line": "Find new hands.", "fx": [["+1 operative", "good"], ["+2 if Sympathetic", "good"], ["+1 Heat", "heat"]]},
	"listen": {"line": "Bars, stairwells, bus stops.", "fx": [["Confirms the mood", "info"], ["Twice: their secret", "info"]]},
	"diversion": {"line": "A fake protest pulls patrols away.", "fx": [["Moves 2 patrols", "good"], ["+1 Heat", "heat"], ["Fail: arrested", "bad"]]},
	"meet": {"line": "Trust is slow. The other two ways are not.", "fx": [["Goes in the Ledger", "info"]]},
	"confess": {"line": "The promise was never real.", "fx": [["They might walk", "bad"]]},
	"op": {"line": "The district's hard target. A real fight.", "fx": [["Everyone free goes", "info"], ["Loosens the regime's grip", "good"]]},
	"rally": {"line": "Fill the streets. The district goes free.", "fx": [["No operation first: crushed", "bad"]]},
	"seize": {"line": "By force, ready or not.", "fx": [["Yours this week", "good"], ["You hold it like an occupier", "bad"]]},
	"safehouse": {"line": "A flat nobody knows about.", "fx": [["Survive one raid", "good"]]},
}

## How you can come at a key recruit (the three paths every one of them has, like Teodor).
const MEET_CHOICES := [
	{"id": "honest", "title": "Tell them what you're really doing", "desc": "The slow way. It only works once they've seen you do it."},
	{"id": "blackmail", "title": "Use what you know", "desc": "They join now. They'll look at you like the police. It goes in the Ledger.", "needs_secret": true},
	{"id": "lie", "title": "Promise what you can't deliver", "desc": "They join now, and believe you. It comes out in about a month. It goes in the Ledger."},
	{"id": "around", "title": "Talk about nothing for an hour", "desc": "Nothing decided."},
]

const EXPOSE_CHOICES := [
	{"id": "", "title": "Verify it", "desc": "Real documents, checked twice. Support +8, Legitimacy +1."},
	{"id": "fabricate", "title": "Fabricate it", "desc": "Write the memo yourself. Support +14, no waiting. If it's traced, it costs you. It goes in the Ledger."},
]

const DIFFICULTY := {
	"story": {"title": "Story", "line": "Fewer guards, fewer eyes, and you can't die in a fight. The story is the point."},
	"standard": {"title": "Standard", "line": "The squad gets out about two times in three. Losses stay lost."},
	"brutal": {"title": "Brutal", "line": "More guards, more eyes, no bolt hole. The regime is good at this."},
}


static func action_info(a: String, city: bool) -> Dictionary:
	return CITY_ACTIONS.get(a, ACTIONS.get(a, {"title": a, "desc": ""})) if city else ACTIONS.get(a, CITY_ACTIONS.get(a, {"title": a, "desc": ""}))


static func action_card(a: String, city: bool) -> Dictionary:
	var info := action_info(a, city)
	var fallback := {"line": info.get("desc", ""), "fx": []}
	return CITY_CARDS.get(a, ACTION_CARDS.get(a, fallback)) if city else ACTION_CARDS.get(a, CITY_CARDS.get(a, fallback))


## State TV for a week in the city: one line per thing the regime would rather you read its way.
static func city_bulletin(s) -> Array[String]:
	var Data = load("res://scripts/sim/data.gd")
	var lines: Array[String] = []
	var free := 0
	var held := 0
	var worst := ""
	for id in s.districts:
		var d: Dictionary = s.districts[id]
		if d.status == "free":
			free += 1
		elif d.status == "occupied":
			held += 1
		elif d.open and (worst == "" or int(d.attention) > int(s.districts[worst].attention)):
			worst = id
	if s.heat >= 7:
		lines.append("Police have identified the organisers of the recent disorder. Arrests are expected within days.")
	elif s.heat >= 4:
		lines.append("Additional patrols are reassuring residents after a small number of incidents.")
	if free > 0:
		lines.append("%d district%s affected by service disruptions. Residents are advised to stay patient." % [free, " is" if free == 1 else "s are"])
	if held > 0:
		lines.append("Armed extremists are holding %d district%s against the wishes of residents." % [held, "" if held == 1 else "s"])
	if worst != "":
		lines.append(str(Data.district(worst).get("state_tv", "Calm continues across Port Varga.")))
	lines.append("The Harbor Exchange closed at a record high.")
	return lines
