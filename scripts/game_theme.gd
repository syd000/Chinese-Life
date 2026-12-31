# THE COLORS OF THE WHOLE GAME.
# Open assets/ui/game_theme.tres (double-click it) and change the color pickers
# in the Inspector. Every scene updates, in the editor and in the game.
#
# To give a Label or Button one of the special looks, set its
# "Theme Type Variation" in the Inspector (or in code) to one of:
#   HeaderLabel  PinyinLabel  EnglishLabel  NewWordLabel  GrammarLabel
#   InteractionLabel  PromptLabel  ChoiceButton  CardButton
#   BackgroundPanel  BookPanel
@tool
extends Theme

const FONT := preload("res://assets/fonts/NotoSansSC-Regular.ttf")

@export_group("Surfaces")
@export var background := Color("e6d5b4"):
	set(v): background = v; rebuild()
@export var panel := Color("f7eeda"):
	set(v): panel = v; rebuild()
@export var border := Color("7c5c3e"):
	set(v): border = v; rebuild()
@export var border_width := 3:
	set(v): border_width = v; rebuild()

@export_group("Text")
@export var header_text := Color("4a2e1a"):
	set(v): header_text = v; rebuild()
@export var hanzi_text := Color("33251a"):
	set(v): hanzi_text = v; rebuild()
@export var pinyin_text := Color("7d6a55"):
	set(v): pinyin_text = v; rebuild()
@export var english_text := Color("8d7b66"):
	set(v): english_text = v; rebuild()
@export var interaction_text := Color("2f7a5b"):  # jade
	set(v): interaction_text = v; rebuild()
@export var new_word_text := Color("1f61b4"):     # blue
	set(v): new_word_text = v; rebuild()
@export var grammar_text := Color("a87000"):      # golden yellow
	set(v): grammar_text = v; rebuild()

@export_group("Buttons")
@export var jade_accent := Color("5b9c80"):
	set(v): jade_accent = v; rebuild()
@export var button_base := Color("dcc6a0"):
	set(v): button_base = v; rebuild()
@export var button_border := Color("6f5034"):
	set(v): button_border = v; rebuild()
@export var button_text := Color("3b2615"):
	set(v): button_text = v; rebuild()
@export var button_hover := Color("c3decd"):
	set(v): button_hover = v; rebuild()
@export var button_pressed := Color("8fc0a6"):
	set(v): button_pressed = v; rebuild()
@export var corner_radius := 8:
	set(v): corner_radius = v; rebuild()


func _init() -> void:
	rebuild()


func rebuild() -> void:
	default_font = FONT
	default_font_size = 16

	# Panels (dialogue box, clock, pause menu, pop-up definitions)
	set_stylebox("panel", "PanelContainer", _box(panel, border, border_width, 10))
	set_stylebox("panel", "TooltipPanel", _box(panel, border, border_width, 10))
	set_color("font_color", "TooltipLabel", hanzi_text)
	set_font_size("font_size", "TooltipLabel", 18)

	_variation("BackgroundPanel", "PanelContainer")
	set_stylebox("panel", "BackgroundPanel", _box(background, background, 0, 0, 0))
	_variation("BookPanel", "PanelContainer")
	set_stylebox("panel", "BookPanel", _box(panel, border, border_width * 3, 22, 14))

	# Text
	set_color("font_color", "Label", hanzi_text)
	for entry in [["HeaderLabel", header_text], ["PinyinLabel", pinyin_text],
			["EnglishLabel", english_text], ["NewWordLabel", new_word_text],
			["GrammarLabel", grammar_text], ["InteractionLabel", interaction_text],
			["PromptLabel", interaction_text]]:
		_variation(entry[0], "Label")
		set_color("font_color", entry[0], entry[1])
	set_color("font_outline_color", "PromptLabel", panel)
	set_constant("outline_size", "PromptLabel", 8)

	# Menu buttons (main menu, pause menu)
	_buttons("Button", button_base, button_border, button_hover, button_pressed)
	# Choices look like the dialogue panel
	_variation("ChoiceButton", "Button")
	_buttons("ChoiceButton", panel, border, panel, button_pressed)
	set_stylebox("hover", "ChoiceButton", _box(panel, jade_accent, border_width + 2, 8))
	# Dictionary cards
	_variation("CardButton", "Button")
	_buttons("CardButton", panel.lightened(0.3), button_base, button_hover, button_pressed)
	set_stylebox("disabled", "CardButton", _box(background, button_base, 2, 8))

	# Dictionary tabs
	set_stylebox("panel", "TabContainer", _box(panel, border, border_width, 10))
	set_stylebox("tab_selected", "TabContainer", _box(button_pressed, border, 2, 7))
	set_stylebox("tab_unselected", "TabContainer", _box(button_base, border, 1, 7))
	set_stylebox("tab_hovered", "TabContainer", _box(button_hover, border, 2, 7))
	set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	for c in ["font_selected_color", "font_unselected_color", "font_hovered_color"]:
		set_color(c, "TabContainer", button_text)


	# Volume sliders (Settings)
	set_stylebox("slider", "HSlider", _box(button_base, button_border, 2, 5, 6))
	for part in ["grabber_area", "grabber_area_highlight"]:
		set_stylebox(part, "HSlider", _box(jade_accent, button_border, 2, 5, 6))
	set_icon("grabber", "HSlider", _knob(panel))
	set_icon("grabber_highlight", "HSlider", _knob(button_hover))


# A round slider handle.
func _knob(fill: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	gradient.offsets = PackedFloat32Array([0.0, 0.68, 0.96])
	gradient.colors = PackedColorArray([fill, button_border, Color(button_border, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 24
	texture.height = 24
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _buttons(type: String, base: Color, edge: Color, hover: Color, pressed: Color) -> void:
	set_stylebox("normal", type, _box(base, edge, border_width, 8))
	set_stylebox("hover", type, _box(hover, edge, border_width, 8))
	set_stylebox("pressed", type, _box(pressed, edge, border_width, 8))
	set_stylebox("disabled", type, _box(background, edge, border_width, 8))
	set_stylebox("focus", type, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_hover_pressed_color"]:
		set_color(c, type, button_text)
	set_color("font_disabled_color", type, english_text)


func _variation(new_type: String, base_type: String) -> void:
	set_type_variation(new_type, base_type)


func _box(fill: Color, edge: Color, width: int, margin: int, radius := -1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(corner_radius if radius < 0 else radius)
	box.set_content_margin_all(margin)
	return box
