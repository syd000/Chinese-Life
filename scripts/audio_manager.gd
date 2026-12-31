# AUTOLOAD "AudioManager" (the scene scenes/world/audio_manager.tscn)
# All sound in the game:
#   Music: drop background.ogg / .mp3 / .wav into assets/audio/music/
#   SFX:   every button and tab gets hover and click sounds automatically
#   TTS:   Mandarin speech, using the voices installed on the computer
# Default sounds and base levels: open audio_manager.tscn and use the Inspector.
# The player's volume sliders (Settings) are applied on top of those.
extends Node

signal spoke(text: String)   # every time something is about to be read aloud
signal speech_finished(utterance: int)   # ended OR cancelled, see speak()

const DEFAULT_HOVER := "res://assets/audio/sfx/hover.wav"
const DEFAULT_CLICK := "res://assets/audio/sfx/click.wav"
const MUSIC_DIR := "res://assets/audio/music/"
const MUSIC_FILES := ["background.ogg", "background.mp3", "background.wav"]

# Give a button this meta to have it read aloud on hover:
#   button.set_meta(AudioManager.SPEECH_META, "你好")
const SPEECH_META := &"speech"
const _APPEARED_AT := &"audio_appeared_at"
const _HOOKED := &"audio_hooked"

# A button that appears under a resting mouse is not "hovered" until the
# mouse moves this many pixels.
const HOVER_SLOP := 8.0

const SETTINGS_PATH := "user://settings.cfg"
# Slider name -> audio bus. "voice" has no bus: text-to-speech is played by the
# operating system, so its volume is worked out in speak().
const BUSES := {"master": "Master", "music": "Music", "sfx": "SFX"}

# Tried in this order when "Tts Voice" is empty. Cantonese is never picked.
const LANGUAGES := ["zh-cn", "cmn", "zh-tw", "zh"]
const GOOD_VOICES := ["tingting", "ting-ting", "lili", "xiaoxiao", "huihui", "yaoyao", "meijia"]

@export_group("Music")
## Leave empty to use background.ogg/.mp3/.wav from assets/audio/music/
@export var music: AudioStream
@export_range(-40.0, 6.0) var music_volume_db := -12.0

@export_group("Sound effects")
## Leave empty to use the sounds in assets/audio/sfx/
@export var hover_sound: AudioStream
@export var click_sound: AudioStream
@export_range(-40.0, 6.0) var sfx_volume_db := 0.0

@export_group("Mandarin voice")
@export var tts_enabled := true
@export_range(0, 100) var tts_volume := 80
## 1.0 is normal speed. A bit slower is easier for learners.
@export_range(0.5, 1.5) var tts_rate := 0.85
## Part of a voice name, e.g. "Tingting". Empty = choose automatically.
@export var tts_voice := ""

@onready var _music: AudioStreamPlayer = $Music
@onready var _hover: AudioStreamPlayer = $Hover
@onready var _click: AudioStreamPlayer = $Click

# Slider positions, 0.0 to 1.0.
var volumes := {"master": 1.0, "music": 1.0, "sfx": 1.0, "voice": 1.0}

var _voice := ""
var _warned := false
var _utterance := 0   # id of the newest thing sent to text-to-speech
var _started := 0     # newest id the system says it has started


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_hover.stream = hover_sound if hover_sound else load(DEFAULT_HOVER)
	_click.stream = click_sound if click_sound else load(DEFAULT_CLICK)
	_hover.volume_db = sfx_volume_db
	_click.volume_db = sfx_volume_db
	_music.volume_db = music_volume_db
	_music.finished.connect(_music.play)   # loop, whatever the file's settings
	play_music(music if music else _find_music())
	_load_volumes()
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_STARTED, _on_speech_started)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _on_speech_done)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _on_speech_done)
	# Buttons built into other autoload scenes (the dialogue's replay button) were
	# added before node_added was connected, so hook those now.
	for node in get_tree().root.find_children("*", "", true, false):
		_on_node_added(node)


func _exit_tree() -> void:
	stop_speaking()


# ---------- Volume settings ----------

func set_volume(key: String, value: float) -> void:
	volumes[key] = clampf(value, 0.0, 1.0)
	_apply_volume(key)


func save_volumes() -> void:
	var config := ConfigFile.new()
	for key in volumes:
		config.set_value("volume", key, volumes[key])
	config.save(SETTINGS_PATH)


func _load_volumes() -> void:
	var config := ConfigFile.new()
	var loaded := config.load(SETTINGS_PATH) == OK
	for key in volumes:
		set_volume(key, float(config.get_value("volume", key, 1.0)) if loaded else 1.0)


func _apply_volume(key: String) -> void:
	if not BUSES.has(key):
		return
	var bus := AudioServer.get_bus_index(BUSES[key])
	if bus < 0:
		push_warning("Audio bus '%s' is missing from default_bus_layout.tres" % BUSES[key])
		return
	AudioServer.set_bus_mute(bus, volumes[key] <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volumes[key], 0.001)))


