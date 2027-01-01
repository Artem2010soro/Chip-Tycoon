extends Node
## Управление процедурным аудио (SFX + эмбиент), тактильной вибрацией Haptics и режимом 30 FPS (Autoload: AudioHaptics).

const SynthSoundBankScript = preload("res://src/autoload/synth_sound_bank.gd")
const SFX_POOL_SIZE := 4

var music_volume_pct: int = 30
var sfx_volume_pct: int = 30
var haptics_enabled: bool = true
var battery_saver_enabled: bool = false
var last_played_cue: String = ""
var total_sfx_played: int = 0

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _music_player: AudioStreamPlayer
var _is_headless: bool = false


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	_streams = SynthSoundBankScript.build_all_streams()
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxVoice_%d" % i
		add_child(p)
		_sfx_pool.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "AmbientMusicPlayer"
	_music_player.stream = _streams.get("ambient_drone")
	add_child(_music_player)
	_sync_music_playback()

	EventBus.rewarded_ad_completed.connect(func(_pl: int, _r: Dictionary): play_sfx("upgrade", 18))


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for p in _sfx_pool:
		if p != null:
			p.stop()
			p.stream = null
	_streams.clear()


func apply_settings(settings: Dictionary) -> void:
	music_volume_pct = clampi(int(settings.get("music_volume", music_volume_pct)), 0, 100)
	sfx_volume_pct = clampi(int(settings.get("sfx_volume", sfx_volume_pct)), 0, 100)
	haptics_enabled = bool(settings.get("haptics_enabled", true))
	set_battery_saver(bool(settings.get("battery_saver", false)))
	_sync_music_playback()


func set_battery_saver(enabled: bool) -> void:
	var changed := (battery_saver_enabled != enabled)
	battery_saver_enabled = enabled
	Engine.max_fps = 30 if enabled else 60
	_sync_music_playback()
	if changed:
		EventBus.power_saving_changed.emit(enabled)


func tap_feedback(duration_ms: int = 12) -> void:
	play_sfx("tap", duration_ms)


## Воспроизводит процедурный звуковой сигнал ("tap", "upgrade", "fabricate", "victory", "alert") и тактильный импульс.
func play_sfx(cue_name: String, haptic_ms: int = 0) -> void:
	last_played_cue = cue_name
	if haptic_ms > 0 and haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(haptic_ms)

	if sfx_volume_pct <= 0 or _sfx_pool.is_empty() or not _streams.has(cue_name):
		return

	var voice := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	voice.stream = _streams[cue_name]
	voice.volume_db = linear_to_db(clampf(float(sfx_volume_pct) / 100.0, 0.001, 1.0))
	if not _is_headless:
		voice.play()
	total_sfx_played += 1


func _sync_music_playback() -> void:
	if _music_player == null:
		return
	if music_volume_pct <= 0 or battery_saver_enabled or _is_headless:
		if _music_player.playing:
			_music_player.stop()
		return
	_music_player.volume_db = linear_to_db(clampf(float(music_volume_pct) / 100.0, 0.001, 1.0))
	if not _music_player.playing:
		_music_player.play()
