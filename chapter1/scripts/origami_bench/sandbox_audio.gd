class_name SandboxAudio
extends Node
## Desk-scale soundscape. All sound sources use the supplied 48 kHz Ogg recordings.

const AUDIO_DIR := "res://assets/audio/"
const CHIME_PITCHES: Array[float] = [1.0, 1.122, 1.260, 1.498, 1.682, 2.0, 2.245, 2.520]
const VOICE_COUNT := 14
const GOLD_THRESHOLD := preload("res://scripts/origami_bench/paper_sheet.gd").GOLD_THRESHOLD
const MUSIC: Array[String] = [
	"mus_felt_sparse_01", "mus_felt_sparse_02", "mus_felt_sparse_03"
]

var _rng := RandomNumberGenerator.new()
var _clips: Dictionary[String, AudioStreamOggVorbis] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _piano: AudioStreamPlayer
var _rustle: AudioStreamPlayer
var _music_wait := 2.4
var _phrase := 0
var _combo := 0
var _chime_delay := -1.0
var _chime_pitch := 1.0
var _drag_speed := 0.0
var _rustle_gain := 0.0
var _grain_wait := 0.0
var _snap_cooldown := 0.0
var _hover_cooldown := 0.0
var _paper_type := "paper"
var _material_pitch := 1.0
var _material_gain := 0.0
var _outdoors := false
var _outdoor_mix := 0.0
var _room: AudioStreamPlayer
var _hearth: AudioStreamPlayer
var _creek: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _crickets: AudioStreamPlayer


var embedded_mode := false


func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	for i in VOICE_COUNT:
		_voices.append(_new_player("Foley%02d" % i))
	# Cache the short, latency-sensitive gestures before the first drag.
	for effect: String in [
		"sfx_paper_touch", "sfx_paper_crease_iron", "sfx_paper_peek_chime",
		"sfx_scissors_snip", "sfx_item_place", "sfx_paper_undo",
		"sfx_gather_fire_wisps", "sfx_hint_water"
	]:
		_clip(effect)
	if not embedded_mode:
		_room = _start_bed("Room", "amb_paper_room", -7.0)
		_hearth = _start_bed("Hearth", "amb_hearth_fire", -11.0, 4.6)
		_creek = _start_bed("Creek", "amb_creek_flow", -34.0)
		_wind = _start_bed("NightWind", "amb_night_wind_paper_leaves", -34.0)
		_crickets = _start_bed("Crickets", "amb_night_crickets", -42.0)
		_piano = _new_player("FeltPiano")
		_piano.volume_db = -10.5
	_rustle = _new_player("PaperRustle")
	_rustle.stream = _looping_clip("sfx_paper_bend")


