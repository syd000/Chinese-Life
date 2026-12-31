
extends CharacterBody2D

@export var walk_speed: float = 100.0
@export var run_speed: float = 165.0

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_area: Area2D = $InteractionArea

var facing: String = "down"
var nearby_target: InteractableTarget = null

func _ready():
	interaction_area.area_entered.connect(_on_area_entered)
	interaction_area.area_exited.connect(_on_area_exited)

func _physics_process(_delta):
	move_player()
	update_animation()
	update_nearest_target()

func move_player():
	if DialogueManager.active:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var direction = Input.get_vector(
		"move_left", "move_right",
		"move_up", "move_down"
	)

	var speed = run_speed if Input.is_action_pressed("run") else walk_speed

	velocity = direction * speed
	move_and_slide()

	if direction != Vector2.ZERO:
		if abs(direction.x) > abs(direction.y):
			facing = "right" if direction.x > 0 else "left"
		else:
			facing = "down" if direction.y > 0 else "up"

func update_animation():
	if animation.sprite_frames == null:
		return

	var state = "idle"

	if velocity.length() > 1.0:
		state = "run" if Input.is_action_pressed("run") else "walk"

	var anim_name = state + "_" + facing

	if animation.sprite_frames.has_animation(anim_name):
		if animation.animation != anim_name:
			animation.play(anim_name)

func _on_area_entered(area: Area2D):
	if area.is_in_group("interactables"):
		update_nearest_target()

func _on_area_exited(area: Area2D):
	if area == nearby_target:
		nearby_target = null

	update_nearest_target()

func update_nearest_target():
	var closest: Area2D = null
	var closest_distance = INF

	for area in interaction_area.get_overlapping_areas():
		if not area is InteractableTarget:
			continue

		var distance = global_position.distance_to(area.global_position)

		if distance < closest_distance:
			closest_distance = distance
			closest = area

	if nearby_target != closest:
		if is_instance_valid(nearby_target):
			nearby_target.set_prompt_visible(false)

		nearby_target = closest

		if is_instance_valid(nearby_target):
			nearby_target.set_prompt_visible(true)

func _unhandled_input(event):
	if event.is_action_pressed("interact"):
		if is_instance_valid(nearby_target):
			DialogueManager.interact(nearby_target)
			get_viewport().set_input_as_handled()
