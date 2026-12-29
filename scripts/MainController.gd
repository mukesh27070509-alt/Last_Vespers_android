extends Node

onready var world = $World
onready var player = $Player
onready var cutscenes = $CutsceneManager
onready var puzzles = $PuzzleUI
onready var touch_controls = $TouchControls
onready var unified_settings = $UnifiedSettings
onready var save_ui = $SaveLoadUI
onready var hud = $HUD
onready var toast_lbl = $HUD/ToastLabel
onready var obj_label = $HUD/TopBar/ObjectiveLabel
onready var wax_label = $HUD/TopBar/WaxLabel
onready var clock_label = $HUD/TopBar/ClockLabel
onready var prompt_label = $HUD/CenterPrompt
onready var post_rect = $PS2PostProcess/ScreenShader
onready var menu_layer = $MenuLayer
onready var warning_panel = $MenuLayer/WarningPanel
onready var title_panel = $MenuLayer/TitlePanel
onready var end_panel = $MenuLayer/EndPanel
onready var pause_panel = $MenuLayer/PausePanel
onready var diff_panel = $MenuLayer/DifficultyPanel
onready var continue_btn = $MenuLayer/TitlePanel/MenuBox/VBox/ContinueButton

var nuns = {}
var current_step = ""
var pending_action = ""
var flicker_t = 0.0

func _ready():
	add_to_group("main_controller")
	GameState.connect("objective_changed", self, "_on_objective_changed")
	GameState.connect("save_toast", self, "_on_save_toast")
	player.connect("hint_requested", self, "_on_hint_requested")
	player.connect("player_died", self, "_on_player_died")
	player.touch_controls = touch_controls
	touch_controls.connect("touch_interact", player, "trigger_interact")
	touch_controls.connect("touch_candle", player, "toggle_candle")
	touch_controls.connect("touch_hint", self, "_on_hint_requested")
	$MenuLayer/TitlePanel/CornerToggles/TouchToggle.pressed = GameState.touch_controls_enabled
	unified_settings.setup_refs(world, player, post_rect)
	unified_settings.connect("settings_closed", self, "_on_UnifiedSettings_closed")
	save_ui.connect("manual_save_requested", self, "_on_manual_save")
	save_ui.connect("load_requested", self, "_on_load_save")
	save_ui.connect("closed", self, "_on_SaveUI_closed")
	pause_panel.visible = false
	diff_panel.visible = false
	_refresh_title_buttons()
	cutscenes.connect("cutscene_finished", self, "_on_cutscene_finished")
	puzzles.connect("puzzle_solved", self, "_on_puzzle_solved")
	puzzles.connect("choice_made", self, "_on_final_choice")

	world.player_ref = player
	world.setup_runtime_systems(player.camera)
	_spawn_nuns()
	player.set_mouse_captured(false)
	GameState.in_cutscene = true
	hud.visible = false
	warning_panel.visible = true
	title_panel.visible = false
	end_panel.visible = false

func _spawn_nuns():
	var nun_script = load("res://scripts/NunAI.gd")
	var specs = [
		["clara", "Sister Clara", "res://assets/textures/portraits/portrait_clara.png", Vector3(2, 0, -4)],
		["dorothea", "Sister Dorothea", "res://assets/textures/portraits/portrait_dorothea.png", Vector3(-2, 0, -4)],
		["frances", "Sister Frances", "res://assets/textures/portraits/portrait_frances.png", Vector3(0, 0, 41)],
		["evangeline", "Sister Evangeline", "res://assets/textures/portraits/portrait_evangeline.png", Vector3(24, 0, 12)],
		["beatrice", "Sister Beatrice", "res://assets/textures/portraits/portrait_beatrice.png", Vector3(0, 0, -10.2)]
	]
	for s in specs:
		var n = KinematicBody.new()
		n.set_script(nun_script)
		n.nun_id = s[0]
		n.display_name = s[1]
		n.face_texture_path = s[2]
		n.translation = s[3]
		n.player_ref = player
		world.add_child(n)
		nuns[s[0]] = n

func _process(_delta):
	var env = get_viewport().world.environment if get_viewport() and get_viewport().world else null
	if env:
		var target_fog = 16.0 if GameState.phase == "NIGHT" else 30.0
		env.fog_depth_end = lerp(env.fog_depth_end, target_fog, _delta * 1.5)
	if GameState.current_chapter == GameState.Chapter.DAY5_BEATRICE and not GameState.in_cutscene:
		flicker_t += _delta
		if flicker_t > 2.2:
			flicker_t = 0.0
			GameState.set_reality(0.95 if GameState.reality_mix < 0.5 else 0.25)
	if post_rect and post_rect.material:
		post_rect.material.set_shader_param("hallucination_intensity", HapticsAndFeelings.feeling_intensity)
	if not GameState.in_cutscene:
		prompt_label.text = player.get_prompt_text()
		var c_key = "F"
		for ev in InputMap.get_action_list("candle"):
			if ev is InputEventKey:
				c_key = OS.get_scancode_string(ev.scancode)
				break
		wax_label.text = "HP: %d%% | Candle [%s]: %d%% | Bottles [G/RMB]: %d | Nuns: %d/5" % [int(GameState.player_hp), c_key, int(player.candle_wax), GameState.bottles_count, 5 - GameState.killed_nuns.size()]
		if clock_label:
			var icon = "☾" if GameState.phase == "NIGHT" else "☀"
			clock_label.text = "%s  %s  —  %s" % [icon, GameState.get_chapter_name(), GameState.phase]
	else:
		prompt_label.text = ""

func _on_objective_changed(txt):
	obj_label.text = "OBJECTIVE: " + txt

func _setup_title_camera():
	player.global_transform.origin = Vector3(0, 0.2, 5.5)
	player.rotation_degrees = Vector3.ZERO
	player.head.rotation_degrees = Vector3.ZERO
	player.camera.look_at(Vector3(0, 1.8, -12.0), Vector3.UP)
	if world.title_nun:
		world.title_nun.visible = true

func _on_WarningAck_pressed():
	warning_panel.visible = false
	title_panel.visible = true
	_setup_title_camera()
	AudioManager.play_ambient_drone()

func _on_StartButton_pressed():
	title_panel.visible = false
	diff_panel.visible = true

