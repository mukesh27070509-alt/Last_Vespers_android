extends CanvasLayer

signal settings_closed()

const ACTIONS = [
	["move_forward", "Move Forward"],
	["move_backward", "Move Backward"],
	["move_left", "Move Left"],
	["move_right", "Move Right"],
	["candle", "Toggle Candle (On / Off)"],
	["crouch", "Crouch (Stealth)"],
	["hint_cutscene", "Guided Hint"],
	["skip_cutscene", "Skip Cutscene"]
]

var panel : Panel
var tab_btns = []
var active_tab = 1 # 0=DISPLAY, 1=GRAPHICS, 2=PERFORMANCE, 3=AUDIO, 4=GAMEPLAY, 5=CONTROLS
var left_scroll : ScrollContainer
var left_content : VBoxContainer
var status_lbl : Label

# Right telemetry & impact widgets
var gpu_lbl : Label
var impact_title : Label
var impact_desc : Label
var gpu_badge : Label
var cpu_badge : Label
var vram_badge : Label
var vram_bar : ProgressBar
var preview_lbl : Label

var world_ref = null
var player_ref = null
var post_rect_ref = null
var waiting_action = ""

# Persistent settings values
var master_db = 0.0
var music_db = -9.0
var sfx_db = -3.0
var res_idx = 0
var fullscreen = false
var vsync_enabled = false
var brightness = 1.0
var target_fps_idx = 1 # 0=60, 1=144, 2=Unlimited
var current_preset = 1 # 0=PERFORMANCE, 1=MEDIUM, 2=HIGH/RTX
var rtx_enabled = false
var shadows_enabled = true
var msaa_mode = 1
var fog_quality = 1
var mouse_sens = 0.0024
var gp_sens = 2.6

func _ready():
	layer = 19
	_build_ui()
	visible = false
	_load_all()

func setup_refs(w, p, pr):
	world_ref = w
	player_ref = p
	post_rect_ref = pr
	apply_all()

func _make_style(bg_col, border_col, bw = 2):
	var s = StyleBoxFlat.new()
	s.bg_color = bg_col
	s.border_color = border_col
	s.border_width_left = bw
	s.border_width_top = bw
	s.border_width_right = bw
	s.border_width_bottom = bw
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_bottom_right = 4
	return s

