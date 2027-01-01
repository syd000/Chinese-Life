# AUTOLOAD "Dialogue" (the scene scenes/ui/dialogue.tscn)
# The ONE dialogue box, used by both objects and NPCs.
#   Object: inner thought, text only.
#   NPC:    the same box plus a name and a portrait.
# Sizes and positions: edit dialogue.tscn. Colors: assets/ui/game_theme.tres.
extends CanvasLayer

const LEAVE := ["离开", "Leave", ""]
const ASK_ENGLISH := "你 可以 用 英语 再 说 一遍 吗？"
const FRIDGE_SCENE := preload("res://scenes/ui/fridge.tscn")
const PAGE_SIZE := 4

@export var hanzi_size := 28
@export var pinyin_size := 15
@export var choice_hanzi_size := 20
@export var choice_pinyin_size := 12
## Typewriter speed, in characters per second.
@export var chars_per_second := 14.0
## Without a voice, choices appear this long after the text has finished typing.
@export var no_voice_delay := 0.8

@onready var portrait: TextureRect = %Portrait
@onready var name_label: Label = %Name
@onready var words_box: HFlowContainer = %Words
@onready var english_label: Label = %English
@onready var choices_box: VBoxContainer = %Choices
@onready var continue_label: Label = %Continue
@onready var toast: PanelContainer = %WordAdded
@onready var toast_text: Label = %WordAddedText
@onready var replay_button: Button = %Replay

var active := false

var _thing: Node          # the Interactable being talked to
var _part: Dictionary     # the current block, e.g. "start"
var _line := 0
var _english := false
var _choices: Array = []
var _words: Array = []    # words of the line on screen
var _toast: Tween
var _fridge: Control
var _page := 0               # fridge page on screen
var _last_random := {}       # "television/start" -> last random_say index

var _typed := 0.0             # characters revealed so far
var _length := 0              # characters in the line
var _typing := false
var _utterance := 0           # speech we are waiting for (0 = none)
var _speech_done := false
var _speech_time := 0.0
var _speech_limit := 0.0      # stop waiting after this many seconds
var _choices_ready := false   # typed AND spoken: choices may be shown


func _ready() -> void:
	_show_box(false)
	toast.modulate.a = 0.0
	GameData.pinyin_changed.connect(func(): if active: _redraw())
	GameData.word_added.connect(_on_word_added)
	AudioManager.speech_finished.connect(_on_speech_finished)
	replay_button.pressed.connect(replay)
	_fridge = FRIDGE_SCENE.instantiate()
	_fridge.visible = false
	$Root.add_child(_fridge)
	$Root.move_child(_fridge, 0)
	_fridge.item_selected.connect(_select_item)
	_fridge.page_selected.connect(_show_page)
	_fridge.closed.connect(close)


func open(thing: Node) -> void:
	if active or not thing.data.get("dialogue", {}).has("start"):
		return
	_thing = thing
	active = true
	_show_box(true)
	_go_to("start")


func close() -> void:
	active = false
	_typing = false
	_utterance = 0
	AudioManager.stop_speaking()
	_show_box(false)
	_fridge.visible = false
	_thing = null
	GameData.save_words()


# The "WORD ADDED" label stays on screen, so only hide the other parts.
func _show_box(value: bool) -> void:
	$Root/Box.visible = value
	portrait.visible = value
	choices_box.visible = value


func _go_to(part_name: String) -> void:
	var part: Dictionary = _thing.data["dialogue"].get(part_name, {})
	if part.get("open", "") == "fridge":
		_show_page(0)
		return
	if part.has("random_say"):
		part = part.duplicate()
		part["say"] = _pick_random(part["random_say"], "%s/%s" % [_thing.id, part_name])
	if part.get("say", []).is_empty():
		close()
		return
	if part.has("start_quest"):
		GameData.start_quest(part["start_quest"])
	if part.get("finish_quest", false):
		GameData.finish_quest()
	_show_part(part)


func _show_part(part: Dictionary) -> void:
	_part = part
	if _part.has("emotion"):
		_thing.set_emotion(_part["emotion"])
	_line = 0
	_start_line()


# A random entry, never the same one twice in a row.
func _pick_random(options: Array, key: String) -> Array:
	if options.is_empty():
		return []
	var indexes := range(options.size())
	if options.size() > 1:
		indexes.erase(_last_random.get(key, -1))
	var index: int = indexes.pick_random()
	_last_random[key] = index
	return options[index]


# ---------- Refrigerator ----------

