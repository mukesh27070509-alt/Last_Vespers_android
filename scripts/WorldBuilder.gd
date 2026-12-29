extends Spatial

var ps2_shader : Shader
var swap_materials = []
var room_lights = []
var cullable_props = []
var dust_particles : CPUParticles = null
var prop_cull_dist = 28.0
var light_cull_dist = 24.0
var material_cache = {}
var cull_timer = 0.0
var player_ref = null
var family_figures = []
var interactables_map = {}
var title_nun : MeshInstance
var opt_mgr = null
var proc_gen = null
var lighting_mgr = null
var sun_light : DirectionalLight = null
var pom_materials = []
var clearcoat_materials = []
var leaf_materials = []
var smoke_materials = []

func _ready():
	ps2_shader = load("res://shaders/ps2_spatial.gdshader")
	GameState.connect("reality_changed", self, "_on_reality_changed")
	_build_convent()

func _make_swap_mat(clean_tex_name, ruin_tex_name, uv_scale = 2.0):
	var mat = ShaderMaterial.new()
	mat.shader = ps2_shader
	var tc = load("res://assets/textures/" + clean_tex_name)
	var tr = load("res://assets/textures/" + ruin_tex_name)
	mat.set_shader_param("tex_clean", tc)
	mat.set_shader_param("tex_ruin", tr)
	mat.set_shader_param("reality_mix", GameState.reality_mix)
	mat.set_shader_param("uv_scale", uv_scale)
	swap_materials.append(mat)
	return mat

func _on_reality_changed(val):
	for m in swap_materials:
		m.set_shader_param("reality_mix", val)

func set_graphics_options(jitter_val, shadows_on, preset_tier = 1):
	for m in swap_materials:
		m.set_shader_param("jitter_scale", jitter_val)
	for l in room_lights:
		l.shadow_enabled = shadows_on
	if preset_tier == 0:
		prop_cull_dist = 18.0
		light_cull_dist = 16.0
	elif preset_tier == 1:
		prop_cull_dist = 28.0
		light_cull_dist = 24.0
	else:
		prop_cull_dist = 55.0
		light_cull_dist = 42.0
	if dust_particles:
		dust_particles.emitting = (preset_tier > 0)
		dust_particles.visible = (preset_tier > 0)
	var pom_steps = 2 if preset_tier == 0 else (5 if preset_tier == 1 else 8)
	for pm in pom_materials:
		if pm:
			pm.set_shader_param("pom_steps", pom_steps)
	for cm in clearcoat_materials:
		if cm:
			cm.set_shader_param("clearcoat_strength", 0.35 if preset_tier == 0 else (0.75 if preset_tier == 1 else 0.95))
	for sm in smoke_materials:
		if sm:
			sm.set_shader_param("density", 0.14 if preset_tier == 0 else (0.24 if preset_tier == 1 else 0.32))
	if opt_mgr:
		opt_mgr.set_preset(preset_tier)
	if lighting_mgr:
		lighting_mgr.apply_preset(preset_tier, shadows_on)

func _add_box(parent, pos, size, mat, has_collision = true):
	var mi = MeshInstance.new()
	var cm = CubeMesh.new()
	cm.size = size
	mi.mesh = cm
	mi.translation = pos
	mi.material_override = mat
	parent.add_child(mi)
	if has_collision:
		var sb = StaticBody.new()
		var cs = CollisionShape.new()
		var bs = BoxShape.new()
		bs.extents = size * 0.5
		cs.shape = bs
		sb.add_child(cs)
		sb.translation = pos
		parent.add_child(sb)
	return mi

func _get_cached_mat(tex_name):
	if material_cache.has(tex_name):
		return material_cache[tex_name]
	var mat = SpatialMaterial.new()
	if tex_name != "" and ResourceLoader.exists("res://assets/textures/" + tex_name):
		mat.albedo_texture = load("res://assets/textures/" + tex_name)
	material_cache[tex_name] = mat
	return mat

func _add_obj(parent, obj_name, pos, rot_y, tex_name, scale_vec = Vector3.ONE, has_collision = true):
	var mi = MeshInstance.new()
	var path = "res://assets/models/" + obj_name
	if ResourceLoader.exists(path):
		mi.mesh = load(path)
	else:
		var cm = CubeMesh.new()
		cm.size = Vector3(1, 1, 1)
		mi.mesh = cm
	mi.translation = pos
	mi.rotation_degrees.y = rot_y
	mi.scale = scale_vec
	mi.material_override = _get_cached_mat(tex_name)
	parent.add_child(mi)
	if obj_name != "agnes_habit.obj":
		cullable_props.append(mi)
	if has_collision and mi.mesh:
		var aabb = mi.mesh.get_aabb()
		if aabb.size.length() > 0.05:
			var sb = StaticBody.new()
			var cs = CollisionShape.new()
			var bs = BoxShape.new()
			bs.extents = (aabb.size * scale_vec) * 0.48
			cs.shape = bs
			cs.translation = aabb.position + aabb.size * 0.5
			sb.add_child(cs)
			sb.translation = pos
			sb.rotation_degrees.y = rot_y
			parent.add_child(sb)
	return mi

func _add_blood_decal(pos, scale_sz = 1.6):
	var mi = MeshInstance.new()
	var q = QuadMesh.new()
	q.size = Vector2(scale_sz, scale_sz)
	mi.mesh = q
	mi.translation = pos
	mi.rotation_degrees.x = -90
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	if ResourceLoader.exists("res://assets/textures/blood_splatter.png"):
		mat.albedo_texture = load("res://assets/textures/blood_splatter.png")
	mi.material_override = mat
	add_child(mi)

func _process(delta):
	cull_timer += delta
	if cull_timer >= 0.25 and player_ref:
		cull_timer = 0.0
		var ppos = player_ref.global_transform.origin
		for l in room_lights:
			l.visible = l.global_transform.origin.distance_to(ppos) < light_cull_dist
		for pr in cullable_props:
			if is_instance_valid(pr):
				pr.visible = pr.global_transform.origin.distance_to(ppos) < prop_cull_dist

