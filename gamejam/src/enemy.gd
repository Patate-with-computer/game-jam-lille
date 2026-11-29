extends CharacterBody2D

@export var speed: float = 40.0
@export var pause_min: float = 0.3
@export var pause_max: float = 1.5

@export var detect_range: float = 100.0
@export var stop_distance: float = 14.0
@export var chase_speed: float = 55.0

@export var max_lives: int = 2

const KNOCK_SPEED := 160.0
const STUN_TIME := 0.35
const HIT_INVINCIBLE := 0.3

const HIT_COLOR := Color(1.0, 0.25, 0.25)
const BLOOD_COLOR := Color(0.25, 0.85, 0.2)
const DEAD_COLOR := Color(0.3, 0.3, 0.35)
const DEATH_PUSH := 14.0
const DEATH_FALL_TIME := 0.3
const CORPSE_TIME := 10.0


const APPLE_SCRIPT := preload("res://src/apple.gd")

@export_range(0.0, 1.0) var apple_drop_chance: float = 0.7

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT
]
const NO_CELL := Vector2i(-999999, -999999)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var main: Node
var lives: int = 2
var is_dead: bool = false
var cell: Vector2i
var prev_cell: Vector2i = NO_CELL
var target: Vector2
var moving: bool = false
var knocked: bool = false
var hit_cooldown: float = 0.0
var wait_left: float = 0.0
var stuck_time: float = 0.0
var last_direction: String = "down"
var flash_tween: Tween


func _ready() -> void:
	lives = max_lives
	collision_layer = 1 << 1
	collision_mask = 1 << 0
	play_idle()


func setup(main_node: Node, start_cell: Vector2i) -> void:
	main = main_node
	cell = start_cell
	global_position = main.cell_to_world(cell)
	wait_left = randf_range(pause_min, pause_max)


func _exit_tree() -> void:
	if main != null and is_instance_valid(main):
		main.release(cell)
		main.release(prev_cell)


func is_chasing() -> bool:
	var player: Node2D = main.player
	if player == null or player.is_dead:
		return false
	return global_position.distance_to(player.global_position) <= detect_range


func take_hit(from_dir: Vector2) -> void:
	if is_dead or hit_cooldown > 0.0:
		return

	lives -= 1

	if lives <= 0:
		is_dead = true
		spawn_blood(from_dir, 18)
		call_deferred("_die", from_dir)
		return

	hit_cooldown = HIT_INVINCIBLE
	spawn_blood(from_dir, 8)
	flash_red()

	if moving and prev_cell != NO_CELL:
		var d_prev: float = global_position.distance_to(main.cell_to_world(prev_cell))
		var d_next: float = global_position.distance_to(target)
		if d_prev < d_next:
			main.release(cell)
			cell = prev_cell
		else:
			main.release(prev_cell)
		prev_cell = NO_CELL

	var step: Vector2i
	if abs(from_dir.x) >= abs(from_dir.y):
		step = Vector2i(int(sign(from_dir.x)), 0)
	else:
		step = Vector2i(0, int(sign(from_dir.y)))

	var knock_cell: Vector2i = cell + step
	if main.is_walkable(knock_cell) and not main.is_occupied(knock_cell):
		main.release(cell)
		cell = knock_cell
		main.reserve(cell)

	target = main.cell_to_world(cell)
	moving = true
	knocked = true
	collision_mask = 0


func flash_red() -> void:
	if flash_tween != null:
		flash_tween.kill()
	flash_tween = create_tween()
	for i in 3:
		flash_tween.tween_property(sprite, "modulate", HIT_COLOR, 0.06)
		flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.06)


func spawn_blood(from_dir: Vector2, amount: int) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = from_dir
	p.spread = 55.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.damping_min = 80.0
	p.damping_max = 120.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = BLOOD_COLOR

	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = fade

	main.add_child(p)
	p.global_position = global_position
	p.emitting = true
	p.finished.connect(p.queue_free)


func _die(from_dir: Vector2) -> void:
	moving = false
	knocked = false
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0

	main.release(cell)
	main.release(prev_cell)
	cell = NO_CELL
	prev_cell = NO_CELL

	if flash_tween != null:
		flash_tween.kill()
	sprite.modulate = Color.WHITE
	sprite.play("idle_" + last_direction)
	sprite.pause()

	# Le cadavre quitte le conteneur des ennemis vivants (main le remplace)
	# et se place juste au-dessus de la map, sous le reste
	var game := main
	reparent(game)
	game.move_child(self, min(1, game.get_child_count() - 1))
	_drop_apple()

	var dir := from_dir.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var side := 1.0 if dir.x >= 0.0 else -1.0

	var fall := create_tween().set_parallel(true)
	fall.tween_property(self, "global_position", global_position + dir * DEATH_PUSH, DEATH_FALL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(self, "rotation", deg_to_rad(90.0) * side, DEATH_FALL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(sprite, "modulate", DEAD_COLOR, DEATH_FALL_TIME + 0.1)

	var vanish := create_tween()
	vanish.tween_interval(DEATH_FALL_TIME + CORPSE_TIME)
	vanish.tween_property(self, "modulate:a", 0.0, 1.0)
	vanish.tween_callback(queue_free)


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
		var dist: float = global_position.distance_to(player_pos)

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
	if is_dead:
		return

	hit_cooldown = max(hit_cooldown - delta, 0.0)

	var current_speed := speed
	if knocked:
		current_speed = KNOCK_SPEED
	elif is_chasing():
		current_speed = chase_speed

	if moving:
		var to_target := target - global_position
		var step := current_speed * delta

		if to_target.length() <= step:
			global_position = target
			velocity = Vector2.ZERO
			moving = false
			stuck_time = 0.0
			if prev_cell != NO_CELL:
				main.release(prev_cell)
				prev_cell = NO_CELL

			if knocked:
				knocked = false
				collision_mask = 1 << 0
				wait_left = STUN_TIME
			else:
				wait_left = 0.0 if is_chasing() else randf_range(pause_min, pause_max)
		else:
			velocity = to_target.normalized() * current_speed
	else:
		velocity = Vector2.ZERO
		wait_left -= delta
		if wait_left <= 0.0:
			pick_next_cell()

	move_and_slide()

	if moving and not knocked and prev_cell != NO_CELL:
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


func _drop_apple() -> void:
	if randf() > apple_drop_chance:
		return
	var apple := APPLE_SCRIPT.new()
	main.add_child(apple)
	apple.global_position = global_position
	# au-dessus du cadavre et de l'herbe, sous les ennemis vivants et le joueur
	main.move_child(apple, main.enemy_container.get_index())
