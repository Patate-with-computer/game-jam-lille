extends Node2D

@export var grass_scene: PackedScene = preload("res://scenes/grass.tscn")
@export var map_scene: PackedScene = preload("res://scenes/map_1.tscn")
@export var enemy_scene: PackedScene = preload("res://scenes/enemy.tscn")
@export var player_scene: PackedScene = preload("res://scenes/player.tscn")
@export var game_over_scene: PackedScene = preload("res://scenes/game_over.tscn")
@export var camera_zoom: float = 3.0

@export_range(0.0, 1.0) var grass_density: float = 0.1

@export var nbr_enemies: int = 1
@export var reload_enemies: float = 3.0

@onready var grass_container: Node2D = $GrassContainer
@onready var enemy_container: Node2D = $Enemies

var map: Node2D
var grid: TileMapLayer
var player: CharacterBody2D

var lives_label: Label

var walls: Dictionary = {}
var walkable: Dictionary = {}
var occupied: Dictionary = {}
var free_cells: Array = []
var replenish_running: bool = false

var game_over_instance: CanvasLayer


func _ready() -> void:
	randomize()
	load_map()
	generate_grass()
	build_grid()
	spawn_player()
	create_hud()
	spawn_enemies()



func load_map() -> void:
	map = map_scene.instantiate()
	add_child(map)
	move_child(map, 0)

const HEART_SIZE := 28.0
const HEART_SPACING := 6.0
const HEART_MARGIN := 16.0
const HEART_FULL := Color(0.9, 0.1, 0.15)
const HEART_EMPTY := Color(0.2, 0.2, 0.2, 0.6)

var hearts: Array[Polygon2D] = []


func make_heart_points(size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(Vector2(x, y) * size / 32.0)
	return pts


func create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)

	var max_lives: int = player.lives
	var points := make_heart_points(HEART_SIZE)

	for i in max_lives:
		var heart := Polygon2D.new()
		heart.polygon = points
		heart.color = HEART_FULL
		heart.position = Vector2(
			-HEART_MARGIN - HEART_SIZE / 2.0 - (max_lives - 1 - i) * (HEART_SIZE + HEART_SPACING),
			HEART_MARGIN + HEART_SIZE / 2.0
		)
		root.add_child(heart)

		var outline := Line2D.new()
		outline.points = points
		outline.closed = true
		outline.width = 2.0
		outline.default_color = Color(0.1, 0.0, 0.0)
		heart.add_child(outline)

		hearts.append(heart)

	player.lives_changed.connect(_on_lives_changed)


func _on_lives_changed(new_lives: int) -> void:
	for i in hearts.size():
		hearts[i].color = HEART_FULL if i < new_lives else HEART_EMPTY

func generate_grass() -> void:
	var layers := map.find_children("*", "TileMapLayer", true, false)

	for layer: TileMapLayer in layers:
		for cell in layer.get_used_cells():
			var data := layer.get_cell_tile_data(cell)
			if data == null or not data.get_meta("grass", false):
				continue
			if randf() > grass_density:
				continue

			var grass := grass_scene.instantiate()
			grass_container.add_child(grass)
			grass.global_position = layer.to_global(layer.map_to_local(cell))
			grass.scale = layer.global_scale


func cell_to_world(cell: Vector2i) -> Vector2:
	return grid.to_global(grid.map_to_local(cell))


func is_walkable(cell: Vector2i) -> bool:
	return walkable.has(cell)


func is_wall_at(world_pos: Vector2) -> bool:
	return walls.has(grid.local_to_map(grid.to_local(world_pos)))


func is_occupied(cell: Vector2i) -> bool:
	return occupied.has(cell)


func reserve(cell: Vector2i) -> void:
	occupied[cell] = true


func release(cell: Vector2i) -> void:
	occupied.erase(cell)


func build_grid() -> void:
	var layers := map.find_children("*", "TileMapLayer", true, false)
	grid = layers[0]

	var zone := map.find_child("EnemySpawnZone", true, false) as Area2D
	var poly_node := zone.get_node("CollisionPolygon2D") as CollisionPolygon2D
	var polygon := poly_node.polygon

	for layer: TileMapLayer in layers:
		for cell in layer.get_used_cells():
			var data := layer.get_cell_tile_data(cell)
			if data != null and data.get_meta("wall", false):
				walls[cell] = true

	var rect := grid.get_used_rect()
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var cell := Vector2i(x, y)
			if walls.has(cell):
				continue
			var local := poly_node.to_local(cell_to_world(cell))
			if Geometry2D.is_point_in_polygon(local, polygon):
				walkable[cell] = true

	free_cells = walkable.keys()
	if free_cells.is_empty():
		push_error("Aucune cellule valide pour les ennemis !")


func spawn_player() -> void:
	player = player_scene.instantiate()
	add_child(player)

	player.main = self

	player.died.connect(_on_player_died)

	var spawn := map.find_child("PlayerSpawn", true, false) as Marker2D

	if spawn != null:
		player.global_position = spawn.global_position
	else:
		push_warning("PlayerSpawn introuvable, spawn aléatoire.")
		player.global_position = cell_to_world(free_cells.pick_random())

	var cam := Camera2D.new()
	cam.zoom = Vector2(camera_zoom, camera_zoom)
	player.add_child(cam)

func _on_player_died() -> void:
	if game_over_instance != null:
		return

	Engine.time_scale = 1.0

	game_over_instance = game_over_scene.instantiate()
	add_child(game_over_instance)

	get_tree().paused = true


func spawn_enemies() -> void:
	for i in nbr_enemies:
		spawn_enemy()

func get_free_cell() -> Variant:
	for i in 30:
		var c: Vector2i = free_cells.pick_random()
		if not occupied.has(c):
			return c
	return null


func spawn_enemy() -> void:
	if free_cells.is_empty():
		return

	var start_cell = get_free_cell()
	if start_cell == null:
		return

	reserve(start_cell)

	var enemy := enemy_scene.instantiate()
	enemy.tree_exited.connect(_on_enemy_removed)
	enemy_container.add_child(enemy)
	enemy.setup(self, start_cell)


func _on_enemy_removed() -> void:
	if not is_inside_tree():
		return
	if not replenish_running and enemy_container.get_child_count() < nbr_enemies:
		replenish_enemies()


func replenish_enemies() -> void:
	replenish_running = true

	while enemy_container.get_child_count() < nbr_enemies:
		await get_tree().create_timer(reload_enemies).timeout
		spawn_enemy()

	replenish_running = false