func _add_interactable(id, prompt, pos, color = Color(0.9, 0.85, 0.6)):
	var script = load("res://scripts/Interactable.gd")
	var inter = StaticBody.new()
	inter.set_script(script)
	inter.interact_id = id
	inter.prompt_text = prompt
	inter.translation = pos
	inter.collision_layer = 2
	inter.collision_mask = 0

	var cs = CollisionShape.new()
	var bs = BoxShape.new()
	bs.extents = Vector3(0.55, 0.8, 0.55)
	cs.shape = bs
	cs.translation.y = 0.8
	inter.add_child(cs)

	# Floating box visual hidden for clean realistic environment

	add_child(inter)
	interactables_map[id] = inter
	return inter

func _add_light(pos, color, energy = 1.4, rng = 12.0):
	var l = OmniLight.new()
	l.translation = pos
	l.light_color = color
	l.light_energy = energy * 0.65
	l.omni_range = rng
	add_child(l)
	room_lights.append(l)
	return l

func _build_convent():
	var stone_mat = _make_swap_mat("stone_clean.png", "stone_ruin.png", 3.0)
	var floor_mat = _make_swap_mat("floor_tile_clean.png", "floor_tile_ruin.png", 6.0)
	var wood_mat = _make_swap_mat("wood_clean.png", "wood_ruin.png", 2.0)
	var grass_mat = _make_swap_mat("grass_graveyard.png", "stone_ruin.png", 6.0)
	var padded_mat = _make_swap_mat("padded_wall.png", "stone_ruin.png", 2.0)

	# 1. MAIN CHAPEL & NAVE: x=[-8, 8], z=[-16, 8] (seamless connections on all 4 sides!)
	_add_box(self, Vector3(0, -0.25, -4), Vector3(16.6, 0.5, 24.6), floor_mat)
	_add_box(self, Vector3(0, 5.2, -4), Vector3(16.6, 0.5, 24.6), wood_mat, false)
	# West wall (x=-8): doorway to Dining Hall at z=[-9, -3]
	_add_box(self, Vector3(-8, 2.5, -12.5), Vector3(0.6, 5, 7.0), stone_mat)
	_add_box(self, Vector3(-8, 2.5, 2.5), Vector3(0.6, 5, 11.0), stone_mat)
	_add_box(self, Vector3(-8, 4.2, -6), Vector3(0.6, 1.6, 6.0), stone_mat) # doorway lintel
	# East wall (x=8): doorway to Cloister at z=[-8, -2]
	_add_box(self, Vector3(8, 2.5, -12), Vector3(0.6, 5, 8.0), stone_mat)
	_add_box(self, Vector3(8, 2.5, 3), Vector3(0.6, 5, 10.0), stone_mat)
	_add_box(self, Vector3(8, 4.2, -5), Vector3(0.6, 1.6, 6.0), stone_mat) # doorway lintel
	# North wall (z=-16): doorway to Bell Tower/Sacristy at x=[-2.5, 2.5]
	_add_box(self, Vector3(-5.25, 2.5, -16), Vector3(5.5, 5, 0.6), stone_mat)
	_add_box(self, Vector3(5.25, 2.5, -16), Vector3(5.5, 5, 0.6), stone_mat)
	_add_box(self, Vector3(0, 4.2, -16), Vector3(5.0, 1.6, 0.6), stone_mat)
	# South wall (z=8): doorway to Graveyard at x=[-2.5, 2.5]
	_add_box(self, Vector3(-5.25, 2.5, 8), Vector3(5.5, 5, 0.6), stone_mat)
	_add_box(self, Vector3(5.25, 2.5, 8), Vector3(5.5, 5, 0.6), stone_mat)
	_add_box(self, Vector3(0, 4.2, 8), Vector3(5.0, 1.6, 0.6), stone_mat)

	# Stained glass high above the North archway
	var sg_mat = SpatialMaterial.new()
	sg_mat.albedo_texture = load("res://assets/textures/stained_glass.png")
	sg_mat.flags_unshaded = true
	_add_box(self, Vector3(0, 4.1, -15.65), Vector3(2.8, 1.6, 0.15), sg_mat, false)

	for z in [-2, -5, -8]:
		_add_obj(self, "pew.obj", Vector3(-3.2, 0, z), 0, "wood_clean.png")
		_add_obj(self, "pew.obj", Vector3(3.2, 0, z), 0, "wood_clean.png")
	_add_obj(self, "altar.obj", Vector3(0, 0, -11.5), 0, "stone_clean.png")
	_add_light(Vector3(0, 3.8, -10), Color(1.0, 0.85, 0.65), 1.6, 15.0)
	_add_light(Vector3(0, 3.8, 0), Color(0.85, 0.78, 0.65), 1.2, 14.0)

	# 2. DINING HALL: x=[-22, -8], z=[-16, 2] (shares x=-8 with Chapel, z=2 with Kitchen!)
	_add_box(self, Vector3(-15, -0.25, -7), Vector3(14.6, 0.5, 18.6), floor_mat)
	_add_box(self, Vector3(-15, 5.2, -7), Vector3(14.6, 0.5, 18.6), wood_mat, false)
	_add_box(self, Vector3(-22, 2.5, -7), Vector3(0.6, 5, 18.6), stone_mat)
	_add_box(self, Vector3(-15, 2.5, -16), Vector3(14.6, 5, 0.6), stone_mat)
	# Partition between Dining Hall & Kitchen at z=2 with doorway at x=[-18, -14]
	_add_box(self, Vector3(-20, 2.5, 2), Vector3(4.0, 5, 0.6), stone_mat)
	_add_box(self, Vector3(-11, 2.5, 2), Vector3(6.0, 5, 0.6), stone_mat)
	_add_box(self, Vector3(-16, 4.2, 2), Vector3(4.0, 1.6, 0.6), stone_mat)

	_add_obj(self, "dining_table.obj", Vector3(-16, 0, -6), 0, "wood_clean.png")
	_add_light(Vector3(-15, 3.5, -6), Color(1.0, 0.8, 0.55), 1.5, 14.0)
	family_figures.append(_add_obj(self, "family_thomas.obj", Vector3(-17.2, 0, -7.1), 0, "padded_wall.png"))
	family_figures.append(_add_obj(self, "family_lily.obj", Vector3(-16.0, 0, -7.1), 0, "padded_wall.png"))
	family_figures.append(_add_obj(self, "family_samuel.obj", Vector3(-14.8, 0, -7.1), 0, "padded_wall.png"))

	# 3. CLOISTER & NURSERY: x=[8, 26], z=[-16, 2] (shares x=8 with Chapel, z=2 with Infirmary!)
	_add_box(self, Vector3(17, -0.25, -7), Vector3(18.6, 0.5, 18.6), floor_mat)
	_add_box(self, Vector3(17, 5.2, -7), Vector3(18.6, 0.5, 18.6), wood_mat, false)
	_add_box(self, Vector3(26, 2.5, -7), Vector3(0.6, 5, 18.6), stone_mat)
	_add_box(self, Vector3(17, 2.5, -16), Vector3(18.6, 5, 0.6), stone_mat)
	# Partition between Cloister & Infirmary at z=2 with doorway at x=[14, 18]
	_add_box(self, Vector3(11, 2.5, 2), Vector3(6.0, 5, 0.6), stone_mat)
	_add_box(self, Vector3(22, 2.5, 2), Vector3(8.0, 5, 0.6), stone_mat)
	_add_box(self, Vector3(16, 4.2, 2), Vector3(4.0, 1.6, 0.6), stone_mat)
	_add_light(Vector3(16, 3.5, -5), Color(0.85, 0.88, 1.0), 1.3, 13.0)

	# 4. KITCHEN & COLD STORAGE: x=[-26, -8], z=[2, 16]
	_add_box(self, Vector3(-17, -0.25, 9), Vector3(18.6, 0.5, 14.6), floor_mat)
	_add_box(self, Vector3(-17, 5.2, 9), Vector3(18.6, 0.5, 14.6), wood_mat, false)
	_add_box(self, Vector3(-26, 2.5, 9), Vector3(0.6, 5, 14.6), stone_mat)
	_add_box(self, Vector3(-17, 2.5, 16), Vector3(18.6, 5, 0.6), stone_mat)
	_add_box(self, Vector3(-24, 2.5, 2), Vector3(4.6, 5, 0.6), stone_mat)
	_add_light(Vector3(-16, 3.5, 9), Color(0.95, 0.75, 0.55), 1.3, 13.0)

	# 5. INFIRMARY & OPERATING ROOM: x=[8, 26], z=[2, 16]
	_add_box(self, Vector3(17, -0.25, 9), Vector3(18.6, 0.5, 14.6), padded_mat)
	_add_box(self, Vector3(17, 5.2, 9), Vector3(18.6, 0.5, 14.6), padded_mat, false)
	_add_box(self, Vector3(26, 2.5, 9), Vector3(0.6, 5, 14.6), padded_mat)
	_add_box(self, Vector3(17, 2.5, 16), Vector3(18.6, 5, 0.6), padded_mat)
	_add_obj(self, "hospital_bed.obj", Vector3(15, 0, 11), 0, "padded_wall.png")
	_add_obj(self, "hospital_bed.obj", Vector3(23, 0, 10), 90, "padded_wall.png")
	_add_light(Vector3(18, 3.6, 9), Color(0.75, 0.95, 0.90), 1.4, 13.0)

	# 6. RITUAL STONE WALKWAY (z=[8, 22]) -> DISTANT GRAVEYARD & CRYPT (z=[22, 52])
	_add_box(self, Vector3(0, -0.25, 15), Vector3(8.0, 0.5, 14.6), floor_mat) # Stone ritual path
	_add_box(self, Vector3(-4.0, 1.5, 15), Vector3(0.5, 3.0, 14.6), stone_mat)
	_add_box(self, Vector3(4.0, 1.5, 15), Vector3(0.5, 3.0, 14.6), stone_mat)
	_add_light(Vector3(0, 3.2, 15), Color(0.85, 0.72, 0.45), 1.1, 11.0)

	_add_box(self, Vector3(0, -0.25, 37), Vector3(22.6, 0.5, 30.6), grass_mat)
	_add_box(self, Vector3(-11, 2.0, 37), Vector3(0.6, 4, 30.6), stone_mat)
	_add_box(self, Vector3(11, 2.0, 37), Vector3(0.6, 4, 30.6), stone_mat)
	_add_box(self, Vector3(0, 2.0, 52), Vector3(22.6, 4, 0.6), stone_mat)
	_add_box(self, Vector3(-7.5, 2.0, 22), Vector3(7.6, 4, 0.6), stone_mat)
	_add_box(self, Vector3(7.5, 2.0, 22), Vector3(7.6, 4, 0.6), stone_mat)
	for gx in [-4, 0, 4]:
		_add_obj(self, "grave_cross.obj", Vector3(gx, 0, 39), 0, "grave_stone.png")
	_add_light(Vector3(0, 4.5, 38), Color(0.55, 0.65, 0.85), 1.0, 20.0)

	# 7. NORTH WING (BELL TOWER, SACRISTY, CONFESSIONAL): x=[-11, 11], z=[-26, -16]
	_add_box(self, Vector3(0, -0.25, -21), Vector3(22.6, 0.5, 10.6), floor_mat)
	_add_box(self, Vector3(0, 6.2, -21), Vector3(22.6, 0.5, 10.6), wood_mat, false)
	_add_box(self, Vector3(0, 3.0, -26), Vector3(22.6, 6, 0.6), stone_mat)
	_add_box(self, Vector3(-11, 3.0, -21), Vector3(0.6, 6, 10.6), stone_mat)
	_add_box(self, Vector3(11, 3.0, -21), Vector3(0.6, 6, 10.6), stone_mat)
	_add_box(self, Vector3(-9.5, 3.0, -16), Vector3(3.6, 6, 0.6), stone_mat)
	_add_box(self, Vector3(9.5, 3.0, -16), Vector3(3.6, 6, 0.6), stone_mat)
	_add_light(Vector3(0, 4.5, -21), Color(0.85, 0.65, 0.55), 1.3, 14.0)


	# EXTRA ARCHITECTURAL & REALISTIC PROPS
	# Gothic pillars lining the Chapel nave
	for pz in [-2, -6, -10, -14]:
		_add_obj(self, "gothic_pillar.obj", Vector3(-5.4, 0, pz), 0, "stone_clean.png")
		_add_obj(self, "gothic_pillar.obj", Vector3(5.4, 0, pz), 0, "stone_clean.png")

	# Standing candelabras with warm light
	for cx in [-2.6, 2.6]:
		_add_obj(self, "candelabra.obj", Vector3(cx, 0, -11.5), 0, "wood_clean.png")
		_add_light(Vector3(cx, 2.0, -11.5), Color(1.0, 0.72, 0.38), 1.1, 7.0)
	for cx in [-4.0, 4.0]:
		_add_obj(self, "candelabra.obj", Vector3(cx, 0, 2.0), 0, "wood_clean.png")
		_add_light(Vector3(cx, 2.0, 2.0), Color(1.0, 0.72, 0.38), 0.9, 6.5)

	# Dining chairs around the table
	for chx in [-17.2, -16.0, -14.8]:
		_add_obj(self, "chair.obj", Vector3(chx, 0, -7.0), 0, "wood_clean.png")
		_add_obj(self, "chair.obj", Vector3(chx, 0, -5.0), 180, "wood_clean.png")

	# Nursery cribs in East Nursery
	for cz in [-7.5, -4.5, -1.5]:
		_add_obj(self, "crib.obj", Vector3(23.5, 0, cz), 90, "wood_clean.png")

	# Dead weeping willow & extra graves in South Graveyard
	_add_obj(self, "willow_tree.obj", Vector3(0, 0, 43.5), 0, "wood_ruin.png")
	for gz in [28, 33, 38, 43]:
		_add_obj(self, "grave_cross.obj", Vector3(-7.0, 0, gz), 0, "grave_stone.png")
		_add_obj(self, "grave_cross.obj", Vector3(7.0, 0, gz), 0, "grave_stone.png")

	# Title screen Nun silhouette facing the stained glass altar
	title_nun = _add_obj(self, "agnes_habit.obj", Vector3(0, 0, -4.5), 180, "nun_habit.png", Vector3.ONE, false)
	title_nun.visible = true


	# Vaulted Ceiling Meshes across all indoor wings
	for cz in [-12, -4, 4]:
		_add_obj(self, "vaulted_ceiling.obj", Vector3(-4, 4.75, cz), 0, "wood_clean.png", Vector3.ONE, false)
		_add_obj(self, "vaulted_ceiling.obj", Vector3(4, 4.75, cz), 0, "wood_clean.png", Vector3.ONE, false)
	for cz in [-12, -4]:
		_add_obj(self, "vaulted_ceiling.obj", Vector3(-15, 4.75, cz), 0, "wood_clean.png", Vector3.ONE, false)
		_add_obj(self, "vaulted_ceiling.obj", Vector3(14, 4.75, cz), 0, "wood_clean.png", Vector3.ONE, false)
		_add_obj(self, "vaulted_ceiling.obj", Vector3(22, 4.75, cz), 0, "wood_clean.png", Vector3.ONE, false)
	_add_obj(self, "vaulted_ceiling.obj", Vector3(-16, 4.75, 9), 0, "wood_clean.png", Vector3.ONE, false)
	_add_obj(self, "vaulted_ceiling.obj", Vector3(16, 4.75, 9), 0, "padded_wall.png", Vector3.ONE, false)
	_add_obj(self, "vaulted_ceiling.obj", Vector3(0, 5.75, -21), 0, "wood_clean.png", Vector3.ONE, false)

	# Cupboards, Side Tables, and Kitchen Counters
	_add_obj(self, "cupboard.obj", Vector3(-21.2, 0, -10), 90, "wood_clean.png")
	_add_obj(self, "cupboard.obj", Vector3(-21.2, 0, -3), 90, "wood_clean.png")
	_add_obj(self, "cupboard.obj", Vector3(12, 0, -15.2), 0, "wood_clean.png")
	_add_obj(self, "cupboard.obj", Vector3(25.2, 0, 6), -90, "wood_clean.png")
	_add_obj(self, "cupboard.obj", Vector3(-10.2, 0, -21), 90, "wood_clean.png")
	_add_obj(self, "side_table.obj", Vector3(13, 0, -7), 0, "wood_clean.png")
	_add_obj(self, "side_table.obj", Vector3(17, 0, -4), 0, "wood_clean.png")
	_add_obj(self, "side_table.obj", Vector3(20, 0, 12), 0, "wood_clean.png")
	_add_obj(self, "kitchen_counter.obj", Vector3(-16, 0, 14.5), 0, "wood_clean.png")
	_add_obj(self, "kitchen_counter.obj", Vector3(-22, 0, 14.5), 0, "wood_clean.png")

	# Horror Blood Decals
	_add_blood_decal(Vector3(0, 0.02, -10.5), 1.8)
	_add_blood_decal(Vector3(-24, 0.02, 10), 2.1)
	_add_blood_decal(Vector3(24, 0.02, 11), 2.0)
	_add_blood_decal(Vector3(-16, 0.02, -4.5), 1.6)


	# EXTRA REALISTIC DETAILS: Chandeliers, Open Bibles, Cooking Pots, Medical Carts, Iron Fencing & Dust Motes
	for chz in [-8, 0]:
		_add_obj(self, "chandelier.obj", Vector3(0, 3.85, chz), 0, "wood_ruin.png", Vector3.ONE, false)
		_add_light(Vector3(0, 3.6, chz), Color(1.0, 0.80, 0.48), 1.0, 10.0)
	_add_obj(self, "chandelier.obj", Vector3(-16, 3.85, -6), 0, "wood_ruin.png", Vector3.ONE, false)

	_add_obj(self, "bible_book.obj", Vector3(0, 1.22, -11.5), 0, "padded_wall.png", Vector3.ONE, false)
	_add_obj(self, "bible_book.obj", Vector3(-3.2, 0.50, -5.0), 15, "padded_wall.png", Vector3.ONE, false)
	_add_obj(self, "cooking_pot.obj", Vector3(-16, 0.98, 14.5), 0, "grave_stone.png")
	_add_obj(self, "cooking_pot.obj", Vector3(-16, 0.0, 11.0), 0, "grave_stone.png")
	_add_obj(self, "medical_cart.obj", Vector3(22, 0, 13.5), 0, "padded_wall.png")
	_add_obj(self, "medical_cart.obj", Vector3(13, 0, 13.5), 90, "padded_wall.png")

	for fz in [25, 30, 35, 40, 45, 50]:
		_add_obj(self, "iron_fence.obj", Vector3(-10.2, 0, fz), 90, "wood_ruin.png")
		_add_obj(self, "iron_fence.obj", Vector3(10.2, 0, fz), 90, "wood_ruin.png")

	# Atmospheric drifting dust motes in chapel light
	var dust = CPUParticles.new()
	dust_particles = dust
	dust.amount = 64
	dust.lifetime = 5.0
	dust.emission_shape = CPUParticles.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(7, 2.5, 11)
	dust.gravity = Vector3(0, -0.05, 0)
	dust.initial_velocity = 0.15
	var pm = SpatialMaterial.new()
	pm.flags_unshaded = true
	pm.albedo_color = Color(1.0, 0.92, 0.72, 0.45)
	pm.flags_transparent = true
	var qm = QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	dust.mesh = qm
	dust.material_override = pm
	dust.translation = Vector3(0, 2.5, -4)
	add_child(dust)


	# SEARCHABLE ROOM DETAIL HINTS (Every room has extra environmental clues!)
	_add_interactable("clue_pew_hymnal", "[Left Click] Inspect Torn Hymnal", Vector3(-3.2, 0, -5.0))
	_add_interactable("clue_candle_stand", "[Left Click] Examine Votive Candles", Vector3(4.0, 0, 2.0))
	_add_interactable("clue_table_plates", "[Left Click] Inspect Dinner Plates", Vector3(-16.0, 0, -6.0))
	_add_interactable("clue_cupboard_linens", "[Left Click] Search Dining Cupboard", Vector3(-21.0, 0, -10.0))
	_add_interactable("clue_cloister_ledger", "[Left Click] Read Nurse Shift Roster (Hint)", Vector3(13.0, 0, -7.0))
	_add_interactable("clue_nursery_crib", "[Left Click] Inspect Nursery Crib Rail", Vector3(23.5, 0, -4.5))
	_add_interactable("clue_kitchen_bottles", "[Left Click] Check Pharmacy Shelf (Hint)", Vector3(-22.0, 0, 14.5))
	_add_interactable("clue_cold_pans", "[Left Click] Inspect Fallen Pans", Vector3(-24.0, 0, 12.0))
	_add_interactable("clue_grave_dates", "[Left Click] Read Mossy Grave Ledger (Hint)", Vector3(-4.0, 0, 39.0))
	_add_interactable("clue_willow_ribbon", "[Left Click] Examine Ribbon on Willow", Vector3(0.0, 0, 43.5))
	_add_interactable("clue_infirmary_restraints", "[Left Click] Inspect Bed Restraints (Hint)", Vector3(15.0, 0, 11.0))
	_add_interactable("clue_medical_tray", "[Left Click] Search Medical Cart", Vector3(22.0, 0, 13.5))
	_add_interactable("clue_sacristy_robe", "[Left Click] Search Sacristy Cupboard", Vector3(-10.0, 0, -21.0))


	# SUNLIGHT (DirectionalLight)
	var sun = DirectionalLight.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.84, 0.66)
	sun.light_energy = 0.38
	add_child(sun)

	# FULL CHURCH EXTERIOR STRUCTURE (Pitched Roofs, Steeple, Spire & Buttresses)
	# Pitched Gable Roof over Main Nave (left & right slopes)
	var roof_l = _add_box(self, Vector3(-4.2, 6.8, -4), Vector3(9.4, 0.45, 25.0), stone_mat, false)
	roof_l.rotation_degrees.z = 24
	var roof_r = _add_box(self, Vector3(4.2, 6.8, -4), Vector3(9.4, 0.45, 25.0), stone_mat, false)
	roof_r.rotation_degrees.z = -24

	# Exterior Stone Buttresses along South & Graveyard walls
	for bx in [-7.5, -3.5, 3.5, 7.5]:
		_add_box(self, Vector3(bx, 2.5, 8.5), Vector3(0.9, 5.0, 1.0), stone_mat)

	# Tall Bell Tower Steeple rising above North Wing (z=-21)
	_add_box(self, Vector3(0, 11.5, -21), Vector3(8.5, 11.0, 8.5), stone_mat, false)
	# Pointed Steeple Spire
	var spire = MeshInstance.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 4.6
	cyl.height = 8.0
	cyl.radial_segments = 4
	spire.mesh = cyl
	spire.translation = Vector3(0, 21.0, -21)
	spire.rotation_degrees.y = 45
	spire.material_override = stone_mat
	add_child(spire)

	# Hanging Bronze Church Bell inside Bell Tower
	var bell = MeshInstance.new()
	var bcyl = CylinderMesh.new()
	bcyl.top_radius = 0.4
	bcyl.bottom_radius = 0.85
	bcyl.height = 1.1
	bell.mesh = bcyl
	bell.translation = Vector3(0, 4.4, -21)
	bell.material_override = _get_cached_mat("wood_clean.png")
	add_child(bell)


	# FLOOR DETAILING (Crimson Nave Carpet Runner & Stone Border Trim)
	var carpet_mat = SpatialMaterial.new()
	carpet_mat.albedo_color = Color(0.38, 0.06, 0.08)
	carpet_mat.params_diffuse_mode = SpatialMaterial.DIFFUSE_TOON
	_add_box(self, Vector3(0, 0.015, -2.0), Vector3(2.2, 0.03, 17.5), carpet_mat, false)
	var trim_mat = SpatialMaterial.new()
	trim_mat.albedo_color = Color(0.75, 0.62, 0.28)
	_add_box(self, Vector3(-1.12, 0.018, -2.0), Vector3(0.08, 0.03, 17.5), trim_mat, false)
	_add_box(self, Vector3(1.12, 0.018, -2.0), Vector3(0.08, 0.03, 17.5), trim_mat, false)

	# HANGING CANDLES in Chapel, Dining Hall & Cloister
	for hcz in [-11, -5, 1]:
		_add_obj(self, "hanging_candle.obj", Vector3(-3.2, 3.6, hcz), 0, "wood_ruin.png", Vector3.ONE, false)
		_add_obj(self, "hanging_candle.obj", Vector3(3.2, 3.6, hcz), 0, "wood_ruin.png", Vector3.ONE, false)
		_add_light(Vector3(-3.2, 3.4, hcz), Color(1.0, 0.78, 0.42), 0.75, 7.5)
		_add_light(Vector3(3.2, 3.4, hcz), Color(1.0, 0.78, 0.42), 0.75, 7.5)
	_add_obj(self, "hanging_candle.obj", Vector3(16, 3.6, -5), 0, "wood_ruin.png", Vector3.ONE, false)
	_add_light(Vector3(16, 3.4, -5), Color(1.0, 0.78, 0.42), 0.8, 8.0)


	# REFERENCE-MATCHED CHURCH INTERIOR & EXTERIOR DETAILS
	# 1. Chapel Nave: Gothic arches & side stained-glass moonlight windows
	for az in [-2, -8, -14]:
		_add_obj(self, "gothic_arch.obj", Vector3(0, 0, az), 0, "stone_clean.png", Vector3.ONE, false)
	for wz in [-12, 2]:
		_add_box(self, Vector3(-7.65, 2.8, wz), Vector3(0.12, 2.8, 1.8), sg_mat, false)
		_add_box(self, Vector3(7.65, 2.8, wz), Vector3(0.12, 2.8, 1.8), sg_mat, false)

	# 2. Clara's Cloister Room: Bed, Nightstand, Music Box & Wall Medication Chart
	_add_obj(self, "hospital_bed.obj", Vector3(11.5, 0, -7.5), 90, "wood_clean.png")
	_add_obj(self, "wooden_crate.obj", Vector3(17.0, 0.75, -4.0), 0, "wood_clean.png", Vector3(0.45, 0.35, 0.35), false)
	_add_box(self, Vector3(14.0, 1.8, -9.6), Vector3(0.55, 0.72, 0.06), _get_cached_mat("padded_wall.png"), false)

	# 3. Kitchen & Pharmacy: Haloperidol & Sedatives Cabinets + Wall Crucifix
	_add_obj(self, "pharmacy_cabinet.obj", Vector3(-11.0, 0, 15.2), 180, "wood_clean.png")
	_add_obj(self, "pharmacy_cabinet.obj", Vector3(-13.2, 0, 15.2), 180, "wood_clean.png")
	_add_obj(self, "wall_crucifix.obj", Vector3(-25.5, 2.3, 10.0), 90, "wood_ruin.png", Vector3.ONE, false)

	# 4. Infirmary & Evangeline's Office: Fluorescent Light, Safe, Tape Recorder, Crucifix, Mirror
	_add_obj(self, "fluorescent_light.obj", Vector3(18.0, 4.7, 10.0), 0, "padded_wall.png", Vector3.ONE, false)
	_add_obj(self, "office_safe.obj", Vector3(20.0, 0, 12.0), 180, "grave_stone.png")
	_add_obj(self, "tape_recorder.obj", Vector3(20.0, 0.76, 12.0), 0, "wood_ruin.png", Vector3.ONE, false)
	_add_obj(self, "wall_crucifix.obj", Vector3(15.0, 2.3, 15.5), 180, "wood_ruin.png", Vector3.ONE, false)
	_add_box(self, Vector3(25.6, 1.7, 12.0), Vector3(0.08, 1.2, 0.9), _get_cached_mat("padded_wall.png"), false)

	# 5. Sacristy / Beatrice's Study: Wall Crucifix, Desk Ledgers, Newspaper
	_add_obj(self, "wall_crucifix.obj", Vector3(-7.0, 2.4, -25.5), 0, "wood_ruin.png", Vector3.ONE, false)
	_add_obj(self, "side_table.obj", Vector3(-7.0, 0, -21.0), 0, "wood_clean.png")
	_add_obj(self, "bible_book.obj", Vector3(-7.0, 0.76, -21.0), 10, "padded_wall.png", Vector3.ONE, false)

	# 6. Groundskeeper Shed Crates & Mausoleum Crypt + Stepped Tombstones + Crows
	_add_obj(self, "wooden_crate.obj", Vector3(-3.2, 0, 20.5), 15, "wood_clean.png")
	_add_obj(self, "wooden_crate.obj", Vector3(-3.2, 0.70, 20.5), -10, "wood_clean.png")
	_add_obj(self, "mausoleum_crypt.obj", Vector3(-7.5, 0, 47.0), 45, "grave_stone.png")
	for tx in [-6.5, -3.5]:
		for tz in [26, 30, 34]:
			_add_obj(self, "stepped_tombstone.obj", Vector3(tx, 0, tz), 0, "grave_stone.png")
	for cpos in [Vector3(-3, 5.5, 32), Vector3(2, 6.2, 36), Vector3(-1, 5.8, 41), Vector3(4, 6.5, 44)]:
		_add_obj(self, "crow_bird.obj", cpos, 25, "nun_habit.png", Vector3.ONE, false)


	# HINTED INTERACTIVE FURNITURE & PROPS
	_add_obj(self, "music_box.obj", Vector3(17.0, 0.76, -4.0), 0, "wood_clean.png", Vector3.ONE, false)
	_add_obj(self, "diary_book.obj", Vector3(-19.0, 0.96, 8.0), 15, "padded_wall.png", Vector3.ONE, false)
	_add_obj(self, "side_table.obj", Vector3(-19.0, 0.0, 8.0), 0, "wood_clean.png")
	_add_obj(self, "candlestick_trio.obj", Vector3(-6.2, 0.0, 45.2), 45, "wood_clean.png", Vector3.ONE, false)
	_add_obj(self, "patient_file.obj", Vector3(20.0, 0.76, 12.0), -10, "padded_wall.png", Vector3.ONE, false)
	_add_obj(self, "confessional_booth.obj", Vector3(9.6, 0.0, -24.6), -45, "wood_clean.png")
	_add_obj(self, "scorched_toy.obj", Vector3(0.0, 0.0, -23.0), 0, "wood_ruin.png", Vector3.ONE, false)


	# COLD STORAGE FROZEN ICE IN EVERY CORNER OF THE ROOM
	var ice_mat = SpatialMaterial.new()
	ice_mat.albedo_texture = load("res://assets/textures/ice_crystal.png")
	ice_mat.albedo_color = Color(0.85, 0.96, 1.0, 0.88)
	ice_mat.flags_transparent = true
	ice_mat.roughness = 0.15
	ice_mat.metallic = 0.1
	for ic_pos in [Vector3(-25.0, 0, 3.0), Vector3(-25.0, 0, 15.0), Vector3(-18.5, 0, 3.0), Vector3(-18.5, 0, 15.0)]:
		var ic = _add_obj(self, "ice_cluster.obj", ic_pos, 35, "ice_crystal.png", Vector3(0.85, 0.9, 0.85))
		ic.material_override = ice_mat

	# APOTHECARY SCALE (Day 2 Extended Script Puzzle 1)
	_add_obj(self, "apothecary_scale.obj", Vector3(-14.0, 0.95, 14.5), 0, "wood_clean.png", Vector3.ONE, false)
	_add_interactable("day2_scale", "[Left Click] Balance Apothecary Scale (2g, 5g, 10g)", Vector3(-14.0, 0, 14.5), Color(0.85, 0.72, 0.3))


	# NORTH WING CLUE ASSETS (Newspaper on Sacristy desk, Tape Recorder at Confessional corner, Hospital Gown in Sacristy Cupboard)
	_add_box(self, Vector3(-7.0, 0.77, -21.4), Vector3(0.45, 0.02, 0.36), _get_cached_mat("clue_newspaper.png"), false)
	_add_obj(self, "tape_recorder.obj", Vector3(8.4, 0.0, -23.4), -45, "wood_ruin.png", Vector3.ONE, false)
	_add_obj(self, "agnes_patient.obj", Vector3(-9.6, 0.0, -21.0), 90, "padded_wall.png", Vector3(0.75, 0.75, 0.75), false)


	# STRUCTURE REFINEMENTS: Seal Kitchen/Infirmary outer walls & add interior room partitions with doorways
	_add_box(self, Vector3(-8.0, 2.5, 12.0), Vector3(0.6, 5.0, 8.6), stone_mat)
	_add_box(self, Vector3(8.0, 2.5, 12.0), Vector3(0.6, 5.0, 8.6), padded_mat)

	# Partition: Kitchen / Cold Storage at x=-18 (doorway at z=7..11)
	_add_box(self, Vector3(-18.0, 2.5, 4.5), Vector3(0.5, 5.0, 5.0), stone_mat)
	_add_box(self, Vector3(-18.0, 2.5, 13.5), Vector3(0.5, 5.0, 5.0), stone_mat)
	_add_box(self, Vector3(-18.0, 4.2, 9.0), Vector3(0.5, 1.6, 4.0), stone_mat)

	# Partition: Cloister / Nursery at x=20 (doorway at z=-6..-2)
	_add_box(self, Vector3(20.0, 2.5, -11.0), Vector3(0.5, 5.0, 10.0), stone_mat)
	_add_box(self, Vector3(20.0, 2.5, 0.0), Vector3(0.5, 5.0, 4.0), stone_mat)
	_add_box(self, Vector3(20.0, 4.2, -4.0), Vector3(0.5, 1.6, 4.0), stone_mat)

	# Partition: Infirmary / Operating Room at x=21 (doorway at z=8..12)
	_add_box(self, Vector3(21.0, 2.5, 5.0), Vector3(0.5, 5.0, 6.0), padded_mat)
	_add_box(self, Vector3(21.0, 2.5, 14.0), Vector3(0.5, 5.0, 4.0), padded_mat)
	_add_box(self, Vector3(21.0, 4.2, 10.0), Vector3(0.5, 1.6, 4.0), padded_mat)

	# Extended Script Props: Baptismal Font, East Wing Fuse Box, Graveyard Tool Shed
	_add_obj(self, "baptismal_font.obj", Vector3(2.8, 0.0, 4.2), 0, "stone_clean.png")
	_add_obj(self, "fuse_box.obj", Vector3(8.5, 1.5, 14.0), 90, "grave_stone.png", Vector3.ONE, false)
	_add_obj(self, "tool_shed.obj", Vector3(7.5, 0.0, 47.0), -30, "wood_ruin.png")


	# LAYERED 3D GROUND FOG (Drifting mist particles in Graveyard & Nave)
	for fog_pos in [Vector3(0, 0.8, 36), Vector3(0, 0.8, 16), Vector3(0, 0.7, -4)]:
		var fog_p = CPUParticles.new()
		fog_p.amount = 28
		fog_p.lifetime = 6.0
		fog_p.emission_shape = CPUParticles.EMISSION_SHAPE_BOX
		fog_p.emission_box_extents = Vector3(8.5, 0.6, 10.0)
		fog_p.gravity = Vector3(0.08, 0.01, 0.04)
		fog_p.initial_velocity = 0.25
		var fq = QuadMesh.new()
		fq.size = Vector2(2.8, 1.4)
		fog_p.mesh = fq
		var fm = SpatialMaterial.new()
		fm.flags_unshaded = true
		fm.flags_transparent = true
		fm.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
		fm.albedo_color = Color(0.72, 0.74, 0.78, 0.14)
		fog_p.material_override = fm
		fog_p.translation = fog_pos
		add_child(fog_p)

	# DORMITORY CELLS 1-6 IN CLOISTER (North wall alcoves)
	for cx in [11, 14, 17, 20, 23]:
		_add_box(self, Vector3(cx, 2.5, -13.5), Vector3(0.3, 5.0, 4.5), stone_mat)

	# BASEMENT BOILER ROOM (y=-4.0) & WALKABLE RAMP FROM INFIRMARY
	_add_box(self, Vector3(17, -4.25, 9), Vector3(14.0, 0.5, 12.0), stone_mat)
	_add_box(self, Vector3(10, -2.0, 9), Vector3(0.5, 4.5, 12.0), stone_mat)
	_add_box(self, Vector3(24, -2.0, 9), Vector3(0.5, 4.5, 12.0), stone_mat)
	_add_box(self, Vector3(17, -2.0, 15), Vector3(14.0, 4.5, 0.5), stone_mat)
	var ramp = _add_box(self, Vector3(23.5, -2.0, 5.5), Vector3(2.2, 0.4, 8.5), wood_mat)
	ramp.rotation_degrees.x = 28.0
	_add_light(Vector3(17, -1.2, 9), Color(1.0, 0.45, 0.2), 1.1, 12.0)

	# EXTRA EXTENDED SCRIPT INTERACTABLES
	_add_interactable("prologue_font", "[Left Click] Inspect Baptismal Font (Ash)", Vector3(2.8, 0, 4.2))
	_add_interactable("day1_cell6", "[Left Click] Inspect Padlocked Cell 6", Vector3(24.5, 0, -13.0))
	_add_interactable("day3_shed", "[Left Click] Repair Tool Shed Generator", Vector3(7.5, 0, 47.0))
	_add_interactable("day4_fuses", "[Left Click] Route East Wing Fuse Box", Vector3(8.5, 0, 14.0))

	# INTERACTABLES
	_add_interactable("prologue_altar", "[Left Click] Inspect Altar", Vector3(0, 0, -10.5), Color(0.8, 0.2, 0.2))
	_add_interactable("prologue_table", "[Left Click] Sit at Dining Table", Vector3(-16, 0, -4.5), Color(0.9, 0.9, 0.7))

	_add_interactable("day1_chart", "[Left Click] Read Clara's Medication Chart", Vector3(14, 0, -7), Color(0.9, 0.9, 0.8))
	_add_interactable("day1_musicbox", "[Left Click] Open Locked Music Box", Vector3(17, 0, -4), Color(0.85, 0.65, 0.25))
	_add_interactable("day1_drawing", "[Left Click] Examine Child's Drawing (Nursery)", Vector3(23, 0, -4), Color(0.95, 0.9, 0.75))

	_add_interactable("day2_stew", "[Left Click] 'Purify' the Stew Pot", Vector3(-16, 0, 11), Color(0.4, 0.7, 0.35))
	_add_interactable("day2_diary", "[Left Click] Read Dorothea's Diary", Vector3(-19, 0, 8), Color(0.75, 0.55, 0.35))

	_add_interactable("day3_graves", "[Left Click] Read the Three Small Graves", Vector3(0, 0, 38.0), Color(0.7, 0.7, 0.75))
	_add_interactable("day3_crypt", "[Left Click] Place Candles at Crypt", Vector3(-6.2, 0, 45.2), Color(0.95, 0.8, 0.35))

	_add_interactable("day4_cell", "[Left Click] Inspect Padded Cell Wall", Vector3(15, 0, 12.5), Color(0.9, 0.85, 0.85))
	_add_interactable("day4_safe", "[Left Click] Open Evangeline's Safe (101406)", Vector3(20, 0, 12), Color(0.45, 0.45, 0.5))
	_add_interactable("day4_mirror", "[Left Click] Look in Operating Room Mirror", Vector3(24, 0, 12), Color(0.75, 0.85, 0.95))

	_add_interactable("day5_sacristy", "[Left Click] Unlock Sacristy (Newspaper)", Vector3(-7, 0, -21), Color(0.85, 0.8, 0.65))
	_add_interactable("day5_confessional", "[Left Click] Unlock Confessional (Tape)", Vector3(9.0, 0, -23.8), Color(0.65, 0.45, 0.35))
	_add_interactable("day5_toys", "[Left Click] Inspect Bell Tower Toys", Vector3(0, 0, -23), Color(0.75, 0.35, 0.35))

	_add_interactable("finale_table", "[Left Click] Approach the Last Supper", Vector3(-16, 0, -4.5), Color(0.9, 0.15, 0.15))

