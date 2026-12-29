extends StaticBody

export var interact_id = ""
export var prompt_text = "[Left Click] Examine"
export var active = true

var hint_light : OmniLight
var gold_sparks : CPUParticles

func _ready():
	add_to_group("interactables")
	# Glowing yellow light on hinted objective areas
	hint_light = OmniLight.new()
	hint_light.light_color = Color(1.0, 0.86, 0.22)
	hint_light.light_energy = 1.5
	hint_light.omni_range = 4.8
	hint_light.translation = Vector3(0, 1.35, 0)
	hint_light.visible = false
	add_child(hint_light)

	# Gold Sparks particle system showing where the hinted object is
	gold_sparks = CPUParticles.new()
	gold_sparks.amount = 24
	gold_sparks.lifetime = 1.6
	gold_sparks.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
	gold_sparks.emission_sphere_radius = 0.38
	gold_sparks.direction = Vector3(0, 1, 0)
	gold_sparks.spread = 28.0
	gold_sparks.gravity = Vector3(0, 0.35, 0)
	gold_sparks.initial_velocity = 0.55
	var qm = QuadMesh.new()
	qm.size = Vector2(0.06, 0.06)
	gold_sparks.mesh = qm
	var pm = SpatialMaterial.new()
	pm.flags_unshaded = true
	pm.flags_transparent = true
	pm.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
	pm.albedo_color = Color(1.0, 0.85, 0.20, 0.95)
	gold_sparks.material_override = pm
	gold_sparks.translation = Vector3(0, 0.85, 0)
	gold_sparks.emitting = false
	gold_sparks.visible = false
	add_child(gold_sparks)

func _process(_delta):
	var is_hinted = active and GameState.guided_mode and is_in_group("current_objective")
	if hint_light:
		hint_light.visible = is_hinted
		if is_hinted:
			hint_light.light_energy = 1.3 + sin(OS.get_ticks_msec() * 0.006) * 0.45
	if gold_sparks:
		gold_sparks.visible = is_hinted
		gold_sparks.emitting = is_hinted

func get_prompt():
	if not active:
		return ""
	return prompt_text

func interact():
	if not active:
		return
	get_tree().call_group("main_controller", "on_interact", interact_id, self)