# The picture and grid are in fridge.tscn. The sentence and the choices use the
# normal dialogue box.
func _show_page(page: int) -> void:
	if not active:
		return
	var ids: Array = _thing.data.get("items", []).filter(func(id): return GameData.things.has(id))
	var pages := maxi(1, ceili(ids.size() / float(PAGE_SIZE)))
	_page = clampi(page, 0, pages - 1)
	var shown := ids.slice(_page * PAGE_SIZE, (_page + 1) * PAGE_SIZE)
	_fridge.show_page(_thing.data, shown, _page, pages)

	var hanzi: Array = []
	var english: Array = []
	var choices: Array = []
	for id in shown:
		var item: Dictionary = GameData.things[id]
		hanzi.append(item["name"])
		english.append(item.get("list_en", _english_name(id)))
		choices.append([item["name"], _english_name(id).capitalize(), "@item:" + id])
	if _page > 0:
		choices.append(["上一页", "Previous", "@page:%d" % (_page - 1)])
	if _page < pages - 1:
		choices.append(["下一页", "Next", "@page:%d" % (_page + 1)])

	var line := ["里面 没有 东西。", "There is nothing inside."]
	if not shown.is_empty():
		line = ["我 看见： %s。" % _join(hanzi, "、 ", " 和 ", " 和 "),
				"I see: %s." % _join(english, ", ", " and ", ", and ")]
	_show_part({"say": [line], "choices": choices, "columns": 2})


# Used by both the sprite grid and the dialogue choices.
func _select_item(id: String) -> void:
	if not active or not GameData.things.has(id):
		return
	var item: Dictionary = GameData.things[id]
	var word: String = item["name"]
	GameData.see_word(word, _thing.id)
	var say: Array = [["这是 %s。" % word, "This is: %s." % _english_name(id)]]
	say = item.get("dialogue", {}).get("start", {}).get("say", say).duplicate()
	if id == GameData.quest_item:
		GameData.has_quest_item = true
		say = [["我 拿 了 %s。 去 给 妈妈 吧。" % word,
				"I took the %s. Time to give it to Mom." % _english_name(id)]]
	elif GameData.quest_item != "" and not GameData.has_quest_item:
		var wanted: String = GameData.things[GameData.quest_item]["name"]
		say.append(["妈妈 要 %s。" % wanted,
				"Mom wants the %s." % _english_name(GameData.quest_item)])
	_show_part({"say": say, "choices": [["返回 冰箱", "Back to the fridge", "@back"]]})


func _english_name(id: String) -> String:
	var word: String = GameData.things[id]["name"]
	return String(GameData.words.get(word, {}).get("en", id)).to_lower()


# ["a","b","c"] -> "a, b, and c"
func _join(list: Array, comma: String, pair: String, last: String) -> String:
	if list.size() < 2:
		return "".join(list)
	var head := comma.join(list.slice(0, -1))
	return head + (pair if list.size() == 2 else last) + str(list[-1])


# Runs once per new line: this is where words are counted as seen.
func _start_line() -> void:
	_english = false
	_words = GameData.split_sentence(_part["say"][_line][0])
	for word in _words:
		word["is_new"] = GameData.see_word(word.id, _thing.id)
	_typed = 0.0
	_length = 0
	for word in _words:
		_length += word.hanzi.length() + word.punct.length()
	_typing = _length > 0
	_choices_ready = false
	_redraw()
	_say_line()


# Speaks the line and starts the safety timer for it.
func _say_line() -> void:
	var text := _spoken_text(_words)
	_utterance = AudioManager.speak(text)
	_speech_done = false
	_speech_time = 0.0
	if _utterance == 0:   # no voice: just give the player time to read
		_speech_limit = _length / chars_per_second + no_voice_delay
	else:   # generous, only reached if the system never reports the end
		_speech_limit = 3.0 + text.length() * 0.6 / AudioManager.tts_rate


func replay() -> void:
	if not active:
		return
	if _choices_ready:   # choices stay on screen
		AudioManager.speak(_spoken_text(_words))
	else:                # wait for the new reading instead
		_say_line()


func _on_speech_finished(utterance: int) -> void:
	# Older ids are lines that were cut off: ignore them.
	if utterance == _utterance:
		_speech_done = true


# Stops while the game is paused, so the timers freeze behind the pause menu.
func _process(delta: float) -> void:
	if not active or _choices_ready:
		return
	if _typing:
		_typed += delta * chars_per_second
		if _typed >= _length:
			_finish_typing()
		else:
			_apply_typing()
	if not _speech_done:
		_speech_time += delta
		if _speech_time >= _speech_limit or (_utterance > 0 and _speech_time >= 3.0
				and AudioManager.never_started(_utterance)):
			_speech_done = true
	if _speech_done and not _typing:
		_choices_ready = true
		_draw_choices()
		_draw_hint()


func _finish_typing() -> void:
	_typed = _length
	_typing = false
	_apply_typing()
	_draw_hint()


# Shows the first _typed characters. Hidden text still takes up its space, so
# nothing jumps around while typing.
func _apply_typing() -> void:
	var left := int(_typed)
	for i in _words.size():
		var block := words_box.get_child(i)
		var column := block.get_child(0)
		if column.get_child_count() > 1:   # pinyin appears with its word
			column.get_child(0).modulate.a = 1.0 if left > 0 else 0.0
		left = _type_label(column.get_child(-1), left)
		if block.get_child_count() > 1:    # punctuation
			left = _type_label(block.get_child(1), left)


