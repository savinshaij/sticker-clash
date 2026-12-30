extends Node
## Pools and plays all Kenney Desert Shooter Pack .ogg sound effects across
## dedicated Master, SFX, and Music audio buses, plus a subtle procedural desert synth loop.

const SOUND_DIR := "res://assets/Sounds/"
const POOL_SIZE := 16

var muted: bool = false:
	set(value):
		muted = value
		_update_mute()

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer = null
var _music_phase: float = 0.0
var _music_playback: AudioStreamGeneratorPlayback = null
var _music_time: float = 0.0

func _ready() -> void:
	_ensure_buses()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_preload_all()
	_setup_music_loop()

func _ensure_buses() -> void:
	if AudioServer.get_bus_index("SFX") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("Music") == -1:
		var idx2: int = AudioServer.bus_count
		AudioServer.add_bus(idx2)
		AudioServer.set_bus_name(idx2, "Music")
		AudioServer.set_bus_send(idx2, "Master")

func _update_mute() -> void:
	var m_idx: int = AudioServer.get_bus_index("Master")
	if m_idx >= 0:
		AudioServer.set_bus_mute(m_idx, muted)

func set_bus_volume(bus_name: String, linear_01: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var v: float = clampf(linear_01, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.001 or (bus_name == "Master" and muted))
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, v)))

func _preload_all() -> void:
	var names: Array[String] = [
		"coin-a", "coin-b", "coin-c", "coin-d",
		"error-a", "error-b", "error-c",
		"explosion-a", "explosion-b", "explosion-c",
		"fall-a", "fall-b",
		"hurt-a", "hurt-b", "hurt-c", "hurt-d", "hurt-e",
		"jump-a", "jump-b", "jump-c", "jump-d", "jump-e", "jump-f",
		"lose-a", "lose-b", "lose-c", "lose-d",
		"move-a", "move-b", "move-c", "move-d",
		"select-a",
		"shoot-a", "shoot-b", "shoot-c", "shoot-d", "shoot-e", "shoot-f", "shoot-g", "shoot-h"
	]
	for n: String in names:
		var path: String = SOUND_DIR + n + ".ogg"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)

func _setup_music_loop() -> void:
	# Lightweight procedural desert drone/pulse so Music Volume works everywhere (Web/Mobile/PC)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.25
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.stream = gen
	_music_player.volume_db = -12.0
	add_child(_music_player)
	_music_player.play()
	_music_playback = _music_player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(delta: float) -> void:
	if _music_playback == null or muted:
		return
	var m_idx: int = AudioServer.get_bus_index("Music")
	if m_idx >= 0 and AudioServer.is_bus_mute(m_idx):
		return
	var avail: int = _music_playback.get_frames_available()
	if avail <= 0:
		return
	var rate: float = 22050.0
	var base_notes: Array[float] = [110.0, 110.0, 130.81, 98.0] # A minor desert pulse
	for i in range(mini(avail, 1024)):
		_music_time += 1.0 / rate
		var bar_idx: int = int(_music_time / 2.0) % base_notes.size()
		var freq: float = base_notes[bar_idx]
		var beat_env: float = exp(-fmod(_music_time, 0.5) * 6.5) * 0.14
		var bass: float = sin(_music_phase * TAU) * (0.10 + beat_env)
		var fifth: float = sin(_music_phase * TAU * 1.5) * 0.035
		var s: float = clampf(bass + fifth, -0.4, 0.4)
		_music_phase = fmod(_music_phase + freq / rate, 1.0)
		_music_playback.push_frame(Vector2(s, s))
	# keep delta referenced cleanly
	if delta < 0.0:
		return

func play_sfx(sound_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if muted:
		return
	var stream: AudioStream = _streams.get(sound_name, null)
	if stream == null:
		return
	var player: AudioStreamPlayer = _get_free_player()
	player.bus = "SFX"
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()

func play_variant(prefix: String, volume_db: float = -4.0) -> void:
	var variants := {
		"coin": ["coin-a", "coin-b", "coin-c", "coin-d"],
		"hurt": ["hurt-a", "hurt-b", "hurt-c", "hurt-d", "hurt-e"],
		"explosion": ["explosion-a", "explosion-b", "explosion-c"],
		"shoot": ["shoot-a", "shoot-b", "shoot-c", "shoot-d"],
		"jump": ["jump-a", "jump-b", "jump-c", "jump-d"],
		"lose": ["lose-a", "lose-b", "lose-c"],
		"error": ["error-a", "error-b", "error-c"],
	}
	var list: Array = variants.get(prefix, ["select-a"])
	play_sfx(str(list[randi() % list.size()]), volume_db, 0.08)

func _get_free_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			return p
	return _players[0]
