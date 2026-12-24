extends RefCounted
## One Night in Port Varga: what has happened so far tonight, the two fights it asks for and the front page it earns. No nodes
## here; scripts/jam/jam.gd shows it and tactical.gd plays the fights. Every word is in data/jam.json.
## Saved the moment anything happens (user://night.save), and nothing is shown as finished before the browser has it (keep.gd).

const Data = preload("res://scripts/sim/data.gd")
const SavedFile = preload("res://scripts/saved_file.gd")
const Keep = preload("res://scripts/jam/keep.gd")
const Battle = preload("res://scripts/tactics/battle.gd")
const PATH := "user://night.save"
const VERSION := 1
const HOME := "res://scenes/jam.tscn"
const CREW := [
	{"name": "You", "op": 0, "is_you": true, "cls": "talker"},
	{"name": "Mara", "op": 1, "is_you": false, "cls": "medic"},
	{"name": "Kesh", "op": 2, "is_you": false, "cls": "scout"},
	{"name": "Teodor", "op": 3, "is_you": false, "cls": "steward"},
]

var stage := "one"      # one: the signal box; after_one; choice; two: Plate Row; after_two; page
var seed_value := 1
var choice := ""        # "air" or "dark"
var one := {}           # what each job came to (Battle.mission_result, the parts the page needs)
var two := {}
var fight := {}         # the fight as it stood at the start of your last turn
var told := false       # this fight's result is on its way to the player


static func words(key: String) -> Dictionary:
	return Data.table("jam").words[key]


# ---------- the two jobs ----------

static func job_one(s: int) -> Dictionary:
	return {"mission": "signal_box", "seed": s, "guards": 2, "extra_pct": 30, "legitimacy": 2, "rescue": true, "squad": CREW.duplicate(true)}


## "air" keeps the radio on, with Kesh at it, and draws a patrol off to look for him; "dark" switches it off and brings him along.
static func job_two(s: int, picked: String, hurt: Array) -> Dictionary:
	var squad := []
	for m in CREW:
		if picked == "air" and m.name == "Kesh":
			continue
		var each: Dictionary = m.duplicate()
		if m.name in hurt:
			each["hp"] = 1
		squad.append(each)
	return {"mission": "plate_row", "seed": s + 77, "guards": 3 if picked == "air" else 4, "legitimacy": 2, "squad": squad}


## What tactical.gd needs to play the job the night is at.
func meta() -> Dictionary:
	told = false
	var out := {"night": self, "home": HOME, "params": job_one(seed_value) if stage == "one" else job_two(seed_value, choice, one.get("hurt", []))}
	if not fight.is_empty():
		out["resume"] = fight
	return out


func brief(b) -> Array:
	var w := words("job_one" if b.kind == "upload" else "job_two")
	return [w.title, w.body]


## One line of help at a time, for somebody who has never played one of these. "" once there is nothing to say.
func hint(f) -> String:
	var b = f.battle
	var w := words("hints")
	var us: Array = b.alive_units(Battle.US)
	if b.is_over() or us.is_empty() or b.side != Battle.US or f.busy:
		return ""
	var spent := us.filter(func(u): return u.ap < b.ap_full(u))
	if b.kind == "walk":
		var her = null
		for u in us:
			if u.asset:
				her = u
			if u.pos.y <= b.line_next():
				return w.red
		if her == null:
			return w.rest if b.objective_done() else ""
		if b.can_leave(her):
			return w.out
		if b.turn == 1 and her.ap > 0:
			return w.her
		if b.turn == 2 and her.carries:
			return w.plates
		return ""
	if b.objective_done():
		return w.leave
	if us.any(func(u): return b.can_upload(u)):
		return w.upload
	if b.upload == 1:
		return w.upload_again
	if b.turn == 1:
		if spent.is_empty():
			return w.move
		return w.end if spent.size() == us.size() else w.faces
	return w.sneak if b.turn == 2 else ""


# ---------- what happens ----------

## tactical.gd, at every checkpoint of a fight.
func keep_fight(b) -> bool:
	if told or b.is_over():
		return true
	fight = b.to_dict()
	return save()


## The fight is over: write it down, wait until it is really kept, and only then say so.
func fight_over(f, r: Dictionary) -> void:
	if told:
		return
	told = true
	settle(r)
	save()
	print("night: job over")
	await Keep.wait(f, self)
	if is_instance_valid(f) and f.is_inside_tree():
		f.get_tree().paused = false
		Engine.remove_meta("mission")
		Engine.set_meta("night", self)
		f.get_tree().change_scene_to_file(HOME)