func _new_player(player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	add_child(player)
	return player


func _clip(clip_name: String) -> AudioStreamOggVorbis:
	if not _clips.has(clip_name):
		_clips[clip_name] = load(AUDIO_DIR + clip_name + ".ogg") as AudioStreamOggVorbis
	return _clips[clip_name]


func _looping_clip(clip_name: String) -> AudioStreamOggVorbis:
	# Do not set loop on shared cached resources. A short bend can also be a one-shot.
	var stream := _clip(clip_name).duplicate() as AudioStreamOggVorbis
	stream.loop = true
	return stream


func _start_bed(player_name: String, clip_name: String, db: float, offset := 0.0) -> AudioStreamPlayer:
	var player := _new_player(player_name)
	player.stream = _looping_clip(clip_name)
	player.volume_db = db
	player.play(offset)
	return player


func play_fx(clip_name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if _voices.is_empty():
		return
	# Reuse voices, keeping the ambient loops and piano out of the stealing pool.
	for i in VOICE_COUNT:
		if not _voices[_next_voice].playing:
			break
		_next_voice = (_next_voice + 1) % VOICE_COUNT
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICE_COUNT
	# The Codex pauses the tree. Only its own sounds should keep playing.
	voice.process_mode = PROCESS_MODE_ALWAYS if clip_name.begins_with("sfx_journal_") else PROCESS_MODE_INHERIT
	voice.stream = _clip(clip_name)
	if clip_name in ["sfx_paper_touch", "sfx_paper_bend", "sfx_paper_crease_iron"]:
		pitch *= _material_pitch
		db += _material_gain
	voice.pitch_scale = clampf(pitch, 0.25, 3.0)
	voice.volume_db = db
	voice.play()


func _process(delta: float) -> void:
	if not embedded_mode and _piano != null:
		_music_wait -= delta
		if _music_wait <= 0.0:
			_piano.stream = _clip(MUSIC[_phrase])
			_piano.play()
			_phrase = (_phrase + 1) % MUSIC.size()
			_music_wait = _rng.randf_range(20.0, 30.0)
	if _chime_delay >= 0.0:
		_chime_delay -= delta
		if _chime_delay < 0.0:
			play_fx("sfx_paper_peek_chime", -9.0, _chime_pitch)
	_snap_cooldown = maxf(0.0, _snap_cooldown - delta)
	_hover_cooldown = maxf(0.0, _hover_cooldown - delta)
	_update_ambience(delta)
	_update_rustle(delta)


func drag(speed: float) -> void:
	## Tangential hand speed in metres per second. Zero lets the loop fade naturally.
	_drag_speed = maxf(speed, 0.0)


func _update_rustle(delta: float) -> void:
	var pressure := sqrt(clampf((_drag_speed - 0.008) / 1.2, 0.0, 1.0))
	var response := 43.0 if pressure > _rustle_gain else 17.0
	_rustle_gain = lerpf(_rustle_gain, pressure, 1.0 - exp(-response * delta))
	_grain_wait -= delta
	if _rustle_gain < 0.003:
		if _rustle.playing:
			_rustle.stop()
		return
	_rustle.volume_db = linear_to_db(_rustle_gain) - 7.0 + _material_gain
	_rustle.pitch_scale = (0.78 + 0.48 * _rustle_gain) * _material_pitch
	if not _rustle.playing:
		_rustle.play(_rng.randf_range(0.0, 0.075))
	if pressure > 0.08 and _grain_wait <= 0.0:
		play_fx("sfx_paper_touch", -26.0 + 11.0 * pressure, _rng.randf_range(0.88, 1.06))
		_grain_wait = _rng.randf_range(0.24, 0.34) * (1.25 - 0.45 * pressure)


func snap() -> void:
	# Suppress chatter if a pointer straddles the edge of two snap zones.
	if _snap_cooldown <= 0.0:
		play_fx("sfx_paper_touch", -16.0, 1.28)
		_snap_cooldown = 0.085


func iron(quality: float) -> void:
	play_fx("sfx_paper_crease_iron", -9.0, _rng.randf_range(0.98, 1.03))
	if quality >= GOLD_THRESHOLD:
		match _paper_type:
			"fire":
				play_fx("sfx_gather_fire_wisps", -22.0)
			"wood":
				play_fx("sfx_item_place", -18.0, 0.94)
			"sound":
				play_fx("sfx_paper_peek_chime", -16.0, 1.35)
		_chime_pitch = CHIME_PITCHES[_combo]
		_combo = mini(_combo + 1, CHIME_PITCHES.size() - 1)
		_chime_delay = 0.105


func select_paper(kind: String) -> void:
	match kind:
		"fire":
			play_fx("sfx_acquire_fire_paper", -10.0, _rng.randf_range(0.98, 1.04))
		"wood":
			play_fx("sfx_acquire_water_paper", -11.0, _rng.randf_range(0.86, 0.92))
		"sound":
			play_fx("sfx_paper_peek_chime", -9.0, _rng.randf_range(1.18, 1.26))


func set_paper_type(kind: String) -> void:
	_paper_type = kind.to_lower()
	_material_gain = 1.0 if _paper_type == "wood" else 0.0
	match _paper_type:
		"wood":
			_material_pitch = 0.88
		"sound":
			_material_pitch = 1.16
		"fire":
			_material_pitch = 1.02
		_:
			_material_pitch = 1.0


func corner_hover() -> void:
	if _hover_cooldown > 0.0:
		return
	play_fx("sfx_paper_touch", -25.0 - _material_gain, 1.0)
	_hover_cooldown = 0.22


func set_outdoors(enabled: bool) -> void:
	# Keep the beds alive so repeated crossings preserve their continuous texture.
	_outdoors = enabled


func _update_ambience(delta: float) -> void:
	if embedded_mode or _room == null:
		return
	var target := 1.0 if _outdoors else 0.0
	_outdoor_mix = lerpf(_outdoor_mix, target, 1.0 - exp(-2.0 * delta))
	_room.volume_db = lerpf(-7.0, -20.0, _outdoor_mix)
	_hearth.volume_db = lerpf(-11.0, -22.0, _outdoor_mix)
	_creek.volume_db = lerpf(-34.0, -16.0, _outdoor_mix)
	_wind.volume_db = lerpf(-34.0, -19.0, _outdoor_mix)
	_crickets.volume_db = lerpf(-42.0, -24.5, _outdoor_mix)


func glide_flap() -> void:
	play_fx("sfx_paper_bend", -20.0, _rng.randf_range(1.02, 1.12))
	play_fx("sfx_paper_peek_chime", -23.0, 1.498)


func reset_combo() -> void:
	# Let already sounding chimes decay, cancelling only a pending attack.
	_combo = 0
	_chime_delay = -1.0


func unlock(kind: String) -> void:
	var suffix := "water" if kind in ["wood", "sound", "water"] else "fire"
	play_fx("sfx_manual_unlock_" + suffix, -12.0)


func awaken(kind: String) -> void:
	var suffix := "water" if kind in ["wood", "sound", "water"] else "fire"
	play_fx("sfx_origami_pop_" + suffix, -8.0)

func shutdown() -> void:
	set_process(false)
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream=null
	_clips.clear()
	_voices.clear()