func _build_ui():
	var bg = ColorRect.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = Color(0.04, 0.03, 0.03, 0.90)
	add_child(bg)

	panel = Panel.new()
	panel.anchor_left = 0.04
	panel.anchor_right = 0.96
	panel.anchor_top = 0.04
	panel.anchor_bottom = 0.96
	panel.add_stylebox_override("panel", _make_style(Color(0.11, 0.09, 0.07, 0.98), Color(0.55, 0.43, 0.25, 1.0), 3))
	add_child(panel)

	var root_vb = VBoxContainer.new()
	root_vb.anchor_right = 1.0
	root_vb.anchor_bottom = 1.0
	root_vb.margin_left = 18
	root_vb.margin_top = 12
	root_vb.margin_right = -18
	root_vb.margin_bottom = -12
	root_vb.set("custom_constants/separation", 10)
	panel.add_child(root_vb)

	# Top Title Banner
	var title = Label.new()
	title.text = "SETTINGS"
	title.align = Label.ALIGN_CENTER
	title.add_color_override("font_color", Color(0.95, 0.84, 0.60))
	root_vb.add_child(title)

	# Top 6 Tab Buttons (DISPLAY | GRAPHICS | PERFORMANCE | AUDIO | GAMEPLAY | CONTROLS)
	var tab_hb = HBoxContainer.new()
	tab_hb.alignment = BoxContainer.ALIGN_CENTER
	tab_hb.set("custom_constants/separation", 8)
	root_vb.add_child(tab_hb)
	var tab_names = ["DISPLAY", "GRAPHICS", "PERFORMANCE", "AUDIO", "GAMEPLAY", "CONTROLS"]
	for i in range(tab_names.size()):
		var tb = Button.new()
		tb.text = tab_names[i]
		tb.rect_min_size = Vector2(125, 34)
		tb.connect("pressed", self, "_on_tab_selected", [i])
		tab_hb.add_child(tb)
		tab_btns.append(tb)

	# Main Split: Left Parchment Settings + Right Telemetry & Preview
	var split = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.set("custom_constants/separation", 14)
	root_vb.add_child(split)

	var left_panel = Panel.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.15
	left_panel.add_stylebox_override("panel", _make_style(Color(0.89, 0.84, 0.72, 1.0), Color(0.45, 0.34, 0.20, 1.0), 3))
	split.add_child(left_panel)

	left_scroll = ScrollContainer.new()
	left_scroll.anchor_right = 1.0
	left_scroll.anchor_bottom = 1.0
	left_scroll.margin_left = 14
	left_scroll.margin_top = 12
	left_scroll.margin_right = -14
	left_scroll.margin_bottom = -12
	left_panel.add_child(left_scroll)

	left_content = VBoxContainer.new()
	left_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_content.set("custom_constants/separation", 10)
	left_scroll.add_child(left_content)

	# Right Telemetry & Impact Panel
	var right_panel = Panel.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.95
	right_panel.add_stylebox_override("panel", _make_style(Color(0.16, 0.13, 0.10, 1.0), Color(0.50, 0.39, 0.24, 1.0), 3))
	split.add_child(right_panel)

	var r_vb = VBoxContainer.new()
	r_vb.anchor_right = 1.0
	r_vb.anchor_bottom = 1.0
	r_vb.margin_left = 16
	r_vb.margin_top = 14
	r_vb.margin_right = -16
	r_vb.margin_bottom = -14
	r_vb.set("custom_constants/separation", 12)
	right_panel.add_child(r_vb)

	var tel_hdr = Label.new()
	tel_hdr.text = "HARDWARE TELEMETRY & MEMORY BUDGET"
	tel_hdr.align = Label.ALIGN_CENTER
	tel_hdr.add_color_override("font_color", Color(0.95, 0.84, 0.60))
	r_vb.add_child(tel_hdr)

	vram_bar = ProgressBar.new()
	vram_bar.min_value = 0
	vram_bar.max_value = 100
	vram_bar.value = 42
	vram_bar.rect_min_size = Vector2(0, 26)
	r_vb.add_child(vram_bar)

	var imp_box = Panel.new()
	imp_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	imp_box.add_stylebox_override("panel", _make_style(Color(0.89, 0.84, 0.72, 1.0), Color(0.45, 0.34, 0.20, 1.0), 2))
	r_vb.add_child(imp_box)

	var imp_vb = VBoxContainer.new()
	imp_vb.anchor_right = 1.0
	imp_vb.anchor_bottom = 1.0
	imp_vb.margin_left = 12
	imp_vb.margin_top = 10
	imp_vb.margin_right = -12
	imp_vb.margin_bottom = -10
	imp_vb.set("custom_constants/separation", 8)
	imp_box.add_child(imp_vb)

	impact_title = Label.new()
	impact_title.text = "SETTING IMPACT — HIGH / RTX PRESET"
	impact_title.align = Label.ALIGN_CENTER
	impact_title.add_color_override("font_color", Color(0.18, 0.12, 0.08))
	imp_vb.add_child(impact_title)

	var b_hb = HBoxContainer.new()
	b_hb.alignment = BoxContainer.ALIGN_CENTER
	b_hb.set("custom_constants/separation", 16)
	imp_vb.add_child(b_hb)
	gpu_badge = _make_badge("GPU: MEDIUM")
	cpu_badge = _make_badge("CPU: LOW")
	vram_badge = _make_badge("VRAM: MEDIUM")
	b_hb.add_child(gpu_badge)
	b_hb.add_child(cpu_badge)
	b_hb.add_child(vram_badge)

	impact_desc = Label.new()
	impact_desc.text = "Balances crisp shadows, HDR glow, and atmospheric fog across St. Veronica's Convent."
	impact_desc.autowrap = true
	impact_desc.add_color_override("font_color", Color(0.22, 0.17, 0.12))
	imp_vb.add_child(impact_desc)

	var prev_box = Panel.new()
	prev_box.rect_min_size = Vector2(0, 125)
	prev_box.add_stylebox_override("panel", _make_style(Color(0.08, 0.07, 0.07, 1.0), Color(0.55, 0.43, 0.25, 1.0), 2))
	r_vb.add_child(prev_box)
	preview_lbl = Label.new()
	preview_lbl.anchor_right = 1.0
	preview_lbl.anchor_bottom = 1.0
	preview_lbl.align = Label.ALIGN_CENTER
	preview_lbl.valign = Label.VALIGN_CENTER
	preview_lbl.autowrap = true
	preview_lbl.add_color_override("font_color", Color(0.92, 0.84, 0.65))
	prev_box.add_child(preview_lbl)

	# Bottom Footer: Hardware string + BACK | RESET | APPLY CHANGES
	var foot = HBoxContainer.new()
	foot.set("custom_constants/separation", 10)
	root_vb.add_child(foot)

	gpu_lbl = Label.new()
	gpu_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gpu_lbl.add_color_override("font_color", Color(0.75, 0.70, 0.60))
	gpu_lbl.text = "GPU: " + VisualServer.get_video_adapter_name() + " | OS: " + OS.get_name()
	foot.add_child(gpu_lbl)

	status_lbl = Label.new()
	status_lbl.add_color_override("font_color", Color(1.0, 0.85, 0.45))
	foot.add_child(status_lbl)

	var b_back = Button.new()
	b_back.text = "[ESC] BACK"
	b_back.rect_min_size = Vector2(115, 34)
	b_back.connect("pressed", self, "close_settings")
	foot.add_child(b_back)

	var b_rst = Button.new()
	b_rst.text = "[R] RESET"
	b_rst.rect_min_size = Vector2(110, 34)
	b_rst.connect("pressed", self, "_on_reset_defaults")
	foot.add_child(b_rst)

	var b_app = Button.new()
	b_app.text = "APPLY CHANGES"
	b_app.rect_min_size = Vector2(140, 34)
	b_app.connect("pressed", self, "close_settings")
	foot.add_child(b_app)

