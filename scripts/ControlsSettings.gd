extends CanvasLayer

signal controls_closed()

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
var list_box : VBoxContainer
var status_lbl : Label
var waiting_action = ""
var buttons_map = {}

func _ready():
	layer = 19
	_build_ui()
	visible = false
	_load_controls()

func _build_ui():
	var bg = ColorRect.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = Color(0.02, 0.02, 0.04, 0.86)
	add_child(bg)

	panel = Panel.new()
	panel.anchor_left = 0.22
	panel.anchor_right = 0.78
	panel.anchor_top = 0.10
	panel.anchor_bottom = 0.90
	add_child(panel)

	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 22
	vb.margin_top = 18
	vb.margin_right = -22
	vb.margin_bottom = -18
	vb.set("custom_constants/separation", 8)
	panel.add_child(vb)

	var title = Label.new()
	title.text = "CONTROLS & KEYBINDINGS"
	title.align = Label.ALIGN_CENTER
	title.add_color_override("font_color", Color(0.95, 0.82, 0.65))
	vb.add_child(title)

	var note = Label.new()
	note.text = "Interact / Strike: Left Mouse Click  |  Next Cutscene Line: E"
	note.align = Label.ALIGN_CENTER
	vb.add_child(note)

	list_box = VBoxContainer.new()
	list_box.set("custom_constants/separation", 6)
	list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(list_box)

	for pair in ACTIONS:
		var act = pair[0]
		var label_txt = pair[1]
		var hb = HBoxContainer.new()
		list_box.add_child(hb)

		var lbl = Label.new()
		lbl.text = label_txt
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lbl)

		var b = Button.new()
		b.rect_min_size = Vector2(140, 32)
		b.connect("pressed", self, "_on_rebind_pressed", [act])
		hb.add_child(b)
		buttons_map[act] = b

	status_lbl = Label.new()
	status_lbl.align = Label.ALIGN_CENTER
	status_lbl.add_color_override("font_color", Color(1.0, 0.85, 0.45))
	vb.add_child(status_lbl)

	var btn_row = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGN_CENTER
	btn_row.set("custom_constants/separation", 16)
	vb.add_child(btn_row)

	var reset_b = Button.new()
	reset_b.text = "Reset Defaults"
	reset_b.rect_min_size = Vector2(140, 36)
	reset_b.connect("pressed", self, "_on_reset_defaults")
	btn_row.add_child(reset_b)

	var close_b = Button.new()
	close_b.text = "Save & Back"
	close_b.rect_min_size = Vector2(140, 36)
	close_b.connect("pressed", self, "close_controls")
	btn_row.add_child(close_b)

func open_controls():
	waiting_action = ""
	status_lbl.text = "Click any button, then press a new key."
	_refresh_buttons()
	visible = true
	GameState.in_cutscene = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func close_controls():
	waiting_action = ""
	_save_controls()
	visible = false
	emit_signal("controls_closed")

func _refresh_buttons():
	for pair in ACTIONS:
		var act = pair[0]
		var key_name = "Unbound"
		for ev in InputMap.get_action_list(act):
			if ev is InputEventKey:
				key_name = OS.get_scancode_string(ev.scancode)
				break
		if buttons_map.has(act):
			buttons_map[act].text = key_name

func _on_rebind_pressed(act):
	waiting_action = act
	status_lbl.text = "Press any key for: " + act + "..."

func _input(event):
	if not visible or waiting_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		# Replace existing key event in InputMap while keeping joypad bindings
		var existing = InputMap.get_action_list(waiting_action)
		for ev in existing:
			if ev is InputEventKey:
				InputMap.action_erase_event(waiting_action, ev)
		var new_ev = InputEventKey.new()
		new_ev.scancode = event.scancode
		InputMap.action_add_event(waiting_action, new_ev)
		waiting_action = ""
		status_lbl.text = "Key updated!"
		_refresh_buttons()
		get_tree().set_input_as_handled()

func _on_reset_defaults():
	var defaults = {
		"move_forward": KEY_W, "move_backward": KEY_S,
		"move_left": KEY_A, "move_right": KEY_D,
		"candle": KEY_F, "crouch": KEY_CONTROL,
		"hint_cutscene": KEY_H, "skip_cutscene": KEY_SPACE
	}
	for act in defaults:
		for ev in InputMap.get_action_list(act):
			if ev is InputEventKey:
				InputMap.action_erase_event(act, ev)
		var kev = InputEventKey.new()
		kev.scancode = defaults[act]
		InputMap.action_add_event(act, kev)
	_refresh_buttons()
	status_lbl.text = "Controls reset to defaults."

func _save_controls():
	var cfg = ConfigFile.new()
	for pair in ACTIONS:
		var act = pair[0]
		for ev in InputMap.get_action_list(act):
			if ev is InputEventKey:
				cfg.set_value("controls", act, ev.scancode)
				break
	cfg.save("user://controls.cfg")

func _load_controls():
	var cfg = ConfigFile.new()
	if cfg.load("user://controls.cfg") == OK:
		for pair in ACTIONS:
			var act = pair[0]
			if cfg.has_section_key("controls", act):
				var sc = int(cfg.get_value("controls", act))
				for ev in InputMap.get_action_list(act):
					if ev is InputEventKey:
						InputMap.action_erase_event(act, ev)
				var kev = InputEventKey.new()
				kev.scancode = sc
				InputMap.action_add_event(act, kev)
	_refresh_buttons()
