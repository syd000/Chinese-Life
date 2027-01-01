# The open-refrigerator window (scenes/ui/fridge.tscn).
# It only draws. Dialogue decides what is on the page and what a click does.
extends PanelContainer

signal item_selected(id: String)
signal page_selected(page: int)
signal closed

const PLACEHOLDER := preload("res://assets/ui/icon.svg")

@onready var title: HBoxContainer = %Title
@onready var picture: TextureRect = %Picture
@onready var grid: GridContainer = %Grid
@onready var previous_button: Button = %Previous
@onready var next_button: Button = %Next

var _data: Dictionary = {}
var _ids: Array = []
var _page := 0


func _ready() -> void:
	%Close.pressed.connect(func(): closed.emit())
	previous_button.pressed.connect(func(): page_selected.emit(_page - 1))
	next_button.pressed.connect(func(): page_selected.emit(_page + 1))


func show_page(data: Dictionary, ids: Array, page: int, pages: int) -> void:
	_data = data
	_ids = ids
	_page = page
	# modulate hides a button but keeps its space, so nothing jumps around.
	_set_shown(previous_button, page > 0)
	_set_shown(next_button, page < pages - 1)
	visible = true
	redraw()


func redraw() -> void:
	_clear(title)
	title.add_child(GameData.word_block(GameData.split_sentence(_data.get("name", ""))[0], 22, 12))
	picture.texture = _load_picture(_data.get("open_image", ""))
	_clear(grid)
	for id in _ids:
		grid.add_child(_item_button(id))


func _item_button(id: String) -> Button:
	var item: Dictionary = GameData.things[id]
	var word: Dictionary = GameData.split_sentence(item["name"])[0]

	var button := Button.new()
	button.theme_type_variation = "CardButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 100)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(AudioManager.SPEECH_META, word.hanzi)   # read on hover
	GameData.add_definition(button, word.hanzi, word.pinyin, word.english)
	button.pressed.connect(func(): item_selected.emit(id))

	var rows := VBoxContainer.new()
	rows.set_anchors_preset(Control.PRESET_FULL_RECT)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(rows)

	var sprite := TextureRect.new()
	sprite.texture = _load_picture(item.get("sprite", ""))
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.custom_minimum_size = Vector2(44, 44)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(sprite)

	var block := GameData.word_block(word, 18, 11)
	block.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(block)
	return button


# Missing art shows the Godot icon.
func _load_picture(path: String) -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return load(path)
	return PLACEHOLDER


func _set_shown(button: Button, shown: bool) -> void:
	button.modulate.a = 1.0 if shown else 0.0
	button.disabled = not shown
	button.mouse_filter = Control.MOUSE_FILTER_STOP if shown else Control.MOUSE_FILTER_IGNORE


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