func _make_badge(txt):
	var l = Label.new()
	l.text = txt
	l.add_color_override("font_color", Color(0.48, 0.14, 0.10))
	return l

func _on_tab_selected(idx):
	active_tab = idx
	_rebuild_left_tab()

func _rebuild_left_tab():
	for i in range(tab_btns.size()):
		if i == active_tab:
			tab_btns[i].add_stylebox_override("normal", _make_style(Color(0.89, 0.84, 0.72, 1.0), Color(0.85, 0.68, 0.30, 1.0), 2))
			tab_btns[i].add_color_override("font_color", Color(0.14, 0.10, 0.06))
		else:
			tab_btns[i].add_stylebox_override("normal", _make_style(Color(0.22, 0.18, 0.14, 1.0), Color(0.50, 0.39, 0.24, 1.0), 1))
			tab_btns[i].add_color_override("font_color", Color(0.90, 0.84, 0.72))

	for c in left_content.get_children():
		c.queue_free()

	if active_tab == 0: # DISPLAY
		_add_section("DISPLAY & RESOLUTION")
		_add_option_row("Resolution", ["1280 x 720 (HD)", "1600 x 900", "1920 x 1080 (FHD)", "2560 x 1440 (QHD)"], res_idx, "_on_res_selected")
		_add_toggle_row("Fullscreen", fullscreen, "_on_full_toggled")
		_add_toggle_row("V-Sync", vsync_enabled, "_on_vsync_toggled")
		_add_option_row("Target Frame Rate", ["60 FPS", "144 FPS", "Unlimited"], target_fps_idx, "_on_fps_selected")
		_add_slider("Brightness / Exposure", 0.6, 1.5, 0.05, brightness, "_on_bright_changed")

	elif active_tab == 1 or active_tab == 2: # GRAPHICS / PERFORMANCE
		_add_section("PRESETS")
		var phb = HBoxContainer.new()
		phb.alignment = BoxContainer.ALIGN_CENTER
		phb.set("custom_constants/separation", 10)
		left_content.add_child(phb)
		for pi in range(3):
			var pb = Button.new()
			pb.text = ["PERFORMANCE", "MEDIUM", "HIGH / RTX PRESET"][pi]
			pb.rect_min_size = Vector2(145, 34)
			pb.connect("pressed", self, "_on_preset_selected", [pi])
			phb.add_child(pb)

		_add_section("LIGHTING & ILLUMINATION")
		_add_toggle_row("High-End Lighting / HDR Glow (RTX)", rtx_enabled, "_on_rtx_toggled")
		_add_toggle_row("Dynamic Candle & Room Shadows", shadows_enabled, "_on_shadows_toggled")
		_add_section("ENVIRONMENT & GRAPHICS QUALITY")
		_add_option_row("Anti-Aliasing (MSAA)", ["Off", "2x MSAA", "4x MSAA"], msaa_mode, "_on_msaa_selected")
		_add_option_row("Volumetric Fog Density", ["Low", "Medium", "High"], fog_quality, "_on_fog_selected")

	elif active_tab == 3: # AUDIO
		_add_section("AUDIO CHANNELS")
		_add_slider("Master Volume (dB)", -40.0, 6.0, 1.0, master_db, "_on_master_changed")
		_add_slider("Haunting Music Volume (dB)", -40.0, 6.0, 1.0, music_db, "_on_music_changed")
		_add_slider("SFX & Voices Volume (dB)", -40.0, 6.0, 1.0, sfx_db, "_on_sfx_changed")

	elif active_tab == 4: # GAMEPLAY
		_add_section("GAMEPLAY & ACCESSIBILITY")
		_add_toggle_row("Guided Cutscene Assist (Gold Sparks & Hints)", GameState.guided_mode, "_on_guided_toggled")
		_add_toggle_row("On-Screen Touch Controls", GameState.touch_controls_enabled, "_on_touch_toggled")
		_add_option_row("Difficulty", ["Story / Easy", "Normal", "Nightmare"], GameState.difficulty, "_on_diff_selected")

	elif active_tab == 5: # CONTROLS
		_add_section("SENSITIVITY")
		_add_slider("Mouse Look Sensitivity", 0.0008, 0.006, 0.0002, mouse_sens, "_on_mouse_changed")
		_add_slider("Gamepad Look Sensitivity", 1.0, 5.0, 0.2, gp_sens, "_on_gp_changed")
		_add_section("KEYBINDINGS (Interact: Left Click | Next Line: E)")
		for pair in ACTIONS:
			var act = pair[0]
			var hb = HBoxContainer.new()
			left_content.add_child(hb)
			var l = Label.new()
			l.text = pair[1]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_color_override("font_color", Color(0.16, 0.12, 0.08))
			hb.add_child(l)
			var b = Button.new()
			b.rect_min_size = Vector2(140, 28)
			b.text = _get_key_name(act)
			b.connect("pressed", self, "_on_rebind_pressed", [act])
			hb.add_child(b)

	_update_telemetry()

