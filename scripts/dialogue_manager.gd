
extends Node

signal dialogue_updated(data: Dictionary)
signal dialogue_closed

var current_node: Dictionary = {}
var speaker_id: String = ""
var line_index: int = 0
var show_english: bool = false
var active: bool = false

func interact(target: InteractableTarget):
	if active:
		return

	var data = target.get_data()

	if data.is_empty():
		return

	speaker_id = data.get("id", "") if target.target_type == "npc" else ""
	start_dialogue(data.get("intro_dialogue", ""), speaker_id)

func start_dialogue(dialogue_id: String, speaker: String = ""):
	var data = ContentDB.get_dialogue(dialogue_id)

	if data.is_empty():
		push_warning("Dialogue not found: " + dialogue_id)
		return

	speaker_id = speaker
	current_node = data
	line_index = 0
	show_english = false
	active = true

	update_dialogue()

func update_dialogue():
	var lines = current_node.get("lines", [])

	if lines.is_empty():
		close_dialogue()
		return

	var line = lines[line_index].duplicate(true)

	for token in line.get("tokens", []):
		var word_id = token.get("vocab_id", "")

		if word_id != "":
			token["is_new"] = not Vocabulary.is_discovered(word_id)
			Vocabulary.discover(word_id)

	var speaker_data = ContentDB.get_npc(speaker_id) if speaker_id != "" else {}

	var choices = current_node.get("choices", []).duplicate(true)

	if speaker_id != "":
		choices.append({
			"hanzi": "你可以用英语再说一遍吗？",
			"english": "Can you say that again in English?",
			"action": "english"
		})

	dialogue_updated.emit({
		"speaker_name": speaker_data.get("name", ""),
		"portrait": speaker_data.get("sprite", ""),
		"is_npc": speaker_id != "",
		"line": line,
		"choices": choices,
		"show_english": show_english,
		"has_next": line_index < lines.size() - 1
	})

func advance():
	if not active:
		return

	if show_english:
		show_english = false
		update_dialogue()
		return

	var lines = current_node.get("lines", [])

	if line_index < lines.size() - 1:
		line_index += 1
		show_english = false
		update_dialogue()
	elif current_node.get("choices", []).is_empty():
		close_dialogue()

func choose(index: int):
	if not active:
		return

	var choices = current_node.get("choices", []).duplicate(true)

	if speaker_id != "":
		choices.append({
			"hanzi": "你可以用英语再说一遍吗？",
			"action": "english"
		})

	if index < 0 or index >= choices.size():
		return

	var choice = choices[index]

	match choice.get("action", ""):
		"close":
			close_dialogue()
		"english":
			show_english = true
			update_dialogue()
		_:
			var next_id = choice.get("next", "")

			if next_id != "":
				start_dialogue(next_id, speaker_id)

func close_dialogue():
	active = false
	current_node.clear()
	speaker_id = ""
	line_index = 0
	show_english = false
	dialogue_closed.emit()
