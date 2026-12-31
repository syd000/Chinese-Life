extends Control

const GAME_SCENE := "res://scenes/main/main.tscn"


func _ready() -> void:
	%Start.pressed.connect(func(): get_tree().change_scene_to_file(GAME_SCENE))
	%CreditsButton.pressed.connect(_show_credits.bind(true))
	%Back.pressed.connect(_show_credits.bind(false))
	%Quit.pressed.connect(_quit)
	_show_credits(false)


func _show_credits(value: bool) -> void:
	%Buttons.visible = not value
	%Credits.visible = value


func _quit() -> void:
	GameData.save_words()
	get_tree().quit()
