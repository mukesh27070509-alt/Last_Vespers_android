extends CanvasLayer

signal puzzle_solved(puzzle_id)
signal choice_made(choice_id)

var panel : Panel
var title_lbl : Label
var desc_lbl : Label
var content_box : VBoxContainer
var status_lbl : Label

var active_puzzle = ""
var music_seq = []
var scale_weight = 0
var stew_items = []
var safe_code = ""
var candle_order = []

func _ready():
	layer = 12
	_build_ui()
	visible = false

func _build_ui():
	var bg = ColorRect.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = Color(0.02, 0.02, 0.04, 0.78)
	add_child(bg)

	panel = Panel.new()
	panel.anchor_left = 0.25
	panel.anchor_right = 0.75
	panel.anchor_top = 0.2
	panel.anchor_bottom = 0.8
	add_child(panel)

	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 20
	vb.margin_top = 20
	vb.margin_right = -20
	vb.margin_bottom = -20
	vb.set("custom_constants/separation", 12)
	panel.add_child(vb)

	title_lbl = Label.new()
	title_lbl.align = Label.ALIGN_CENTER
	vb.add_child(title_lbl)

	desc_lbl = Label.new()
	desc_lbl.autowrap = true
	desc_lbl.align = Label.ALIGN_CENTER
	vb.add_child(desc_lbl)

	content_box = VBoxContainer.new()
	content_box.set("custom_constants/separation", 8)
	vb.add_child(content_box)

	status_lbl = Label.new()
	status_lbl.align = Label.ALIGN_CENTER
	vb.add_child(status_lbl)

	var close_btn = Button.new()
	close_btn.text = "Close"
	close_btn.connect("pressed", self, "close_puzzle")
	vb.add_child(close_btn)

func _clear_content():
	for c in content_box.get_children():
		c.queue_free()
	status_lbl.text = ""

func open_puzzle(puzzle_id):
	active_puzzle = puzzle_id
	_clear_content()
	visible = true
	GameState.in_cutscene = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if puzzle_id == "music_box":
		music_seq.clear()
		title_lbl.text = "LOCKED MUSIC BOX (Nursery Key)"
		desc_lbl.text = "Match the 3-note lullaby melody to unlock the nursery.\n(Guided Hint: Press E -> G -> A)"
		var hb = HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGN_CENTER
		content_box.add_child(hb)
		for note in ["E", "G", "A", "C"]:
			var b = Button.new()
			b.text = "Note " + note
			b.rect_min_size = Vector2(90, 44)
			b.connect("pressed", self, "_on_music_note", [note])
			hb.add_child(b)
		var hint_b = Button.new()
		hint_b.text = "Play Lullaby Hint"
		hint_b.connect("pressed", AudioManager, "play_lullaby")
		content_box.add_child(hint_b)

	elif puzzle_id == "apothecary_scale":
		scale_weight = 0
		title_lbl.text = "APOTHECARY SCALE (Dispensary Cabinet)"
		desc_lbl.text = "Balance the brass weights (2g, 5g, 10g = 17g total) against the sedative vials:"
		var hb = HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGN_CENTER
		content_box.add_child(hb)
		for w in [2, 5, 10, 1]:
			var b = Button.new()
			b.text = "+%dg" % w
			b.rect_min_size = Vector2(85, 44)
			b.connect("pressed", self, "_on_scale_weight", [w])
			hb.add_child(b)
		var rst = Button.new()
		rst.text = "Reset Scale"
		rst.connect("pressed", self, "_on_scale_reset")
		content_box.add_child(rst)

	elif puzzle_id == "poison_stew":
		stew_items.clear()
		title_lbl.text = "KITCHEN CAULDRON — 'PURIFY' THE STEW"
		desc_lbl.text = "Select 3 bottles from the dispensary to add to the pot:\n(Haloperidol, Sedative Drops, Bitter Herb)"
		for item in ["Haloperidol", "Sedative Drops", "Bitter Herb", "Salt Water"]:
			var b = Button.new()
			b.text = "Add " + item
			b.connect("pressed", self, "_on_stew_item", [item])
			content_box.add_child(b)

	elif puzzle_id == "crypt_candles":
		candle_order.clear()
		title_lbl.text = "FAMILY CRYPT — THREE CANDLE HOLDERS"
		desc_lbl.text = "All three share death date Oct 14. Order the candles by birth year:\n(Oldest to Youngest: Thomas -> Lily -> Samuel)"
		var hb = HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGN_CENTER
		content_box.add_child(hb)
		for nm in ["Thomas", "Lily", "Samuel"]:
			var b = Button.new()
			b.text = nm
			b.rect_min_size = Vector2(105, 44)
			b.connect("pressed", self, "_on_candle_name", [nm])
			hb.add_child(b)

	elif puzzle_id == "office_safe":
		safe_code = ""
		title_lbl.text = "EVANGELINE'S OFFICE SAFE"
		desc_lbl.text = "Combine the grave death date (1014) + padded cell intake number (06):\n(Code: 101406)"
		var grid = GridContainer.new()
		grid.columns = 3
		content_box.add_child(grid)
		for d in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK"]:
			var b = Button.new()
			b.text = d
			b.rect_min_size = Vector2(70, 38)
			b.connect("pressed", self, "_on_safe_key", [d])
			grid.add_child(b)

	elif puzzle_id == "final_choice":
		title_lbl.text = "THE FAMILY SPEAKS"
		desc_lbl.text = "The Voice becomes all five sisters whispering your name.\nWhat do you choose, Agnes?"
		for opt in ["Remember", "Stay with them"]:
			var b = Button.new()
			b.text = opt
			b.rect_min_size = Vector2(220, 48)
			b.connect("pressed", self, "_on_final_choice", [opt])
			content_box.add_child(b)