func _begin_fresh_with_difficulty(diff_val):
	GameState.difficulty = diff_val
	diff_panel.visible = false
	if world.title_nun:
		world.title_nun.visible = false
	player.camera.rotation_degrees = Vector3.ZERO
	hud.visible = true
	GameState.reset_game()
	_start_prologue()

func _on_DiffEasy_pressed():
	_begin_fresh_with_difficulty(GameState.Difficulty.EASY)

func _on_DiffNormal_pressed():
	_begin_fresh_with_difficulty(GameState.Difficulty.NORMAL)

func _on_DiffNightmare_pressed():
	_begin_fresh_with_difficulty(GameState.Difficulty.NIGHTMARE)

func _on_DiffBack_pressed():
	diff_panel.visible = false
	title_panel.visible = true

func _on_GuidedToggle_toggled(button_pressed):
	GameState.guided_mode = button_pressed

func _on_TouchToggle_toggled(button_pressed):
	GameState.touch_controls_enabled = button_pressed

func _on_hint_requested():
	if GameState.in_cutscene:
		return
	var tpos = GameState.active_target_pos
	var cam_from = player.global_transform.origin + Vector3(0, 2.2, 0)
	cutscenes.play_sequence([
		{"speaker": "THE VOICE (Guided Hint)", "text": "Look toward the golden glow... " + GameState.objective_text, "cam_pos": cam_from, "cam_look": tpos}
	], player.camera)

# ==========================================
# CHAPTER FLOW & GUIDED CUTSCENES
# ==========================================

func _start_prologue():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.CALM)
	GameState.current_chapter = GameState.Chapter.PROLOGUE
	GameState.set_reality(0.0)
	player.global_transform.origin = Vector3(0, 0.2, 4)
	world.set_family_visible(true)
	for k in nuns:
		nuns[k].visible = false

	current_step = "prologue_altar"
	world.highlight_objective("prologue_altar")
	GameState.set_objective("Walk through the nave and inspect the Altar.", Vector3(0, 1.2, -10.5))

	cutscenes.play_sequence([
		{"speaker": "PROLOGUE: AWAKENING", "text": "Blackness. Distant church bells toll. A woman hums a soft lullaby.", "video": "res://assets/video/cutscene_awakening.ogv", "sfx": "bell"},
		{"speaker": "AGNES (V.O.)", "text": "'Lord, I wake again. The candles are lit, the sisters are near, and my family waits for me at supper. Thank you for keeping us together.'", "fade": Color(0, 0, 0, 0.8), "sfx": "lullaby", "voice": "voice_agnes_prologue"},
		{"speaker": "GUIDED CUTSCENE", "text": "You wake on the chapel floor. Ahead lies the Altar. Use WASD to walk, F for your candle, and Left Click to interact.", "cam_pos": Vector3(0, 2.4, 3), "cam_look": Vector3(0, 1.2, -10.5)}
	], player.camera)

func _start_day1():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.CALM)
	GameState.current_chapter = GameState.Chapter.DAY1_CLARA
	GameState.phase = "MORNING"
	GameState.set_reality(0.1)
	player.global_transform.origin = Vector3(0, 0.2, -2)
	player.candle_wax = 100.0
	for k in nuns:
		nuns[k].visible = (k != "frances")
	nuns["clara"].translation = Vector3(1.5, 0, -2.5)
	nuns["clara"].state = nuns["clara"].State.IDLE

	current_step = "day1_chart"
	world.highlight_objective("day1_chart")
	GameState.set_objective("Explore the East Cloister: read Clara's Medication Chart.", Vector3(14, 1.2, -7))

	cutscenes.play_sequence([
		{"speaker": "DAY 1: THE KIND ONE", "text": "Morning Mass. Sister Clara sits beside you, smiling gently.", "fade": Color(0, 0, 0, 0.7), "sfx": "bell"},
		{"speaker": "SISTER CLARA", "text": "'You slept well, Agnes? You didn't scream last night. That's progress.'", "voice": "v_clara_morning", "cam_pos": Vector3(0, 1.8, -1.0), "cam_look": Vector3(1.5, 1.5, -2.5)},
		{"speaker": "AGNES", "text": "'I don't scream. I sing.'"},
		{"speaker": "SISTER CLARA (nervous)", "text": "'Yes... of course. Come see me in the cloister if your head hurts.'"},
		{"speaker": "GUIDED CUTSCENE", "text": "Head into the East Cloister to find Clara's room and inspect her records.", "cam_pos": Vector3(6, 2.2, -4), "cam_look": Vector3(14, 1.2, -7)}
	], player.camera)

func _start_day2():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.UNEASE)
	GameState.current_chapter = GameState.Chapter.DAY2_DOROTHEA
	GameState.phase = "MORNING"
	GameState.set_reality(0.25)
	player.global_transform.origin = Vector3(0, 0.2, -2)
	player.candle_wax = 100.0
	nuns["dorothea"].translation = Vector3(-2.0, 0, -3.0)
	nuns["dorothea"].visible = true

	current_step = "day2_scale"
	world.highlight_objective("day2_scale")
	GameState.set_objective("Balance the Apothecary Scale in the Southwest Kitchen.", Vector3(-14, 1.2, 14.5))

	cutscenes.play_sequence([
		{"speaker": "DAY 2: THE COOK", "text": "Morning Mass. Sister Dorothea is trembling and avoids looking at you.", "fade": Color(0, 0, 0, 0.7), "sfx": "bell"},
		{"speaker": "SISTER DOROTHEA", "text": "'Clara didn't come to prayers. Have you seen her?'", "voice": "v_dorothea_morning", "cam_pos": Vector3(0, 1.8, -1.0), "cam_look": Vector3(-2.0, 1.5, -3.0)},
		{"speaker": "AGNES", "text": "'She went home to the Lord.'"},
		{"speaker": "SISTER BEATRICE (sharp)", "text": "'Clara was transferred to the east wing before dawn. Back to your duties, Dorothea.'"},
		{"speaker": "GUIDED CUTSCENE", "text": "Head to the Southwest Kitchen & Pharmacy to inspect the stew pot.", "cam_pos": Vector3(-8, 2.2, 4), "cam_look": Vector3(-16, 1.2, 11)}
	], player.camera)

