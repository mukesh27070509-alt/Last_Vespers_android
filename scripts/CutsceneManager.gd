extends CanvasLayer

signal cutscene_finished()

var top_bar : ColorRect
var bot_bar : ColorRect
var fade_rect : ColorRect
var video_player : VideoPlayer
var dialog_panel : Panel
var speaker_lbl : Label
var text_lbl : Label
var continue_lbl : Label
var clue_rect : TextureRect
var left_portrait : TextureRect
var right_portrait : TextureRect
var skip_btn : Button
var cam_tween : Tween

var queue = []
var is_playing = false
var player_cam : Camera = null
var orig_cam_transform : Transform

func _ready():
	layer = 10
	_build_ui()
	hide_all()

func _build_ui():
	fade_rect = ColorRect.new()
	fade_rect.anchor_right = 1.0
	fade_rect.anchor_bottom = 1.0
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)

	video_player = VideoPlayer.new()
	video_player.anchor_right = 1.0
	video_player.anchor_bottom = 1.0
	video_player.expand = true
	video_player.visible = false
	add_child(video_player)

	cam_tween = Tween.new()
	add_child(cam_tween)

	top_bar = ColorRect.new()
	top_bar.anchor_right = 1.0
	top_bar.rect_min_size = Vector2(0, 60)
	top_bar.color = Color(0, 0, 0, 1)
	add_child(top_bar)

	bot_bar = ColorRect.new()
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.margin_top = -150
	bot_bar.color = Color(0, 0, 0, 1)
	add_child(bot_bar)

	clue_rect = TextureRect.new()
	clue_rect.anchor_left = 0.5
	clue_rect.anchor_top = 0.42
	clue_rect.anchor_right = 0.5
	clue_rect.anchor_bottom = 0.42
	clue_rect.margin_left = -120
	clue_rect.margin_top = -120
	clue_rect.margin_right = 120
	clue_rect.margin_bottom = 120
	clue_rect.expand = true
	clue_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	clue_rect.visible = false
	add_child(clue_rect)

	left_portrait = TextureRect.new()
	left_portrait.anchor_left = 0.08
	left_portrait.anchor_top = 1.0
	left_portrait.anchor_right = 0.08
	left_portrait.anchor_bottom = 1.0
	left_portrait.margin_left = 0
	left_portrait.margin_top = -360
	left_portrait.margin_right = 200
	left_portrait.margin_bottom = -155
	left_portrait.expand = true
	left_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_portrait.visible = false
	add_child(left_portrait)

	right_portrait = TextureRect.new()
	right_portrait.anchor_left = 0.92
	right_portrait.anchor_top = 1.0
	right_portrait.anchor_right = 0.92
	right_portrait.anchor_bottom = 1.0
	right_portrait.margin_left = -200
	right_portrait.margin_top = -360
	right_portrait.margin_right = 0
	right_portrait.margin_bottom = -155
	right_portrait.expand = true
	right_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_portrait.visible = false
	add_child(right_portrait)

	dialog_panel = Panel.new()
	dialog_panel.anchor_left = 0.1
	dialog_panel.anchor_right = 0.9
	dialog_panel.anchor_top = 1.0
	dialog_panel.anchor_bottom = 1.0
	dialog_panel.margin_top = -140
	dialog_panel.margin_bottom = -15
	add_child(dialog_panel)

	speaker_lbl = Label.new()
	speaker_lbl.margin_left = 18
	speaker_lbl.margin_top = 10
	speaker_lbl.margin_right = 500
	speaker_lbl.margin_bottom = 35
	dialog_panel.add_child(speaker_lbl)

	text_lbl = Label.new()
	text_lbl.margin_left = 18
	text_lbl.margin_top = 38
	text_lbl.margin_right = 780
	text_lbl.margin_bottom = 105
	text_lbl.autowrap = true
	dialog_panel.add_child(text_lbl)

	continue_lbl = Label.new()
	continue_lbl.text = "[E: Next | SPACE: Skip Cutscene]"
	continue_lbl.anchor_left = 1.0
	continue_lbl.anchor_top = 1.0
	continue_lbl.anchor_right = 1.0
	continue_lbl.anchor_bottom = 1.0
	continue_lbl.margin_left = -220
	continue_lbl.margin_top = -28
	continue_lbl.margin_right = -14
	continue_lbl.margin_bottom = -6
	dialog_panel.add_child(continue_lbl)

	skip_btn = Button.new()
	skip_btn.text = "Skip Cutscene >>"
	skip_btn.anchor_left = 1.0
	skip_btn.anchor_right = 1.0
	skip_btn.margin_left = -150
	skip_btn.margin_top = 14
	skip_btn.margin_right = -16
	skip_btn.margin_bottom = 44
	skip_btn.connect("pressed", self, "_on_skip")
	add_child(skip_btn)

func hide_all():
	top_bar.visible = false
	bot_bar.visible = false
	dialog_panel.visible = false
	clue_rect.visible = false
	left_portrait.visible = false
	right_portrait.visible = false
	skip_btn.visible = false
	video_player.stop()
	video_player.visible = false
	fade_rect.color = Color(0, 0, 0, 0)

func play_sequence(steps, cam = null):
	queue = steps.duplicate()
	is_playing = true
	GameState.in_cutscene = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	player_cam = cam
	if player_cam:
		orig_cam_transform = player_cam.global_transform
	top_bar.visible = true
	bot_bar.visible = true
	dialog_panel.visible = true
	skip_btn.visible = true
	_next_step()

