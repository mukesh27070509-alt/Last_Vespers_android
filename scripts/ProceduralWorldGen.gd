extends Node

# Deterministic Procedural World Generator (Godot 3.5 / GLES2-safe)
# Populates graveyard & exterior perimeter with photo-scanned style trees,
# shaking translucent canopies, graves, coffins, batched stones/grass, and volumetric smoke.

var rng = RandomNumberGenerator.new()

func populate_world(world_ref, opt_mgr, world_seed = 1967):
	rng.seed = world_seed

	var clearcoat_shader = load("res://shaders/clearcoat_flake.gdshader")
	var leaf_shader = load("res://shaders/leaf_translucency_wind.gdshader")
	var smoke_shader = load("res://shaders/volumetric_smoke.gdshader")
	var pom_shader = load("res://shaders/parallax_occlusion.gdshader")

	# 1. Materials
	var coffin_mat = ShaderMaterial.new()
	coffin_mat.shader = clearcoat_shader
	if ResourceLoader.exists("res://assets/textures/scanned_coffin_albedo.png"):
		coffin_mat.set_shader_param("albedo_tex", load("res://assets/textures/scanned_coffin_albedo.png"))
	if ResourceLoader.exists("res://assets/textures/scanned_coffin_normal.png"):
		coffin_mat.set_shader_param("normal_tex", load("res://assets/textures/scanned_coffin_normal.png"))
	coffin_mat.set_shader_param("clearcoat_strength", 0.85)
	coffin_mat.set_shader_param("flake_intensity", 0.28)

	var bark_mat = ShaderMaterial.new()
	bark_mat.shader = pom_shader
	if ResourceLoader.exists("res://assets/textures/scanned_bark_albedo.png"):
		bark_mat.set_shader_param("albedo_tex", load("res://assets/textures/scanned_bark_albedo.png"))
	if ResourceLoader.exists("res://assets/textures/scanned_bark_normal.png"):
		bark_mat.set_shader_param("normal_tex", load("res://assets/textures/scanned_bark_normal.png"))
	if ResourceLoader.exists("res://assets/textures/scanned_bark_height.png"):
		bark_mat.set_shader_param("height_tex", load("res://assets/textures/scanned_bark_height.png"))
	bark_mat.set_shader_param("pom_steps", 4)
	bark_mat.set_shader_param("height_scale", 0.03)
	bark_mat.set_shader_param("uv_scale", 1.5)

	var leaf_mat = ShaderMaterial.new()
	leaf_mat.shader = leaf_shader
	if ResourceLoader.exists("res://assets/textures/leaf_atlas.png"):
		leaf_mat.set_shader_param("leaf_tex", load("res://assets/textures/leaf_atlas.png"))
	leaf_mat.set_shader_param("wind_speed", 1.9)
	leaf_mat.set_shader_param("wind_strength", 0.17)
	leaf_mat.set_shader_param("translucency_strength", 0.72)

	var stone_mat = ShaderMaterial.new()
	stone_mat.shader = pom_shader
	if ResourceLoader.exists("res://assets/textures/scanned_stone_albedo.png"):
		stone_mat.set_shader_param("albedo_tex", load("res://assets/textures/scanned_stone_albedo.png"))
	if ResourceLoader.exists("res://assets/textures/scanned_stone_normal.png"):
		stone_mat.set_shader_param("normal_tex", load("res://assets/textures/scanned_stone_normal.png"))
	if ResourceLoader.exists("res://assets/textures/scanned_stone_height.png"):
		stone_mat.set_shader_param("height_tex", load("res://assets/textures/scanned_stone_height.png"))
	stone_mat.set_shader_param("pom_steps", 5)
	stone_mat.set_shader_param("height_scale", 0.04)
	stone_mat.set_shader_param("uv_scale", 1.2)

	var trim_mat = ShaderMaterial.new()
	trim_mat.shader = pom_shader
	if ResourceLoader.exists("res://assets/textures/trim_sheet_gothic.png"):
		trim_mat.set_shader_param("albedo_tex", load("res://assets/textures/trim_sheet_gothic.png"))
	if ResourceLoader.exists("res://assets/textures/trim_sheet_gothic_normal.png"):
		trim_mat.set_shader_param("normal_tex", load("res://assets/textures/trim_sheet_gothic_normal.png"))
	if ResourceLoader.exists("res://assets/textures/trim_sheet_gothic_height.png"):
		trim_mat.set_shader_param("height_tex", load("res://assets/textures/trim_sheet_gothic_height.png"))
	trim_mat.set_shader_param("pom_steps", 5)
	trim_mat.set_shader_param("uv_scale", 1.0)

	# 2. Scanned Cathedral Facade framing the Chapel South entrance (z=8.4)
	var cath = _place_mesh(world_ref, "res://assets/models/scanned_cathedral_facade.obj", Vector3(0, 0, 8.8), 0, trim_mat, Vector3(1.15, 1.05, 1.0))
	if opt_mgr and cath:
		opt_mgr.register_lod_prop(cath, cath.mesh, "res://assets/models/lod/scanned_cathedral_facade_lod1.obj", "", Vector2.ONE, false)

	# 3. Scanned Mourning Person Statues flanking the Nave Altar & Crypt
	for sp in [[Vector3(-3.8, 0, -13.0), 18], [Vector3(3.8, 0, -13.0), -18], [Vector3(-5.2, 0, 44.8), 45]]:
		var st = _place_mesh(world_ref, "res://assets/models/scanned_person_statue.obj", sp[0], sp[1], stone_mat, Vector3.ONE)
		if opt_mgr and st:
			opt_mgr.register_lod_prop(st, st.mesh, "res://assets/models/lod/scanned_person_statue_lod1.obj", "res://assets/textures/imposter_grave.png", Vector2(1.2, 2.0), true)

	# 4. Scanned Oak Coffins (Clearcoat flake shader) near Crypt & Ritual Walkway
	var coffin_spots = [
		[Vector3(-8.8, 0, 43.2), 12],
		[Vector3(-9.2, 0, 31.0), -4],
		[Vector3(8.8, 0, 35.0), 6],
		[Vector3(-6.2, 0, -23.6), 90]
	]
	for cf in coffin_spots:
		var cnode = _place_mesh(world_ref, "res://assets/models/scanned_coffin.obj", cf[0], cf[1], coffin_mat, Vector3.ONE)
		if opt_mgr and cnode:
			opt_mgr.register_lod_prop(cnode, cnode.mesh, "res://assets/models/lod/scanned_coffin_lod1.obj", "", Vector2.ONE, true)

	# 5. Procedural Scanned Trees with Leaf Translucency & Wind Shaking
	var tree_spots = [
		Vector3(-9.2, 0, 25.5), Vector3(9.0, 0, 26.5),
		Vector3(-9.5, 0, 36.5), Vector3(9.2, 0, 39.5),
		Vector3(-8.8, 0, 49.5), Vector3(4.5, 0, 49.0),
		Vector3(-14.5, 0, 28.0), Vector3(14.5, 0, 32.0),
		Vector3(-15.0, 0, 43.0), Vector3(15.0, 0, 45.0)
	]
	for tp in tree_spots:
		var sc = rng.randf_range(0.85, 1.25)
		var rot = rng.randf_range(0.0, 360.0)
		var tr = _place_mesh(world_ref, "res://assets/models/scanned_tree.obj", tp, rot, bark_mat, Vector3(sc, sc, sc))
		var lv = _place_mesh(world_ref, "res://assets/models/scanned_tree_leaves.obj", tp, rot, leaf_mat, Vector3(sc, sc, sc))
		if opt_mgr and tr:
			opt_mgr.register_lod_prop(tr, tr.mesh, "res://assets/models/lod/scanned_tree_lod1.obj", "res://assets/textures/imposter_tree.png", Vector2(4.2 * sc, 6.2 * sc), true)
		if opt_mgr and lv:
			opt_mgr.register_lod_prop(lv, lv.mesh, "res://assets/models/lod/scanned_tree_leaves_lod1.obj", "", Vector2.ONE, true)

	# 6. Procedural Scanned Graves (avoiding main ritual path x=[-2.8..2.8])
	var grave_count = 0
	for _i in range(28):
		var side = -1.0 if rng.randf() < 0.5 else 1.0
		var gx = side * rng.randf_range(3.6, 9.4)
		var gz = rng.randf_range(24.0, 46.5)
		var rot = rng.randf_range(-14.0, 14.0)
		var sc = rng.randf_range(0.82, 1.16)
		var gn = _place_mesh(world_ref, "res://assets/models/scanned_grave.obj", Vector3(gx, 0, gz), rot, stone_mat, Vector3(sc, sc, sc))
		if opt_mgr and gn:
			opt_mgr.register_lod_prop(gn, gn.mesh, "res://assets/models/lod/scanned_grave_lod1.obj", "res://assets/textures/imposter_grave.png", Vector2(1.2 * sc, 2.0 * sc), true)
		grave_count += 1

	# 7. Draw Call Batching (MultiMeshInstance) for scattered graveyard rocks & grass tufts
	if opt_mgr:
		var rock_mesh = SphereMesh.new()
		rock_mesh.radius = 0.22
		rock_mesh.height = 0.28
		rock_mesh.radial_segments = 6
		rock_mesh.rings = 4
		var rock_mat = SpatialMaterial.new()
		rock_mat.albedo_color = Color(0.32, 0.31, 0.29)
		rock_mat.roughness = 0.92
		var rock_xforms = []
		for _r in range(64):
			var rx = rng.randf_range(-10.0, 10.0)
			var rz = rng.randf_range(23.0, 50.5)
			var rs = rng.randf_range(0.45, 1.35)
			var basis = Basis().rotated(Vector3.UP, rng.randf_range(0, 6.28)).scaled(Vector3(rs, rs * 0.55, rs))
			rock_xforms.append(Transform(basis, Vector3(rx, 0.04, rz)))
		opt_mgr.build_multimesh_batch(world_ref, rock_mesh, rock_xforms, rock_mat)

		var grass_mesh = QuadMesh.new()
		grass_mesh.size = Vector2(0.35, 0.55)
		var grass_mat = SpatialMaterial.new()
		grass_mat.albedo_color = Color(0.18, 0.25, 0.14, 0.85)
		grass_mat.flags_transparent = true
		grass_mat.params_cull_mode = SpatialMaterial.CULL_DISABLED
		var grass_xforms = []
		for _g in range(120):
			var gx = rng.randf_range(-10.2, 10.2)
			var gz = rng.randf_range(22.8, 51.0)
			if abs(gx) < 2.2:
				continue
			var gs = rng.randf_range(0.7, 1.3)
			var gb = Basis().rotated(Vector3.UP, rng.randf_range(0, 6.28)).scaled(Vector3(gs, gs, gs))
			grass_xforms.append(Transform(gb, Vector3(gx, 0.25 * gs, gz)))
		opt_mgr.build_multimesh_batch(world_ref, grass_mesh, grass_xforms, grass_mat)

	# 8. Volumetric Smoke Wisps drifting across Graveyard, Ritual Walkway & Cold Storage
	var smoke_mat = ShaderMaterial.new()
	smoke_mat.shader = smoke_shader
	smoke_mat.set_shader_param("density", 0.26)
	smoke_mat.set_shader_param("drift_speed", 0.22)
	var sq = QuadMesh.new()
	sq.size = Vector2(6.5, 3.2)
	for spos in [
		Vector3(0, 1.4, 29), Vector3(-5, 1.6, 37), Vector3(5, 1.5, 42),
		Vector3(0, 1.4, 15), Vector3(-21, 1.3, 10), Vector3(0, 1.5, -9)
	]:
		var sm = MeshInstance.new()
		sm.mesh = sq
		sm.material_override = smoke_mat
		sm.translation = spos
		sm.rotation_degrees.y = rng.randf_range(-25.0, 25.0)
		world_ref.add_child(sm)

	# Register materials with WorldBuilder for dynamic graphics preset updates
	return {
		"pom_materials": [bark_mat, stone_mat, trim_mat],
		"clearcoat_materials": [coffin_mat],
		"leaf_materials": [leaf_mat],
		"smoke_materials": [smoke_mat],
		"graves_placed": grave_count
	}

func _place_mesh(parent, mesh_path, pos, rot_y, mat, scale_vec):
	if not ResourceLoader.exists(mesh_path):
		return null
	var mi = MeshInstance.new()
	mi.mesh = load(mesh_path)
	mi.translation = pos
	mi.rotation_degrees.y = rot_y
	mi.scale = scale_vec
	mi.material_override = mat
	parent.add_child(mi)
	return mi