# ---------- Music ----------

# Also use this to change songs, e.g. AudioManager.play_music(load("res://..."))
func play_music(stream: AudioStream) -> void:
	if stream == _music.stream and _music.playing:
		return
	_music.stream = stream
	if stream:
		_music.play()


func stop_music() -> void:
	_music.stop()


func play_click() -> void:
	_click.play()


func _find_music() -> AudioStream:
	for file in MUSIC_FILES:
		if ResourceLoader.exists(MUSIC_DIR + file):
			return load(MUSIC_DIR + file)
	return null


# ---------- Buttons ----------

func _on_node_added(node: Node) -> void:
	if not (node is BaseButton or node is TabBar):
		return
	if node is BaseButton:
		node.set_meta(_APPEARED_AT, node.get_viewport().get_mouse_position())
	if node.has_meta(_HOOKED):   # added to the tree a second time
		return
	node.set_meta(_HOOKED, true)
	if node is TabBar:
		node.tab_hovered.connect(func(_tab): _hover.play())
		node.tab_clicked.connect(func(_tab): _click.play())
		return
	var button := node as BaseButton
	button.mouse_entered.connect(_on_mouse_entered.bind(button))
	button.gui_input.connect(_on_button_input.bind(button))
	button.pressed.connect(_click.play)
	# A menu that is shown again also counts as "appearing under the mouse".
	button.visibility_changed.connect(_on_button_shown.bind(button))


func _on_button_shown(button: BaseButton) -> void:
	if button.is_visible_in_tree():
		button.set_meta(_APPEARED_AT, button.get_viewport().get_mouse_position())


func _on_mouse_entered(button: BaseButton) -> void:
	if not _is_resting_mouse(button):
		_hovered(button)


func _on_button_input(event: InputEvent, button: BaseButton) -> void:
	# Only for a button that appeared under the mouse and has not reacted yet.
	if event is InputEventMouseMotion and button.has_meta(_APPEARED_AT) \
			and not _is_resting_mouse(button):
		_hovered(button)


func _is_resting_mouse(button: BaseButton) -> bool:
	if not button.has_meta(_APPEARED_AT):
		return false
	var mouse := button.get_viewport().get_mouse_position()
	return mouse.distance_to(button.get_meta(_APPEARED_AT)) < HOVER_SLOP


func _hovered(button: BaseButton) -> void:
	button.remove_meta(_APPEARED_AT)
	if button.disabled:
		return
	_hover.play()
	if button.has_meta(SPEECH_META):
		speak(button.get_meta(SPEECH_META))


# ---------- Mandarin text-to-speech ----------

# Is there a Mandarin voice to speak with?
func can_speak() -> bool:
	if not tts_enabled or not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	if _voice.is_empty():   # looked up late: some systems load voices slowly
		_voice = pick_voice(DisplayServer.tts_get_voices(), tts_voice)
	if _voice.is_empty() and not _warned:
		_warned = true
		push_warning("No Mandarin voice found. Install a Chinese (Mandarin) voice in your system settings.")
	return not _voice.is_empty()


# Stops whatever is being said and says this instead.
# Returns an id that speech_finished will send back, or 0 if nothing will be
# said (no voice, or the volume is at zero).
func speak(text: String) -> int:
	if not tts_enabled or text.is_empty():
		return 0
	spoke.emit(text)
	if not can_speak():
		return 0
	var volume := roundi(tts_volume * volumes["master"] * volumes["voice"])
	if volume <= 0:
		stop_speaking()
		return 0
	_utterance += 1
	DisplayServer.tts_speak(text, _voice, volume, 1.0, tts_rate, _utterance, true)
	return _utterance


# True if the system never began this one and is silent: don't wait for it.
func never_started(utterance: int) -> bool:
	return _started < utterance and not DisplayServer.tts_is_speaking()


func stop_speaking() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


func _on_speech_started(utterance: int) -> void:
	_started = maxi(_started, utterance)


func _on_speech_done(utterance: int) -> void:
	speech_finished.emit(utterance)


# Returns the id of the best Mandarin voice, or "" if there is none.
func pick_voice(voices: Array, wanted := "") -> String:
	var best := ""
	var best_score := 0
	for voice in voices:
		var name: String = voice.get("name", "").to_lower()
		if not wanted.is_empty() and name.contains(wanted.to_lower()):
			return voice["id"]
		var language: String = voice.get("language", "").to_lower().replace("_", "-")
		if language.contains("hk") or language.contains("yue"):
			continue
		var score := 0
		for i in LANGUAGES.size():
			if language.begins_with(LANGUAGES[i]):
				score = (LANGUAGES.size() - i) * 10
				break
		if score > 0 and GOOD_VOICES.any(func(good): return name.contains(good)):
			score += 5
		if score > best_score:
			best_score = score
			best = voice["id"]
	return best
