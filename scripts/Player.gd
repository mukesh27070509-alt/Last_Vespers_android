extends KinematicBody

export var move_speed = 4.6
export var sprint_speed = 6.8
export var crouch_speed = 2.3
export var mouse_sens = 0.0024
export var gamepad_look_sens = 2.6
export var touch_look_sens = 0.0055
export var gravity = 20.0

onready var head = $Head
onready var camera = $Head/Camera
onready var candle_light = $Head/CandleLight
onready var ray = $Head/Camera/InteractRay

var velocity = Vector3.ZERO
var pitch = 0.0
var candle_on = true
var candle_wax = 100.0
var is_crouching = false
var step_accum = 0.0
var noise_level = 0.0
var touch_controls = null
var weapon_drawn = false
var attack_swing_t = 0.0
var damage_cooldown = 0.0

var candle_viewmodel : MeshInstance
var left_hand_viewmodel : MeshInstance
var flame_mesh : MeshInstance

signal interacted(target)
signal hint_requested()
signal player_died()

func _ready():
	candle_light.visible = candle_on
	ray.enabled = true
	ray.collision_mask = 3
	_build_agnes_viewmodels()

func _build_agnes_viewmodels():
	candle_viewmodel = MeshInstance.new()
	var p = "res://assets/models/player_hand_candle.obj"
	if ResourceLoader.exists(p):
		candle_viewmodel.mesh = load(p)
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.92, 0.84, 0.76)
	mat.params_diffuse_mode = SpatialMaterial.DIFFUSE_TOON
	candle_viewmodel.material_override = mat
	candle_viewmodel.translation = Vector3(0.28, -0.26, -0.45)
	camera.add_child(candle_viewmodel)

	flame_mesh = MeshInstance.new()
	var sph = SphereMesh.new()
	sph.radius = 0.018
	sph.height = 0.045
	flame_mesh.mesh = sph
	var fmat = SpatialMaterial.new()
	fmat.flags_unshaded = true
	fmat.albedo_color = Color(1.0, 0.78, 0.25)
	flame_mesh.material_override = fmat
	flame_mesh.translation = Vector3(0.0, 0.165, -0.04)
	candle_viewmodel.add_child(flame_mesh)

	left_hand_viewmodel = MeshInstance.new()
	var lp = "res://assets/models/player_hand_left.obj"
	if ResourceLoader.exists(lp):
		left_hand_viewmodel.mesh = load(lp)
	left_hand_viewmodel.material_override = mat
	left_hand_viewmodel.translation = Vector3(-0.28, -0.32, -0.45)
	camera.add_child(left_hand_viewmodel)

func has_weapon_drawn():
	return weapon_drawn or GameState.phase == "NIGHT"

func set_mouse_captured(captured):
	if GameState.touch_controls_enabled:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return
	if captured:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _unhandled_input(event):
	if GameState.in_cutscene:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not GameState.touch_controls_enabled:
		rotate_y(-event.relative.x * mouse_sens)
		pitch = clamp(pitch - event.relative.y * mouse_sens, -1.35, 1.35)
		head.rotation.x = pitch
	if event.is_action_pressed("candle"):
		toggle_candle()
	if event.is_action_pressed("interact"):
		trigger_interact()
	if event.is_action_pressed("hint_cutscene"):
		emit_signal("hint_requested")
	if (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_RIGHT) or (event is InputEventKey and event.pressed and event.scancode == KEY_G):
		throw_distraction_bottle()

func toggle_candle():
	candle_on = !candle_on
	candle_light.visible = candle_on and candle_wax > 0.0

func trigger_interact():
	if GameState.in_cutscene:
		return
	if ray.is_colliding():
		var col = ray.get_collider()
		if col and col.has_method("interact"):
			if col.is_in_group("nuns"):
				attack_swing_t = 0.35
			emit_signal("interacted", col)
			col.interact()

func throw_distraction_bottle():
	if GameState.bottles_count <= 0:
		return
	GameState.bottles_count -= 1
	var rb = RigidBody.new()
	rb.mass = 0.8
	var cs = CollisionShape.new()
	var sp = SphereShape.new()
	sp.radius = 0.14
	cs.shape = sp
	rb.add_child(cs)
	var mi = MeshInstance.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.08
	cm.height = 0.24
	mi.mesh = cm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.45, 0.72, 0.55)
	mi.material_override = mat
	rb.add_child(mi)

	get_parent().add_child(rb)
	rb.global_transform.origin = camera.global_transform.origin - camera.global_transform.basis.z * 0.8
	rb.apply_central_impulse((-camera.global_transform.basis.z * 9.5) + Vector3(0, 2.8, 0))
	AudioManager.play_sfx("door_unlock", -2.0)

	# Alert nearby nuns toward where the bottle lands after 0.65s
	yield(get_tree().create_timer(0.65), "timeout")
	if is_instance_valid(rb):
		AudioManager.play_sfx("mirror_shatter", -5.0)
		get_tree().call_group("nuns", "hear_distraction", rb.global_transform.origin)
		yield(get_tree().create_timer(2.5), "timeout")
		if is_instance_valid(rb):
			rb.queue_free()

func take_damage(amount, from_pos):
	if damage_cooldown > 0.0 or GameState.in_cutscene:
		return
	damage_cooldown = 1.1
	GameState.set_hp(GameState.player_hp - amount)
	HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.KILL, 0.45)
	AudioManager.play_sfx("kill_sting", -2.0)
	var knock = (global_transform.origin - from_pos)
	knock.y = 0
	if knock.length() > 0.05:
		velocity += knock.normalized() * 6.5
	if GameState.player_hp <= 0.0:
		emit_signal("player_died")

