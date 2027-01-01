# AUTOLOAD "GameData"
# 1. Loads the JSON files in res://data/
# (also runs the clock and weather, and builds pinyin-over-hanzi blocks)
# 2. Splits sentences into words
# 3. Remembers which words the player has seen
# 4. Checks your data when the game starts and reports typos
extends Node

signal word_added(word: String)
signal pinyin_changed
signal clock_changed

const SAVE_PATH := "user://vocabulary.json"
const RESET_VOCAB_ON_START := true
const PUNCTUATION := "，。！？、：；…“”‘’（）,.!?"

var words: Dictionary = {}       # words.json
var things: Dictionary = {}      # npcs.json + objects.json
var discovered: Dictionary = {}  # the player's saved dictionary
var calendar: Dictionary = {}    # calendar.json
var categories: Dictionary = {}  # categories.json (dictionary tabs)

var show_pinyin := true          # press P to toggle
var clock_running := false       # the HUD turns this on
var weekday := 0                 # 0 = Monday
var month := 1
var day := 1
var hour := 7
var minute := 0
var weather := ""
var temperature := 20
var quest_item := ""            # item id Mom asked for, "" = no quest
var has_quest_item := false
var _seconds := 0.0
var _weather_hours_left := 0


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	words = _load_json("res://data/words.json")
	things = _load_json("res://data/objects.json")
	var npcs := _load_json("res://data/npcs.json")
	for id in npcs:
		npcs[id]["is_npc"] = true
		if things.has(id):
			push_warning("'%s' is in both npcs.json and objects.json" % id)
		things[id] = npcs[id]
	if RESET_VOCAB_ON_START:
		reset_vocabulary()
	elif FileAccess.file_exists(SAVE_PATH):
		discovered = _load_json(SAVE_PATH)
	calendar = _load_json("res://data/calendar.json")
	categories = _load_json("res://data/categories.json")
	var start: Dictionary = calendar["start"]
	weekday = int(start["weekday"])
	month = int(start["month"])
	day = int(start["day"])
	hour = int(start["hour"])
	minute = int(start["minute"])
	_change_weather()
	_check_data()


func start_quest(item_id: String) -> void:
	if quest_item != item_id:
		quest_item = item_id
		has_quest_item = false


func finish_quest() -> void:
	quest_item = ""
	has_quest_item = false


func reset_vocabulary() -> void:
	discovered.clear()
	save_words()


func _process(delta: float) -> void:
	if not clock_running:
		return
	_seconds += delta
	var length: float = calendar["seconds_per_game_minute"]
	while _seconds >= length:
		_seconds -= length
		advance_minute()


func advance_minute() -> void:
	minute += 1
	if minute >= 60:
		minute = 0
		hour += 1
		if hour >= 24:
			hour = 0
			_next_day()
		_weather_hours_left -= 1
		if _weather_hours_left <= 0:
			_change_weather()
	clock_changed.emit()


func _next_day() -> void:
	weekday = (weekday + 1) % 7
	day += 1
	var lengths := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if day > lengths[month - 1]:
		day = 1
		month = month % 12 + 1


# Random weather. "weight" = how likely, "months" = only in those months.
func _change_weather() -> void:
	var options: Array = []
	for name in calendar["weather"]:
		var info: Dictionary = calendar["weather"][name]
		var months: Array = info.get("months", [])
		if name != weather and (months.is_empty() or months.has(float(month))):
			for i in int(info.get("weight", 1)):
				options.append(name)
	weather = options.pick_random()
	var temps: Array = calendar["weather"][weather]["temp"]
	temperature = randi_range(int(temps[0]), int(temps[1]))
	var hours: Array = calendar["weather_change_hours"]
	_weather_hours_left = randi_range(int(hours[0]), int(hours[1]))


# 上午, 下午 ... for the current hour
func day_period() -> String:
	var result := ""
	for entry in calendar["day_periods"]:
		if hour >= int(entry[0]):
			result = entry[1]
	return result


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		show_pinyin = not show_pinyin
		pinyin_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_words()


# ONE word: pinyin centered right above its character(s), punctuation after.
# Used by the dialogue, the choices and the clock.
# style = "", "NewWordLabel" or "GrammarLabel" (see game_theme.gd)
func word_block(word: Dictionary, big: int, small: int, style := "") -> Control:
	var block := HBoxContainer.new()
	block.add_theme_constant_override("separation", 0)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	if word.english != "":
		add_definition(column, word.hanzi, word.pinyin, word.english)
	if show_pinyin:
		column.add_child(make_label(word.pinyin if word.pinyin != "" else " ", small, "PinyinLabel"))
	column.add_child(make_label(word.hanzi, big, style))
	block.add_child(column)

	if word.punct != "":
		var punct := make_label(word.punct, big)
		punct.size_flags_vertical = Control.SIZE_SHRINK_END
		block.add_child(punct)
	return block