func _add_section(txt):
	var l = Label.new()
	l.text = "~  " + txt + "  ~"
	l.align = Label.ALIGN_CENTER
	l.add_color_override("font_color", Color(0.35, 0.22, 0.10))
	left_content.add_child(l)

func _add_option_row(txt, items, sel_idx, cb):
	var hb = HBoxContainer.new()
	left_content.add_child(hb)
	var l = Label.new()
	l.text = txt
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_color_override("font_color", Color(0.16, 0.12, 0.08))
	hb.add_child(l)
	var ob = OptionButton.new()
	ob.rect_min_size = Vector2(190, 28)
	for i in range(items.size()):
		ob.add_item(items[i], i)
	ob.selected = sel_idx
	ob.connect("item_selected", self, cb)
	hb.add_child(ob)

func _add_toggle_row(txt, val, cb):
	var hb = HBoxContainer.new()
	left_content.add_child(hb)
	var l = Label.new()
	l.text = txt
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_color_override("font_color", Color(0.16, 0.12, 0.08))
	hb.add_child(l)
	var cb_btn = CheckBox.new()
	cb_btn.text = "ON" if val else "OFF"
	cb_btn.pressed = val
	cb_btn.add_color_override("font_color", Color(0.16, 0.12, 0.08))
	cb_btn.connect("toggled", self, cb)
	hb.add_child(cb_btn)

func _add_slider(txt, mn, mx, st, val, cb):
	var hb = HBoxContainer.new()
	left_content.add_child(hb)
	var l = Label.new()
	l.text = txt
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_color_override("font_color", Color(0.16, 0.12, 0.08))
	hb.add_child(l)
	var sl = HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = st
	sl.value = val
	sl.rect_min_size = Vector2(190, 22)
	sl.connect("value_changed", self, cb)
	hb.add_child(sl)

func _get_key_name(act):
	for ev in InputMap.get_action_list(act):
		if ev is InputEventKey:
			return OS.get_scancode_string(ev.scancode)
	return "Unbound"

