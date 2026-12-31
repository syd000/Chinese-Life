# Everything on screen while playing: book button, clock/weather, pause menu.
extends CanvasLayer

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"

@onready var book_button: TextureButton = %BookButton
@onready var dictionary: Control = %Dictionary
@onready var pause_menu: Control = %PauseMenu


func _ready() -> void:
	pause_menu.visible = false
	book_button.pivot_offset = book_button.size / 2
	book_button.mouse_entered.connect(_glow.bind(true))
	book_button.mouse_exited.connect(_glow.bind(false))
	book_button.pressed.connect(_open_dictionary)
	dictionary.closed.connect(_close_dictionary)
	%Resume.pressed.connect(_set_paused.bind(false))
	%ToMenu.pressed.connect(_to_menu)
	%SettingsButton.pressed.connect(%Settings.open)
	GameData.clock_changed.connect(_draw_clock)
	GameData.pinyin_changed.connect(_draw_clock)
	GameData.clock_running = true
	_draw_clock()


func _exit_tree() -> void:
	GameData.clock_running = false


func _glow(on: bool) -> void:
	book_button.modulate = Color(1.7, 1.6, 1.0) if on else Color.WHITE
	book_button.scale = Vector2.ONE * (1.15 if on else 1.0)


func _open_dictionary() -> void:
	if pause_menu.visible:
		return
	GameData.save_words()
	get_tree().paused = true
	_glow(false)
	dictionary.open()


func _close_dictionary() -> void:
	dictionary.visible = false
	get_tree().paused = false


func _set_paused(value: bool) -> void:
	get_tree().paused = value
	pause_menu.visible = value


func _to_menu() -> void:
	Dialogue.close()
	Dialogue.hide_toast()
	_set_paused(false)
	get_tree().change_scene_to_file(MENU_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):   # Esc
		if dictionary.visible:
			_close_dictionary()
		else:
			_set_paused(not pause_menu.visible)
		get_viewport().set_input_as_handled()


func _draw_clock() -> void:
	# date: 星期一  五月 十日
	_clear(%DateRow)
	_add_word(%DateRow, GameData.calendar["weekdays"][GameData.weekday])
	_add(%DateRow, _number(GameData.month) + "月", _number_pinyin(GameData.month) + " yuè", "month %d" % GameData.month)
	_add(%DateRow, _number(GameData.day) + "日", _number_pinyin(GameData.day) + " rì", "day %d" % GameData.day)

	# time: 上午 09:30, with a sun or moon picture
	var night: bool = GameData.hour >= GameData.calendar["night_from"] \
		or GameData.hour < GameData.calendar["night_until"]
	%TimeIcon.texture = load(GameData.calendar["night_icon" if night else "day_icon"])
	_clear(%TimeRow)
	_add_word(%TimeRow, GameData.day_period())
	var twelve := GameData.hour % 12
	if twelve == 0:
		twelve = 12
	_add(%TimeRow, "%02d:%02d" % [twelve, GameData.minute], "")

	# weather: 晴天 25°C 热, with a weather picture
	%WeatherIcon.texture = load(GameData.calendar["weather"][GameData.weather]["icon"])
	_clear(%WeatherRow)
	_add_word(%WeatherRow, GameData.weather)
	_add(%WeatherRow, "%d°C" % GameData.temperature, "")
	if GameData.temperature >= 28:
		_add_word(%WeatherRow, "热")
	elif GameData.temperature <= 10:
		_add_word(%WeatherRow, "冷")


# A word from words.json. Seeing it on the clock adds it to the dictionary.
func _add_word(row: HBoxContainer, id: String) -> void:
	if not GameData.discovered.has(id):
		GameData.see_word(id, "clock", true)
	row.add_child(GameData.word_block(GameData.split_sentence(id)[0], 22, 12))


func _add(row: HBoxContainer, hanzi: String, pinyin: String, english := "") -> void:
	var word := {"hanzi": hanzi, "pinyin": pinyin, "english": english, "punct": ""}
	row.add_child(GameData.word_block(word, 22, 12))


func _clear(row: HBoxContainer) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()


# 1-99 in Chinese, e.g. 12 -> 十二
func _number(n: int) -> String:
	var digits := ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	if n < 10:
		return digits[n]
	return (digits[n / 10] if n >= 20 else "") + "十" + digits[n % 10]


func _number_pinyin(n: int) -> String:
	var digits := ["", "yī", "èr", "sān", "sì", "wǔ", "liù", "qī", "bā", "jiǔ"]
	if n < 10:
		return digits[n]
	var text: String = (digits[n / 10] if n >= 20 else "") + "shí"
	return text + digits[n % 10]
