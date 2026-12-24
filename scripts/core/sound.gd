extends Node
## Music with crossfades and a small pool of sound-effect players.

const SFX_DIR: String = "res://assets/audio/sfx/"
const MUSIC_DIR: String = "res://assets/audio/music/"
const POOL: int = 12
const FADE: float = 1.2

var current_track: String = ""
var _music: Array[AudioStreamPlayer] = []
var _active: int = 0
var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _streams: Dictionary = {}
var _fade: Tween
var _waiting: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Sfx"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i: int in 2:
		_music.append(_player("Music"))
	for i: int in POOL:
		_pool.append(_player("Sfx"))
	_waiting = ResourceLoader.list_directory(SFX_DIR)
	Events.settings_changed.connect(_apply_volume)
	_apply_volume()


## Loads the effects one per frame while the title shows, so the first use of a skill never waits for the disk.
func _process(_delta: float) -> void:
	if _waiting.is_empty():
		set_process(false)
		return
	var file: String = _waiting[-1]
	_waiting.resize(_waiting.size() - 1)
	if file.ends_with(".wav"):
		_stream(SFX_DIR + file)


func _player(bus: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _apply_volume() -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), float(Settings.get_value("music")))
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Sfx"), float(Settings.get_value("sfx")))


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _streams[path]


func play(id: String, pitch_spread: float = 0.06) -> void:
	var stream: AudioStream = _stream(SFX_DIR + id + ".wav")
	if stream == null:
		return
	var player: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % POOL
	player.stream = stream
	player.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	player.play()


func music(track: String) -> void:
	if track == current_track:
		return
	current_track = track
	var stream: AudioStream = _stream(MUSIC_DIR + track + ".ogg")
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	var old: AudioStreamPlayer = _music[_active]
	_active = 1 - _active
	var fresh: AudioStreamPlayer = _music[_active]
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	_fade.tween_property(old, "volume_linear", 0.0, FADE)
	fresh.stream = stream
	if stream != null:
		fresh.volume_linear = 0.0
		fresh.play()
		_fade.tween_property(fresh, "volume_linear", 1.0, FADE)
	_fade.chain().tween_callback(old.stop)
