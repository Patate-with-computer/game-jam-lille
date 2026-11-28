extends Node2D

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hitbox: Area2D = $Hitbox

var is_cut: bool = false

func _ready() -> void:
	sprite.play("idle")

	hitbox.input_event.connect(_on_hitbox_input_event)
	sprite.animation_finished.connect(_on_animation_finished)


func _on_hitbox_input_event(
	viewport: Node,
	event: InputEvent,
	shape_idx: int
) -> void:

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if is_cut:
				return
			cut_grass()


func cut_grass() -> void:
	if is_cut:
		return

	is_cut = true
	sprite.play("cut")

	var tween = create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, 0.8)


func _on_animation_finished() -> void:
	if sprite.animation == "cut":
		queue_free()
