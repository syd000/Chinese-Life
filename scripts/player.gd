extends CharacterBody2D

@export var walk_speed := 100.0
@export var run_speed := 165.0

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = $Camera2D

# The sprite sheets only face RIGHT. For left we use the same animation, flipped.
var facing := "down"   # down, down_right, right, up_right, up
var nearby: Interactable = null
var hovered: Interactable = null   # under the mouse
var _floor := Rect2()
var _straight_time := 0.0


func _ready() -> void:
	# Keep the player and camera inside the painted floor.
	var map := get_parent().get_node_or_null("TileMapLayer") as TileMapLayer
	if map:
		var used := map.get_used_rect()
		var tile := Vector2(map.tile_set.tile_size)
		_floor = map.transform * Rect2(Vector2(used.position) * tile, Vector2(used.size) * tile)
		camera.limit_left = int(_floor.position.x)
		camera.limit_top = int(_floor.position.y)
		camera.limit_right = int(_floor.end.x)
		camera.limit_bottom = int(_floor.end.y)


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if not Dialogue.active:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var running := Input.is_action_pressed("run")
	velocity = direction * (run_speed if running else walk_speed)
	move_and_slide()
	if _floor.has_area():
		# The margins keep the whole sprite on the floor.
		position = position.clamp(_floor.position + Vector2(24, 30), _floor.end - Vector2(24, 30))

	if direction != Vector2.ZERO:
		# Two keys are never released at exactly the same moment, so wait a
		# moment before turning from a diagonal to a straight direction.
		var straight := is_zero_approx(direction.x) or is_zero_approx(direction.y)
		_straight_time = _straight_time + delta if straight else 0.0
		var moving := animation.animation.begins_with("walk") or animation.animation.begins_with("run")
		if not (moving and straight and facing.contains("_") and _straight_time < 0.1):
			_face(direction)
		animation.play(("run_" if running else "walk_") + facing)
	elif not (animation.animation.begins_with("interact") and animation.is_playing()):
		animation.play("idle_" + facing)

	_find_nearby()


func _face(direction: Vector2) -> void:
	var d := direction.normalized()
	if absf(d.x) > 0.38:   # 0.38 = halfway between straight and diagonal
		animation.flip_h = d.x < 0
		if absf(d.y) > 0.38:
			facing = "down_right" if d.y > 0 else "up_right"
		else:
			facing = "right"
	else:
		facing = "down" if d.y > 0 else "up"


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


# Hand cursor over people and objects.
func _process(_delta: float) -> void:
	hovered = null
	# Only when the mouse is not over the UI.
	if not Dialogue.active and get_viewport().gui_get_hovered_control() == null:
		for thing: Interactable in get_tree().get_nodes_in_group("interactables"):
			if thing.is_under_mouse():
				hovered = thing
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hovered else Input.CURSOR_ARROW)


# Pausing or leaving the scene puts the normal cursor back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


# Press E next to something, or click it when you are close enough.
func _unhandled_input(event: InputEvent) -> void:
	if Dialogue.active:
		return
	if nearby and event.is_action_pressed("interact") and not event.is_echo():
		_talk(nearby)
	elif hovered and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and global_position.distance_to(hovered.global_position) <= hovered.reach:
		_talk(hovered)


func _talk(thing: Interactable) -> void:
	_face(thing.global_position - global_position)
	animation.play("interact_" + facing)
	Dialogue.open(thing)
	get_viewport().set_input_as_handled()