func settle(r: Dictionary) -> void:
	var kept := {}
	for k in ["success", "out", "hurt", "left", "kills", "defections", "load_out", "alarm", "turns"]:
		kept[k] = r.get(k)
	fight = {}
	if stage == "one":
		kept["left"] = []   # the first job carries its people home (rescue): hurt, never gone
		one = kept
		stage = "after_one"
	elif stage == "two":
		two = kept
		stage = "after_two"


func pick(what: String) -> void:
	choice = what
	stage = "two"


# ---------- the front page ----------

func hurt_names() -> Array:
	var out := []
	for n in one.get("hurt", []) + two.get("hurt", []):
		if not n in out and not n in left_names():
			out.append(n)
	return out


func left_names() -> Array:
	return two.get("left", []).filter(func(n): return n != "Halina")


func killed() -> int:
	return int(one.get("kills", 0)) + int(two.get("kills", 0))


## Which of the six pages the morning gets. The plates decide whose page it is; after that it is about people.
func page() -> String:
	if two.get("load_out", false):
		if not left_names().is_empty() or not two.get("success", false):
			return "back"
		return "all" if one.get("success", false) else "read"
	if killed() > 0:
		return "mourn"
	return "late" if two.get("success", false) else "thanks"


## The small print: [heading, text] rows, most telling first.
func small_print() -> Array:
	var w: Dictionary = words("page").small
	var ours: bool = two.get("load_out", false)
	var who := "our_" if ours else "state_"
	var out := []
	var left := left_names()
	if ours and not two.get("success", false):
		left = left + ["Halina"]
	if killed() > 0 and ours:
		out.append(_fill(w.our_killed, officers().substr(0, 1).to_upper() + officers().substr(1)))
	if not left.is_empty():
		out.append(_fill(w[who + "left"], names(left)))
	else:
		out.append(w[who + "none"])
	out.append(w[who + ("aired" if one.get("success", false) else "quiz")])
	out.append(w[who + choice] if choice != "" else w.state_weather)
	if not hurt_names().is_empty():
		out.append(_fill(w[who + "hurt"], names(hurt_names())))
	if int(one.get("defections", 0)) + int(two.get("defections", 0)) > 0:
		out.append(w[who + "over"])
	if ours and two.get("success", false):
		out.append(w.our_her)
	elif not ours:
		out.append(w.state_printer)
		out.append(w.state_weather)
	return out.slice(0, 4)


func headline() -> Array:
	var w: Dictionary = words("page")[page()]
	match page():
		"mourn":
			return [w.head % officers(), w.sub]
		"back":
			return [w.head, w.sub % names(left_names() + ([] if two.get("success", false) else ["Halina"]))]
	return [w.head, w.sub]


func officers() -> String:
	var g: Array = words("page").guards
	return g[clampi(killed(), 1, g.size()) - 1]


static func _fill(row: Array, what: String) -> Array:
	return [row[0], row[1] % what if "%s" in row[1] else row[1]]


## "You" is somebody the paper has to call something.
static func names(list: Array) -> String:
	var l := list.map(func(n): return "A man with a red scarf" if n == "You" else n)
	if l.size() > 1 and l[0] == "A man with a red scarf":
		l = l.slice(1) + ["a man with a red scarf"]
	return str(l[0]) if l.size() == 1 else ", ".join(l.slice(0, -1)) + " and " + str(l[-1])


# ---------- on disk ----------

func to_text() -> String:
	return JSON.stringify({"v": VERSION, "stage": stage, "seed": seed_value, "choice": choice, "one": one, "two": two,
		"fight": Marshalls.variant_to_base64(fight) if not fight.is_empty() else ""})


var failed := false
var saved_text := ""


func save() -> bool:
	var t := to_text()
	failed = not SavedFile.put(PATH, t.to_utf8_buffer())
	if not failed:
		saved_text = t
	return not failed


## Tonight as it was left, or null.
static func load_saved():
	if not SavedFile.has(PATH):
		return null
	var t = SavedFile.text(PATH)
	var d = JSON.parse_string(t) if t is String else null
	if not d is Dictionary or int(d.get("v", 0)) != VERSION or not str(d.get("stage", "")) in ["one", "after_one", "choice", "two", "after_two", "page"]:
		return null
	d = Data.fix_ints(d)
	var n = load("res://scripts/jam/night.gd").new()
	n.stage = d.stage
	n.seed_value = int(d.seed)
	n.choice = str(d.choice)
	n.one = d.one
	n.two = d.two
	if str(d.fight) != "":
		var f = Marshalls.base64_to_variant(str(d.fight))
		n.fight = f if f is Dictionary else {}
	n.saved_text = t
	return n
