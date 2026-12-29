extends CanvasLayer

signal settings_closed()

var panel : Panel
var preset_btn : OptionButton
var shadows_chk : CheckBox
var msaa_btn : OptionButton
var vsync_chk : CheckBox

var current_preset = 1 # 0 = Low PC/Mobile, 1 = Medium PC, 2 = High/Ultra PC
var shadows_enabled = true
var msaa_mode = 1 # 0 = Off, 1 = 2x, 2 = 4x
var vsync_enabled = true

var world_ref = null
var player_ref = null
var post_rect_ref = null

func _ready():
	layer = 18
	_build_ui()
	visible = false
	_load_config()

func setup_refs(w, p, pr):
	world_ref = w
	player_ref = p
	post_rect_ref = pr
	apply_settings()

func _build_ui():
	var bg = ColorRect.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = Color(0.02, 0.02, 0.04, 0.84)
	add_child(bg)

	panel = Panel.new()
	panel.anchor_left = 0.24
	panel.anchor_right = 0.76
	panel.anchor_top = 0.18
	panel.anchor_bottom = 0.82
	add_child(panel)

	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 24
	vb.margin_top = 20
	vb.margin_right = -24
	vb.margin_bottom = -20
	vb.set("custom_constants/separation", 14)
	panel.add_child(vb)

	var title = Label.new()
	title.text = "PC GRAPHICS SETTINGS"
	title.align = Label.ALIGN_CENTER
	title.add_color_override("font_color", Color(0.95, 0.82, 0.65))
	vb.add_child(title)

	var hb_p = HBoxContainer.new()
	vb.add_child(hb_p)
	var lp = Label.new()
	lp.text = "Quality Preset: "
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb_p.add_child(lp)
	preset_btn = OptionButton.new()
	preset_btn.add_item("Low PC / Mobile", 0)
	preset_btn.add_item("Medium PC", 1)
	preset_btn.add_item("High / Ultra PC", 2)
	preset_btn.connect("item_selected", self, "_on_preset_selected")
	hb_p.add_child(preset_btn)

	shadows_chk = CheckBox.new()
	shadows_chk.text = "Dynamic Candle & Room Shadows"
	shadows_chk.connect("toggled", self, "_on_shadows_toggled")
	vb.add_child(shadows_chk)

	var hb_ms = HBoxContainer.new()
	vb.add_child(hb_ms)
	var lms = Label.new()
	lms.text = "Anti-Aliasing (MSAA): "
	lms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb_ms.add_child(lms)
	msaa_btn = OptionButton.new()
	msaa_btn.add_item("Off", 0)
	msaa_btn.add_item("2x MSAA", 1)
	msaa_btn.add_item("4x MSAA", 2)
	msaa_btn.connect("item_selected", self, "_on_msaa_selected")
	hb_ms.add_child(msaa_btn)

	vsync_chk = CheckBox.new()
	vsync_chk.text = "VSync"
	vsync_chk.connect("toggled", self, "_on_vsync_toggled")
	vb.add_child(vsync_chk)

	var apply_btn = Button.new()
	apply_btn.text = "Apply & Close"
	apply_btn.rect_min_size = Vector2(0, 38)
	apply_btn.connect("pressed", self, "close_settings")
	vb.add_child(apply_btn)

func open_settings():
	_sync_ui()
	visible = true
	GameState.in_cutscene = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func close_settings():
	apply_settings()
	_save_config()
	visible = false
	emit_signal("settings_closed")

func _sync_ui():
	preset_btn.selected = current_preset
	shadows_chk.pressed = shadows_enabled
	msaa_btn.selected = msaa_mode
	vsync_chk.pressed = vsync_enabled

func _on_preset_selected(idx):
	current_preset = idx
	if idx == 0:
		shadows_enabled = false
		msaa_mode = 0
	elif idx == 1:
		shadows_enabled = true
		msaa_mode = 1
	elif idx == 2:
		shadows_enabled = true
		msaa_mode = 2
	_sync_ui()
	apply_settings()

func _on_shadows_toggled(p):
	shadows_enabled = p
	apply_settings()

func _on_msaa_selected(idx):
	msaa_mode = idx
	apply_settings()

func _on_vsync_toggled(p):
	vsync_enabled = p
	apply_settings()

func apply_settings():
	OS.vsync_enabled = vsync_enabled
	var vp = get_viewport()
	if vp:
		if msaa_mode == 0:
			vp.msaa = Viewport.MSAA_DISABLED
		elif msaa_mode == 1:
			vp.msaa = Viewport.MSAA_2X
		else:
			vp.msaa = Viewport.MSAA_4X

	if world_ref and world_ref.has_method("set_graphics_options"):
		world_ref.set_graphics_options(4096.0, shadows_enabled)

	if player_ref and player_ref.candle_light:
		player_ref.candle_light.shadow_enabled = shadows_enabled

func _save_config():
	var cfg = ConfigFile.new()
	cfg.set_value("graphics", "preset", current_preset)
	cfg.set_value("graphics", "shadows_enabled", shadows_enabled)
	cfg.set_value("graphics", "msaa_mode", msaa_mode)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)
	cfg.save("user://settings.cfg")

func _load_config():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		current_preset = cfg.get_value("graphics", "preset", 1)
		shadows_enabled = cfg.get_value("graphics", "shadows_enabled", true)
		msaa_mode = cfg.get_value("graphics", "msaa_mode", 1)
		vsync_enabled = cfg.get_value("graphics", "vsync_enabled", true)
	_sync_ui()
