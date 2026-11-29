extends Area2D

const TEXTURE_PATH := "res://img/apple.png"
const HEAL_AMOUNT := 1

var sprite: Sprite2D
var eaten := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 << 0
	monitorable = false

	var tex := load(TEXTURE_PATH) as Texture2D
	if tex == null:
		push_error("apple.png introuvable : " + TEXTURE_PATH)
		queue_free()
		return

	sprite = Sprite2D.new()
	sprite.texture = tex
	add_child(sprite)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = max(tex.get_width(), tex.get_height()) * 0.6
	shape.shape = circle
	add_child(shape)

	# petit "pop" à l'apparition
	sprite.scale = Vector2.ZERO
	var t := create_tween()
	t.tween_property(sprite, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(_delta: float) -> void:
	if eaten:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("worm") and body.has_method("heal") and body.heal(HEAL_AMOUNT):
			_eat()
			return


func _eat() -> void:
	eaten = true
	set_physics_process(false)
	var t := create_tween().set_parallel(true)
	t.tween_property(sprite, "scale", Vector2(1.6, 1.6), 0.2)
	t.tween_property(sprite, "modulate:a", 0.0, 0.2)
	t.chain().tween_callback(queue_free)
