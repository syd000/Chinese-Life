# The word book. One tab per "cat" in words.json, in file order.
# Words you have not seen yet are blank slots.
extends Control

signal closed

const COLUMNS := 5

@onready var tabs: TabContainer = %Tabs
@onready var detail: Label = %Detail


func _ready() -> void:
	GameData.add_definition(%Title, "我的词典", "wǒ de cídiǎn", "My Dictionary")
	GameData.add_definition(%Count, "已发现", "yǐ fāxiàn", "Words you have found")
	GameData.add_definition(%Close, "关闭", "guānbì", "Close")
	%Close.pressed.connect(func(): closed.emit())


func open() -> void:
	var last_tab := tabs.current_tab
	for page in tabs.get_children():
		tabs.remove_child(page)
		page.queue_free()

	var categories := {}   # name -> list of word ids
	for id in GameData.words:
		var category: String = GameData.words[id].get("cat", "其他")
		if not categories.has(category):
			categories[category] = []
		categories[category].append(id)

	var found := 0
	for category in categories:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.name = category
		tabs.add_child(scroll)

		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		scroll.add_child(grid)
		var info: Dictionary = GameData.categories.get(category, {})
		if not info.is_empty():   # hover a tab to see what it means
			tabs.set_tab_tooltip(scroll.get_index(), "%s  %s\n%s" % [category, info["py"], info["en"]])

		for id in categories[category]:
			if GameData.discovered.has(id):
				found += 1
			grid.add_child(_card(id))

	if last_tab >= 0 and last_tab < tabs.get_tab_count():
		tabs.current_tab = last_tab
	%Count.text = "%d / %d" % [found, GameData.words.size()]
	detail.text = "点一个词  Click a word to read more."
	visible = true


func _card(id: String) -> Button:
	var card := Button.new()
	card.theme_type_variation = "CardButton"
	card.custom_minimum_size = Vector2(0, 92)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.focus_mode = Control.FOCUS_NONE
	card.clip_text = true
	if not GameData.discovered.has(id):
		card.text = "？？？"
		card.disabled = true
		return card
	var info: Dictionary = GameData.words[id]
	card.text = "%s\n%s\n%s" % [info.get("py", ""), id.get_slice("#", 0), info.get("en", "")]
	card.pressed.connect(_show_detail.bind(id))
	
	var replay := Button.new()
	replay.icon = preload("res://assets/ui/speaker.svg")
	replay.custom_minimum_size = Vector2(24, 24)
	replay.expand_icon = true
	replay.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	replay.position = Vector2(-28, -28)
	replay.pressed.connect(func(): AudioManager.speak(id.get_slice("#", 0)))
	card.add_child(replay)
	
	return card


func _show_detail(id: String) -> void:
	var info: Dictionary = GameData.words[id]
	var seen: Dictionary = GameData.discovered[id]
	var place: String = seen.get("found_at", "")
	if place == "clock":
		place = "天气和时间"
	elif GameData.things.has(place):
		place = GameData.things[place].get("name", place)
	var text := "%s  %s  —  %s" % [id.get_slice("#", 0), info.get("py", ""), info.get("en", "")]
	if info.get("ex", "") != "":
		text += "\n例句: " + info["ex"]
	text += "\n第一次看到 First seen: %s    次数 Times: %d" % [place, int(seen.get("times_seen", 0))]
	detail.text = text
