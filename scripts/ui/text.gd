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
const SPEAKERS := {"YOU": "You", "TEODOR": "Teodor", "MARA": "Mara", "KESH": "Kesh", "ANCHOR": "The Anchor",
	"BRISA": "Brisa", "JUNO": "Juno", "REYK": "Reyk", "CORVINA": "Mother Corvina", "PRYCE": "Pryce-Hall", "PRYCE-HALL": "Pryce-Hall"}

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


# ---------- the district pages (Dec 22, 2026) ----------

## What a job is called on a district's page and on the city map. title: its card. short: its small button.
## fx: what it does. say: the longer line on the page where you pick who goes. %s in a title is a name.
const JOBS := {
	"aid": {"title": "Feed people", "short": "Feed", "fx": "+10 support", "say": "Food and medicine. Quiet, unless they stop you."},
	"expose": {"title": "Paper the walls", "short": "Posters", "fx": "+8 support, +1 heat", "say": "Show people what was done to them. It also earns 1 legitimacy."},
	"listen": {"title": "Listen in", "short": "Listen", "fx": "Learn what they think", "say": "Find out how they really feel and where the patrols are. Do it twice and you learn what someone here is hiding."},
	"recruit": {"title": "Find people", "short": "Recruit", "fx": "+1 of us, +1 heat", "say": "New hands for the cell. Two of them if this place already likes you."},
	"diversion": {"title": "Light a signal fire", "short": "Decoy", "fx": "Pulls patrols here, +1 heat", "say": "A fake protest drags two patrols here and off everywhere else. If it goes wrong, whoever lit it is arrested."},
	"scavenge": {"title": "Scavenge", "short": "Scavenge", "fx": "Cash, supplies or parts", "say": "Go through the scrapyards. Sometimes they get stopped on the way back."},
	"lay_low": {"title": "Lay low", "short": "Lay low", "fx": "-3 heat", "say": "Keep everyone quiet for a week."},
	"safehouse": {"title": "Set up a bolt hole", "short": "Bolt hole", "fx": "Survive one raid", "say": "A flat nobody knows. If they come for you at heat 9, they come for the wrong door. Once."},
	"meet": {"title": "Meet %s", "short": "%s", "fx": "What you say goes in the Ledger", "say": "%s could bring this place with them."},
	"see_teodor": {"title": "Meet Teodor", "short": "Teodor", "fx": "What you say matters", "say": "The night foreman at the depot. He could stop every crane in the yards."},
	"confess": {"title": "Tell %s the truth", "short": "The truth", "fx": "They might walk", "say": "The promise was never real. They might stay. They might not."},
	"strike": {"title": "Call the strike", "short": "Strike", "fx": "+20 at the depot, +2 heat", "say": "Teodor stops the cranes. One patrol fewer for two weeks."},
	"signal_box": {"title": "The Signal Box", "short": "Signal Box", "fx": "A real fight", "say": "Get in, air the raid footage, get out."},
	"op": {"title": "%s", "short": "Operation", "fx": "A real fight", "say": "Win it and their hold here breaks."},
	"rally": {"title": "Call the rally", "short": "Rally", "fx": "This place goes free", "say": "Fill the streets."},
	"seize": {"title": "Take it by force", "short": "Force", "fx": "Yours now. They'll hate it.", "say": "You hold it like an occupier. It stays cold, and it goes in the Ledger."},
}


## A few words for a district page: how a place feels about you, said about the people in it.
## `sure`: somebody has confirmed it, or the rally is already open. Otherwise it is only what was heard, and reads that way.
static func mood_line(label: String, sure := true) -> String:
	return ("They're " if sure else "They sound ") + label.to_lower() if not " or " in label else label + "?"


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
	"story": {"title": "Story", "line": "Lighter fights (someone gets out about six times in seven), fewer eyes, and you can't die in a fight. The story is the point."},
	"standard": {"title": "Standard", "line": "The squad gets out about two times in three. Losses stay lost."},
	"brutal": {"title": "Brutal", "line": "Someone gets out less than half the time. More eyes, no bolt hole. The regime is good at this."},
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


## Story stills shown in game (scope: "story stills and ending art are shown in the game"). The rules queue
## an id in run.flags.stills at the moment it happens; the screen shows the picture and its line once.
const STILLS := {
	"teodor": {"art": "res://assets/ui/story/still_teodor_dock.jpg", "line": "The container yard, two in the morning. One man is not asleep."},
	"strike": {"art": "res://assets/ui/story/still_strike.jpg", "line": "The cranes stop. Nobody tells them to. Everybody just knows."},
	"broadcast": {"art": "res://assets/ui/story/still_broadcast.jpg", "line": "Every screen in the district, at once. People stop walking."},
	"raid": {"art": "res://assets/ui/story/still_safehouse.jpg", "line": "Four in the morning. The wrong door, this time."},
	"city": {"art": "res://assets/ui/story/still_yards_night.jpg", "line": "The Rail Yards were the first argument. Port Varga has eleven more."},
	"kell": {"art": "res://assets/ui/story/still_phones.jpg", "line": "They come out of Kell blinking, with nothing in their hands, and somebody is there for each of them."},
}