# Hovering this control shows a pop-up definition and a hand cursor.
func add_definition(control: Control, hanzi: String, pinyin: String, english: String) -> void:
	control.tooltip_text = "%s  %s\n%s" % [hanzi, pinyin, english]
	control.mouse_filter = Control.MOUSE_FILTER_PASS   # clicks still go through
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


# Every button and tab in the game gets the hand cursor automatically.
func _on_node_added(node: Node) -> void:
	if node is TabBar or (node is BaseButton and not node.disabled):
		node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func make_label(text: String, font_size: int, style := "") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _load_json(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s, line %d: %s" % [path, json.get_error_line() + 1, json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		push_error(path + " must start with { and end with }")
		return {}
	return json.data


# "我 想 吃 面条。" becomes four words. YOU decide the words by typing spaces.
# Punctuation stuck to a word is split off so it is not part of the word.
# For a word with two readings, add a tag: 还 and 还#return are separate
# entries in words.json, and both show as 还.
func split_sentence(sentence: String) -> Array:
	var result: Array = []
	for chunk in sentence.split(" ", false):
		var end := chunk.length()
		while end > 0 and PUNCTUATION.contains(chunk[end - 1]):
			end -= 1
		var id := chunk.substr(0, end)
		var info: Dictionary = words.get(id, {})
		result.append({
			"id": id,
			"hanzi": id.get_slice("#", 0),
			"punct": chunk.substr(end),
			"pinyin": info.get("py", ""),
			"english": info.get("en", ""),
			"grammar": info.get("grammar", false),
		})
	return result


# Call once each time the player reads a word.
# Returns true if this is the first time ever.
# quiet = no "WORD ADDED" popup (used by the clock).
func see_word(id: String, found_at: String, quiet := false) -> bool:
	if not words.has(id):
		return false
	var is_new := not discovered.has(id)
	if is_new:
		discovered[id] = {"found_at": found_at, "times_seen": 0,
			"recognized": false, "practiced": false}
	discovered[id]["times_seen"] = int(discovered[id].get("times_seen", 0)) + 1
	if is_new and not quiet:
		word_added.emit(id.get_slice("#", 0))
	return is_new


func save_words() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(discovered, "\t"))


func _check_data() -> void:
	for name in calendar["weather"]:
		_check_words(name, "calendar.json")
	for name in calendar["weekdays"]:
		_check_words(name, "calendar.json")
	for entry in calendar["day_periods"]:
		_check_words(entry[1], "calendar.json")
	for id in things:
		var thing: Dictionary = things[id]
		var dialogue: Dictionary = thing.get("dialogue", {})
		for item_id in thing.get("items", []):
			if not things.has(item_id):
				push_warning("%s: item \"%s\" is not in objects.json" % [id, item_id])
		if not dialogue.has("start"):
			push_warning("%s: dialogue needs a \"start\" part" % id)
		for path in [thing.get("sprite", "")] + thing.get("emotions", {}).values():
			if path != "" and not ResourceLoader.exists(path):
				push_warning("%s: picture not found: %s" % [id, path])
		for part_name in dialogue:
			var part: Dictionary = dialogue[part_name]
			var where := "%s > %s" % [id, part_name]
			if part.has("start_quest") and not things.has(part["start_quest"]):
				push_warning(where + ": start_quest item does not exist")
			if part.get("say", []).is_empty() and not part.has("open"):
				push_warning(where + ": \"say\" is empty")
			for line in part.get("say", []):
				_check_words(line[0], where)
			for option in part.get("random_say", []):
				for line in option:
					_check_words(line[0], where)
			for choice in part.get("choices", []):
				_check_words(choice[0], where)
				if choice.size() > 2 and choice[2] != "" and not dialogue.has(choice[2]):
					push_warning("%s: a choice goes to \"%s\", which does not exist" % [where, choice[2]])


func _check_words(sentence: String, where: String) -> void:
	for word in split_sentence(sentence):
		if word.id != "" and not words.has(word.id):
			push_warning("%s: add \"%s\" to words.json (or check the spaces)" % [where, word.id])
