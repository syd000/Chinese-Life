# Used by EVERY object and NPC (scenes/world/interactable.tscn).
# In the Inspector you only set "Id". Everything else comes from
# data/npcs.json or data/objects.json.
class_name Interactable
extends CharacterBody2D

@export var id := ""

@onready var sprite: Sprite2D = $Sprite2D
@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var prompt: Label = $Prompt

var data: Dictionary = {}
var emotion := ""
var reach := 70.0      # how close the player must be
var _home: Vector2
var _target: Vector2
var _wait := 0.0


func _ready() -> void:
	prompt.visible = false
	data = GameData.things.get(id, {})
	if data.is_empty():
		push_warning("No entry called '%s' in npcs.json or objects.json" % id)
		return
	add_to_group("interactables")
	_home = global_position
	_target = global_position
	reach = data.get("reach", reach)
	var size: Array = data.get("size", [30, 55] if data.get("is_npc", false) else [32, 32])
	var box := RectangleShape2D.new()
	box.size = Vector2(size[0], size[1])
	shape.shape = box
	set_emotion(data.get("emotion", ""))


# Uses data.emotions[name] if there is one, otherwise data.sprite.
func set_emotion(new_emotion: String) -> void:
	emotion = new_emotion
	var path: String = data.get("emotions", {}).get(emotion, data.get("sprite", ""))
	if path != "" and ResourceLoader.exists(path):
		sprite.texture = load(path)
	var height: float = data.get("height", 70 if data.get("is_npc", false) else 32)
	sprite.scale = Vector2.ONE * (height / sprite.texture.get_height())
	prompt.position.y = -height / 2 - 26


func is_under_mouse() -> bool:
	return sprite.get_rect().has_point(sprite.get_local_mouse_position())


func current_texture() -> Texture2D:
	return sprite.texture


# Optional wandering: set "wander": 40 in the data. Stops during dialogue.
func _physics_process(delta: float) -> void:
	var radius: float = data.get("wander", 0)
	if radius <= 0 or Dialogue.active:
		return
	_wait -= delta
	if _wait <= 0:
		_wait = randf_range(2.0, 4.0)
		_target = _home + Vector2(randf_range(-radius, radius), randf_range(-radius, radius))
	if global_position.distance_to(_target) < 3:
		return
	velocity = global_position.direction_to(_target) * data.get("speed", 25.0)
	move_and_slide()
	sprite.flip_h = velocity.x < 0
