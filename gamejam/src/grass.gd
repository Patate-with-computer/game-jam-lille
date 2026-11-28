extends Node2D

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hitbox: Area2D = $Hitbox

var is_cut: bool = false
var nbr_of_grass: int = 3
var grass_variant: int = 1


func _ready() -> void:
	hitbox.collision_layer = 1 << 2
	hitbox.collision_mask = 0

	grass_variant = randi() % nbr_of_grass + 1
	sprite.play("idle_" + str(grass_variant))
	sprite.animation_finished.connect(_on_animation_finished)


func cut_grass() -> void:
	if is_cut:
		return
	is_cut = true
	sprite.play("cut_" + str(grass_variant))

	var tween = create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, 0.8)


func _on_animation_finished() -> void:
	if sprite.animation.begins_with("cut_"):
		queue_free()
