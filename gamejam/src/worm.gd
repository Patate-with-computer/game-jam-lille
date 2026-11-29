extends CharacterBody2D

@export var SPEED: float = 100.0
@onready var animation: AnimatedSprite2D = $AnimatedSprite2D

signal worm_died
signal entered_puzzle
signal exited_puzzle

var can_move := false
var is_dead := false
var is_exiting_dirt := false
var waiting_for_transition: PackedScene = null

func _ready() -> void:
	add_to_group("worm")
	animation.animation_finished.connect(_on_animation_finished)

func _physics_process(_delta: float) -> void:
	if is_dead or is_exiting_dirt or not can_move:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = direction * SPEED
	move_and_slide()
	if direction.x != 0:
		animation.flip_h = direction.x < 0
	if direction != Vector2.ZERO:
		_play_animation("moving")
	else:
		_play_animation("idle")

func start_puzzle_entry() -> void:
	if is_dead: return
	can_move = false
	is_exiting_dirt = false
	_play_animation("going_in_dirt")

func start_puzzle_exit(next_scene: PackedScene = null) -> void:
	if is_dead or is_exiting_dirt: return
	can_move = false
	is_exiting_dirt = true
	waiting_for_transition = next_scene
	velocity = Vector2.ZERO
	_play_animation("going_out_of_dirt")

func die() -> void:
	if is_dead: return
	is_dead = true
	can_move = false
	is_exiting_dirt = false
	velocity = Vector2.ZERO
	_play_animation("death")
	worm_died.emit()

func _play_animation(anim_name: String) -> void:
	if animation.sprite_frames and animation.sprite_frames.has_animation(anim_name):
		if animation.animation != anim_name:
			animation.play(anim_name)

func _on_animation_finished() -> void:
	if animation.animation == "going_in_dirt":
		can_move = true
		entered_puzzle.emit()
		_play_animation("idle")
	elif animation.animation == "going_out_of_dirt":
		exited_puzzle.emit()
		if waiting_for_transition != null:
			get_tree().change_scene_to_packed(waiting_for_transition)
