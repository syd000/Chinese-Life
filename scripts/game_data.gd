# AUTOLOAD "GameData"
# 1. Loads the JSON files in res://data/
# 2. Splits sentences into words
# 3. Remembers which words the player has seen
# 4. Checks your data when the game starts and reports typos
extends Node

signal word_added(word: String)

const SAVE_PATH := "user://vocabulary.json"
const PUNCTUATION := "，。！？、：；…“”‘’（）,.!?"

var words: Dictionary = {}       # words.json
var things: Dictionary = {}      # npcs.json + objects.json
var discovered: Dictionary = {}  # the player's saved dictionary


func _ready() -> void:
	words = _load_json("res://data/words.json")
	things = _load_json("res://data/objects.json")
	var npcs := _load_json("res://data/npcs.json")
	for id in npcs:
		npcs[id]["is_npc"] = true
		if things.has(id):
			push_warning("'%s' is in both npcs.json and objects.json" % id)
		things[id] = npcs[id]
	if FileAccess.file_exists(SAVE_PATH):
		discovered = _load_json(SAVE_PATH)
	_check_data()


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
func see_word(id: String, found_at: String) -> bool:
	if not words.has(id):
		return false
	var is_new := not discovered.has(id)
	if is_new:
		discovered[id] = {"found_at": found_at, "times_seen": 0,
			"recognized": false, "practiced": false}
	discovered[id]["times_seen"] = int(discovered[id].get("times_seen", 0)) + 1
	if is_new:
		word_added.emit(id.get_slice("#", 0))
	return is_new


func save_words() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(discovered, "\t"))


func _check_data() -> void:
	for id in things:
		var thing: Dictionary = things[id]
		var dialogue: Dictionary = thing.get("dialogue", {})
		if not dialogue.has("start"):
			push_warning("%s: dialogue needs a \"start\" part" % id)
		for path in [thing.get("sprite", "")] + thing.get("emotions", {}).values():
			if path != "" and not ResourceLoader.exists(path):
				push_warning("%s: picture not found: %s" % [id, path])
		for part_name in dialogue:
			var part: Dictionary = dialogue[part_name]
			var where := "%s > %s" % [id, part_name]
			if part.get("say", []).is_empty():
				push_warning(where + ": \"say\" is empty")
			for line in part.get("say", []):
				_check_words(line[0], where)
			for choice in part.get("choices", []):
				_check_words(choice[0], where)
				if choice.size() > 2 and choice[2] != "" and not dialogue.has(choice[2]):
					push_warning("%s: a choice goes to \"%s\", which does not exist" % [where, choice[2]])


func _check_words(sentence: String, where: String) -> void:
	for word in split_sentence(sentence):
		if word.id != "" and not words.has(word.id):
			push_warning("%s: add \"%s\" to words.json (or check the spaces)" % [where, word.id])
