extends CharacterBody2D


@export var SPEED = 100.0
const JUMP_VELOCITY = 0.0

@onready var animation : AnimatedSprite2D = $AnimatedSprite2D
# "" = idle
# "hit" = hit an ennemy
# "is_hit" = is hit by an ennemy
# "interact" = interact
var current_action := ""
var base_facing_direction := "front"
var mirror_on_axis := false
var is_dead := false
var main: Node

func _ready() -> void:
	animation.animation_finished.connect(_when_animation_end)

func _physics_process(delta: float) -> void:
	if is_dead: return
	if Input.is_action_just_pressed("attack"): do_hit()
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if current_action == "is_hit":
		velocity = Vector2.ZERO
	else:
		velocity = direction * SPEED

	# Déplacement bloqué par les murs, axe par axe
	var motion := velocity * delta
	if not main.is_wall_at(global_position + Vector2(motion.x, 0)):
		global_position.x += motion.x
	if not main.is_wall_at(global_position + Vector2(0, motion.y)):
		global_position.y += motion.y

	if direction != Vector2.ZERO and current_action != "is_hit":
		_update_facing_direction(direction)
	if current_action != "":
		_play_animation(current_action)
		return
	if direction == Vector2.ZERO:
		_play_animation("idle")
	else:
		_play_animation("walk")


func _update_facing_direction(vector: Vector2) -> void:
	var angle := rad_to_deg(vector.angle())

	if angle >= -22.5 and angle < 22.5:
		base_facing_direction = "right"
		mirror_on_axis = false
	elif angle >= 22.5 and angle < 67.5:
		base_facing_direction = "right_down"
		mirror_on_axis = false
	elif angle >= 67.5 and angle < 112.5:
		base_facing_direction = "front"
		mirror_on_axis = false
	elif angle >= 112.5 and angle < 157.5:
		base_facing_direction = "right_down"
		mirror_on_axis = true
	elif angle >= 157.5 or angle < -157.5:
		base_facing_direction = "right"
		mirror_on_axis = true
	elif angle >= -157.5 and angle < -112.5:
		base_facing_direction = "right_up"
		mirror_on_axis = true
	elif angle >= -112.5 and angle < -67.5:
		base_facing_direction = "back"
		mirror_on_axis = false
	else:
		base_facing_direction = "right_up"
		mirror_on_axis = false

func _when_animation_end() -> void:
	if current_action in ["hit", "is_hit", "interact"]:
		current_action = ""

func _play_animation(animation_name: String) -> void:
	var target_anim := animation_name + "_" + base_facing_direction
	animation.flip_h = mirror_on_axis
	if animation.animation != target_anim:
		animation.play(target_anim)

func do_hit() -> void:
	if is_dead or current_action == "hurt": return
	current_action = "hit"
	_play_animation("hit")

# func do_interact() -> void:
# 	if is_dead or current_action != "":
# 		return
# 	current_action = "interact"
# 	_play_animation("interact")

func do_is_hit() -> void:
	if is_dead: return
	current_action = "hurt"
	_play_animation("hurt")

func do_die() -> void:
	if is_dead: return
	is_dead = true
	current_action = ""
	velocity = Vector2.ZERO
	_play_animation("hurt")


	# Add the gravity.
	# if not is_on_floor():
	# 	velocity += get_gravity() * delta

	# # Handle jump.
	# if Input.is_action_just_pressed("ui_accept") and is_on_floor():
	# 	velocity.y = JUMP_VELOCITY

	# # Get the input direction and handle the movement/deceleration.
	# # As good practice, you should replace UI actions with custom gameplay actions.
	# var direction := Input.get_axis("ui_left", "ui_right")
	# if direction:
	# 	velocity.x = direction * SPEED
	# else:
	# 	velocity.x = move_toward(velocity.x, 0, SPEED)

	# move_and_slide()
