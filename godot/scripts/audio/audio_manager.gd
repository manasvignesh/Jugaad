extends Node

const BUS_MUSIC := &"Music"
const BUS_MUSIC_DUCK := &"MusicDuck"
const BUS_SFX := &"SFX"
const BUS_AMBIENCE := &"Ambience"
const BUS_UI := &"UI"

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _motor_player: AudioStreamPlayer
var _sfx_players: Dictionary = {}
var _streams: Dictionary = {}
var _current_music_key: String = ""


func _ready() -> void:
	_music_a = _make_player(BUS_MUSIC, 1)
	_music_b = _make_player(BUS_MUSIC, 1)
	_active_music = _music_a
	_ambience_player = _make_player(BUS_AMBIENCE, 1)
	_motor_player = _make_player(BUS_SFX, 1)

	_load_all_streams()
	apply_settings()


func _make_player(bus_name: StringName, polyphony: int = 4) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.max_polyphony = polyphony
	add_child(p)
	return p


func _load_stream(key: String, path: String, loop_wav: bool = false, polyphony: int = 4) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	if loop_wav and stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var sample_count := int(wav.data.size() / 2)
		if sample_count > 0:
			wav.loop_end = sample_count
	_streams[key] = stream
	if not loop_wav:
		var p := _make_player(BUS_UI if key.begins_with("ui") or key == "snap_click" else BUS_SFX, polyphony)
		p.stream = stream
		_sfx_players[key] = p


func _load_all_streams() -> void:
	_load_stream("music_workshop", "res://assets/audio/music_workshop.wav", true, 1)
	_load_stream("music_simulation", "res://assets/audio/music_simulation.wav", true, 1)
	_load_stream("ambience_rooftop", "res://assets/audio/sfx_ambience_rooftop.wav", true, 1)
	_load_stream("motor_loop", "res://assets/audio/sfx_motor_loop.wav", true, 1)

	_load_stream("snap_click", "res://assets/audio/sfx_snap_click.wav", false, 6)
	_load_stream("ui_tap", "res://assets/audio/sfx_ui_tap.wav", false, 6)
	_load_stream("undo", "res://assets/audio/sfx_undo.wav", false, 4)
	_load_stream("hit_wood", "res://assets/audio/sfx_hit_wood.wav", false, 6)
	_load_stream("hit_plastic", "res://assets/audio/sfx_hit_plastic.wav", false, 6)
	_load_stream("hit_metal", "res://assets/audio/sfx_hit_metal.wav", false, 6)
	_load_stream("elastic", "res://assets/audio/sfx_elastic_stretch.wav", false, 4)
	_load_stream("boing", "res://assets/audio/sfx_spring_boing.wav", false, 4)
	_load_stream("splash", "res://assets/audio/sfx_water_splash.wav", false, 4)
	_load_stream("balloon_pop", "res://assets/audio/sfx_balloon_pop.wav", false, 4)
	_load_stream("fail_comedy", "res://assets/audio/sfx_fail_comedy.wav", false, 2)
	_load_stream("victory", "res://assets/audio/sfx_victory_stinger.wav", false, 2)

	if _streams.has("ambience_rooftop"):
		_ambience_player.stream = _streams["ambience_rooftop"]
	if _streams.has("motor_loop"):
		_motor_player.stream = _streams["motor_loop"]


func apply_settings() -> void:
	if not is_instance_valid(SaveManager):
		return
	var s: Dictionary = SaveManager.settings
	set_bus_volume(BUS_MUSIC, float(s.get("music_volume", 0.75)))
	set_bus_volume(BUS_SFX, float(s.get("sfx_volume", 0.85)))
	set_bus_volume(BUS_AMBIENCE, float(s.get("ambience_volume", 0.65)))
	set_bus_volume(BUS_UI, float(s.get("ui_volume", 0.85)))


func set_bus_volume(bus_name: StringName, slider_01: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var gain := clampf(slider_01, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, gain <= 0.0)
	if gain > 0.0:
		AudioServer.set_bus_volume_linear(idx, gain * gain)


func play_music(track_key: String, crossfade_s: float = 0.8) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if track_key == _current_music_key and _active_music.playing:
		return
	if not _streams.has(track_key):
		return
	_current_music_key = track_key
	var next_player := _music_b if _active_music == _music_a else _music_a
	var old_player := _active_music
	next_player.stream = _streams[track_key]
	next_player.volume_db = -36.0
	next_player.play()
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(next_player, "volume_db", 0.0, crossfade_s)
	if old_player.playing:
		tw.tween_property(old_player, "volume_db", -36.0, crossfade_s)
		tw.chain().tween_callback(old_player.stop)
	_active_music = next_player


func start_ambience() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _ambience_player.stream and not _ambience_player.playing:
		_ambience_player.play()


func set_motor_active(active: bool, rpm_ratio: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if active and _motor_player.stream:
		_motor_player.pitch_scale = clampf(0.75 + absf(rpm_ratio) * 0.5, 0.65, 1.45)
		_motor_player.volume_db = -8.0
		if not _motor_player.playing:
			_motor_player.play()
	else:
		if _motor_player.playing:
			_motor_player.stop()


func play_sfx(key: String, pitch_jitter: float = 0.06, volume_offset_db: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _sfx_players.has(key):
		return
	var p: AudioStreamPlayer = _sfx_players[key]
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.volume_db = volume_offset_db
	p.play()


func duck_music_temporarily(duration_s: float = 1.1) -> void:
	var idx := AudioServer.get_bus_index(BUS_MUSIC_DUCK)
	if idx == -1:
		return
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(idx, db), 0.0, -10.0, 0.12)
	tw.tween_interval(duration_s)
	tw.tween_method(func(db: float) -> void: AudioServer.set_bus_volume_db(idx, db), -10.0, 0.0, 0.45)