func _start_day3():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.UNEASE)
	GameState.current_chapter = GameState.Chapter.DAY3_FRANCES
	GameState.phase = "DAY"
	GameState.set_reality(0.45)
	player.global_transform.origin = Vector3(0, 0.2, 6)
	player.candle_wax = 100.0
	nuns["frances"].translation = Vector3(5, 0, 44)
	nuns["frances"].visible = true

	current_step = "day3_graves"
	world.highlight_objective("day3_graves")
	GameState.set_objective("Walk into the South Graveyard and read the three small graves.", Vector3(0, 1.2, 38.0))

	cutscenes.play_sequence([
		{"speaker": "DAY 3: THE GRAVEKEEPER", "text": "The graveyard gates open. Heavy fog rolls in. Sister Frances digs silently in the far corner.", "fade": Color(0, 0, 0, 0.7), "sfx": "bell"},
		{"speaker": "GUIDED CUTSCENE", "text": "Walk south into the graveyard and examine the three small graves under the willow.", "cam_pos": Vector3(0, 2.5, 28), "cam_look": Vector3(0, 1.0, 38.0)}
	], player.camera)

func _start_day4():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.UNEASE)
	GameState.current_chapter = GameState.Chapter.DAY4_EVANGELINE
	GameState.phase = "DAY"
	GameState.set_reality(0.65)
	player.global_transform.origin = Vector3(8, 0.2, 6)
	player.candle_wax = 100.0
	nuns["evangeline"].translation = Vector3(24, 0, 11)
	nuns["evangeline"].visible = true

	current_step = "day4_cell"
	world.highlight_objective("day4_cell")
	GameState.set_objective("Explore the Southeast Infirmary and inspect the padded cell.", Vector3(15, 1.2, 12.5))

	cutscenes.play_sequence([
		{"speaker": "DAY 4: THE DOCTOR", "text": "Morning Mass: Only Evangeline and Beatrice remain. Evangeline refuses to kneel.", "fade": Color(0, 0, 0, 0.7), "sfx": "bell"},
		{"speaker": "SISTER EVANGELINE", "text": "'Three staff members missing in seventy-two hours, Beatrice. We have to restrain her today.'", "expression": "angry"},
		{"speaker": "SISTER BEATRICE", "text": "'Not in the chapel. Go back to the east wing.'"},
		{"speaker": "GUIDED CUTSCENE", "text": "Enter the Southeast Infirmary to inspect the padded cell and Evangeline's office safe.", "cam_pos": Vector3(11, 2.2, 8), "cam_look": Vector3(15, 1.2, 12.5)}
	], player.camera)

func _start_day5():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.PANIC)
	GameState.current_chapter = GameState.Chapter.DAY5_BEATRICE
	GameState.phase = "DAY"
	GameState.beatrice_keys = 0
	GameState.set_reality(0.8)
	player.global_transform.origin = Vector3(0, 0.2, 2)
	player.candle_wax = 100.0
	nuns["beatrice"].translation = Vector3(0, 0, -10.2)
	nuns["beatrice"].visible = true

	current_step = "day5_sacristy"
	world.highlight_objective("day5_sacristy")
	GameState.set_objective("Unlock the Sacristy (North-West) with Beatrice's keys.", Vector3(-7, 1.2, -21))

	cutscenes.play_sequence([
		{"speaker": "DAY 5: THE MOTHER SUPERIOR", "text": "The Voice whispers your name endlessly. The convent flickers between warm candlelight and charred ruin.", "fade": Color(0, 0, 0, 0.7), "sfx": "bell"},
		{"speaker": "GUIDED CUTSCENE", "text": "Only Sister Beatrice remains. Search the Sacristy, Confessional, and Bell Tower in the North wing.", "cam_pos": Vector3(0, 2.5, -12), "cam_look": Vector3(-7, 1.2, -21)}
	], player.camera)

func _start_finale():
	call_deferred("_trigger_autosave")
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.GRIEF)
	GameState.current_chapter = GameState.Chapter.FINALE
	GameState.set_reality(1.0)
	player.global_transform.origin = Vector3(0, 0.2, 0)
	world.set_family_visible(true)

	current_step = "finale_table"
	world.highlight_objective("finale_table")
	GameState.set_objective("Walk to the Dining Hall for The Last Supper.", Vector3(-16, 1.2, -4.5))

	cutscenes.play_sequence([
		{"speaker": "FINALE: THE LAST SUPPER", "text": "Fog fills the building. Every room is revealed in truth: burned, collapsed, and rotting.", "fade": Color(0, 0, 0, 0.85), "sfx": "bell", "reality": 1.0},
		{"speaker": "AGNES", "text": "Clara lies in the bell tower. Dorothea in cold storage. Frances in the grave. Evangeline on the operating table. They have been dead for days..."},
		{"speaker": "GUIDED CUTSCENE", "text": "Return to the Dining Hall to face Thomas, Lily, and Samuel.", "cam_pos": Vector3(-8, 2.2, -4), "cam_look": Vector3(-16, 1.2, -4.5)}
	], player.camera)

# ==========================================
# INTERACTION & PUZZLE HANDLERS
# ==========================================

