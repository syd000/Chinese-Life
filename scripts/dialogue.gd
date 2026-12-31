# AUTOLOAD "Dialogue" (the scene scenes/ui/dialogue.tscn)
# The ONE dialogue box, used by both objects and NPCs.
#   Object: inner thought, text only.
#   NPC:    the same box plus a name and a portrait.
# Colors, sizes and positions: open dialogue.tscn and edit them there.
extends CanvasLayer

const NEW_COLOR := Color("34d399")      # first time seeing a word
const GRAMMAR_COLOR := Color("fbbf24")  # words marked "grammar": true
const LEAVE := ["离开", "Leave", ""]
const ASK_ENGLISH := "你 可以 用 英语 再 说 一遍 吗？"

@export var hanzi_size := 28
@export var pinyin_size := 15
@export var choice_hanzi_size := 20
@export var choice_pinyin_size := 12

@onready var portrait: TextureRect = %Portrait
@onready var name_label: Label = %Name
@onready var words_box: HFlowContainer = %Words
@onready var english_label: Label = %English
@onready var choices_box: VBoxContainer = %Choices
@onready var continue_label: Label = %Continue
@onready var word_added_label: Label = %WordAdded

var active := false

var _thing: Node          # the Interactable being talked to
var _part: Dictionary     # the current block, e.g. "start"
var _line := 0
var _english := false
var _choices: Array = []
var _words: Array = []    # words of the line on screen
var _toast: Tween


func _ready() -> void:
	_show_box(false)
	word_added_label.modulate.a = 0.0
	GameData.pinyin_changed.connect(func(): if active: _redraw())
	GameData.word_added.connect(_on_word_added)


func open(thing: Node) -> void:
	if active or not thing.data.get("dialogue", {}).has("start"):
		return
	_thing = thing
	active = true
	_show_box(true)
	_go_to("start")


func close() -> void:
	active = false
	_show_box(false)
	_thing = null
	GameData.save_words()


# The "WORD ADDED" label stays on screen, so only hide the other parts.
func _show_box(value: bool) -> void:
	$Root/Box.visible = value
	portrait.visible = value
	choices_box.visible = value


func _go_to(part_name: String) -> void:
	_part = _thing.data["dialogue"].get(part_name, {})
	if _part.get("say", []).is_empty():
		close()
		return
	if _part.has("emotion"):
		_thing.set_emotion(_part["emotion"])
	_line = 0
	_start_line()


# Runs once per new line: this is where words are counted as seen.
func _start_line() -> void:
	_english = false
	_words = GameData.split_sentence(_part["say"][_line][0])
	for word in _words:
		word["is_new"] = GameData.see_word(word.id, _thing.id)
	_redraw()


# Safe to run any time (pinyin toggle, English button).
func _redraw() -> void:
	var is_npc: bool = _thing.data.get("is_npc", false)
	name_label.visible = is_npc
	name_label.text = _thing.data.get("name", "")
	portrait.visible = is_npc
	portrait.texture = _thing.current_texture()

	_draw_words()

	var line: Array = _part["say"][_line]
	english_label.visible = _english
	english_label.text = line[1] if line.size() > 1 else ""

	_draw_choices()

	continue_label.visible = not _is_waiting_for_choice()
	continue_label.text = "按 E 继续" if not _is_last_line() else "按 E 结束"


func _is_last_line() -> bool:
	return _line >= _part["say"].size() - 1


func _is_waiting_for_choice() -> bool:
	return _is_last_line() and not _part.get("choices", []).is_empty()


func _draw_words() -> void:
	_clear(words_box)
	for word in _words:
		var color := Color.TRANSPARENT   # transparent = normal text color
		if word.is_new:
			color = NEW_COLOR
		elif word.grammar:
			color = GRAMMAR_COLOR
		words_box.add_child(GameData.word_block(word, hanzi_size, pinyin_size, color))


# Order: your choices, then Leave, then "say it in English" (always last).
func _draw_choices() -> void:
	_clear(choices_box)
	_choices = []
	if _is_waiting_for_choice():
		_choices = _part["choices"].duplicate()
		if not _choices.any(func(c): return c[0] == LEAVE[0]):
			_choices.append(LEAVE)
	_choices.append([ASK_ENGLISH, "Can you say that again in English?", "english"])

	for i in _choices.size():
		choices_box.add_child(_choice_button(i))


# A button with word blocks inside it (pinyin above every word).
# The words are children of the button, so hovering shows the definition
# and clicking a word still clicks the button.
func _choice_button(index: int) -> Button:
	var choice: Array = _choices[index]
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(choose.bind(index))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 2)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_child(margin)
	# The button grows to fit what is inside it.
	margin.minimum_size_changed.connect(func():
		button.custom_minimum_size = margin.get_combined_minimum_size())

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	margin.add_child(rows)

	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 6)
	rows.add_child(line)

	var number := GameData.make_label("%d." % (index + 1), choice_hanzi_size)
	number.size_flags_vertical = Control.SIZE_SHRINK_END
	line.add_child(number)
	for word in GameData.split_sentence(choice[0]):
		line.add_child(GameData.word_block(word, choice_hanzi_size, choice_pinyin_size))

	if _english and choice.size() > 1:
		var english := GameData.make_label(choice[1], choice_pinyin_size + 1)
		english.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		rows.add_child(english)
	return button


func choose(index: int) -> void:
	if not active or index < 0 or index >= _choices.size():
		return
	if index == _choices.size() - 1:   # English is always last
		_english = true
		_redraw()
		return
	var choice: Array = _choices[index]
	for word in GameData.split_sentence(choice[0]):
		GameData.see_word(word.id, _thing.id)
	var next: String = choice[2] if choice.size() > 2 else ""
	if next == "":
		close()
	else:
		_go_to(next)


func advance() -> void:
	if not active or _is_waiting_for_choice():
		return
	if _is_last_line():
		close()
	else:
		_line += 1
		_start_line()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if active and event.keycode >= KEY_1 and event.keycode <= KEY_9:
			choose(event.keycode - KEY_1)
	if active and event.is_action_pressed("interact") and not event.is_echo():
		advance()
		get_viewport().set_input_as_handled()


func _on_word_added(word: String) -> void:
	word_added_label.text = "WORD ADDED: " + word
	if _toast:
		_toast.kill()
	word_added_label.modulate.a = 1.0
	_toast = create_tween()
	_toast.tween_interval(1.5)
	_toast.tween_property(word_added_label, "modulate:a", 0.0, 0.5)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
