extends CharacterBody2D

const FEET := Vector2(0, 0)
const MAX_LIVES := 8
const CONTACT_MARGIN := 2.0
const INVINCIBLE_TIME := 1.0
const BLINK_INTERVAL := 0.08
const KNOCKBACK_FORCE := 160.0
const KNOCKBACK_DECAY := 600.0
const HURT_COLOR := Color(1.0, 0.3, 0.3)

const DEATH_SLOWMO := 0.3
const DEATH_DARKEN_TIME := 1.2
const DEATH_PAUSE := 0.8
const SCALE_IN := Vector2(1.0, 1.0)
const SCALE_OUT := Vector2(3.0, 3.0)

signal burrowed

var burrowing := false
var emerging := false

signal worm_died
signal entered_puzzle
signal exited_puzzle
signal lives_changed(lives: int)

@export var SPEED: float = 100.0
@export var can_move := true

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var lives: int = MAX_LIVES
var invincible := false
var knockback := Vector2.ZERO
var is_dead := false
var is_exiting_dirt := false
var waiting_for_transition: PackedScene = null
var main: Node


func _ready() -> void:
	add_to_group("worm")
	collision_layer = 1
	collision_mask = (1 << 0) | (1 << 1)
	animation.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if main != null and not invincible and not burrowing and not emerging:
		_check_contact()

	var locked := is_exiting_dirt or not can_move
	var direction := Vector2.ZERO

	if locked:
		velocity = Vector2.ZERO
	else:
		direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		velocity = direction * SPEED

	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)

	if main != null:
		var motion := velocity * delta
		if main.is_wall_at(global_position + FEET + Vector2(motion.x, 0)):
			velocity.x = 0
		if main.is_wall_at(global_position + FEET + Vector2(0, motion.y)):
			velocity.y = 0

	move_and_slide()

	if locked:
		return

	if direction.x != 0:
		animation.flip_h = direction.x < 0
	if direction != Vector2.ZERO:
		_play_animation("moving")
	else:
		_play_animation("idle")


func _check_contact() -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = body_shape.global_transform
	query.collision_mask = 1 << 1
	query.margin = CONTACT_MARGIN
	query.exclude = [get_rid()]

	var hits := get_world_2d().direct_space_state.intersect_shape(query, 8)
	for hit in hits:
		var body := hit["collider"] as Node2D
		if body != null and body.has_method("take_hit"):
			take_damage(body.global_position)
			return


func take_damage(from_pos: Vector2) -> void:
	if is_dead or invincible:
		return

	lives -= 1
	lives_changed.emit(lives)

	if lives <= 0:
		die()
		return

	knockback = (global_position - from_pos).normalized() * KNOCKBACK_FORCE
	_start_invincibility()


func _start_invincibility() -> void:
	invincible = true
	var elapsed := 0.0
	var faded := false
	while elapsed < INVINCIBLE_TIME:
		if is_dead:
			return
		faded = not faded
		var c := HURT_COLOR if elapsed < 0.2 else Color.WHITE
		c.a = 0.25 if faded else 1.0
		animation.modulate = c
		await get_tree().create_timer(BLINK_INTERVAL).timeout
		elapsed += BLINK_INTERVAL
	animation.modulate = Color.WHITE
	invincible = false


func start_puzzle_entry(next_scene: PackedScene = null) -> void:
	if is_dead:
		return

	can_move = false
	is_exiting_dirt = false
	waiting_for_transition = next_scene
	velocity = Vector2.ZERO
	_play_animation("going_in_dirt")


func start_puzzle_exit(next_scene: PackedScene = null) -> void:
	if is_dead or is_exiting_dirt:
		return
	can_move = false
	is_exiting_dirt = true
	waiting_for_transition = next_scene
	velocity = Vector2.ZERO
	_play_animation("getting_out_of_dirt")

func burrow_in() -> void:
	if is_dead:
		return

	burrowing = true
	can_move = false
	velocity = Vector2.ZERO
	scale = SCALE_OUT
	_play_animation("going_in_dirt")


func emerge(target_scale: Vector2 = SCALE_IN) -> void:
	if is_dead:
		return

	emerging = true
	can_move = false
	velocity = Vector2.ZERO
	scale = target_scale
	_play_animation("getting_out_of_dirt")


func die() -> void:
	if is_dead:
		return
	is_dead = true
	can_move = false
	is_exiting_dirt = false
	burrowing = false
	emerging = false
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	animation.modulate = Color.WHITE
	_play_animation("death")

	Engine.time_scale = DEATH_SLOWMO

	var darken := create_tween()
	darken.set_ignore_time_scale(true)
	darken.tween_property(animation, "modulate", Color(0.35, 0.35, 0.4), DEATH_DARKEN_TIME)
	await darken.finished

	await get_tree().create_timer(DEATH_PAUSE, true, false, true).timeout

	Engine.time_scale = 1.0
	worm_died.emit()


func _play_animation(anim_name: String) -> void:
	if animation.sprite_frames and animation.sprite_frames.has_animation(anim_name):
		if animation.animation != anim_name:
			animation.play(anim_name)


func _on_animation_finished() -> void:
	var anim := animation.animation

	if anim == "going_in_dirt":
		if burrowing:
			burrowed.emit()
			return

		if waiting_for_transition != null:
			get_tree().change_scene_to_packed(waiting_for_transition)
			return

		can_move = true
		entered_puzzle.emit()
		_play_animation("idle")

	elif anim == "getting_out_of_dirt":
		if emerging:
			emerging = false
			can_move = true
			_play_animation("idle")
			return
		exited_puzzle.emit()
		if waiting_for_transition != null:
			get_tree().change_scene_to_packed(waiting_for_transition)

func heal(amount: int = 1) -> bool:
	if is_dead or lives >= MAX_LIVES:
		return false
	lives = mini(lives + amount, MAX_LIVES)
	lives_changed.emit(lives)
	return true
