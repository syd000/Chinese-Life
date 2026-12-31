
extends CharacterBody2D

@export var npc_id: String = ""
@export var wander_enabled: bool = false
@export var wander_speed: float = 25.0
@export var wander_radius: float = 40.0

@onready var sprite: Sprite2D = $Sprite2D

var npc_data: Dictionary = {}
var current_emotion: String = "neutral"
var wander_origin: Vector2
var wander_target: Vector2
var wander_timer: float = 0.0

func _ready():
	wander_origin = global_position
	wander_target = global_position
	load_npc()

func _physics_process(delta):
	if not wander_enabled or DialogueManager.active:
		velocity = Vector2.ZERO
		return

	wander_timer -= delta

	if global_position.distance_to(wander_target) < 5 or wander_timer <= 0:
		wander_target = wander_origin + Vector2(
			randf_range(-wander_radius, wander_radius),
			randf_range(-wander_radius, wander_radius)
		)
		wander_timer = randf_range(2.0, 4.0)

	velocity = global_position.direction_to(wander_target) * wander_speed
	move_and_slide()

	if abs(velocity.x) > 1:
		sprite.flip_h = velocity.x < 0

func load_npc():
	npc_data = ContentDB.get_npc(npc_id)

	if npc_data.is_empty():
		push_warning("NPC not found: " + npc_id)
		return

	current_emotion = npc_data.get("emotion", "neutral")
	update_sprite()

func update_sprite():
	var sprite_path = npc_data.get("sprite", "")
	var emotions = npc_data.get("emotion_sprites", {})

	if emotions.has(current_emotion):
		sprite_path = emotions[current_emotion]

	if sprite_path != "":
		var texture = load(sprite_path)

		if texture is Texture2D:
			sprite.texture = texture

func set_emotion(emotion: String):
	current_emotion = emotion
	update_sprite()