func _on_music_note(note):
	music_seq.append(note)
	status_lbl.text = "Notes: " + str(music_seq)
	if music_seq == ["E", "G", "A"]:
		_solve()
	elif music_seq.size() >= 3:
		music_seq.clear()
		status_lbl.text = "Wrong melody! Try E -> G -> A."

func _on_scale_weight(w):
	scale_weight += w
	status_lbl.text = "Scale Weight: %dg / 17g" % scale_weight
	if scale_weight == 17:
		_solve()
	elif scale_weight > 17:
		scale_weight = 0
		status_lbl.text = "Too heavy! Resetting scale."

func _on_scale_reset():
	scale_weight = 0
	status_lbl.text = "Scale Weight: 0g / 17g"

func _on_stew_item(item):
	if item == "Salt Water":
		status_lbl.text = "Agnes whispers: 'Not that... use the sisters' medicine.'"
		return
	if not stew_items.has(item):
		stew_items.append(item)
	status_lbl.text = "Added: " + str(stew_items)
	if stew_items.size() >= 3:
		_solve()

func _on_candle_name(nm):
	candle_order.append(nm)
	status_lbl.text = "Order: " + str(candle_order)
	if candle_order == ["Thomas", "Lily", "Samuel"]:
		_solve()
	elif candle_order.size() >= 3:
		candle_order.clear()
		status_lbl.text = "The lock clicks shut. Order oldest to youngest: Thomas -> Lily -> Samuel."

func _on_safe_key(k):
	if k == "C":
		safe_code = ""
	elif k == "OK":
		if safe_code == "101406":
			_solve()
		else:
			safe_code = ""
			status_lbl.text = "Incorrect code. (Hint: 101406)"
			return
	else:
		if safe_code.length() < 6:
			safe_code += k
	status_lbl.text = "Code: " + safe_code

func _on_final_choice(opt):
	visible = false
	GameState.in_cutscene = false
	emit_signal("choice_made", opt)

func _solve():
	var solved = active_puzzle
	visible = false
	GameState.in_cutscene = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	emit_signal("puzzle_solved", solved)

func close_puzzle():
	visible = false
	GameState.in_cutscene = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