func on_interact(interact_id, _node):
	if GameState.in_cutscene:
		return
	if interact_id.begins_with("clue_"):
		_handle_room_clue(interact_id)
		return

	if interact_id == "prologue_font":
		cutscenes.play_sequence([{"speaker": "BAPTISMAL FONT", "text": "The stone basin is filled not with holy water, but cold grey ash.", "feeling": HapticsAndFeelings.Feeling.UNEASE}])
		return
	elif interact_id == "day1_cell6":
		cutscenes.play_sequence([{"speaker": "CELL 6 (PADLOCKED)", "text": "A heavy iron padlock seals Door 6 from the outside. Scratches line the frame.", "sfx": "creak", "feeling": HapticsAndFeelings.Feeling.UNEASE}])
		return
	elif interact_id == "day3_shed":
		cutscenes.play_sequence([{"speaker": "TOOL SHED GENERATOR", "text": "You repair the rusted lever. Inside, you find Frances's Grave-Lantern and Iron Trowel.", "sfx": "door_unlock"}])
		return
	elif interact_id == "day4_fuses":
		cutscenes.play_sequence([{"speaker": "EAST WING FUSE BOX", "text": "You route three intact fuses into the boiler box. Magnetic locks hum open down the medical corridor!", "sfx": "door_unlock"}])
		return
	if interact_id == "prologue_altar" and current_step == "prologue_altar":
		current_step = "prologue_table"
		world.highlight_objective("prologue_table")
		GameState.set_objective("Go West to the Dining Hall and sit with your family.", Vector3(-16, 1.2, -4.5))
		cutscenes.play_sequence([
			{"speaker": "AGNES", "text": "Dried black stains cover the altar cloth."},
			{"speaker": "AGNES", "text": "'Spilled wine. The sisters are careless.'"},
			{"speaker": "GUIDED CUTSCENE", "text": "Head West into the Dining Hall. Your family is waiting.", "cam_pos": Vector3(-8, 2.2, -5), "cam_look": Vector3(-16, 1.2, -6)}
		], player.camera)

	elif interact_id == "prologue_table" and current_step == "prologue_table":
		pending_action = "to_day1"
		cutscenes.play_sequence([
			{"speaker": "THOMAS", "text": "'Agnes, you're late. Come, sit with us.'", "cam_pos": Vector3(-16, 1.5, -4.5), "cam_look": Vector3(-16, 1.2, -7.1)},
			{"speaker": "SAMUEL", "text": "'Mama, look! I drew our house!'"},
			{"speaker": "LILY", "text": "'Mama, you're cold again. Why do your hands smell like smoke?'"},
			{"speaker": "NARRATOR", "text": "A church bell tolls. The pale figures fade away. Only plates of grey, rotted food remain.", "sfx": "bell", "reality": 0.15},
			{"speaker": "THE VOICE (whisper)", "text": "'They are not all clean, Agnes. Some of them will take you from your children.'", "voice": "voice_the_voice"},
			{"speaker": "NOTE ON THE TABLE", "text": "In shaky handwriting: 'Five who keep you from them.'"}
		], player.camera)

	elif interact_id == "day1_chart" and current_step == "day1_chart":
		current_step = "day1_musicbox"
		world.highlight_objective("day1_musicbox")
		GameState.set_objective("Unlock Clara's Music Box nearby.", Vector3(17, 1.2, -4))
		cutscenes.play_sequence([
			{"speaker": "MEDICATION CHART", "text": "'AGNES, Room 6' — doses crossed out in red ink.", "sfx": "paper_rustle"},
			{"speaker": "AGNES", "text": "'The sisters keep records of prayers.'"}
		])

	elif interact_id == "day1_musicbox" and current_step == "day1_musicbox":
		puzzles.open_puzzle("music_box")

	elif interact_id == "day1_drawing" and current_step == "day1_drawing":
		GameState.phase = "NIGHT"
		current_step = "day1_kill"
		call_deferred("_trigger_checkpoint")
		nuns["clara"].translation = Vector3(0, 0, -21)
		nuns["clara"].state = nuns["clara"].State.PATROL
		nuns["clara"].patrol_points = [Vector3(-3, 0, -21), Vector3(3, 0, -21)]
		nuns["clara"].active_target = true
		GameState.active_target_pos = nuns["clara"].global_transform.origin + Vector3(0, 1.5, 0)
		GameState.set_objective("NIGHT: Sneak [Ctrl] to the North Bell Tower and strike Sister Clara [Left Click].", GameState.active_target_pos)
		cutscenes.play_sequence([
			{"speaker": "NURSERY", "text": "You assemble the four torn crayon fragments: three stick figures and 'MAMA'. Behind the frame lies a sharp brass letter opener.", "clue": "res://assets/textures/clue_drawing.png"},
			{"speaker": "THE VOICE (whisper)", "text": "'Dusk falls. Clara is the whisperer who steals your children's names. She is praying in the bell tower.'"},
			{"speaker": "GUIDED CUTSCENE", "text": "Go North to the Bell Tower. Crouch with [Ctrl] to avoid creaking boards and press [Left Click] behind Clara.", "cam_pos": Vector3(0, 2.5, -14), "cam_look": Vector3(0, 1.5, -21)}
		], player.camera)

	elif interact_id == "day2_scale" and current_step == "day2_scale":
		puzzles.open_puzzle("apothecary_scale")
	elif interact_id == "day2_stew" and current_step == "day2_stew":
		puzzles.open_puzzle("poison_stew")

	elif interact_id == "day2_diary" and current_step == "day2_diary":
		GameState.phase = "NIGHT"
		current_step = "day2_kill"
		call_deferred("_trigger_checkpoint")
		nuns["dorothea"].translation = Vector3(-24, 0, 10)
		nuns["dorothea"].state = nuns["dorothea"].State.PATROL
		nuns["dorothea"].patrol_points = [Vector3(-24, 0, 8), Vector3(-24, 0, 13)]
		nuns["dorothea"].active_target = true
		GameState.active_target_pos = nuns["dorothea"].global_transform.origin + Vector3(0, 1.5, 0)
		GameState.set_objective("NIGHT: Confront Sister Dorothea in West Cold Storage [Left Click].", GameState.active_target_pos)
		cutscenes.play_sequence([
			{"speaker": "DOROTHEA'S DIARY", "text": "'Agnes doesn't remember the fire. We never told her the children burned. I pray she never has to remember.'", "reality": 0.6},
			{"speaker": "ENVIRONMENTAL HORROR", "text": "For one blinding moment, the kitchen walls turn ash-black and scorched.", "sfx": "creak", "reality": 0.9},
			{"speaker": "AGNES", "text": "The text blurs into a prayer. Dorothea flees into Cold Storage.", "reality": 0.25},
			{"speaker": "GUIDED CUTSCENE", "text": "Follow Dorothea West into Cold Storage and press [Left Click] to strike her.", "cam_pos": Vector3(-18, 2.0, 10), "cam_look": Vector3(-24, 1.3, 10)}
		], player.camera)

	elif interact_id == "day3_graves" and current_step == "day3_graves":
		current_step = "day3_crypt"
		world.highlight_objective("day3_crypt")
		GameState.set_objective("Open the South Crypt using the three candle holders.", Vector3(-6.2, 1.2, 45.2))
		cutscenes.play_sequence([
			{"speaker": "THREE SMALL GRAVES", "text": "THOMAS ELLIS — LILY ELLIS — SAMUEL ELLIS. All three share the same death date: OCT 24."},
			{"speaker": "AGNES", "text": "'Wooden crosses. The sisters made them for the saints.'"}
		])

	elif interact_id == "day3_crypt" and current_step == "day3_crypt":
		puzzles.open_puzzle("crypt_candles")

	elif interact_id == "day4_cell" and current_step == "day4_cell":
		current_step = "day4_safe"
		world.highlight_objective("day4_safe")
		GameState.set_objective("Open Evangeline's Office Safe (Code: 101406).", Vector3(20, 1.2, 12))
		cutscenes.play_sequence([
			{"speaker": "PADDED CELL", "text": "Beds with leather restraints. Scratched hundreds of times into the wall: 'I AM NOT A NUN'."}
		])

	elif interact_id == "day4_safe" and current_step == "day4_safe":
		puzzles.open_puzzle("office_safe")

	elif interact_id == "day4_mirror" and current_step == "day4_kill":
		_trigger_kill_evangeline()

	elif interact_id == "day5_sacristy" and current_step == "day5_sacristy":
		current_step = "day5_confessional"
		world.highlight_objective("day5_confessional")
		GameState.set_objective("Unlock the Confessional (North-East).", Vector3(9.0, 1.2, -23.8))
		cutscenes.play_sequence([
			{"speaker": "SACRISTY (Clara's Key)", "text": "Newspaper clipping: 'MOTHER OF TWO CHARGED IN HOUSE FIRE — HUSBAND AND CHILDREN PERISH.'", "clue": "res://assets/textures/clue_newspaper.png", "reality": 0.95}
		])

	elif interact_id == "day5_confessional" and current_step == "day5_confessional":
		current_step = "day5_toys"
		world.highlight_objective("day5_toys")
		GameState.set_objective("Inspect the Bell Tower.", Vector3(0, 1.2, -23))
		cutscenes.play_sequence([
			{"speaker": "CONFESSIONAL (Dorothea's Key)", "text": "A cassette plays your own sobbing voice: 'I locked the doors. I wanted us to be together forever.'", "sfx": "creak", "reality": 0.85}
		])

	elif interact_id == "day5_toys" and current_step == "day5_toys":
		GameState.phase = "NIGHT"
		current_step = "day5_kill"
		call_deferred("_trigger_checkpoint")
		nuns["beatrice"].translation = Vector3(0, 0, -10.5)
		nuns["beatrice"].state = nuns["beatrice"].State.PATROL
		nuns["beatrice"].patrol_points = [Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(0, 0, -10.5), Vector3(0, 0, 2)]
		nuns["beatrice"].move_speed = 2.1
		nuns["beatrice"].active_target = true
		nuns["beatrice"].lantern_light.visible = true
		GameState.active_target_pos = nuns["beatrice"].global_transform.origin + Vector3(0, 1.5, 0)
		GameState.set_objective("Confront Sister Beatrice at the Altar [Left Click]!", GameState.active_target_pos)
		cutscenes.play_sequence([
			{"speaker": "HIGH BELL TOWER (Evangeline's Key)", "text": "Scorched children's toys—a melted wooden train and a blackened doll—hang like ornaments."},
			{"speaker": "SISTER BEATRICE", "text": "Down in the nave, Beatrice raises her lantern and hunts toward you!", "sfx": "chase_sting", "cam_pos": Vector3(0, 2.5, -16), "cam_look": Vector3(0, 1.5, -10.5)}
		], player.camera)

	elif interact_id == "finale_table" and current_step == "finale_table":
		pending_action = "open_final_choice"
		cutscenes.play_sequence([
			{"speaker": "THE DINING HALL", "text": "Thomas, Lily, and Samuel sit at the table—charred skeletal remains dressed in cloth.", "cam_pos": Vector3(-16, 1.6, -4.2), "cam_look": Vector3(-16, 1.1, -7.1)},
			{"speaker": "LILY (distorted, breaking)", "text": "'Mama... why did you lock the door?'", "voice": "v_lily_finale"},
			{"speaker": "THOMAS", "text": "'We couldn't breathe, Agnes.'"},
			{"speaker": "SAMUEL", "text": "'It was hot, Mama.'"}
		], player.camera)

