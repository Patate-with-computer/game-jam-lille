extends Node2D

@export var grass_scene: PackedScene = preload("res://scenes/grass.tscn")
@export var map_scene: PackedScene = preload("res://scenes/map_1.tscn")
@export_range(0.0, 1.0) var grass_density: float = 0.1
@export var map_scale: float = 3.0

@onready var grass_container: Node2D = $GrassContainer

var map: Node2D

func _ready() -> void:
	randomize()
	load_map()
	generate_grass()

func load_map() -> void:
	map = map_scene.instantiate()
	map.scale = Vector2(map_scale, map_scale)
	add_child(map)
	move_child(map, 0)

func generate_grass() -> void:
	var layers := map.find_children("*", "TileMapLayer", true, false)

	var grass_tiles := 0
	var spawned := 0

	for layer: TileMapLayer in layers:
		for cell in layer.get_used_cells():
			var data := layer.get_cell_tile_data(cell)
			if data == null or not data.get_meta("grass", false):
				continue

			grass_tiles += 1
			if randf() > grass_density:
				continue

			var grass := grass_scene.instantiate()
			grass_container.add_child(grass)
			grass.global_position = layer.to_global(layer.map_to_local(cell))
			grass.scale = layer.global_scale
			spawned += 1
