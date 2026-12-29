extends Node

# Runtime Optimization Manager (Godot 3.5 / GLES2-safe)
# Handles: Frustum Culling, Occlusion Culling, LOD Switching, Billboard Imposters,
# Draw Call Batching (MultiMeshInstance), and Object Pooling.

var camera_ref : Camera = null
var world_ref : Spatial = null
var preset_tier = 1

# LOD + Imposter registry: { "node": MeshInstance, "lod0": Mesh, "lod1": Mesh, "imposter": MeshInstance, "pos": Vector3, "occludable": bool }
var lod_entries = []
var batch_nodes = []

# Object pools
var decal_pool = []
var spark_pool = []
var pool_idx_decal = 0
var pool_idx_spark = 0

# Tuning thresholds (adjusted by preset tier)
var lod1_dist = 18.0
var imposter_dist = 32.0
var cull_dist = 56.0
var frustum_cos = 0.25

var update_timer = 0.0
var occlusion_cursor = 0
var occlusion_checks_per_tick = 10

var visible_count = 0
var culled_frustum = 0
var culled_occlusion = 0
var active_imposters = 0

func setup(world_node, cam_node):
	world_ref = world_node
	camera_ref = cam_node
	_init_pools()

func set_preset(tier):
	preset_tier = tier
	if tier == 0:
		lod1_dist = 11.0
		imposter_dist = 22.0
		cull_dist = 36.0
		occlusion_checks_per_tick = 6
	elif tier == 1:
		lod1_dist = 18.0
		imposter_dist = 32.0
		cull_dist = 56.0
		occlusion_checks_per_tick = 10
	else:
		lod1_dist = 28.0
		imposter_dist = 46.0
		cull_dist = 82.0
		occlusion_checks_per_tick = 14

func register_lod_prop(mesh_node, lod0_mesh, lod1_path, imposter_tex_path = "", imposter_size = Vector2(2.2, 3.0), occludable = true):
	if not is_instance_valid(mesh_node):
		return
	var lod1_mesh = lod0_mesh
	if lod1_path != "" and ResourceLoader.exists(lod1_path):
		lod1_mesh = load(lod1_path)

	var imp_node = null
	if imposter_tex_path != "" and ResourceLoader.exists(imposter_tex_path) and world_ref:
		imp_node = MeshInstance.new()
		var q = QuadMesh.new()
		q.size = imposter_size
		imp_node.mesh = q
		var mat = SpatialMaterial.new()
		mat.albedo_texture = load(imposter_tex_path)
		mat.params_billboard_mode = SpatialMaterial.BILLBOARD_FIXED_Y
		mat.params_use_alpha_scissor = true
		mat.params_alpha_scissor_threshold = 0.45
		mat.flags_unshaded = false
		imp_node.material_override = mat
		imp_node.translation = mesh_node.translation + Vector3(0, imposter_size.y * 0.5, 0)
		imp_node.visible = false
		world_ref.add_child(imp_node)

	lod_entries.append({
		"node": mesh_node,
		"lod0": lod0_mesh,
		"lod1": lod1_mesh,
		"imposter": imp_node,
		"pos": mesh_node.global_transform.origin if mesh_node.is_inside_tree() else mesh_node.translation,
		"occludable": occludable,
		"occluded": false
	})

func build_multimesh_batch(parent, mesh_res, transforms_list, mat_override = null):
	if not mesh_res or transforms_list.size() == 0:
		return null
	var mmi = MultiMeshInstance.new()
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_res
	mm.instance_count = transforms_list.size()
	for i in range(transforms_list.size()):
		mm.set_instance_transform(i, transforms_list[i])
	mmi.multimesh = mm
	if mat_override:
		mmi.material_override = mat_override
	parent.add_child(mmi)
	batch_nodes.append(mmi)
	return mmi