func _physics_process(delta):
	if damage_cooldown > 0.0:
		damage_cooldown = max(0.0, damage_cooldown - delta)
	if candle_viewmodel:
		candle_viewmodel.visible = not GameState.in_cutscene
	if left_hand_viewmodel:
		left_hand_viewmodel.visible = not GameState.in_cutscene
	if GameState.in_cutscene:
		return

	var rx = Input.get_joy_axis(0, JOY_ANALOG_RX)
	var ry = Input.get_joy_axis(0, JOY_ANALOG_RY)
	var rvec = Vector2(rx, ry)
	if rvec.length() > 0.08:
		var mag = (rvec.length() - 0.08) / 0.92
		var curved = rvec.normalized() * pow(clamp(mag, 0.0, 1.0), 1.55)
		rotate_y(-curved.x * gamepad_look_sens * delta)
		pitch = clamp(pitch - curved.y * gamepad_look_sens * delta, -1.35, 1.35)
		head.rotation.x = pitch

	var fi = HapticsAndFeelings.feeling_intensity
	camera.fov = lerp(camera.fov, 72.0 + fi * 10.0, delta * 3.0)
	if fi > 0.3:
		camera.rotation.z = sin(OS.get_ticks_msec() * 0.012) * 0.025 * fi
	else:
		camera.rotation.z = lerp(camera.rotation.z, 0.0, delta * 5.0)

	if touch_controls and GameState.touch_controls_enabled:
		var td = touch_controls.consume_look_delta()
		if td.length() > 0.0:
			rotate_y(-td.x * touch_look_sens)
			pitch = clamp(pitch - td.y * touch_look_sens, -1.35, 1.35)
			head.rotation.x = pitch

	is_crouching = Input.is_action_pressed("crouch") or (touch_controls != null and touch_controls.crouch_held)
	var target_h = 1.05 if is_crouching else 1.65
	head.translation.y = lerp(head.translation.y, target_h, delta * 8.0)

	var forward_val = Input.get_action_strength("move_forward") - Input.get_action_strength("move_backward")
	var strafe_val = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")

	if touch_controls and GameState.touch_controls_enabled and touch_controls.move_vector.length() > 0.1:
		strafe_val = touch_controls.move_vector.x
		forward_val = -touch_controls.move_vector.y

	var input_dir = (-transform.basis.z * forward_val) + (transform.basis.x * strafe_val)
	input_dir.y = 0
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	var wants_sprint = Input.is_key_pressed(KEY_SHIFT) and not is_crouching and input_dir.length() > 0.2
	var is_sprinting = wants_sprint and GameState.player_stamina > 5.0
	if is_sprinting:
		GameState.player_stamina = max(0.0, GameState.player_stamina - delta * 24.0)
	else:
		GameState.player_stamina = min(100.0, GameState.player_stamina + delta * 16.0)

	var spd = crouch_speed if is_crouching else (sprint_speed if is_sprinting else move_speed)
	var accel = 14.0 if input_dir.length() > 0.1 else 10.0
	velocity.x = lerp(velocity.x, input_dir.x * spd, delta * accel)
	velocity.z = lerp(velocity.z, input_dir.z * spd, delta * accel)

	var snap_vec = Vector3.DOWN * 0.25
	if is_on_floor():
		if Input.is_key_pressed(KEY_SPACE):
			velocity.y = 5.6
			snap_vec = Vector3.ZERO
		else:
			velocity.y = -0.1
	else:
		velocity.y -= gravity * delta
		snap_vec = Vector3.ZERO

	velocity = move_and_slide_with_snap(velocity, snap_vec, Vector3.UP, true, 4, deg2rad(48.0))

	var horiz_speed = Vector2(velocity.x, velocity.z).length()
	var bob = sin(OS.get_ticks_msec() * (0.014 if is_sprinting else 0.010)) * (0.022 if is_sprinting else 0.012) if horiz_speed > 0.5 else 0.0
	if candle_viewmodel:
		candle_viewmodel.translation.y = lerp(candle_viewmodel.translation.y, -0.26 + bob, delta * 10.0)
	if left_hand_viewmodel:
		var base_y = -0.24 if has_weapon_drawn() else -0.35
		if attack_swing_t > 0.0:
			attack_swing_t = max(0.0, attack_swing_t - delta)
			left_hand_viewmodel.rotation_degrees.x = -55.0 * (attack_swing_t / 0.35)
		else:
			left_hand_viewmodel.rotation_degrees.x = lerp(left_hand_viewmodel.rotation_degrees.x, 0.0, delta * 12.0)
		left_hand_viewmodel.translation.y = lerp(left_hand_viewmodel.translation.y, base_y - bob, delta * 10.0)

	if horiz_speed > 0.5 and is_on_floor():
		step_accum += horiz_speed * delta
		noise_level = 0.2 if is_crouching else (1.3 if is_sprinting else 0.85)
		if step_accum > 1.7:
			step_accum = 0.0
			AudioManager.play_sfx("footstep_wood", -12.0 if is_crouching else -6.0)
	else:
		noise_level = 0.0

	if candle_on and candle_wax > 0.0:
		candle_wax = max(5.0, candle_wax - delta * 0.35)
		candle_light.light_energy = 1.45 + sin(OS.get_ticks_msec() * 0.015) * 0.12
		candle_light.visible = true
		if flame_mesh:
			flame_mesh.visible = true
	else:
		candle_light.visible = false
		if flame_mesh:
			flame_mesh.visible = false

func get_prompt_text():
	if ray.is_colliding():
		var col = ray.get_collider()
		if col and col.has_method("get_prompt"):
			return col.get_prompt()
	return ""
