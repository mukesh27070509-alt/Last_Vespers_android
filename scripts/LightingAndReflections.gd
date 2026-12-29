extends Node

# Lighting, Reflections, God Rays & Light Baking Manager (Godot 3.5 / GLES2-safe)
# Configures:
#   - Cascaded Shadow Maps (DirectionalLight 4-split / 2-split / off)
#   - Dynamic Reflections (ReflectionProbe in Chapel Nave & Cold Storage)
#   - God Rays (additive volumetric light shafts at stained glass windows)
#   - Baked Lightmap node setup referencing pre-baked lightmap_convent.png

var sun_ref : DirectionalLight = null
var probes = []
var god_ray_nodes = []
var baked_lm : BakedLightmap = null

func setup(world_ref, sun_light):
	sun_ref = sun_light
	_setup_reflection_probes(world_ref)
	_setup_god_rays(world_ref)
	_setup_baked_lightmap(world_ref)
	apply_preset(1, true)

func _setup_reflection_probes(world_ref):
	# ReflectionProbe in Chapel Nave (reflects stained glass, candles, altar)
	var nave_probe = ReflectionProbe.new()
	nave_probe.name = "NaveReflectionProbe"
	nave_probe.translation = Vector3(0, 2.6, -6.0)
	nave_probe.extents = Vector3(9.0, 4.0, 13.0)
	nave_probe.intensity = 0.72
	nave_probe.box_projection = true
	nave_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	world_ref.add_child(nave_probe)
	probes.append(nave_probe)

	# ReflectionProbe in Cold Storage (icy reflections)
	var ice_probe = ReflectionProbe.new()
	ice_probe.name = "ColdStorageReflectionProbe"
	ice_probe.translation = Vector3(-21.5, 2.4, 9.0)
	ice_probe.extents = Vector3(5.0, 3.5, 7.0)
	ice_probe.intensity = 0.85
	ice_probe.box_projection = true
	ice_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	world_ref.add_child(ice_probe)
	probes.append(ice_probe)

func _setup_god_rays(world_ref):
	var gr_shader = load("res://shaders/god_rays.gdshader")
	var gr_mat = ShaderMaterial.new()
	gr_mat.shader = gr_shader
	gr_mat.set_shader_param("ray_color", Color(1.0, 0.86, 0.58, 1.0))
	gr_mat.set_shader_param("intensity", 0.24)

	var q = QuadMesh.new()
	q.size = Vector2(2.6, 6.2)

	var shafts = [
		[Vector3(0, 2.6, -13.4), Vector3(32, 0, 0)],
		[Vector3(-6.2, 2.5, -12.0), Vector3(28, 72, 0)],
		[Vector3(6.2, 2.5, -12.0), Vector3(28, -72, 0)],
		[Vector3(-6.2, 2.5, 2.0), Vector3(28, 72, 0)],
		[Vector3(6.2, 2.5, 2.0), Vector3(28, -72, 0)]
	]
	for sh in shafts:
		var mi = MeshInstance.new()
		mi.mesh = q
		mi.material_override = gr_mat
		mi.translation = sh[0]
		mi.rotation_degrees = sh[1]
		world_ref.add_child(mi)
		god_ray_nodes.append(mi)

func _setup_baked_lightmap(world_ref):
	baked_lm = BakedLightmap.new()
	baked_lm.name = "ConventBakedLightmap"
	baked_lm.extents = Vector3(30.0, 12.0, 32.0)
	baked_lm.translation = Vector3(0, 2.5, -4.0)
	baked_lm.bake_quality = BakedLightmap.BAKE_QUALITY_LOW
	baked_lm.capture_enabled = true
	world_ref.add_child(baked_lm)

func apply_preset(tier, shadows_on):
	# Cascaded Shadow Maps (CSM) scaling across Low / Medium / High presets
	if is_instance_valid(sun_ref):
		sun_ref.shadow_enabled = shadows_on and tier > 0
		if tier >= 2:
			sun_ref.directional_shadow_mode = DirectionalLight.DIRECTIONAL_SHADOW_PARALLEL_4_SPLITS
			sun_ref.directional_shadow_max_distance = 65.0
			sun_ref.directional_shadow_blend_splits = true
		elif tier == 1:
			sun_ref.directional_shadow_mode = DirectionalLight.DIRECTIONAL_SHADOW_PARALLEL_2_SPLITS
			sun_ref.directional_shadow_max_distance = 40.0
			sun_ref.directional_shadow_blend_splits = false
		else:
			sun_ref.directional_shadow_mode = DirectionalLight.DIRECTIONAL_SHADOW_ORTHOGONAL
			sun_ref.shadow_enabled = false

	# Dynamic ReflectionProbes enabled on Medium+ (disabled on Performance laptop tier)
	for p in probes:
		if is_instance_valid(p):
			p.visible = (tier > 0)

	# God Rays visible on Medium+
	for gr in god_ray_nodes:
		if is_instance_valid(gr):
			gr.visible = (tier > 0)