func _update_telemetry():
	var pname = ["PERFORMANCE", "MEDIUM", "HIGH / RTX PRESET"][current_preset]
	impact_title.text = "SETTING IMPACT — " + pname
	if current_preset == 0:
		gpu_badge.text = "GPU: LOW"
		cpu_badge.text = "CPU: LOW"
		vram_badge.text = "VRAM: LOW"
		vram_bar.value = 28
		preview_lbl.text = "ACTIVE PREVIEW: PERFORMANCE\nFastest framerate for Android & Low-End PCs"
	elif current_preset == 1:
		gpu_badge.text = "GPU: MEDIUM"
		cpu_badge.text = "CPU: MEDIUM"
		vram_badge.text = "VRAM: MEDIUM"
		vram_bar.value = 52
		preview_lbl.text = "ACTIVE PREVIEW: MEDIUM\nBalanced dynamic candle shadows & 2x MSAA"
	else:
		gpu_badge.text = "GPU: HIGH"
		cpu_badge.text = "CPU: MEDIUM"
		vram_badge.text = "VRAM: HIGH"
		vram_bar.value = 78
		preview_lbl.text = "ACTIVE PREVIEW: HIGH / RTX PRESET\nHDR Glow, Full Shadows, 4x MSAA & Volumetric Fog"

func open_settings(tab_idx = 1):
	waiting_action = ""
	status_lbl.text = ""
	active_tab = tab_idx
	_rebuild_left_tab()
	visible = true
	GameState.in_cutscene = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func close_settings():
	waiting_action = ""
	apply_all()
	_save_all()
	visible = false
	emit_signal("settings_closed")

func _on_res_selected(i):
	res_idx = i
	apply_all()

func _on_full_toggled(p):
	fullscreen = p
	apply_all()
	_rebuild_left_tab()

func _on_vsync_toggled(p):
	vsync_enabled = p
	apply_all()
	_rebuild_left_tab()

func _on_fps_selected(i):
	target_fps_idx = i
	apply_all()

func _on_bright_changed(v):
	brightness = v
	apply_all()

func _on_preset_selected(i):
	current_preset = i
	if i == 0:
		rtx_enabled = false
		shadows_enabled = false
		msaa_mode = 0
		fog_quality = 0
	elif i == 1:
		rtx_enabled = false
		shadows_enabled = true
		msaa_mode = 1
		fog_quality = 1
	else:
		rtx_enabled = true
		shadows_enabled = true
		msaa_mode = 2
		fog_quality = 2
	apply_all()
	_rebuild_left_tab()

func _on_rtx_toggled(p):
	rtx_enabled = p
	if p:
		shadows_enabled = true
	apply_all()
	_rebuild_left_tab()

func _on_shadows_toggled(p):
	shadows_enabled = p
	apply_all()
	_rebuild_left_tab()

func _on_msaa_selected(i):
	msaa_mode = i
	apply_all()

func _on_fog_selected(i):
	fog_quality = i
	apply_all()

func _on_master_changed(v):
	master_db = v
	apply_all()

func _on_music_changed(v):
	music_db = v
	apply_all()

func _on_sfx_changed(v):
	sfx_db = v
	apply_all()

func _on_guided_toggled(p):
	GameState.guided_mode = p
	_rebuild_left_tab()

func _on_touch_toggled(p):
	GameState.touch_controls_enabled = p
	_rebuild_left_tab()

func _on_diff_selected(i):
	GameState.difficulty = i

func _on_mouse_changed(v):
	mouse_sens = v
	apply_all()

func _on_gp_changed(v):
	gp_sens = v
	apply_all()

func _on_rebind_pressed(act):
	waiting_action = act
	status_lbl.text = "Press any key for " + act + "..."

func _on_reset_defaults():
	_on_preset_selected(1)
	status_lbl.text = "Reset to Medium Defaults."

func _input(event):
	if not visible:
		return
	if waiting_action != "" and event is InputEventKey and event.pressed and not event.echo:
		for ev in InputMap.get_action_list(waiting_action):
			if ev is InputEventKey:
				InputMap.action_erase_event(waiting_action, ev)
		var kev = InputEventKey.new()
		kev.scancode = event.scancode
		InputMap.action_add_event(waiting_action, kev)
		waiting_action = ""
		status_lbl.text = "Key updated!"
		_rebuild_left_tab()
		get_tree().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_R:
			_on_reset_defaults()
		elif event.scancode == KEY_ENTER:
			close_settings()