func _next_step():
	AudioManager.stop_voice()
	video_player.stop()
	video_player.visible = false
	cam_tween.stop_all()

	if queue.size() == 0:
		_finish()
		return

	var step = queue.pop_front()
	var spk = step.get("speaker", "")
	speaker_lbl.text = spk
	if "VOICE" in spk:
		speaker_lbl.add_color_override("font_color", Color(0.95, 0.25, 0.25))
	elif spk in ["THOMAS", "LILY", "SAMUEL"]:
		speaker_lbl.add_color_override("font_color", Color(0.65, 0.90, 1.0))
	elif "SISTER" in spk or spk in ["CLARA", "DOROTHEA", "FRANCES", "EVANGELINE", "BEATRICE"]:
		speaker_lbl.add_color_override("font_color", Color(0.95, 0.85, 0.55))
	else:
		speaker_lbl.add_color_override("font_color", Color(0.92, 0.92, 0.92))

	text_lbl.text = step.get("text", "")

	# Show Agnes & NPC conversation portraits
	var npc_port = ""
	var expr = step.get("expression", "calm")
	if "CLARA" in spk:
		npc_port = "res://assets/textures/portraits/portrait_clara_" + expr + ".png"
	elif "DOROTHEA" in spk:
		npc_port = "res://assets/textures/portraits/portrait_dorothea_" + expr + ".png"
	elif "FRANCES" in spk:
		npc_port = "res://assets/textures/portraits/portrait_frances_" + expr + ".png"
	elif "EVANGELINE" in spk:
		npc_port = "res://assets/textures/portraits/portrait_evangeline_" + expr + ".png"
	elif "BEATRICE" in spk:
		npc_port = "res://assets/textures/portraits/portrait_beatrice_" + expr + ".png"
	elif "THOMAS" in spk: npc_port = "res://assets/textures/portraits/portrait_thomas.png"
	elif "LILY" in spk: npc_port = "res://assets/textures/portraits/portrait_lily.png"
	elif "SAMUEL" in spk: npc_port = "res://assets/textures/portraits/portrait_samuel.png"

	var agnes_p = "res://assets/textures/portraits/portrait_agnes_reveal.png" if step.get("agnes_reveal", false) else "res://assets/textures/portraits/portrait_agnes.png"
	if not video_player.visible and ResourceLoader.exists(agnes_p) and (npc_port != "" or "AGNES" in spk):
		left_portrait.texture = load(agnes_p)
		left_portrait.visible = true
		left_portrait.modulate = Color(1, 1, 1, 1) if "AGNES" in spk else Color(0.55, 0.55, 0.6, 0.9)
		if npc_port != "" and ResourceLoader.exists(npc_port):
			right_portrait.texture = load(npc_port)
			right_portrait.visible = true
			right_portrait.modulate = Color(1, 1, 1, 1)
		else:
			right_portrait.visible = false
	else:
		left_portrait.visible = false
		right_portrait.visible = false


	if step.has("fade"):
		fade_rect.color = step["fade"]
	else:
		fade_rect.color = Color(0, 0, 0, 0)

	# AI Video Cutscene (.ogv)
	if step.has("video") and ResourceLoader.exists(step["video"]):
		video_player.stream = load(step["video"])
		video_player.visible = true
		video_player.play()

	if step.has("voice"):
		AudioManager.play_voice(step["voice"])
	if step.has("sfx"):
		var s = step["sfx"]
		if s == "bell":
			AudioManager.play_bell()
		elif s == "lullaby":
			AudioManager.play_lullaby()
		elif s == "kill":
			AudioManager.play_kill_sting()
		elif s == "siren":
			AudioManager.play_siren()
		else:
			AudioManager.play_sfx(s)

	if step.has("clue") and ResourceLoader.exists(step["clue"]):
		clue_rect.texture = load(step["clue"])
		clue_rect.visible = true
	else:
		clue_rect.visible = false
	left_portrait.visible = false
	right_portrait.visible = false

	if step.has("reality"):
		GameState.set_reality(step["reality"])
	if step.has("feeling"):
		HapticsAndFeelings.set_feeling(step["feeling"])

	# God of War style sweeping 3D camera dolly
	if player_cam and step.has("cam_pos"):
		var start_pos = step["cam_pos"]
		var target_pos = start_pos + Vector3(0.6, -0.15, -0.6)
		player_cam.global_transform.origin = start_pos
		if step.has("cam_look"):
			player_cam.look_at(step["cam_look"], Vector3.UP)
		cam_tween.interpolate_property(player_cam, "global_transform:origin", start_pos, target_pos, 3.2, Tween.TRANS_SINE, Tween.EASE_OUT)
		cam_tween.start()

func _unhandled_input(event):
	if not is_playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_SPACE:
			_on_skip()
			get_tree().set_input_as_handled()
		elif event.scancode == KEY_E:
			_next_step()
			get_tree().set_input_as_handled()
	elif event.is_action_pressed("skip_cutscene"):
		_on_skip()
		get_tree().set_input_as_handled()

func _on_skip():
	for s in queue:
		if s.has("reality"):
			GameState.set_reality(s["reality"])
	queue.clear()
	_finish()

func _finish():
	AudioManager.stop_voice()
	cam_tween.stop_all()
	is_playing = false
	GameState.in_cutscene = false
	if player_cam:
		player_cam.global_transform = orig_cam_transform
	hide_all()
	if not GameState.touch_controls_enabled:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	emit_signal("cutscene_finished")
