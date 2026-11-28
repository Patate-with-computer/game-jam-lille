extends Node2D

@export var grass_scene: PackedScene

@export var terrain_size: Vector2 = Vector2(1280, 720)
@export var cell_size: Vector2 = Vector2(16, 16)

@export_range(0.0, 1.0)
var grass_density: float = 0.1

@export var grass_scale: float = 3.0

@onready var grass_container: Node2D = $GrassContainer


func _ready() -> void:
	randomize()
	generate_grass()


func generate_grass() -> void:
	var columns = int(terrain_size.x / (cell_size.x * grass_scale))
	var rows = int(terrain_size.y / (cell_size.y * grass_scale))

	for x in range(columns):
		for y in range(rows):

			if randf() > grass_density:
				continue

			var grass = grass_scene.instantiate()

			var cell_position = Vector2(
				x * cell_size.x * grass_scale,
				y * cell_size.y * grass_scale
			)

			grass.scale = Vector2(grass_scale, grass_scale)
			grass.position = cell_position

			grass_container.add_child(grass)
