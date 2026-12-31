# The Settings panel (volume sliders), used by the main menu and the pause menu.
# Call open(). Esc or the Back button closes it.
extends ColorRect

# name in AudioManager.volumes -> label
const SLIDERS := {
	"master": "总音量  Master",
	"music": "音乐  Music",
	"sfx": "音效  Sound effects",
	"voice": "语音  Voice",
}

@onready var rows: VBoxContainer = %Rows
@onready var note: Label = %Note

var _sliders := {}


func _ready() -> void:
	visible = false
	%Back.pressed.connect(close)
	for key in SLIDERS:
		_add_row(key, SLIDERS[key])


func open() -> void:
	for key in _sliders:
		_sliders[key].value = AudioManager.volumes[key] * 100.0
	note.visible = not AudioManager.can_speak()
	visible = true


func close() -> void:
	visible = false
	AudioManager.save_volumes()


func _add_row(key: String, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	rows.add_child(row)

	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 180
	row.add_child(label)

	var slider := HSlider.new()
	slider.max_value = 100
	slider.step = 5
	slider.custom_minimum_size.x = 200
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(slider)
	_sliders[key] = slider

	var percent := Label.new()
	percent.custom_minimum_size.x = 52
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.text = "0%"
	row.add_child(percent)

	slider.value_changed.connect(func(value: float):
		percent.text = "%d%%" % int(value)
		if visible:
			AudioManager.set_volume(key, value / 100.0))
	slider.drag_ended.connect(func(_changed): _preview(key))


# Let the player hear the new level.
func _preview(key: String) -> void:
	AudioManager.save_volumes()
	if key == "voice":
		AudioManager.speak("你好！")
	elif key != "music":   # music is already playing
		AudioManager.play_click()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
