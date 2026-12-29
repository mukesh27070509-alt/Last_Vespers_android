extends Node

enum Feeling { CALM, UNEASE, PANIC, GRIEF, KILL }

var current_feeling = Feeling.CALM
var feeling_intensity = 0.0 # 0.0 to 1.0
var pulse_timer = 0.0
var reverb_effect : AudioEffectReverb

func _ready():
	# Add a Hall Reverb ("Hall Effect") on the Master audio bus that swells with Agnes's feelings
	reverb_effect = AudioEffectReverb.new()
	reverb_effect.room_size = 0.35
	reverb_effect.damping = 0.5
	reverb_effect.wet = 0.08
	reverb_effect.dry = 0.95
	AudioServer.add_bus_effect(0, reverb_effect)

func set_feeling(feeling, duration_burst = 0.0):
	current_feeling = feeling
	if feeling == Feeling.CALM:
		feeling_intensity = 0.05
		_set_hall_reverb(0.30, 0.08)
	elif feeling == Feeling.UNEASE:
		feeling_intensity = 0.35
		_set_hall_reverb(0.58, 0.25)
		vibrate(0.18, 0.28, 0.25)
	elif feeling == Feeling.PANIC:
		feeling_intensity = 0.80
		_set_hall_reverb(0.85, 0.45)
		vibrate(0.55, 0.80, 0.30)
	elif feeling == Feeling.GRIEF:
		feeling_intensity = 0.55
		_set_hall_reverb(0.92, 0.55)
		vibrate(0.15, 0.45, 0.55)
	elif feeling == Feeling.KILL:
		feeling_intensity = 1.0
		_set_hall_reverb(0.95, 0.65)
		vibrate(0.90, 1.0, duration_burst if duration_burst > 0.0 else 0.55)

func _set_hall_reverb(room_sz, wet_amt):
	if reverb_effect:
		reverb_effect.room_size = room_sz
		reverb_effect.wet = wet_amt

func vibrate(weak, strong, duration):
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, clamp(weak, 0.0, 1.0), clamp(strong, 0.0, 1.0), duration)

func _process(delta):
	# Continuous emotion-driven heartbeat / dread vibration pulses
	pulse_timer += delta
	if current_feeling == Feeling.PANIC:
		if pulse_timer >= 0.48:
			pulse_timer = 0.0
			vibrate(0.45, 0.72, 0.16)
	elif current_feeling == Feeling.UNEASE:
		if pulse_timer >= 1.35:
			pulse_timer = 0.0
			vibrate(0.14, 0.18, 0.14)
	elif current_feeling == Feeling.GRIEF:
		if pulse_timer >= 1.8:
			pulse_timer = 0.0
			vibrate(0.10, 0.32, 0.28)
	elif current_feeling == Feeling.KILL:
		# Decay back to PANIC/UNEASE after a kill burst
		if pulse_timer >= 0.8:
			pulse_timer = 0.0
			set_feeling(Feeling.UNEASE)
