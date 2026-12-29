extends Node

signal objective_changed(text)
signal reality_changed(val)
signal chapter_changed(chap)
signal save_toast(msg)
signal hp_changed(val)

enum Chapter {
	PROLOGUE = 0,
	DAY1_CLARA = 1,
	DAY2_DOROTHEA = 2,
	DAY3_FRANCES = 3,
	DAY4_EVANGELINE = 4,
	DAY5_BEATRICE = 5,
	FINALE = 6,
	ENDED = 7
}

enum Difficulty { EASY = 0, NORMAL = 1, NIGHTMARE = 2 }

const SAVE_AUTO = "user://save_auto.json"
const SAVE_CHECKPOINT = "user://save_checkpoint.json"
const SAVE_SLOTS = [
	"user://save_slot_1.json",
	"user://save_slot_2.json",
	"user://save_slot_3.json"
]

var current_chapter = Chapter.PROLOGUE
var difficulty = Difficulty.NORMAL
var phase = "MORNING"
var reality_mix = 0.0
var guided_mode = true
var touch_controls_enabled = false
var in_cutscene = false

var player_hp = 100.0
var player_stamina = 100.0
var bottles_count = 3

var killed_nuns = []
var clues_found = {}
var beatrice_keys = 0
var objective_text = "Wake up in the chapel and walk to the altar."
var active_target_pos = Vector3(0, 1.5, -10)

func _ready():
	touch_controls_enabled = OS.has_touchscreen_ui_hint() or OS.get_name() == "Android"

func get_sight_range():
	if difficulty == Difficulty.EASY:
		return 6.0
	elif difficulty == Difficulty.NIGHTMARE:
		return 10.0
	return 8.0

func get_hearing_range():
	if difficulty == Difficulty.EASY:
		return 5.5
	elif difficulty == Difficulty.NIGHTMARE:
		return 11.0
	return 8.0

func get_speed_mult():
	if difficulty == Difficulty.EASY:
		return 0.85
	elif difficulty == Difficulty.NIGHTMARE:
		return 1.25
	return 1.0

func get_attack_damage():
	if difficulty == Difficulty.EASY:
		return 15.0
	elif difficulty == Difficulty.NIGHTMARE:
		return 35.0
	return 25.0

func set_hp(val):
	player_hp = clamp(val, 0.0, 100.0)
	emit_signal("hp_changed", player_hp)

func set_objective(text, target_pos = Vector3.ZERO):
	objective_text = text
	if target_pos != Vector3.ZERO:
		active_target_pos = target_pos
	emit_signal("objective_changed", text)

func set_reality(val):
	reality_mix = clamp(val, 0.0, 1.0)
	emit_signal("reality_changed", reality_mix)

func mark_nun_killed(nun_id):
	if not killed_nuns.has(nun_id):
		killed_nuns.append(nun_id)

func reset_game():
	current_chapter = Chapter.PROLOGUE
	phase = "MORNING"
	reality_mix = 0.0
	player_hp = 100.0
	player_stamina = 100.0
	bottles_count = 3
	killed_nuns.clear()
	clues_found.clear()
	beatrice_keys = 0
	in_cutscene = false
	emit_signal("hp_changed", player_hp)
	set_objective("Inspect the Baptismal Font and light the Altar Sconces.", Vector3(2.8, 1.2, 4.2))

func get_chapter_name():
	var names = ["Prologue", "Day 1 (Clara)", "Day 2 (Dorothea)", "Day 3 (Frances)", "Day 4 (Evangeline)", "Day 5 (Beatrice)", "Finale", "Ended"]
	if current_chapter >= 0 and current_chapter < names.size():
		return names[current_chapter]
	return "Chapter"

func save_state_to_file(path, extra_step, player_node, toast_msg = ""):
	var dt = OS.get_datetime()
	var ts = "%04d-%02d-%02d %02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute]
	var ppos = player_node.global_transform.origin if player_node else Vector3.ZERO
	var prot = player_node.rotation.y if player_node else 0.0
	var wax = player_node.candle_wax if player_node else 100.0
	var con = player_node.candle_on if player_node else true

	var data = {
		"chapter": current_chapter,
		"difficulty": difficulty,
		"phase": phase,
		"current_step": extra_step,
		"objective_text": objective_text,
		"target_pos": [active_target_pos.x, active_target_pos.y, active_target_pos.z],
		"player_pos": [ppos.x, ppos.y, ppos.z],
		"player_rot_y": prot,
		"player_hp": player_hp,
		"bottles": bottles_count,
		"candle_wax": wax,
		"candle_on": con,
		"reality_mix": reality_mix,
		"killed_nuns": killed_nuns.duplicate(),
		"clues_found": clues_found.duplicate(),
		"beatrice_keys": beatrice_keys,
		"label": get_chapter_name() + " — " + ts,
		"timestamp": ts
	}
	var f = File.new()
	if f.open(path, File.WRITE) == OK:
		f.store_string(JSON.print(data))
		f.close()
		if toast_msg != "":
			emit_signal("save_toast", toast_msg)
		return true
	return false

func load_state_from_file(path):
	var f = File.new()
	if not f.file_exists(path):
		return null
	if f.open(path, File.READ) == OK:
		var txt = f.get_as_text()
		f.close()
		var parsed = JSON.parse(txt)
		if parsed.error == OK and typeof(parsed.result) == TYPE_DICTIONARY:
			return parsed.result
	return null

func has_save(path):
	var f = File.new()
	return f.file_exists(path)

func get_save_summary(path):
	var d = load_state_from_file(path)
	if d and d.has("label"):
		return d["label"]
	return "[Empty]"
