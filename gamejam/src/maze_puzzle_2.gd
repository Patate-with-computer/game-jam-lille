extends Node2D

const HoleScript := preload("res://src/hole.gd")

@export var next_scene: PackedScene

@onready var worm: CharacterBody2D = $worm
@onready var exit_zone: Area2D = $exit_zone

func _ready() -> void:
	exit_zone.body_entered.connect(_on_exit_zone_body_entered)
	worm.scale = worm.SCALE_IN
	worm.emerge()


func _on_exit_zone_body_entered(body: Node2D) -> void:
	if body.is_in_group("worm") and not worm.is_exiting_dirt:
		HoleScript.earn_key()
		worm.start_puzzle_exit(next_scene)
