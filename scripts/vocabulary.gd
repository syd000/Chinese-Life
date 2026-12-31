
extends Node

signal word_discovered(word_id: String)

const SAVE_PATH = "user://vocabulary.json"

var discovered: Dictionary = {}

func _ready():
	load_vocabulary()

func discover(word_id: String):
	if word_id.is_empty() or discovered.has(word_id):
		return

	discovered[word_id] = {
		"discovered": true,
		"recognized": false,
		"practiced": false
	}

	save_vocabulary()
	word_discovered.emit(word_id)

func is_discovered(word_id: String) -> bool:
	return discovered.has(word_id)

func load_vocabulary():
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var json = JSON.new()

	if json.parse(file.get_as_text()) == OK:
		if typeof(json.data) == TYPE_DICTIONARY:
			discovered = json.data

func save_vocabulary():
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(discovered, "\t"))
