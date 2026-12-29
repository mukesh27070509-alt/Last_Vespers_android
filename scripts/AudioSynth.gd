extends Node

# Real-Time Procedural Audio Synthesis (Godot 3.5 AudioStreamGenerator)
# Synthesizes continuous eerie wind howl, sub-bass dread drone harmonics,
# and dynamic tension heartbeat with zero external WAV dependency.

var gen_player : AudioStreamPlayer = null
var playback : AudioStreamGeneratorPlayback = null
var sample_rate = 22050.0
var phase_drone = 0.0
var phase_sub = 0.0
var phase_hb = 0.0
var noise_state = 0.0
var synth_enabled = true

func _ready():
	var gen = AudioStreamGenerator.new()
	gen.mix_rate = sample_rate
	gen.buffer_length = 0.12

	gen_player = AudioStreamPlayer.new()
	gen_player.stream = gen
	gen_player.volume_db = -18.0
	add_child(gen_player)
	gen_player.play()
	playback = gen_player.get_stream_playback()

func set_volume_db(db_val):
	if gen_player:
		gen_player.volume_db = db_val - 9.0

func _process(_delta):
	if not synth_enabled or not playback:
		return
	var tension = 0.0
	if typeof(HapticsAndFeelings) != TYPE_NIL:
		tension = clamp(HapticsAndFeelings.feeling_intensity, 0.0, 1.0)
	var night_boost = 0.25 if GameState.phase == "NIGHT" else 0.0
	var drone_gain = 0.14 + tension * 0.22 + night_boost * 0.08
	var wind_gain = 0.06 + night_boost * 0.08

	var frames = playback.get_frames_available()
	var inc_drone = 55.0 / sample_rate
	var inc_sub = 36.7 / sample_rate
	var hb_rate = 1.05 + tension * 1.4

	for _i in range(frames):
		phase_drone = fmod(phase_drone + inc_drone, 1.0)
		phase_sub = fmod(phase_sub + inc_sub, 1.0)
		phase_hb = fmod(phase_hb + (hb_rate / sample_rate), 1.0)

		# Low-pass filtered white noise for wind howl
		var raw = randf() * 2.0 - 1.0
		noise_state = noise_state * 0.96 + raw * 0.04
		var wind = noise_state * wind_gain

		# Dissonant cathedral sub-drone
		var drone = (sin(phase_drone * TAU) * 0.6 + sin(phase_sub * TAU) * 0.4) * drone_gain

		# Procedural heartbeat thump during high tension
		var hb = 0.0
		if tension > 0.2:
			if phase_hb < 0.07:
				hb = sin((phase_hb / 0.07) * PI) * 0.35 * tension
			elif phase_hb > 0.14 and phase_hb < 0.20:
				hb = sin(((phase_hb - 0.14) / 0.06) * PI) * 0.22 * tension

		var s = clamp(drone + wind + hb, -0.9, 0.9)
		playback.push_frame(Vector2(s, s))
