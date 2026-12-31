extends CharacterBody2D

@export var walk_speed := 100.0
@export var run_speed := 165.0

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D

var facing := "down"
var nearby: Interactable = null


func _physics_process(_delta: float) -> void:
	var direction := Vector2.ZERO
	if not Dialogue.active:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var running := Input.is_action_pressed("run")
	velocity = direction * (run_speed if running else walk_speed)
	move_and_slide()

	if direction != Vector2.ZERO:
		if absf(direction.x) > absf(direction.y):
			facing = "right" if direction.x > 0 else "left"
		else:
			facing = "down" if direction.y > 0 else "up"
	var state := "idle"
	if direction != Vector2.ZERO:
		state = "run" if running else "walk"
	animation.play(state + "_" + facing)

	_find_nearby()


# Picks the closest thing within reach and shows its "E".
func _find_nearby() -> void:
	var closest: Interactable = null
	var best := INF
	for thing: Interactable in get_tree().get_nodes_in_group("interactables"):
		var distance := global_position.distance_to(thing.global_position)
		thing.prompt.visible = false
		if distance <= thing.reach and distance < best:
			best = distance
			closest = thing
	nearby = closest
	if nearby:
		nearby.prompt.visible = not Dialogue.active


func _unhandled_input(event: InputEvent) -> void:
	if not Dialogue.active and nearby and event.is_action_pressed("interact") and not event.is_echo():
		Dialogue.open(nearby)
		get_viewport().set_input_as_handled()