func _on_puzzle_solved(puzzle_id):
	if puzzle_id == "apothecary_scale":
		current_step = "day2_stew"
		world.highlight_objective("day2_stew")
		GameState.set_objective("Purify the Stew Pot in the Kitchen.", Vector3(-16, 1.2, 11))
		cutscenes.play_sequence([{"speaker": "PHARMACY CABINET", "text": "The brass scale balances at 17g. The Haloperidol & Sedatives cabinet clicks open!", "sfx": "door_unlock"}])
	elif puzzle_id == "music_box":
		current_step = "day1_drawing"
		world.highlight_objective("day1_drawing")
		GameState.set_objective("Enter the Nursery (East) and examine the child's drawing.", Vector3(23, 1.2, -4))
		cutscenes.play_sequence([
			{"speaker": "MUSIC BOX", "text": "The lullaby chimes. The Nursery door clicks open.", "sfx": "door_unlock"}
		])
	elif puzzle_id == "poison_stew":
		current_step = "day2_diary"
		world.highlight_objective("day2_diary")
		GameState.set_objective("Read Dorothea's Diary in the Kitchen.", Vector3(-19, 1.2, 8))
		cutscenes.play_sequence([
			{"speaker": "THE STEW POT", "text": "You pour the sedatives into the pot, believing you are purifying it."}
		])
	elif puzzle_id == "crypt_candles":
		GameState.phase = "NIGHT"
		current_step = "day3_kill"
		call_deferred("_trigger_checkpoint")
		nuns["frances"].translation = Vector3(4, 0, 41)
		nuns["frances"].state = nuns["frances"].State.PATROL
		nuns["frances"].patrol_points = [Vector3(-4, 0, 38), Vector3(5, 0, 44), Vector3(0, 0, 33)]
		nuns["frances"].active_target = true
		GameState.active_target_pos = nuns["frances"].global_transform.origin + Vector3(0, 1.5, 0)
		GameState.set_objective("NIGHT: Confront Sister Frances by the open grave [Left Click].", GameState.active_target_pos)
		cutscenes.play_sequence([
			{"speaker": "THE CRYPT", "text": "Inside lies a wedding photo of Agnes and Thomas, plus a melted brass house key fused to a child's locket.", "clue": "res://assets/textures/clue_wedding.png"},
			{"speaker": "FRANCES", "text": "Sister Frances waits calmly beside an open grave.", "cam_pos": Vector3(0, 2.2, 38), "cam_look": Vector3(4, 1.4, 41)}
		], player.camera)
	elif puzzle_id == "office_safe":
		GameState.phase = "NIGHT"
		current_step = "day4_kill"
		call_deferred("_trigger_checkpoint")
		world.highlight_objective("day4_mirror")
		nuns["evangeline"].translation = Vector3(24, 0, 10)
		nuns["evangeline"].state = nuns["evangeline"].State.PATROL
		nuns["evangeline"].patrol_points = [Vector3(22, 0, 7), Vector3(24, 0, 14)]
		nuns["evangeline"].active_target = true
		GameState.set_objective("NIGHT: Enter the Operating Room (East) and face Sister Evangeline / Mirror.", Vector3(24, 1.2, 12))
		cutscenes.play_sequence([
			{"speaker": "PATIENT FILE", "text": "Agnes Ellis. Dissociative psychosis. Husband and children died in a house fire eight years ago, started by patient."},
			{"speaker": "TAPE RECORDER (EVANGELINE)", "text": "'Day 1,429. She still sets a table for three dead people. We decided not to correct it.'"},
			{"speaker": "THE VOICE", "text": "'Lies. She wants to take them from you.'"}
		])

