# AUTOLOAD "Dialogue" (the scene scenes/ui/dialogue.tscn)
# The ONE dialogue box, used by both objects and NPCs.
#   Object: inner thought, text only.
#   NPC:    the same box plus a name and a portrait.
# Colors, sizes and positions: open dialogue.tscn and edit them there.
extends CanvasLayer

const NEW_COLOR := Color("34d399")      # first time seeing a word
const GRAMMAR_COLOR := Color("fbbf24")  # words marked "grammar": true
const LEAVE := ["离开", "Leave", ""]
const ASK_ENGLISH := "你可以用英语再说一遍吗？"

@export var hanzi_size := 28
@export var pinyin_size := 15

@onready var portrait: TextureRect = %Portrait
@onready var name_label: Label = %Name
@onready var words_box: HFlowContainer = %Words
@onready var english_label: Label = %English
@onready var choices_box: VBoxContainer = %Choices
@onready var continue_label: Label = %Continue
@onready var word_added_label: Label = %WordAdded

var active := false
var show_pinyin := true   # press P to toggle

var _thing: Node          # the Interactable being talked to
var _part: Dictionary     # the current block, e.g. "start"
var _line := 0
var _english := false
var _choices: Array = []
var _words: Array = []    # words of the line on screen
var _toast: Tween


func _ready() -> void:
	visible = false
	word_added_label.modulate.a = 0.0
	GameData.word_added.connect(_on_word_added)


func open(thing: Node) -> void:
	if active or not thing.data.get("dialogue", {}).has("start"):
		return
	_thing = thing
	active = true
	visible = true
	_go_to("start")


func close() -> void:
	active = false
	visible = false
	_thing = null
	GameData.save_words()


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
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		column.alignment = BoxContainer.ALIGNMENT_END
		if word.english != "":
			column.tooltip_text = "%s  %s\n%s" % [word.hanzi, word.pinyin, word.english]

		if show_pinyin:
			var pinyin := _label(word.pinyin if word.pinyin != "" else " ", pinyin_size)
			column.add_child(pinyin)

		var hanzi := _label(word.hanzi + word.punct, hanzi_size)
		if word.is_new:
			hanzi.add_theme_color_override("font_color", NEW_COLOR)
		elif word.grammar:
			hanzi.add_theme_color_override("font_color", GRAMMAR_COLOR)
		column.add_child(hanzi)
		words_box.add_child(column)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label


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
		var choice: Array = _choices[i]
		var hanzi := ""
		var pinyin := PackedStringArray()
		if i == _choices.size() - 1:
			hanzi = ASK_ENGLISH
		else:
			for word in GameData.split_sentence(choice[0]):
				hanzi += word.hanzi + word.punct
				pinyin.append(word.pinyin)

		var text := "%d. %s" % [i + 1, hanzi]
		if show_pinyin and not pinyin.is_empty():
			text = " ".join(pinyin) + "\n" + text
		if _english and choice.size() > 1:
			text += "\n" + choice[1]

		var button := Button.new()
		button.text = text
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(choose.bind(i))
		choices_box.add_child(button)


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
		if event.keycode == KEY_P:
			show_pinyin = not show_pinyin
			if active:
				_redraw()
		elif active and event.keycode >= KEY_1 and event.keycode <= KEY_9:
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
