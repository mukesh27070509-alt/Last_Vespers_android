extends CanvasLayer

signal touch_interact()
signal touch_candle()
signal touch_hint()

var move_vector = Vector2.ZERO
var look_delta = Vector2.ZERO
var crouch_held = false

var joy_touch_idx = -1
var look_touch_idx = -1
var joy_center = Vector2(120, 440)
var joy_radius = 65.0

var joy_bg : Panel
var joy_knob : Panel
var btn_interact : Button
var btn_candle : Button
var btn_crouch : Button
var btn_hint : Button

func _ready():
	layer = 9
	_build_ui()
	_update_visibility()

func _build_ui():
	# Left virtual joystick visual
	joy_bg = Panel.new()
	joy_bg.rect_size = Vector2(130, 130)
	joy_bg.rect_position = Vector2(55, 375)
	joy_bg.modulate = Color(1, 1, 1, 0.45)
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joy_bg)

	joy_knob = Panel.new()
	joy_knob.rect_size = Vector2(52, 52)
	joy_knob.rect_position = joy_center - Vector2(26, 26)
	joy_knob.modulate = Color(0.95, 0.85, 0.65, 0.8)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joy_knob)

	# Right-side action buttons
	btn_interact = _make_btn("ACT / KILL", Vector2(835, 360), Vector2(145, 70))
	btn_interact.connect("pressed", self, "_on_interact")

	btn_candle = _make_btn("CANDLE", Vector2(720, 445), Vector2(105, 55))
	btn_candle.connect("pressed", self, "_on_candle")

	btn_crouch = _make_btn("CROUCH", Vector2(835, 445), Vector2(105, 55))
	btn_crouch.toggle_mode = true
	btn_crouch.connect("toggled", self, "_on_crouch_toggled")

	btn_hint = _make_btn("HINT", Vector2(890, 285), Vector2(90, 50))
	btn_hint.connect("pressed", self, "_on_hint")

func _make_btn(label_txt, pos, sz):
	var b = Button.new()
	b.text = label_txt
	b.rect_position = pos
	b.rect_size = sz
	b.modulate = Color(1, 1, 1, 0.78)
	add_child(b)
	return b

func _process(_delta):
	_update_visibility()

func _update_visibility():
	var show_touch = GameState.touch_controls_enabled and not GameState.in_cutscene and visible
	joy_bg.visible = show_touch
	joy_knob.visible = show_touch
	btn_interact.visible = show_touch
	btn_candle.visible = show_touch
	btn_crouch.visible = show_touch
	btn_hint.visible = show_touch

func _input(event):
	if not GameState.touch_controls_enabled or GameState.in_cutscene:
		joy_touch_idx = -1
		look_touch_idx = -1
		move_vector = Vector2.ZERO
		return

	var vp_w = get_viewport().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp_w * 0.45 and joy_touch_idx == -1:
				joy_touch_idx = event.index
				joy_center = event.position
				joy_bg.rect_position = joy_center - Vector2(65, 65)
				joy_knob.rect_position = joy_center - Vector2(26, 26)
			elif event.position.x >= vp_w * 0.45 and look_touch_idx == -1:
				# Avoid stealing button presses on bottom right
				if event.position.y < 280 or event.position.x < 700:
					look_touch_idx = event.index
		else:
			if event.index == joy_touch_idx:
				joy_touch_idx = -1
				move_vector = Vector2.ZERO
				joy_center = Vector2(120, 440)
				joy_bg.rect_position = joy_center - Vector2(65, 65)
				joy_knob.rect_position = joy_center - Vector2(26, 26)
			elif event.index == look_touch_idx:
				look_touch_idx = -1

	elif event is InputEventScreenDrag:
		if event.index == joy_touch_idx:
			var diff = event.position - joy_center
			if diff.length() > joy_radius:
				diff = diff.normalized() * joy_radius
			joy_knob.rect_position = joy_center + diff - Vector2(26, 26)
			move_vector = diff / joy_radius
		elif event.index == look_touch_idx:
			look_delta += event.relative

func consume_look_delta():
	var d = look_delta
	look_delta = Vector2.ZERO
	return d

func _on_interact():
	emit_signal("touch_interact")

func _on_candle():
	emit_signal("touch_candle")

func _on_crouch_toggled(pressed):
	crouch_held = pressed

func _on_hint():
	emit_signal("touch_hint")