func apply_all():
	AudioServer.set_bus_volume_db(0, master_db)
	if AudioManager.has_method("set_synth_volume_db"):
		AudioManager.set_synth_volume_db(master_db)
	if AudioManager.music_player:
		AudioManager.music_player.volume_db = music_db
	if AudioManager.sfx_player:
		AudioManager.sfx_player.volume_db = sfx_db
	if AudioManager.voice_player:
		AudioManager.voice_player.volume_db = sfx_db + 3.0

	OS.window_fullscreen = fullscreen
	OS.vsync_enabled = vsync_enabled
	Engine.target_fps = [60, 144, 0][target_fps_idx]
	if not fullscreen and OS.get_name() != "Android":
		var sizes = [Vector2(1280, 720), Vector2(1600, 900), Vector2(1920, 1080), Vector2(2560, 1440)]
		if res_idx >= 0 and res_idx < sizes.size():
			OS.window_size = sizes[res_idx]

	var vp = get_viewport()
	if vp:
		vp.msaa = Viewport.MSAA_DISABLED if msaa_mode == 0 else (Viewport.MSAA_2X if msaa_mode == 1 else Viewport.MSAA_4X)
		var env = vp.world.environment if vp.world else null
		if env:
			env.tonemap_exposure = brightness
			env.glow_enabled = rtx_enabled
			env.fog_depth_end = [24.0, 36.0, 48.0][fog_quality]

	if post_rect_ref:
		post_rect_ref.visible = (current_preset > 0)
	if world_ref and world_ref.has_method("set_graphics_options"):
		world_ref.set_graphics_options(4096.0, shadows_enabled, current_preset)
	if player_ref:
		player_ref.mouse_sens = mouse_sens
		player_ref.gamepad_look_sens = gp_sens
		if player_ref.candle_light:
			player_ref.candle_light.shadow_enabled = shadows_enabled

func _save_all():
	var cfg = ConfigFile.new()
	cfg.set_value("audio", "master_db", master_db)
	cfg.set_value("audio", "music_db", music_db)
	cfg.set_value("audio", "sfx_db", sfx_db)
	cfg.set_value("video", "res_idx", res_idx)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync_enabled)
	cfg.set_value("video", "brightness", brightness)
	cfg.set_value("video", "fps_idx", target_fps_idx)
	cfg.set_value("graphics", "preset", current_preset)
	cfg.set_value("graphics", "rtx", rtx_enabled)
	cfg.set_value("graphics", "shadows", shadows_enabled)
	cfg.set_value("graphics", "msaa", msaa_mode)
	cfg.set_value("graphics", "fog", fog_quality)
	cfg.set_value("controls", "mouse_sens", mouse_sens)
	cfg.set_value("controls", "gp_sens", gp_sens)
	for pair in ACTIONS:
		for ev in InputMap.get_action_list(pair[0]):
			if ev is InputEventKey:
				cfg.set_value("keys", pair[0], ev.scancode)
				break
	cfg.save("user://settings.cfg")

func _load_all():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		master_db = cfg.get_value("audio", "master_db", 0.0)
		music_db = cfg.get_value("audio", "music_db", -9.0)
		sfx_db = cfg.get_value("audio", "sfx_db", -3.0)
		res_idx = cfg.get_value("video", "res_idx", 0)
		fullscreen = cfg.get_value("video", "fullscreen", false)
		vsync_enabled = cfg.get_value("video", "vsync", false)
		brightness = cfg.get_value("video", "brightness", 1.0)
		target_fps_idx = cfg.get_value("video", "fps_idx", 1)
		current_preset = cfg.get_value("graphics", "preset", 1)
		rtx_enabled = cfg.get_value("graphics", "rtx", false)
		shadows_enabled = cfg.get_value("graphics", "shadows", true)
		msaa_mode = cfg.get_value("graphics", "msaa", 1)
		fog_quality = cfg.get_value("graphics", "fog", 1)
		mouse_sens = cfg.get_value("controls", "mouse_sens", 0.0024)
		gp_sens = cfg.get_value("controls", "gp_sens", 2.6)
		for pair in ACTIONS:
			if cfg.has_section_key("keys", pair[0]):
				var sc = int(cfg.get_value("keys", pair[0]))
				for ev in InputMap.get_action_list(pair[0]):
					if ev is InputEventKey:
						InputMap.action_erase_event(pair[0], ev)
				var kev = InputEventKey.new()
				kev.scancode = sc
				InputMap.action_add_event(pair[0], kev)
