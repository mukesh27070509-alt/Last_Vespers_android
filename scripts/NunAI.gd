extends KinematicBody

export var nun_id = "clara"
export var display_name = "Sister Clara"
export var face_texture_path = "res://assets/textures/portraits/portrait_clara.png"

enum State { IDLE, PRAYING, PATROL, SUSPICIOUS, SEARCH, CHASE, ATTACK, FLEE, COWERING, STAGGER, DEAD }
var state = State.IDLE
var active_target = false
var is_hunter = false
var move_speed = 2.7
var patrol_points = []
var patrol_idx = 0
var player_ref = null

var body_mesh : MeshInstance
var face_quad : MeshInstance
var lantern_light : OmniLight

var last_known_pos = Vector3.ZERO
var state_timer = 0.0
var attack_cooldown = 0.0
var anim_time = 0.0
var current_anim = "idle"
var current_expr = "calm"

func _ready():
	add_to_group("nuns")
	is_hunter = (nun_id == "beatrice")
	_build_visuals()

func _build_visuals():
	body_mesh = MeshInstance.new()
	var obj_path = "res://assets/models/nun_" + nun_id + ".obj"
	if not ResourceLoader.exists(obj_path):
		obj_path = "res://assets/models/nun_body.obj"
	if ResourceLoader.exists(obj_path):
		body_mesh.mesh = load(obj_path)
	else:
		var cyl = CylinderMesh.new()
		cyl.top_radius = 0.25
		cyl.bottom_radius = 0.4
		cyl.height = 1.65
		body_mesh.mesh = cyl
		body_mesh.translation.y = 0.82

	var mat = SpatialMaterial.new()
	var tex_path = "res://assets/textures/tex_" + nun_id + ".png"
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	elif ResourceLoader.exists("res://assets/textures/nun_habit.png"):
		mat.albedo_texture = load("res://assets/textures/nun_habit.png")
	mat.roughness = 0.78
	mat.albedo_color = Color(1.18, 1.18, 1.18)
	mat.emission_enabled = true
	mat.emission = Color(0.06, 0.06, 0.07)
	body_mesh.material_override = mat
	add_child(body_mesh)

	face_quad = MeshInstance.new()
	if ResourceLoader.exists("res://assets/models/nun_face_mesh.obj"):
		face_quad.mesh = load("res://assets/models/nun_face_mesh.obj")
	else:
		var qm = QuadMesh.new()
		qm.size = Vector2(0.22, 0.24)
		face_quad.mesh = qm
	face_quad.translation = Vector3(0, 1.63, 0.005)
	var fmat = SpatialMaterial.new()
	if ResourceLoader.exists(face_texture_path):
		fmat.albedo_texture = load(face_texture_path)
	fmat.params_diffuse_mode = SpatialMaterial.DIFFUSE_TOON
	face_quad.material_override = fmat
	add_child(face_quad)

	var col = CollisionShape.new()
	var cap = CapsuleShape.new()
	cap.radius = 0.36
	cap.height = 1.1
	col.shape = cap
	col.translation.y = 0.9
	add_child(col)

	lantern_light = OmniLight.new()
	lantern_light.light_color = Color(1.0, 0.75, 0.4)
	lantern_light.omni_range = 6.5
	lantern_light.translation = Vector3(0.35, 1.2, 0.3)
	lantern_light.visible = false
	add_child(lantern_light)

func set_expression(expr):
	if current_expr == expr:
		return
	current_expr = expr
	var p = "res://assets/textures/portraits/portrait_" + nun_id + "_" + expr + ".png"
	if ResourceLoader.exists(p):
		set_face(p)

func set_face(tex_path):
	face_texture_path = tex_path
	if face_quad and ResourceLoader.exists(tex_path):
		face_quad.material_override.albedo_texture = load(tex_path)

func get_prompt():
	if state == State.DEAD:
		return ""
	if active_target:
		return "[Left Click] Strike / Takedown: " + display_name
	return "[Left Click] Speak to " + display_name

func interact():
	if state == State.DEAD:
		return
	get_tree().call_group("main_controller", "on_nun_interact", nun_id, self)

func trigger_stagger():
	if state != State.DEAD:
		state = State.STAGGER
		state_timer = 1.4

func hear_distraction(pos):
	if state == State.DEAD or not visible or not active_target:
		return
	if global_transform.origin.distance_to(pos) < 18.0:
		last_known_pos = pos
		state = State.SEARCH
		state_timer = 5.0

func _can_see_player():
	if not player_ref:
		return false
	var my_pos = global_transform.origin + Vector3(0, 1.5, 0)
	var p_pos = player_ref.global_transform.origin + Vector3(0, 1.3, 0)
	var to_p = p_pos - my_pos
	var dist = to_p.length()
	if dist > GameState.get_sight_range():
		return false
	var forward = global_transform.basis.z.normalized()
	var dir = to_p.normalized()
	if forward.dot(dir) < 0.866:
		return false
	var space = get_world().direct_space_state
	var hit = space.intersect_ray(my_pos, p_pos, [self], 1)
	if hit.empty():
		return true
	return hit.collider == player_ref

func _can_hear_player():
	if not player_ref:
		return false
	if player_ref.noise_level <= 0.3:
		return false
	var dist = global_transform.origin.distance_to(player_ref.global_transform.origin)
	return dist <= GameState.get_hearing_range() * player_ref.noise_level

