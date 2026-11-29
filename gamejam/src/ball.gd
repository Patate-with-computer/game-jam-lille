extends CharacterBody2D

const RADIUS := 6.0
const KICK_SPEED := 220.0
const FRICTION := 140.0
const BOUNCE := 0.7
const STOP_SPEED := 8.0
const HIT_COOLDOWN := 0.15

var main: Node
var visual: Node2D
var shadow: Polygon2D
var cooldown := 0.0


func _ready() -> void:
	collision_layer = 1 << 2
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)

	shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * RADIUS * 0.9, sin(a) * RADIUS * 0.4))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.3)
	shadow.position = Vector2(0, RADIUS * 0.8)
	add_child(shadow)

	visual = Node2D.new()
	visual.draw.connect(_draw_ball)
	add_child(visual)


func _draw_ball() -> void:
	var dark := Color(0.1, 0.1, 0.12)
	visual.draw_circle(Vector2.ZERO, RADIUS, Color.WHITE)

	var pentagon := PackedVector2Array()
	for i in 5:
		var a := deg_to_rad(-90.0 + 72.0 * i)
		pentagon.append(Vector2(cos(a), sin(a)) * RADIUS * 0.4)
	visual.draw_colored_polygon(pentagon, dark)

	for i in 5:
		var a := deg_to_rad(-90.0 + 72.0 * i)
		var dir := Vector2(cos(a), sin(a))
		visual.draw_line(dir * RADIUS * 0.4, dir * RADIUS * 0.7, dark, 0.8)
		visual.draw_circle(dir * RADIUS * 0.78, RADIUS * 0.18, dark)

	visual.draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 24, dark, 1.0)


func take_hit(from_dir: Vector2) -> void:
	if cooldown > 0.0:
		return
	var dir := from_dir.normalized()
	if dir == Vector2.ZERO:
		return

	cooldown = HIT_COOLDOWN
	velocity = dir * KICK_SPEED

	visual.scale = Vector2(1.3, 0.7)
	var t := create_tween()
	t.tween_property(visual, "scale", Vector2.ONE, 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	if velocity == Vector2.ZERO or main == null:
		return

	velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	if velocity.length() < STOP_SPEED:
		velocity = Vector2.ZERO
		return

	var motion := velocity * delta

	if main.is_wall_at(global_position + Vector2(motion.x + signf(motion.x) * RADIUS, 0.0)):
		velocity.x = -velocity.x * BOUNCE
		motion.x = 0.0
	if main.is_wall_at(global_position + Vector2(0.0, motion.y + signf(motion.y) * RADIUS)):
		velocity.y = -velocity.y * BOUNCE
		motion.y = 0.0

	global_position += motion

	var roll := velocity.length() * delta / RADIUS
	visual.rotation += roll if velocity.x >= 0.0 else -roll
