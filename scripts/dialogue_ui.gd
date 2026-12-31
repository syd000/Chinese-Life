
extends Control

const FONT_PATH = "res://assets/fonts/NotoSansSC-Regular.ttf"

var upper_row: HBoxContainer
var portrait: TextureRect
var choices_box: VBoxContainer
var dialogue_panel: PanelContainer
var name_label: Label
var sentence_row: HBoxContainer
var english_label: Label
var continue_label: Label
var current_choices: Array = []

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build_ui()

	DialogueManager.dialogue_updated.connect(show_dialogue)
	DialogueManager.dialogue_closed.connect(hide_dialogue)

	hide_dialogue()

func build_ui():
	var font = load(FONT_PATH)

	upper_row = HBoxContainer.new()
	upper_row.anchor_left = 0
	upper_row.anchor_right = 1
	upper_row.anchor_top = 1
	upper_row.anchor_bottom = 1
	upper_row.offset_left = 30
	upper_row.offset_right = -30
	upper_row.offset_top = -390
	upper_row.offset_bottom = -195
	add_child(upper_row)

	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(150, 180)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	upper_row.add_child(portrait)

	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper_row.add_child(spacer)

	choices_box = VBoxContainer.new()
	choices_box.custom_minimum_size.x = 310
	upper_row.add_child(choices_box)

	dialogue_panel = PanelContainer.new()
	dialogue_panel.anchor_left = 0
	dialogue_panel.anchor_right = 1
	dialogue_panel.anchor_top = 1
	dialogue_panel.anchor_bottom = 1
	dialogue_panel.offset_left = 24
	dialogue_panel.offset_right = -24
	dialogue_panel.offset_top = -185
	dialogue_panel.offset_bottom = -20
	add_child(dialogue_panel)

	var content = VBoxContainer.new()
	dialogue_panel.add_child(content)

	name_label = Label.new()
	name_label.add_theme_font_override("font", font)
	name_label.add_theme_font_size_override("font_size", 19)
	content.add_child(name_label)

	sentence_row = HBoxContainer.new()
	sentence_row.add_theme_constant_override("separation", 8)
	content.add_child(sentence_row)

	english_label = Label.new()
	english_label.add_theme_font_override("font", font)
	english_label.add_theme_font_size_override("font_size", 16)
	english_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(english_label)

	continue_label = Label.new()
	continue_label.text = "按 E 继续"
	continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	content.add_child(continue_label)

func show_dialogue(data: Dictionary):
	visible = true

	name_label.text = data.get("speaker_name", "")
	name_label.visible = data.get("is_npc", false)

	var portrait_path = data.get("portrait", "")
	portrait.texture = load(portrait_path) if portrait_path != "" else null
	portrait.visible = data.get("is_npc", false)

	build_sentence(data.get("line", {}).get("tokens", []))

	english_label.text = data.get("line", {}).get("english", "") if data.get("show_english", false) else ""

	var has_next = data.get("has_next", false)
	var choices = data.get("choices", [])

	continue_label.visible = has_next or choices.is_empty()
	continue_label.text = "按 E 继续" if has_next else "按 E 结束"

	build_choices(data.get("choices", []))

func build_sentence(tokens: Array):
	for child in sentence_row.get_children():
		child.queue_free()

	for token in tokens:
		var word = VBoxContainer.new()
		word.add_theme_constant_override("separation", 0)

		var pinyin = Label.new()
		pinyin.text = token.get("pinyin", "")
		pinyin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pinyin.add_theme_font_size_override("font_size", 13)
		word.add_child(pinyin)

		var hanzi = Label.new()
		hanzi.text = token.get("hanzi", "")
		hanzi.add_theme_font_size_override("font_size", 27)

		if token.get("is_new", false):
			hanzi.add_theme_color_override("font_color", Color("#34D399"))
		elif token.get("grammar", false):
			hanzi.add_theme_color_override("font_color", Color("#FBBF24"))

		word.add_child(hanzi)
		sentence_row.add_child(word)

func build_choices(choices: Array):
	current_choices = choices

	for child in choices_box.get_children():
		child.queue_free()

	for i in range(choices.size()):
		var button = Button.new()
		button.text = str(i + 1) + ". " + choices[i].get("hanzi", "")
		button.add_theme_font_size_override("font_size", 17)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_choice_pressed.bind(i))
		choices_box.add_child(button)

func _on_choice_pressed(index: int):
	DialogueManager.choose(index)

func _unhandled_input(event):
	if not visible:
		return

	if event.is_action_pressed("interact"):
		if continue_label.visible:
			DialogueManager.advance()
			get_viewport().set_input_as_handled()

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var index = event.keycode - KEY_1

			if index < current_choices.size():
				DialogueManager.choose(index)
				get_viewport().set_input_as_handled()

func hide_dialogue():
	visible = false