func _physics_process(delta):
	if not visible:
		return
	anim_time += delta
	if attack_cooldown > 0.0:
		attack_cooldown = max(0.0, attack_cooldown - delta)
	_update_animation(delta)

	if state == State.DEAD or GameState.in_cutscene:
		return

	var spd_mult = GameState.get_speed_mult()
	var sees = _can_see_player()
	var hears = _can_hear_player()

	# ALL NUNS ATTACK WHEN STORY MOVES NEAR THEIR DEATH (active_target == true)
	if active_target:
		if sees:
			last_known_pos = player_ref.global_transform.origin
			var d = global_transform.origin.distance_to(last_known_pos)
			if d <= 1.75:
				state = State.ATTACK
			else:
				state = State.CHASE
				HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.PANIC)
		elif state == State.CHASE:
			state = State.SEARCH
			state_timer = 4.5
		elif hears and state in [State.IDLE, State.PRAYING, State.PATROL]:
			last_known_pos = player_ref.global_transform.origin
			state = State.SUSPICIOUS
			state_timer = 2.0

	if state in [State.FLEE, State.COWERING, State.STAGGER]:
		set_expression("scared")
	elif state in [State.CHASE, State.ATTACK]:
		set_expression("angry")
	else:
		set_expression("calm")

	if state == State.STAGGER:
		state_timer -= delta
		if state_timer <= 0.0:
			state = State.PATROL if is_hunter else State.SEARCH

	elif state == State.SUSPICIOUS:
		state_timer -= delta
		_face_point(last_known_pos)
		if state_timer <= 0.0:
			state = State.SEARCH
			state_timer = 3.5

	elif state == State.SEARCH:
		state_timer -= delta
		var dir = last_known_pos - global_transform.origin
		dir.y = 0
		if dir.length() > 0.8:
			_move_dir(dir.normalized(), move_speed * 0.75 * spd_mult)
		else:
			rotate_y(delta * 1.4)
		if state_timer <= 0.0:
			state = State.PATROL if patrol_points.size() > 0 else State.IDLE
			HapticsAndFeelings.set_feeling(HapticsAndFeelings.Feeling.UNEASE)

	elif state == State.CHASE:
		var dir = (last_known_pos - global_transform.origin)
		dir.y = 0
		if dir.length() > 1.6:
			_move_dir(dir.normalized(), move_speed * 1.28 * spd_mult)
		else:
			state = State.ATTACK

	elif state == State.ATTACK:
		if player_ref:
			_face_point(player_ref.global_transform.origin)
			var dist = global_transform.origin.distance_to(player_ref.global_transform.origin)
			if dist <= 2.1 and attack_cooldown <= 0.0:
				attack_cooldown = 1.5
				player_ref.take_damage(GameState.get_attack_damage(), global_transform.origin)
			elif dist > 2.2:
				state = State.CHASE

	elif state == State.FLEE:
		state_timer -= delta
		var away = global_transform.origin - last_known_pos
		away.y = 0
		if away.length() > 0.1 and state_timer > 0.0:
			_move_dir(away.normalized(), move_speed * 1.15 * spd_mult)
		else:
			state = State.COWERING

	elif state == State.PATROL and patrol_points.size() > 0:
		var target = patrol_points[patrol_idx]
		var dir = target - global_transform.origin
		dir.y = 0
		if dir.length() < 0.45:
			patrol_idx = (patrol_idx + 1) % patrol_points.size()
		else:
			_move_dir(dir.normalized(), move_speed * 0.70 * spd_mult)

	elif player_ref and state == State.IDLE:
		var d = global_transform.origin.distance_to(player_ref.global_transform.origin)
		if d < 7.0:
			_face_point(player_ref.global_transform.origin)

func _move_dir(dir, spd):
	move_and_slide(dir * spd, Vector3.UP)
	_face_point(global_transform.origin + dir)

func _face_point(pt):
	var p = pt
	p.y = global_transform.origin.y
	if p.distance_to(global_transform.origin) > 0.05:
		look_at(p, Vector3.UP)
		rotate_y(PI)

func _update_animation(delta):
	if not body_mesh:
		return
	var target_y = 0.0
	var target_rot_x = 0.0
	var target_rot_z = 0.0
	var bob = 0.0

	if state == State.DEAD:
		target_rot_x = 90.0
		target_y = 0.20
	elif state == State.PRAYING:
		target_y = -0.35
		target_rot_x = 12.0 + sin(anim_time * 2.0) * 2.0
	elif state == State.COWERING:
		target_y = -0.42
		target_rot_x = 24.0
		target_rot_z = sin(anim_time * 22.0) * 3.5
	elif state == State.STAGGER:
		target_rot_x = -18.0
		target_rot_z = sin(anim_time * 18.0) * 6.0
	elif state == State.ATTACK:
		target_rot_x = 28.0 * sin(anim_time * 12.0)
	elif state == State.CHASE or state == State.FLEE:
		bob = abs(sin(anim_time * 10.0)) * 0.07
		target_rot_x = 12.0
		target_rot_z = sin(anim_time * 10.0) * 4.0
	elif state == State.PATROL or state == State.SEARCH:
		if is_hunter:
			bob = abs(sin(anim_time * 5.0)) * 0.04
			target_rot_z = sin(anim_time * 5.0) * 2.0
		else:
			bob = abs(sin(anim_time * 3.5)) * 0.03
			target_rot_z = 5.0 + sin(anim_time * 3.5) * 4.0
	else:
		bob = sin(anim_time * 2.2) * 0.015

	body_mesh.translation.y = lerp(body_mesh.translation.y, target_y + bob, delta * 10.0)
	body_mesh.rotation_degrees.x = lerp(body_mesh.rotation_degrees.x, target_rot_x, delta * 10.0)
	body_mesh.rotation_degrees.z = lerp(body_mesh.rotation_degrees.z, target_rot_z, delta * 10.0)
	if face_quad:
		face_quad.translation.y = 1.63 + body_mesh.translation.y

func kill_nun():
	state = State.DEAD
	active_target = false
	if lantern_light:
		lantern_light.visible = false
