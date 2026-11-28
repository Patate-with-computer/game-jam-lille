extends CharacterBody2D

@export var speed: float = 40.0
@export var pause_min: float = 0.3
@export var pause_max: float = 1.5

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT
]

var main: Node
var cell: Vector2i
var target: Vector2
var moving: bool = false
var wait_left: float = 0.0
var last_direction: String = "down"


func _ready() -> void:
	collision_mask = 0
	play_idle()


func setup(main_node: Node, start_cell: Vector2i) -> void:
	main = main_node
	cell = start_cell
	global_position = main.cell_to_world(cell)
	wait_left = randf_range(pause_min, pause_max)


func play_idle() -> void:
	sprite.play("idle_" + last_direction)


func update_animation() -> void:
	if velocity.length() > 0.0:
		var direction := get_direction_name(velocity)
		last_direction = direction
		sprite.play("walk_" + direction)
	else:
		sprite.play("idle_" + last_direction)


func get_direction_name(dir: Vector2) -> String:
	if abs(dir.x) > abs(dir.y):
		return "right" if dir.x > 0.0 else "left"
	return "down" if dir.y > 0.0 else "up"


func pick_next_cell() -> void:
	var options: Array[Vector2i] = []
	for d in DIRECTIONS:
		if main.is_walkable(cell + d):
			options.append(cell + d)

	if options.is_empty():
		wait_left = pause_max
		return

	cell = options.pick_random()
	target = main.cell_to_world(cell)
	moving = true


func _physics_process(delta: float) -> void:
	if moving:
		var to_target := target - global_position
		var step := speed * delta

		if to_target.length() <= step:
			# Arrivé sur la cellule : on se cale dessus et on fait une pause
			global_position = target
			velocity = Vector2.ZERO
			moving = false
			wait_left = randf_range(pause_min, pause_max)
		else:
			velocity = to_target.normalized() * speed
	else:
		velocity = Vector2.ZERO
		wait_left -= delta
		if wait_left <= 0.0:
			pick_next_cell()

	move_and_slide()
	update_animation()