## The note pinned to a week's page (Campaign.lesson): one idea a week in the Rail Yards, then one each for the city and the
## coalition. `by` is whose handwriting it is. The scene that says why plays before it (dialogue/first_weeks.dlg).
## Duff picked these lines on Dec 31, 2026 ("Use these lines"). note() fills in what depends on the run.
const LESSONS := {
	"yards_1": {"by": "Mara", "title": "Feed people first", "text": "Three of us, so three jobs a week. Feed people. Send someone to listen, so we know who's with us. Go and see Teodor at the depot, he's up at two. And the depot is the other half of this place. They eat too."},
	"yards_2": {"by": "Mara", "title": "Show them the film", "text": "The Signal Box is the one that matters. Whoever has no job that week goes along. Not ready? Posters tell the same story, slower. Either way they notice us. That's heat. At nine they come to the door. Laying low brings it down."},
	"yards_3": {"by": "Kesh", "title": "They're looking", "text": "Heat goes up one every week from here. Every patrol makes a job on that side harder. A decoy moves two of them. Laying low takes three off. If they come for us we've got {doors}."},
	"yards_4": {"by": "Mara", "title": "What it takes", "text": "{count}"},
	"yards_5": {"by": "Mara", "title": "What it takes", "text": "{count}"},
	"yards_6": {"by": "Mara", "title": "Last week", "text": "If it's ready, call it. If it isn't, feed people. We'll want them to remember us."},
	"city_1": {"by": "Mara", "title": "Pick one place", "text": "Pick one place and stay with it. Listen first. Listen twice and you'll hear what they're hiding."},
	"act_2": {"title": "The coalition", "text": "Four jobs a week now. Allies ask for promises and envoys offer deals. Each ally has things they won't stand for: do them and they grow uneasy, then leave. Sit down with them before it comes to that."},
	"act_3": {"title": "The last two", "text": "Kell and Continuity Square. Take the Square and it is over, and then it starts: seven articles, and every one either gives power away or keeps it."},
}


## New Game, for someone who has been through the yards on this phone before (Screens.new_game).
const WALKS := [
	{"id": "know", "title": "I know the yards", "line": "Every job from week one, nobody explains, and the first fight can kill."},
	{"id": "walk", "title": "Walk me through it", "line": "Mara and Kesh say why, a week at a time."},
]

const RulesOf = preload("res://scripts/sim/rules.gd")

## A note as it reads this week: {title, text, by}. The numbers are the run's own, and only what you have found out.
static func note(s, id: String) -> Dictionary:
	var n: Dictionary = (LESSONS.get(id, {}) as Dictionary).duplicate()
	if n.is_empty():
		return n
	n["text"] = str(n.text).format({"doors": ["no spare door", "one spare door. One", "two spare doors. Then none"][clampi(int(s.bolt_holes), 0, 2)],
		"count": what_it_takes(s) if s.phase == "yards" else ""})
	return n


## What the rally still needs, line for line with Rules.rally_ending.
static func what_it_takes(s) -> String:
	var out: Array[String] = []
	for z in ["dorms", "depot"]:
		var r: Dictionary = RulesOf.heard(s, z)   # the same reading as the page (district_page.gd _read)
		var word := "%s%d of %d" % ["" if r.certainty == "Confirmed" else "~", r.support, RulesOf.READY_AT]
		if r.certainty == "Rumor":
			word = "old news, listen again" if r.old else "nobody's listened"
		elif r.label == "Ready":
			word = "ready" if r.sure else "sounds ready, can't be sure"
		out.append("%s: %s." % ["Dormitories" if z == "dorms" else "Depot", word])
	out.append("The film: %s." % ("aired" if s.broadcast_aired else "not aired"))
	if s.teodor.strike_used:
		out.append("The strike: called.")
	else:
		out.append("Legitimacy: %d of 3, or get Teodor to call the strike." % clampi(int(s.legitimacy), 0, 3))
	if int(s.kills) >= 3:   # Rules.rally_ending: past this the rally still fills the yards, and you hold them as an occupier
		out.append("%d dead. They'd remember that part." % int(s.kills))
	return " ".join(out)


## Character creator (M3): what you lost before any of this. Small gifts; nothing is locked out.
const LOSSES := [
	{"id": "claim", "title": "The claim", "line": "The insurer denied it twice. She died during the appeal.", "gift": "+2 supplies. You know every clinic that looks the other way."},
	{"id": "house", "title": "The house", "line": "The loan was sold three times. The third owner wanted the house.", "gift": "+2 cash. You learned to count money that isn't there."},
	{"id": "savings", "title": "The crash", "line": "Twenty years in a fund that turned out to be somebody's yacht.", "gift": "+1 parts, +1 cash. You sold everything once already."},
	{"id": "taken", "title": "The knock", "line": "They took your brother at four in the morning. No charge. No file.", "gift": "+1 Legitimacy. People who've lost someone talk to you."},
	{"id": "job", "title": "The contract", "line": "The plant went to the minister's cousin. He closed it within the year.", "gift": "+1 supplies, +1 cash. Half the old shift still answers your calls."},
]

## Looks for You. Duff is the default; the others are recoloured stand-ins until the art pass.
const LOOKS := [
	{"id": "duff", "title": "Duff", "line": "Undercut, stretched lobes, sleeves of ink, a line cook's forearms.", "model": "duff", "tint": [1, 1, 1], "portrait": "res://assets/portraits/duff_neutral_warm.png"},
	{"id": "ana", "title": "Ana", "line": "Cropped hair, scarred eyebrow's cousin, a nurse's patience.", "model": "mara", "tint": [1.0, 0.86, 0.78], "portrait": "res://assets/portraits/mara_calm_warm.png"},
	{"id": "sol", "title": "Sol", "line": "Wiry, hood up, hasn't slept properly since second year.", "model": "kesh", "tint": [0.86, 0.94, 1.0], "portrait": "res://assets/portraits/kesh_suspicious_warm.png"},
	{"id": "bram", "title": "Bram", "line": "Broad, grey at the temples, carries things for other people.", "model": "teodor", "tint": [1.0, 0.92, 0.84], "portrait": "res://assets/portraits/teodor_guarded_warm.png"},
]
