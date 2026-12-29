extends Node

var ambient_player : AudioStreamPlayer
var sfx_player : AudioStreamPlayer
var music_player : AudioStreamPlayer
var voice_player : AudioStreamPlayer
var synth_node = null

var streams = {}

func _ready():
	ambient_player = AudioStreamPlayer.new()
	ambient_player.volume_db = -14.0
	add_child(ambient_player)

	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -4.0
	add_child(sfx_player)

	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -9.0
	add_child(music_player)

	voice_player = AudioStreamPlayer.new()
	voice_player.volume_db = 2.0
	add_child(voice_player)

	var wavs = [
		"church_bell", "lullaby", "whisper_drone", "footstep_wood", "creak",
		"kill_sting", "siren", "heartbeat", "mirror_shatter", "door_unlock",
		"paper_rustle", "earth_fall", "chase_sting",
		"voice_agnes_prologue", "voice_the_voice", "voice_beatrice",
		"v_clara_morning", "v_clara_kill", "v_dorothea_morning", "v_dorothea_kill",
		"v_frances_kill", "v_evangeline_kill", "v_lily_finale",
		"v_agnes_grace", "v_agnes_ending"
	]
	for n in wavs:
		var path = "res://assets/audio/" + n + ".wav"
		if ResourceLoader.exists(path):
			streams[n] = load(path)

	if ResourceLoader.exists("res://scripts/AudioSynth.gd"):
		var synth_script = load("res://scripts/AudioSynth.gd")
		synth_node = Node.new()
		synth_node.set_script(synth_script)
		add_child(synth_node)

	var ogg_path = "res://assets/audio/haunting_theme.ogg"
	if ResourceLoader.exists(ogg_path):
		streams["haunting_theme"] = load(ogg_path)

func play_ambient_drone():
	if streams.has("whisper_drone"):
		var s = streams["whisper_drone"]
		if s is AudioStreamSample:
			s.loop_mode = AudioStreamSample.LOOP_FORWARD
		ambient_player.stream = s
		if not ambient_player.playing:
			ambient_player.play()
	play_haunting_music()

func play_haunting_music():
	if streams.has("haunting_theme"):
		var m = streams["haunting_theme"]
		if m is AudioStreamOGGVorbis:
			m.loop = true
		music_player.stream = m
		music_player.volume_db = -10.0
		if not music_player.playing:
			music_player.play()

func play_sfx(name, vol_db = -4.0):
	if streams.has(name):
		sfx_player.stream = streams[name]
		sfx_player.volume_db = vol_db
		sfx_player.play()

func play_voice(name):
	stop_voice()
	if streams.has(name):
		voice_player.stream = streams[name]
		voice_player.play()

func stop_voice():
	if voice_player.playing:
		voice_player.stop()

func play_lullaby():
	play_sfx("lullaby", -5.0)

func play_bell():
	play_sfx("church_bell", -2.0)

func play_kill_sting():
	play_sfx("kill_sting", -1.0)

func play_siren():
	play_sfx("siren", -3.0)

func set_synth_volume_db(db_val):
	if synth_node and synth_node.has_method("set_volume_db"):
		synth_node.set_volume_db(db_val)