func set_family_visible(vis):
	for f in family_figures:
		f.visible = vis

func highlight_objective(interact_id):
	for k in interactables_map:
		var node = interactables_map[k]
		if node.is_in_group("current_objective"):
			node.remove_from_group("current_objective")
	if interactables_map.has(interact_id):
		interactables_map[interact_id].add_to_group("current_objective")
		GameState.active_target_pos = interactables_map[interact_id].global_transform.origin + Vector3(0, 1.2, 0)


func setup_runtime_systems(cam_node):
	if opt_mgr != null:
		return
	var opt_script = load("res://scripts/OptimizationManager.gd")
	opt_mgr = Node.new()
	opt_mgr.set_script(opt_script)
	add_child(opt_mgr)
	opt_mgr.setup(self, cam_node)

	var proc_script = load("res://scripts/ProceduralWorldGen.gd")
	proc_gen = Node.new()
	proc_gen.set_script(proc_script)
	add_child(proc_gen)
	var mats = proc_gen.populate_world(self, opt_mgr, 1967)
	if mats:
		pom_materials = mats.get("pom_materials", [])
		clearcoat_materials = mats.get("clearcoat_materials", [])
		leaf_materials = mats.get("leaf_materials", [])
		smoke_materials = mats.get("smoke_materials", [])

	var light_script = load("res://scripts/LightingAndReflections.gd")
	lighting_mgr = Node.new()
	lighting_mgr.set_script(light_script)
	add_child(lighting_mgr)
	lighting_mgr.setup(self, sun_light)
