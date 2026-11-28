extends CharacterBody2D

@export var speed: float = 40.0
@export var pause_min: float = 0.3
@export var pause_max: float = 1.5

@export var detect_range: float = 100.0
@export var stop_distance: float = 14.0
@export var chase_speed: float = 55.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT
]
const NO_CELL := Vector2i(-999999, -999999)

var main: Node
var cell: Vector2i
var prev_cell: Vector2i = NO_CELL
var target: Vector2
var moving: bool = false
var wait_left: float = 0.0
var stuck_time: float = 0.0
var last_direction: String = "down"


func _ready() -> void:
	collision_layer = 1 << 1
	collision_mask = 1 << 0
	play_idle()


func is_chasing() -> bool:
	var player: Node2D = main.player
	if player == null or player.is_dead:
		return false
	return global_position.distance_to(player.global_position) <= detect_range


func setup(main_node: Node, start_cell: Vector2i) -> void:
	main = main_node
	cell = start_cell
	global_position = main.cell_to_world(cell)
	wait_left = randf_range(pause_min, pause_max)

func take_hit(_from_dir: Vector2) -> void:
	queue_free()


func _exit_tree() -> void:
	if main != null and is_instance_valid(main):
		main.release(cell)
		main.release(prev_cell)


func play_idle() -> void:
	sprite.play("idle_" + last_direction)


func update_animation() -> void:
	if velocity.length() > 0.0:
		last_direction = get_direction_name(velocity)
		sprite.play("walk_" + last_direction)
	else:
		sprite.play("idle_" + last_direction)


func get_direction_name(dir: Vector2) -> String:
	if abs(dir.x) > abs(dir.y):
		return "right" if dir.x > 0.0 else "left"
	return "down" if dir.y > 0.0 else "up"


func pick_next_cell() -> void:
	var options: Array[Vector2i] = []
	for d in DIRECTIONS:
		var c: Vector2i = cell + d
		if main.is_walkable(c) and not main.is_occupied(c):
			options.append(c)

	if options.is_empty():
		wait_left = randf_range(pause_min, pause_max)
		return

	var next_cell: Vector2i

	if is_chasing():
		var player_pos: Vector2 = main.player.global_position
		var dist := global_position.distance_to(player_pos)

		if dist <= stop_distance:
			wait_left = 0.1
			return

		next_cell = options[0]
		var best := INF
		for c in options:
			var d: float = main.cell_to_world(c).distance_to(player_pos)
			if d < best:
				best = d
				next_cell = c

		if best >= dist:
			wait_left = 0.1
			return
	else:
		next_cell = options.pick_random()

	prev_cell = cell
	cell = next_cell
	main.reserve(cell)
	target = main.cell_to_world(cell)
	moving = true


func _physics_process(delta: float) -> void:
	var current_speed := chase_speed if is_chasing() else speed

	if moving:
		var to_target := target - global_position
		var step := current_speed * delta

		if to_target.length() <= step:
			global_position = target
			velocity = Vector2.ZERO
			moving = false
			stuck_time = 0.0
			main.release(prev_cell)
			prev_cell = NO_CELL
			wait_left = 0.0 if is_chasing() else randf_range(pause_min, pause_max)
		else:
			velocity = to_target.normalized() * current_speed
	else:
		velocity = Vector2.ZERO
		wait_left -= delta
		if wait_left <= 0.0:
			pick_next_cell()

	move_and_slide()

	if moving:
		if get_real_velocity().length() < speed * 0.2:
			stuck_time += delta
			if stuck_time > 0.5:
				main.release(cell)
				cell = prev_cell
				prev_cell = NO_CELL
				target = main.cell_to_world(cell)
				stuck_time = 0.0
		else:
			stuck_time = 0.0

	update_animation()