func on_nun_interact(nun_id, nun_node):
	if GameState.in_cutscene or not nun_node.active_target:
		return
	if nun_id == "clara":
		HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.KILL, 0.6)
		nun_node.kill_nun()
		GameState.mark_nun_killed("clara")
		pending_action = "to_day2"
		cutscenes.play_sequence([
			{"speaker": "SISTER CLARA", "text": "'Agnes? What's in your hand? Please, put it down. I'm your friend.'", "voice": "v_clara_kill", "expression": "scared"},
			{"speaker": "THE VOICE", "text": "The Voice drowns her out. Cut to black.", "video": "res://assets/video/cutscene_sacrifice.ogv", "sfx": "kill"},
			{"speaker": "CLARA'S LAST WORDS", "text": "'I'm sorry I couldn't save you.'", "fade": Color(0, 0, 0, 1)},
			{"speaker": "AGNES", "text": "'The Lord asks for a sacrifice. I'll make the offering.'", "fade": Color(0, 0, 0, 0.8)},
			{"speaker": "DINNER", "text": "A silver platter sits before you. Blood stains your hands. Lily smiles: 'You're eating so fast, Mama.'", "sfx": "lullaby"},
			{"speaker": "AGNES (whisper)", "text": "'Four remain.'", "fade": Color(0, 0, 0, 1)}
		])
	elif nun_id == "dorothea":
		HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.KILL, 0.6)
		nun_node.kill_nun()
		GameState.mark_nun_killed("dorothea")
		pending_action = "to_day3"
		cutscenes.play_sequence([
			{"speaker": "SISTER DOROTHEA", "text": "'Agnes, please. Remember who you are. You are not—'", "voice": "v_dorothea_kill", "expression": "scared"},
			{"speaker": "THE VOICE", "text": "The Voice cuts her off in the dark.", "video": "res://assets/video/cutscene_kill_dorothea.ogv", "sfx": "kill"},
			{"speaker": "DINNER", "text": "The family laughs at the table. Samuel: 'Why is Mama red?' Thomas: 'Hush. It's holy.'", "fade": Color(0, 0, 0, 0.8), "sfx": "lullaby"},
			{"speaker": "AGNES (whisper)", "text": "'Three remain.'", "fade": Color(0, 0, 0, 1)}
		])
	elif nun_id == "frances":
		HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.KILL, 0.7)
		nun_node.kill_nun()
		GameState.mark_nun_killed("frances")
		pending_action = "to_day4"
		cutscenes.play_sequence([
			{"speaker": "SISTER FRANCES", "text": "'I've buried them all, Agnes. Your husband. Your babies. I laid them down myself.'", "voice": "v_frances_kill"},
			{"speaker": "AGNES", "text": "'They're at the table.'"},
			{"speaker": "FRANCES", "text": "'No, child.'"},
			{"speaker": "THE THIRD KILL", "text": "Earth falls into the open grave. Muffled screams fade beneath the soil.", "video": "res://assets/video/cutscene_kill_frances.ogv", "sfx": "earth_fall"},
			{"speaker": "DINNER IN THE GRAVEYARD", "text": "The family sits headless in the fog, but Agnes sees them clearly and hums the lullaby.", "fade": Color(0, 0, 0, 0.7), "sfx": "lullaby"},
			{"speaker": "AGNES (whisper)", "text": "'Two remain.'", "fade": Color(0, 0, 0, 1)}
		])
	elif nun_id == "evangeline":
		_trigger_kill_evangeline()
	elif nun_id == "beatrice":
		HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.GRIEF, 0.7)
		nun_node.kill_nun()
		GameState.mark_nun_killed("beatrice")
		pending_action = "to_finale"
		cutscenes.play_sequence([
			{"speaker": "SISTER BEATRICE", "text": "'Eight years I've watched over you. Eight years I've set that table. I was the one who let you believe.'", "voice": "voice_beatrice"},
			{"speaker": "AGNES", "text": "'Why?'"},
			{"speaker": "SISTER BEATRICE", "text": "'Because the truth would have killed you. And because I loved you.'"},
			{"speaker": "THE FIFTH KILL", "text": "Agnes, weeping, strikes her at the altar. Only the church bell sounds.", "video": "res://assets/video/cutscene_kill_beatrice.ogv", "sfx": "bell"},
			{"speaker": "THE VOICE", "text": "Agnes drags Beatrice's body to the dining hall. 'Now we are all together.'", "fade": Color(0, 0, 0, 1)}
		])

func _trigger_kill_evangeline():
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.KILL, 0.7)
	if current_step != "day4_kill":
		return
	nuns["evangeline"].kill_nun()
	GameState.mark_nun_killed("evangeline")
	pending_action = "to_day5"
	cutscenes.play_sequence([
		{"speaker": "SISTER EVANGELINE", "text": "'I'm trying to help you. Look at the file, look at the date, look at yourself!'", "voice": "v_evangeline_kill", "expression": "angry"},
		{"speaker": "THE MIRROR", "text": "For one second, Agnes sees herself—not in a habit, but in a stained hospital gown.", "clue": "res://assets/textures/portraits/portrait_agnes_reveal.png", "agnes_reveal": true, "reality": 1.0},
		{"speaker": "THE VOICE", "text": "The Voice screams. The mirror shatters in jump-cut flashes!", "video": "res://assets/video/cutscene_kill_evangeline.ogv", "sfx": "mirror_shatter"},
		{"speaker": "DINNER", "text": "Lily asks: 'Mama, why do we only eat when somebody dies?' Agnes does not answer.", "fade": Color(0, 0, 0, 0.85)},
		{"speaker": "AGNES (whisper)", "text": "'One remains.'", "fade": Color(0, 0, 0, 1)}
	])

