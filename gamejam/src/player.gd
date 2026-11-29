extends CharacterBody2D

@export var SPEED: float = 100.0

const FEET := Vector2(0, 0)
const LOCKED_ACTIONS := ["hit", "hurt"]

const DISTANCE_ATTACK := 28.0
const ATTACK_WIDTH := 16.0
const ATTACK_ORIGIN := Vector2(0, -10)
const ATTACK_DURATION := 0.15
const HIT_DURATION := 0.25
const ATTACK_COOLDOWN := 0.5

const MAX_LIVES := 8
const CONTACT_MARGIN := 2.0
const INVINCIBLE_TIME := 1.0
const BLINK_INTERVAL := 0.08
const KNOCKBACK_FORCE := 160.0
const KNOCKBACK_DECAY := 600.0
const HURT_DURATION := 0.3

signal lives_changed(lives: int)

const DEATH_FALL_TIME := 1.2
const DEATH_SLOWMO := 0.3
const DEATH_PAUSE := 0.8

signal died

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var lives: int = MAX_LIVES
var invincible := false
var knockback := Vector2.ZERO
var current_action := ""
var base_facing_direction := "front"
var mirror_on_axis := false
var is_dead := false
var facing_vector := Vector2.DOWN
var action_id := 0
var last_attack_time := -10.0
var attack_area: Area2D
var main: Node


func _ready() -> void:
	collision_layer = 1 << 0
	collision_mask = 1 << 1

	attack_area = Area2D.new()
	attack_area.collision_layer = 0
	attack_area.collision_mask = (1 << 1) | (1 << 2)
	attack_area.monitoring = false
	attack_area.monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(DISTANCE_ATTACK, ATTACK_WIDTH)
	shape.shape = rect
	attack_area.add_child(shape)
	add_child(attack_area)
	attack_area.body_entered.connect(_on_attack_hit)
	attack_area.area_entered.connect(_on_attack_area_entered)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if Input.is_action_just_pressed("attack"):
		do_hit()

	if not invincible:
		_check_contact()

	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if current_action in LOCKED_ACTIONS:
		velocity = Vector2.ZERO
	else:
		velocity = direction * SPEED

	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)

	var motion := velocity * delta
	if main.is_wall_at(global_position + FEET + Vector2(motion.x, 0)):
		velocity.x = 0
	if main.is_wall_at(global_position + FEET + Vector2(0, motion.y)):
		velocity.y = 0

	move_and_slide()

	if direction != Vector2.ZERO and current_action == "":
		_update_facing_direction(direction)

	if current_action == "hit":
		_play_animation("hit")
		return

	if current_action == "hurt":
		return

	if direction == Vector2.ZERO:
		_play_animation("idle")
	else:
		_play_animation("walk")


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


func _play_animation(animation_name: String) -> void:
	var target_anim := animation_name + "_" + base_facing_direction
	animation.flip_h = mirror_on_axis
	if animation.animation != target_anim:
		animation.play(target_anim)


func _activate_attack_area() -> void:
	attack_area.position = ATTACK_ORIGIN + facing_vector * (DISTANCE_ATTACK / 2.0)
	attack_area.rotation = facing_vector.angle()
	attack_area.monitoring = true
	await get_tree().create_timer(ATTACK_DURATION).timeout
	attack_area.monitoring = false


func _on_attack_hit(body: Node2D) -> void:
	if body.has_method("take_hit"):
		body.take_hit(facing_vector)
	AudioManager.play_hurt()


func _on_attack_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target.has_method("cut_grass"):
		target.cut_grass()


func _spawn_hit_particles() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.3
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(DISTANCE_ATTACK / 2.0, ATTACK_WIDTH / 2.0)
	p.direction = Vector2.RIGHT
	p.spread = 25.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 50.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = Color(1, 1, 1, 0.9)

	get_parent().add_child(p)
	p.global_position = global_position + ATTACK_ORIGIN + facing_vector * (DISTANCE_ATTACK / 2.0)
	p.rotation = facing_vector.angle()
	p.emitting = true
	p.finished.connect(p.queue_free)


func take_damage(from_pos: Vector2) -> void:
	if is_dead or invincible:
		return

	lives -= 1
	lives_changed.emit(lives)

	if lives <= 0:
		do_die()
		AudioManager.play_death()
		return

	knockback = (global_position - from_pos).normalized() * KNOCKBACK_FORCE
	do_is_hit()
	AudioManager.play_hurt()
	_start_invincibility()


func _play_hurt() -> void:
	var frames := animation.sprite_frames
	var wanted := "hurt_" + base_facing_direction
	animation.flip_h = mirror_on_axis

	if frames.has_animation(wanted):
		animation.play(wanted)
		return

	for anim_name in frames.get_animation_names():
		if anim_name.begins_with("hurt"):
			animation.play(anim_name)
			return

func _start_invincibility() -> void:
	invincible = true
	var elapsed := 0.0
	while elapsed < INVINCIBLE_TIME:
		animation.modulate.a = 0.25 if animation.modulate.a > 0.5 else 1.0
		await get_tree().create_timer(BLINK_INTERVAL).timeout
		elapsed += BLINK_INTERVAL
	animation.modulate.a = 1.0
	invincible = false

func do_hit() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if is_dead or current_action != "" or now - last_attack_time < ATTACK_COOLDOWN:
		return

	last_attack_time = now
	current_action = "hit"
	action_id += 1
	var id := action_id

	_play_animation("hit")
	_spawn_hit_particles()
	_activate_attack_area()

	await get_tree().create_timer(HIT_DURATION).timeout
	if action_id == id and current_action == "hit":
		current_action = ""


func do_is_hit() -> void:
	if is_dead:
		return

	current_action = "hurt"
	action_id += 1
	var id := action_id

	_play_hurt()

	await get_tree().create_timer(HURT_DURATION).timeout
	if action_id == id and current_action == "hurt" and not is_dead:
		current_action = ""


func do_die() -> void:
	if is_dead:
		return
	is_dead = true
	current_action = ""
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	attack_area.monitoring = false
	animation.modulate.a = 1.0
	_play_hurt()

	Engine.time_scale = DEATH_SLOWMO

	var side := -1.0 if facing_vector.x >= 0.0 else 1.0
	var start_pos := animation.position

	var fall := create_tween()
	fall.set_ignore_time_scale(true)
	fall.set_parallel(true)
	fall.tween_method(_set_fall.bind(side, start_pos), 0.0, 1.0, DEATH_FALL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(animation, "modulate", Color(0.35, 0.35, 0.4), DEATH_FALL_TIME)
	await fall.finished

	await get_tree().create_timer(DEATH_PAUSE, true, false, true).timeout

	Engine.time_scale = 1.0
	died.emit()


func _set_fall(t: float, side: float, start_pos: Vector2) -> void:
	var angle := deg_to_rad(90.0) * side * t
	animation.rotation = angle
	animation.position = start_pos.rotated(angle)
