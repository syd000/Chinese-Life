
extends Node

const NPC_FILE = "res://data/npcs.json"
const OBJECT_FILE = "res://data/interactables.json"
const DIALOGUE_FILE = "res://data/dialogue.json"
const VOCAB_FILE = "res://data/vocabulary.json"

var npcs: Dictionary = {}
var interactables: Dictionary = {}
var dialogues: Dictionary = {}
var vocabulary: Dictionary = {}

func _ready():
	npcs = load_json(NPC_FILE)
	interactables = load_json(OBJECT_FILE)
	dialogues = load_json(DIALOGUE_FILE)
	vocabulary = load_json(VOCAB_FILE)

func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: " + path)
		return {}

	var file = FileAccess.open(path, FileAccess.READ)
	var json = JSON.new()
	var error = json.parse(file.get_as_text())

	if error != OK:
		push_error("JSON error in " + path + ": " + json.get_error_message())
		return {}

	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("Expected a JSON dictionary: " + path)
		return {}

	return json.data

func get_npc(id: String) -> Dictionary:
	return npcs.get(id, {})

func get_interactable(id: String) -> Dictionary:
	return interactables.get(id, {})

func get_dialogue(id: String) -> Dictionary:
	return dialogues.get(id, {})

func get_word(id: String) -> Dictionary:
	return vocabulary.get(id, {})