func _type_label(label: Label, left: int) -> int:
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	label.visible_characters = clampi(left, 0, label.text.length())
	return left - label.text.length()


# The sentence as read aloud: no spaces between words, no #tags.
func _spoken_text(words: Array) -> String:
	return "".join(words.map(func(word): return word.hanzi + word.punct))


# Safe to run any time (pinyin toggle, English button).
func _redraw() -> void:
	var is_npc: bool = _thing.data.get("is_npc", false)
	name_label.visible = is_npc
	name_label.text = _thing.data.get("name", "")
	portrait.visible = is_npc
	portrait.texture = _thing.current_texture()

	if _fridge.visible:
		_fridge.redraw()
	_draw_words()
	_apply_typing()
	replay_button.disabled = not AudioManager.can_speak()
	replay_button.tooltip_text = "没有中文语音  No Mandarin voice installed" \
		if replay_button.disabled else "再听一次  Play again"

	var line: Array = _part["say"][_line]
	english_label.visible = _english
	english_label.text = line[1] if line.size() > 1 else ""

	_draw_choices()
	_draw_hint()


# Bottom right: "press E", or "♪ …" while the choices are still on their way.
func _draw_hint() -> void:
	var waiting := _is_waiting_for_choice()
	continue_label.visible = not (waiting and _choices_ready)
	if waiting:
		continue_label.text = "♪ …"
	else:
		continue_label.text = "按 E 继续" if not _is_last_line() else "按 E 结束"
	continue_label.modulate.a = 0.0 if _typing and not waiting else 1.0


func _is_last_line() -> bool:
	return _line >= _part["say"].size() - 1


func _is_waiting_for_choice() -> bool:
	return _is_last_line() and not _available_choices().is_empty()


# A 4th value "has_item" hides a choice until you carry the quest item.
func _available_choices() -> Array:
	return _part.get("choices", []).filter(func(choice):
		return choice.size() < 4 or choice[3] != "has_item" or GameData.has_quest_item)


func _draw_words() -> void:
	_clear(words_box)
	for word in _words:
		var style := ""
		if word.is_new:
			style = "NewWordLabel"
		elif word.grammar:
			style = "GrammarLabel"
		words_box.add_child(GameData.word_block(word, hanzi_size, pinyin_size, style))


func _draw_choices() -> void:
	_clear(choices_box)
	_choices = []   # empty = number keys do nothing either
	# Buttons are only created once ready, so they can't be clicked or hovered early.
	if not _choices_ready:
		return
	var in_grid := 0   # how many choices go in columns (fridge only)
	if _is_waiting_for_choice():
		_choices = _available_choices()
		if _part.has("columns"):
			in_grid = _choices.size()
		if not _choices.any(func(c): return c[0] == LEAVE[0]):
			_choices.append(LEAVE)
	_choices.append([ASK_ENGLISH, "Can you say that again in English?", "english"])

	var grid: GridContainer = null
	if in_grid > 0:
		grid = GridContainer.new()
		grid.columns = int(_part["columns"])
		choices_box.add_child(grid)

	for i in _choices.size():
		var button := _choice_button(i)
		if i < in_grid:
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(button)
		else:
			choices_box.add_child(button)


# A button with word blocks inside it (pinyin above every word).
# The words are children of the button, so hovering shows the definition
# and clicking a word still clicks the button.
func _choice_button(index: int) -> Button:
	var choice: Array = _choices[index]
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = "ChoiceButton"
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

	var number := GameData.make_label("%d." % (index + 1), choice_hanzi_size, "InteractionLabel")
	number.size_flags_vertical = Control.SIZE_SHRINK_END
	line.add_child(number)
	var words := GameData.split_sentence(choice[0])
	button.set_meta(AudioManager.SPEECH_META, _spoken_text(words))   # read on hover
	for word in words:
		line.add_child(GameData.word_block(word, choice_hanzi_size, choice_pinyin_size))

	if _english and choice.size() > 1:
		var english := GameData.make_label(choice[1], choice_pinyin_size + 2, "EnglishLabel")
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
	elif next.begins_with("@item:"):
		_select_item(next.trim_prefix("@item:"))
	elif next.begins_with("@page:"):
		_show_page(int(next.trim_prefix("@page:")))
	elif next == "@back":
		_show_page(_page)
	else:
		_go_to(next)


func advance() -> void:
	if not active:
		return
	if _typing:   # first press shows the whole line
		_finish_typing()
		return
	if _is_waiting_for_choice():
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


func hide_toast() -> void:
	if _toast:
		_toast.kill()
	toast.modulate.a = 0.0


func _on_word_added(word: String) -> void:
	toast_text.text = "WORD ADDED: " + word
	if _toast:
		_toast.kill()
	toast.modulate.a = 1.0
	_toast = create_tween()
	_toast.tween_interval(1.5)
	_toast.tween_property(toast, "modulate:a", 0.0, 0.5)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