func _init_pools():
	if not world_ref:
		return
	# Pre-allocate reusable blood decal pool (zero runtime allocation)
	var dq = QuadMesh.new()
	dq.size = Vector2(1.4, 1.4)
	var dmat = SpatialMaterial.new()
	dmat.flags_transparent = true
	if ResourceLoader.exists("res://assets/textures/blood_splatter.png"):
		dmat.albedo_texture = load("res://assets/textures/blood_splatter.png")
	for _i in range(12):
		var mi = MeshInstance.new()
		mi.mesh = dq
		mi.material_override = dmat
		mi.rotation_degrees.x = -90
		mi.visible = false
		world_ref.add_child(mi)
		decal_pool.append(mi)

	# Pre-allocate reusable spark/dust burst pool
	var sq = QuadMesh.new()
	sq.size = Vector2(0.08, 0.08)
	var smat = SpatialMaterial.new()
	smat.flags_unshaded = true
	smat.flags_transparent = true
	smat.albedo_color = Color(1.0, 0.85, 0.42, 0.85)
	for _j in range(10):
		var cp = CPUParticles.new()
		cp.amount = 10
		cp.lifetime = 0.65
		cp.one_shot = true
		cp.explosiveness = 0.9
		cp.initial_velocity = 2.2
		cp.gravity = Vector3(0, -4.0, 0)
		cp.mesh = sq
		cp.material_override = smat
		cp.emitting = false
		cp.visible = false
		world_ref.add_child(cp)
		spark_pool.append(cp)

func spawn_pooled_decal(pos, scale_val = 1.0):
	if decal_pool.size() == 0:
		return
	var mi = decal_pool[pool_idx_decal]
	pool_idx_decal = (pool_idx_decal + 1) % decal_pool.size()
	mi.translation = pos + Vector3(0, 0.025, 0)
	mi.scale = Vector3(scale_val, scale_val, scale_val)
	mi.visible = true

func spawn_pooled_sparks(pos):
	if spark_pool.size() == 0:
		return
	var cp = spark_pool[pool_idx_spark]
	pool_idx_spark = (pool_idx_spark + 1) % spark_pool.size()
	cp.translation = pos
	cp.visible = true
	cp.restart()
	cp.emitting = true

func _process(delta):
	update_timer += delta
	if update_timer < 0.14 or not is_instance_valid(camera_ref) or not is_instance_valid(world_ref):
		return
	update_timer = 0.0

	var cam_pos = camera_ref.global_transform.origin
	var cam_fwd = -camera_ref.global_transform.basis.z.normalized()
	var space = world_ref.get_world().direct_space_state if world_ref.get_world() else null

	# Amortized Occlusion Culling raycasts (wall/pillar check)
	if space and lod_entries.size() > 0:
		var checks = min(occlusion_checks_per_tick, lod_entries.size())
		for _c in range(checks):
			var e = lod_entries[occlusion_cursor]
			occlusion_cursor = (occlusion_cursor + 1) % lod_entries.size()
			if not e["occludable"]:
				e["occluded"] = false
				continue
			var target_pos = e["pos"] + Vector3(0, 1.0, 0)
			var dist = cam_pos.distance_to(target_pos)
			if dist < 6.0 or dist > cull_dist:
				e["occluded"] = false
				continue
			var hit = space.intersect_ray(cam_pos, target_pos, [], 1)
			if hit.size() > 0:
				var hit_dist = cam_pos.distance_to(hit["position"])
				e["occluded"] = (hit_dist < dist - 2.2)
			else:
				e["occluded"] = false

	visible_count = 0
	culled_frustum = 0
	culled_occlusion = 0
	active_imposters = 0

	for e in lod_entries:
		var node = e["node"]
		if not is_instance_valid(node):
			continue
		var imp = e["imposter"]
		var to_obj = e["pos"] - cam_pos
		var dist = to_obj.length()

		# Distance cull
		if dist > cull_dist:
			node.visible = false
			if imp:
				imp.visible = false
			culled_frustum += 1
			continue

		# Frustum culling (skip very close props so they never pop out near edges)
		if dist > 4.5:
			var dot_val = cam_fwd.dot(to_obj / max(dist, 0.001))
			if dot_val < frustum_cos:
				node.visible = false
				if imp:
					imp.visible = false
				culled_frustum += 1
				continue

		# Occlusion culling
		if e["occluded"] and dist > 12.0:
			node.visible = false
			if imp:
				imp.visible = false
			culled_occlusion += 1
			continue

		# LOD switching & Billboard Imposters
		if dist >= imposter_dist and imp:
			node.visible = false
			imp.visible = true
			active_imposters += 1
		elif dist >= lod1_dist:
			node.visible = true
			if node.mesh != e["lod1"]:
				node.mesh = e["lod1"]
			if imp:
				imp.visible = false
			visible_count += 1
		else:
			node.visible = true
			if node.mesh != e["lod0"]:
				node.mesh = e["lod0"]
			if imp:
				imp.visible = false
			visible_count += 1
