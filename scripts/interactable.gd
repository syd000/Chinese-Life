class_name InteractableTarget
extends Area2D

@export_enum("npc", "object") var target_type: String = "object"
@export var target_id: String = ""

var prompt: Label

func _ready():
	add_to_group("interactables")
	monitoring = true

	prompt = Label.new()
	prompt.text = "E"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(-15, -40)
	prompt.visible = false

	add_child(prompt)

func set_prompt_visible(value: bool):
	if is_instance_valid(prompt):
		prompt.visible = value

func get_data() -> Dictionary:
	if target_type == "npc":
		return ContentDB.get_npc(target_id)

	return ContentDB.get_interactable(target_id)
