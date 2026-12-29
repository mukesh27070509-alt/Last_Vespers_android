extends CanvasLayer

signal load_requested(path)
signal manual_save_requested(path)
signal closed()

var panel : Panel
var mode_lbl : Label
var list_box : VBoxContainer
var is_in_game = false

func _ready():
	layer = 19
	_build_ui()
	visible = false

func _build_ui():
	var bg = ColorRect.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = Color(0.02, 0.02, 0.04, 0.85)
	add_child(bg)

	panel = Panel.new()
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.14
	panel.anchor_bottom = 0.86
	add_child(panel)

	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 22
	vb.margin_top = 18
	vb.margin_right = -22
	vb.margin_bottom = -18
	vb.set("custom_constants/separation", 10)
	panel.add_child(vb)

	mode_lbl = Label.new()
	mode_lbl.text = "SAVE / LOAD GAME"
	mode_lbl.align = Label.ALIGN_CENTER
	mode_lbl.add_color_override("font_color", Color(0.95, 0.82, 0.65))
	vb.add_child(mode_lbl)

	list_box = VBoxContainer.new()
	list_box.set("custom_constants/separation", 8)
	list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(list_box)

	var close_b = Button.new()
	close_b.text = "Back"
	close_b.rect_min_size = Vector2(0, 36)
	close_b.connect("pressed", self, "close_ui")
	vb.add_child(close_b)

func open_ui(in_game_flag):
	is_in_game = in_game_flag
	visible = true
	GameState.in_cutscene = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh_slots()

func close_ui():
	visible = false
	emit_signal("closed")

func _refresh_slots():
	for c in list_box.get_children():
		c.queue_free()

	# Auto-Save & Checkpoint (Load only)
	_add_slot_row("Auto-Save", GameState.SAVE_AUTO, false)
	_add_slot_row("Latest Checkpoint", GameState.SAVE_CHECKPOINT, false)

	# 3 Manual Save Slots
	for i in range(GameState.SAVE_SLOTS.size()):
		_add_slot_row("Manual Slot " + str(i + 1), GameState.SAVE_SLOTS[i], is_in_game)

func _add_slot_row(title_txt, path, allow_save):
	var hb = HBoxContainer.new()
	hb.set("custom_constants/separation", 8)
	list_box.add_child(hb)

	var summary = GameState.get_save_summary(path)
	var lbl = Label.new()
	lbl.text = title_txt + ": " + summary
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)

	if allow_save:
		var sb = Button.new()
		sb.text = "Save"
		sb.rect_min_size = Vector2(75, 34)
		sb.connect("pressed", self, "_on_save_pressed", [path])
		hb.add_child(sb)

	var lb = Button.new()
	lb.text = "Load"
	lb.rect_min_size = Vector2(75, 34)
	lb.disabled = not GameState.has_save(path)
	lb.connect("pressed", self, "_on_load_pressed", [path])
	hb.add_child(lb)

func _on_save_pressed(path):
	emit_signal("manual_save_requested", path)
	_refresh_slots()

func _on_load_pressed(path):
	visible = false
	emit_signal("load_requested", path)