func on_nun_caught_player(nun_id):
	# Guided mode makes chases forgiving: triggers the dramatic confrontation instead of an unfair reset
	if nuns.has(nun_id):
		on_nun_interact(nun_id, nuns[nun_id])

func _on_final_choice(choice_id):
	var line = "I remember... the fire." if choice_id == "Remember" else "I will stay with you forever."
	pending_action = "show_end_screen"
	cutscenes.play_sequence([
		{"speaker": "AGNES", "text": line},
		{"speaker": "THE LAST SUPPER (CUTSCENE)", "text": "The five nuns sit arranged around the table, Beatrice at the head in a wedding veil. Their ribs are bare.", "video": "res://assets/video/cutscene_last_supper.ogv"},
		{"speaker": "AGNES", "text": "'Bless us, O Lord, and these Thy gifts... which we are about to receive.'", "sfx": "lullaby", "voice": "v_agnes_grace"},
		{"speaker": "POLICE SIRENS", "text": "Car doors slam. Flashlights sweep the windows. 'Police! We have a report of missing persons at the old convent!'", "sfx": "siren"},
		{"speaker": "AGNES (whispering to her family)", "text": "'Hush, my darlings. We have guests.'"},
		{"speaker": "FINAL SHOT", "text": "Agnes turns directly toward you, covered in blood, smiling and weeping: 'You were here the whole time. You never told me to stop.'", "clue": "res://assets/textures/portraits/portrait_agnes_reveal.png", "agnes_reveal": true, "voice": "v_agnes_ending"},
		{"speaker": "LILY (whisper)", "text": "'Mama... there's one more place at the table.'", "fade": Color(0, 0, 0, 1), "sfx": "creak"},
		{"speaker": "THE LAST VESPERS", "text": "POST-CREDITS: A hospital corridor. A new patient is wheeled into Room 6. Outside in the fog, three small shadows wave.", "fade": Color(0, 0, 0, 1)}
	])

func _on_cutscene_finished():
	if pending_action == "to_day1":
		pending_action = ""
		_start_day1()
	elif pending_action == "to_day2":
		pending_action = ""
		_start_day2()
	elif pending_action == "to_day3":
		pending_action = ""
		_start_day3()
	elif pending_action == "to_day4":
		pending_action = ""
		_start_day4()
	elif pending_action == "to_day5":
		pending_action = ""
		_start_day5()
	elif pending_action == "to_finale":
		pending_action = ""
		_start_finale()
	elif pending_action == "open_final_choice":
		pending_action = ""
		puzzles.open_puzzle("final_choice")
	elif pending_action == "show_end_screen":
		pending_action = ""
		hud.visible = false
		end_panel.visible = true
		GameState.in_cutscene = true
		player.set_mouse_captured(false)

func _on_RestartButton_pressed():
	end_panel.visible = false
	title_panel.visible = true

func _refresh_title_buttons():
	if continue_btn:
		continue_btn.disabled = not GameState.has_save(GameState.SAVE_AUTO)

func _on_save_toast(msg):
	if toast_lbl:
		toast_lbl.text = msg
		toast_lbl.visible = true
		yield(get_tree().create_timer(2.8), "timeout")
		if is_instance_valid(toast_lbl) and toast_lbl.text == msg:
			toast_lbl.visible = false

func _trigger_autosave():
	GameState.save_state_to_file(GameState.SAVE_AUTO, current_step, player, "Auto-Saved (" + GameState.get_chapter_name() + ")")

func _trigger_checkpoint():
	GameState.save_state_to_file(GameState.SAVE_CHECKPOINT, current_step, player, "Checkpoint Reached")

func _on_manual_save(path):
	GameState.save_state_to_file(path, current_step, player, "Game Saved!")

func _on_load_save(path):
	var data = GameState.load_state_from_file(path)
	if not data:
		return
	title_panel.visible = false
	pause_panel.visible = false
	diff_panel.visible = false
	end_panel.visible = false
	hud.visible = true
	AudioManager.play_ambient_drone()

	GameState.current_chapter = int(data.get("chapter", 0))
	GameState.phase = data.get("phase", "MORNING")
	current_step = data.get("current_step", "prologue_altar")
	GameState.killed_nuns = data.get("killed_nuns", []).duplicate()
	GameState.clues_found = data.get("clues_found", {}).duplicate()
	GameState.beatrice_keys = int(data.get("beatrice_keys", 0))
	GameState.set_reality(float(data.get("reality_mix", 0.0)))

	var pp = data.get("player_pos", [0, 0.2, 4])
	player.global_transform.origin = Vector3(pp[0], pp[1], pp[2])
	player.rotation.y = float(data.get("player_rot_y", 0.0))
	player.candle_wax = float(data.get("candle_wax", 100.0))
	player.candle_on = bool(data.get("candle_on", true))

	var tp = data.get("target_pos", [0, 1.5, -10])
	GameState.set_objective(data.get("objective_text", ""), Vector3(tp[0], tp[1], tp[2]))
	world.highlight_objective(current_step)

	# Restore nuns alive/dead states
	for k in nuns:
		var n = nuns[k]
		if GameState.killed_nuns.has(k):
			n.kill_nun()
			n.visible = true
		else:
			n.state = n.State.IDLE
			n.rotation_degrees.x = 0
			n.translation.y = 0
			n.visible = true
			n.active_target = (current_step == "day1_kill" and k == "clara") or (current_step == "day2_kill" and k == "dorothea") or (current_step == "day3_kill" and k == "frances") or (current_step == "day4_kill" and k == "evangeline") or (current_step == "day5_kill" and k == "beatrice")

	GameState.in_cutscene = false
	player.set_mouse_captured(true)
	_on_save_toast("Loaded: " + data.get("label", "Save"))

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and hud.visible and not cutscenes.is_playing and not puzzles.visible:
		if unified_settings.visible:
			unified_settings.close_settings()
		elif save_ui.visible:
			save_ui.close_ui()
		elif pause_panel.visible:
			_on_ResumeButton_pressed()
		else:
			_open_pause()

