extends CharacterBody2D

@export var SPEED: float = 100.0

const FEET := Vector2(0, 0)
const ATTACK_REACH := 14.0
const ATTACK_RADIUS := 10.0
const ATTACK_DURATION := 0.15
const ATTACK_RAISE := 6.0
const ATTACK_RAISE_DOWN := 20.0
const LOCKED_ACTIONS := ["hit", "hurt"]

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D

var current_action := ""
var base_facing_direction := "front"
var mirror_on_axis := false
var is_dead := false
var facing_vector := Vector2.DOWN
var attack_area: Area2D
var main: Node


func _ready() -> void:
	collision_layer = 1 << 0
	collision_mask = 1 << 1
	animation.animation_finished.connect(_when_animation_end)

	attack_area = Area2D.new()
	attack_area.collision_mask = (1 << 1) | (1 << 2)
	attack_area.monitoring = false
	attack_area.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = ATTACK_RADIUS
	shape.shape = circle
	attack_area.add_child(shape)
	add_child(attack_area)
	attack_area.body_entered.connect(_on_attack_hit)
	attack_area.area_entered.connect(_on_attack_area_entered)

func _on_attack_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target.has_method("cut_grass"):
		target.cut_grass()

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if Input.is_action_just_pressed("attack"):
		do_hit()

	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if current_action in LOCKED_ACTIONS:
		velocity = Vector2.ZERO
	else:
		velocity = direction * SPEED

	var motion := velocity * delta
	if main.is_wall_at(global_position + FEET + Vector2(motion.x, 0)):
		velocity.x = 0
	if main.is_wall_at(global_position + FEET + Vector2(0, motion.y)):
		velocity.y = 0

	move_and_slide()

	if direction != Vector2.ZERO and current_action == "":
		_update_facing_direction(direction)
	if current_action != "":
		_play_animation(current_action)
		return
	if direction == Vector2.ZERO:
		_play_animation("idle")
	else:
		_play_animation("walk")


func _update_facing_direction(vector: Vector2) -> void:
	facing_vector = vector.normalized()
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
	if current_action in ["hit", "hurt", "interact"]:
		current_action = ""


func _play_animation(animation_name: String) -> void:
	var target_anim := animation_name + "_" + base_facing_direction
	animation.flip_h = mirror_on_axis
	if animation.animation != target_anim:
		animation.play(target_anim)


func do_hit() -> void:
	if is_dead or current_action != "":
		return
	current_action = "hit"
	_play_animation("hit")
	_spawn_hit_particles()
	_activate_attack_area()


func _activate_attack_area() -> void:
	attack_area.position = get_attack_position()
	attack_area.monitoring = true
	await get_tree().create_timer(ATTACK_DURATION).timeout
	attack_area.monitoring = false


func _on_attack_hit(body: Node2D) -> void:
	if body.has_method("take_hit"):
		body.take_hit(facing_vector)


func _spawn_hit_particles() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 8
	p.lifetime = 0.3
	p.explosiveness = 1.0
	p.direction = facing_vector
	p.spread = 35.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 80.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = Color(1, 1, 1, 0.9)

	get_parent().add_child(p)
	p.global_position = global_position + get_attack_position()
	p.emitting = true
	p.finished.connect(p.queue_free)


func do_is_hit() -> void:
	if is_dead:
		return
	current_action = "hurt"
	_play_animation("hurt")


func do_die() -> void:
	if is_dead:
		return
	is_dead = true
	current_action = ""
	velocity = Vector2.ZERO
	_play_animation("hurt")

func get_attack_position() -> Vector2:
	var pos := facing_vector * ATTACK_REACH
	pos.y -= ATTACK_RAISE * abs(facing_vector.x)
	pos.y -= ATTACK_RAISE_DOWN * max(facing_vector.y, 0.0)
	return pos