func _open_pause():
	pause_panel.visible = true
	$MenuLayer/PausePanel/VBox/PauseLoadCheckpoint.disabled = not GameState.has_save(GameState.SAVE_CHECKPOINT)
	GameState.in_cutscene = true
	player.set_mouse_captured(false)

func _on_PauseHUDButton_pressed():
	if hud.visible and not cutscenes.is_playing and not puzzles.visible:
		_open_pause()

func _on_ResumeButton_pressed():
	pause_panel.visible = false
	GameState.in_cutscene = false
	player.set_mouse_captured(true)

func _on_QuickSaveButton_pressed():
	_on_manual_save(GameState.SAVE_SLOTS[0])
	_on_ResumeButton_pressed()

func _on_PauseSaveLoad_pressed():
	pause_panel.visible = false
	save_ui.open_ui(true)

func _on_PauseLoadCheckpoint_pressed():
	_on_load_save(GameState.SAVE_CHECKPOINT)

func _on_PauseSettings_pressed():
	pause_panel.visible = false
	unified_settings.open_settings(0)

func _on_PauseTitle_pressed():
	pause_panel.visible = false
	hud.visible = false
	title_panel.visible = true
	_setup_title_camera()
	_refresh_title_buttons()
	GameState.in_cutscene = true
	player.set_mouse_captured(false)

func _on_ContinueButton_pressed():
	if world.title_nun:
		world.title_nun.visible = false
	player.camera.rotation_degrees = Vector3.ZERO
	_on_load_save(GameState.SAVE_AUTO)

func _on_LoadMenuButton_pressed():
	title_panel.visible = false
	save_ui.open_ui(false)

func _on_SaveUI_closed():
	if not hud.visible:
		title_panel.visible = true
		_refresh_title_buttons()
	else:
		pause_panel.visible = true

func _on_SettingsButton_pressed():
	title_panel.visible = false
	unified_settings.open_settings(0)

func _on_UnifiedSettings_closed():
	if not hud.visible:
		title_panel.visible = true
		GameState.in_cutscene = true
		player.set_mouse_captured(false)
	else:
		pause_panel.visible = true



func _on_player_died():
	GameState.set_hp(100.0)
	if GameState.has_save(GameState.SAVE_CHECKPOINT):
		_on_load_save(GameState.SAVE_CHECKPOINT)
		_on_save_toast("Overwhelmed! Returned to Latest Checkpoint.")
	else:
		player.global_transform.origin = Vector3(0, 0.2, 4)
		_on_save_toast("Escaped back to the Chapel!")

func _handle_room_clue(interact_id):
	if interact_id == "clue_pew_hymnal":
		cutscenes.play_sequence([{"speaker": "TORN HYMNAL", "text": "The pages are stained with soot. Someone crossed out 'Sanctuary' and wrote 'WARD 6'.", "sfx": "paper_rustle", "feeling": HapticsAndFeelings.Feeling.UNEASE}])
	elif interact_id == "clue_candle_stand":
		cutscenes.play_sequence([{"speaker": "VOTIVE CANDLES", "text": "Five tall candles burn in the dark—one for each sister watching over you."}])
	elif interact_id == "clue_table_plates":
		cutscenes.play_sequence([{"speaker": "CRACKED PLATES", "text": "Six places are set. Under three of the plates, names are etched in shaky ink: THOMAS, LILY, SAMUEL.", "feeling": HapticsAndFeelings.Feeling.UNEASE}])
	elif interact_id == "clue_cupboard_linens":
		cutscenes.play_sequence([{"speaker": "DINING CUPBOARD", "text": "Inside are neatly folded children's clothes—singed and blackened at the cuffs.", "sfx": "creak", "feeling": HapticsAndFeelings.Feeling.UNEASE}])
	elif interact_id == "clue_cloister_ledger":
		cutscenes.play_sequence([{"speaker": "NURSE SHIFT ROSTER (HINT)", "text": "Clara's handwriting: 'Music Box Key Melody: E -> G -> A. Agnes calms down when she hears it.'", "sfx": "paper_rustle"}])
	elif interact_id == "clue_nursery_crib":
		cutscenes.play_sequence([{"speaker": "NURSERY CRIB", "text": "A faded hospital bracelet is tied to the wooden rail: 'ELLIS, LILY — AGE 8'."}])
	elif interact_id == "clue_kitchen_bottles":
		cutscenes.play_sequence([{"speaker": "PHARMACY SHELF (HINT)", "text": "Bottles labeled 'Haloperidol', 'Sedative Drops', and 'Bitter Herb'. Apothecary Scale needs 17g (2g + 5g + 10g).", "sfx": "paper_rustle"}])
	elif interact_id == "clue_cold_pans":
		cutscenes.play_sequence([{"speaker": "FALLEN PANS", "text": "Dented copper pans lie scattered across the frost, as if thrown in panic."}])
	elif interact_id == "clue_grave_dates":
		cutscenes.play_sequence([{"speaker": "GRAVE LEDGER (HINT)", "text": "All three Ellis graves share death date OCTOBER 14 (10-14). Order crypt candles by birth year: Thomas -> Lily -> Samuel.", "sfx": "paper_rustle"}])
	elif interact_id == "clue_willow_ribbon":
		cutscenes.play_sequence([{"speaker": "DEAD WILLOW", "text": "A child's white hair ribbon hangs tangled in the dead branches, smelling of smoke."}])
	elif interact_id == "clue_infirmary_restraints":
		cutscenes.play_sequence([{"speaker": "BED RESTRAINTS (HINT)", "text": "Leather straps snapped from the inside. Clipboard: 'Safe Code = Grave Date (1014) + Cell (06) = 101406.'", "sfx": "paper_rustle"}])
	elif interact_id == "clue_medical_tray":
		cutscenes.play_sequence([{"speaker": "MEDICAL CART", "text": "Surgical scalpels and empty sedative vials marked 'Patient: Agnes Ellis'."}])
	elif interact_id == "clue_sacristy_robe":
		cutscenes.play_sequence([{"speaker": "SACRISTY CUPBOARD", "text": "A patient's hospital gown—not a nun's habit—stained with ash and dried blood.", "sfx": "creak", "feeling": HapticsAndFeelings.Feeling.PANIC}])
