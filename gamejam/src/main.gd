extends Node2D

@export var grass_scene: PackedScene = preload("res://scenes/grass.tscn")
@export var map_scene: PackedScene = preload("res://scenes/map_1.tscn")
@export var enemy_scene: PackedScene = preload("res://scenes/enemy.tscn")
@export var player_scene: PackedScene = preload("res://scenes/player.tscn")
@export var game_over_scene: PackedScene = preload("res://scenes/game_over.tscn")
@export var win_scene: PackedScene = preload("res://scenes/win.tscn")

const PUSHBACK_FORCE := 260.0

var win_instance: CanvasLayer
var end_msg_label: Label
var end_msg_tween: Tween

@export var camera_zoom: float = 3.0

@export_range(0.0, 1.0) var grass_density: float = 0.1

@export var nbr_enemies: int = 1
@export var reload_enemies: float = 3.0

@onready var grass_container: Node2D = $GrassContainer
@onready var enemy_container: Node2D = $Enemies

const BallScript := preload("res://src/ball.gd")

@export var NBR_BALLS: int = 10

const MAX_HEARTS := 8

var hole_nodes: Array = []

const HoleScript := preload("res://src/hole.gd")

@export var worm_scene: PackedScene = preload("res://scenes/worm.tscn")
@export var play_as_worm: bool = false

@export var hole_scene_paths: Array[String] = ["res://scenes/maze_puzzle_1.tscn", "res://scenes/maze_puzzle_2.tscn", "res://scenes/maze_puzzle_3.tscn"]

const TRANSFORM_KEY := KEY_T

var hint_label: Label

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
	setup_end_zone()
	spawn_holes()
	spawn_player()
	create_hud()
	spawn_enemies()
	spawn_balls()

func spawn_balls() -> void:
	if free_cells.is_empty():
		return

	var used: Array[Vector2i] = []

	for i in NBR_BALLS:
		var found := false
		var cell := Vector2i.ZERO

		for attempt in 30:
			var c: Vector2i = free_cells.pick_random()
			if not used.has(c) and not occupied.has(c):
				cell = c
				found = true
				break

		if not found:
			continue

		used.append(cell)

		var ball := BallScript.new()
		ball.main = self
		add_child(ball)
		ball.global_position = cell_to_world(cell)
		move_child(ball, enemy_container.get_index())


const MAX_KEYS := 3
const KEY_SIZE := 28.0
const KEY_SPACING := 8.0
const KEY_MARGIN := 16.0
const KEY_ON := Color(1.0, 0.82, 0.2)
const KEY_OFF := Color(0.3, 0.3, 0.3, 0.6)

var keys: Array[Node2D] = []


func _key_rect(x1: float, y1: float, x2: float, y2: float) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		Vector2(x1, y1), Vector2(x2, y1), Vector2(x2, y2), Vector2(x1, y2)
	])
	return p


func make_key() -> Node2D:
	var key := Node2D.new()

	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a), sin(a)) * 6.0)
	ring.points = pts
	ring.closed = true
	ring.width = 3.5
	ring.position = Vector2(0, -9)
	key.add_child(ring)

	key.add_child(_key_rect(-1.75, -3.0, 1.75, 12.0))
	key.add_child(_key_rect(1.75, 5.0, 6.0, 7.5))
	key.add_child(_key_rect(1.75, 9.5, 5.0, 12.0))

	key.scale = Vector2.ONE * KEY_SIZE / 28.0
	return key


func _set_key_color(key: Node2D, color: Color) -> void:
	for c in key.get_children():
		if c is Polygon2D:
			c.color = color
		elif c is Line2D:
			c.default_color = color


func create_keys(layer: CanvasLayer) -> void:
	for i in MAX_KEYS:
		var key := make_key()
		key.position = Vector2(
			KEY_MARGIN + KEY_SIZE / 2.0 + i * (KEY_SIZE + KEY_SPACING),
			KEY_MARGIN + KEY_SIZE / 2.0 + 2.0
		)
		layer.add_child(key)
		keys.append(key)

	for i in MAX_KEYS:
		_set_key_color(keys[i], KEY_ON if i < HoleScript.keys_collected else KEY_OFF)

	if HoleScript.key_just_earned:
		HoleScript.key_just_earned = false
		var k := keys[HoleScript.keys_collected - 1]
		var base := k.scale
		k.scale = base * 2.0
		var t := create_tween()
		t.tween_property(k, "scale", base, 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func spawn_holes() -> void:
	var positions: Array[Vector2] = []

	var spots := map.find_child("HoleSpots", true, false)
	if spots != null:
		for s in spots.get_children():
			if s is Marker2D:
				positions.append(s.global_position)

	while positions.size() < 3:
		positions.append(cell_to_world(free_cells.pick_random()))

	for i in 3:
		var hole := HoleScript.new()
		hole.hole_id = i
		hole_nodes.append(hole)
		if i < hole_scene_paths.size():
			hole.target_scene = hole_scene_paths[i]
		add_child(hole)
		hole.global_position = positions[i]
		move_child(hole, 1)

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

	var max_lives: int = player.MAX_LIVES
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

	hint_label = Label.new()
	hint_label.text = " "
	hint_label.add_theme_font_size_override("font_size", 18)
	hint_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hint_label.add_theme_constant_override("outline_size", 6)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(hint_label)
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hint_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint_label.offset_right = -HEART_MARGIN
	hint_label.offset_top = HEART_MARGIN * 2.0 + HEART_SIZE

	end_msg_label = Label.new()
	end_msg_label.add_theme_font_size_override("font_size", 28)
	end_msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	end_msg_label.add_theme_constant_override("outline_size", 8)
	end_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_msg_label.modulate.a = 0.0
	layer.add_child(end_msg_label)
	end_msg_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	end_msg_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_msg_label.offset_top += 80.0
	end_msg_label.offset_bottom += 80.0

	create_keys(layer)
	_update_hint()
	_on_lives_changed(player.lives)

func setup_end_zone() -> void:
	var zone := map.find_child("EndZone", true, false) as Area2D
	if zone == null:
		push_warning("EndZone introuvable dans la map")
		return
	zone.body_entered.connect(_on_end_zone_body_entered.bind(zone))


func _on_end_zone_body_entered(body: Node2D, zone: Area2D) -> void:
	var c := body as CharacterBody2D
	if c == null or c != player or player.is_dead:
		return
	if win_instance != null or game_over_instance != null:
		return

	var missing: int = MAX_KEYS - HoleScript.keys_collected
	if missing <= 0:
		_win()
		return

	var dir: Vector2 = -c.velocity.normalized()
	if dir == Vector2.ZERO:
		dir = (c.global_position - zone.global_position).normalized()
	player.knockback = dir * PUSHBACK_FORCE

	_show_end_message("Il te manque %d clé%s !" % [missing, "s" if missing > 1 else ""])


func _show_end_message(text: String) -> void:
	end_msg_label.text = text
	if end_msg_tween != null:
		end_msg_tween.kill()
	end_msg_label.modulate.a = 1.0
	end_msg_tween = create_tween()
	end_msg_tween.tween_interval(1.8)
	end_msg_tween.tween_property(end_msg_label, "modulate:a", 0.0, 0.5)


func _win() -> void:
	Engine.time_scale = 1.0
	win_instance = win_scene.instantiate()
	add_child(win_instance)
	get_tree().paused = true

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
	var id: int = HoleScript.last_hole_id
	var lives_back: int = HoleScript.saved_lives
	HoleScript.last_hole_id = -1
	HoleScript.saved_lives = -1

	if id >= 0 and id < hole_nodes.size():
		_spawn_character(worm_scene, hole_nodes[id].global_position, lives_back)
		player.emerge(player.SCALE_OUT)
		return

	var pos: Vector2
	var spawn := map.find_child("PlayerSpawn", true, false) as Marker2D
	if spawn != null:
		pos = spawn.global_position
	else:
		pos = cell_to_world(free_cells.pick_random())

	_spawn_character(worm_scene if play_as_worm else player_scene, pos, -1)


func _spawn_character(scene: PackedScene, pos: Vector2, keep_lives: int) -> void:
	player = scene.instantiate()
	add_child(player)
	player.main = self
	player.global_position = pos

	if player.is_in_group("worm"):
		player.scale = player.SCALE_OUT

	if keep_lives > 0:
		player.lives = keep_lives

	player.lives_changed.connect(_on_lives_changed)

	if player.has_signal("died"):
		player.died.connect(_on_player_died)
	if player.has_signal("worm_died"):
		player.worm_died.connect(_on_player_died)

	var cam := Camera2D.new()
	cam.zoom = Vector2(camera_zoom, camera_zoom)
	player.add_child(cam)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == TRANSFORM_KEY:
		switch_character()


func switch_character() -> void:
	if player == null or player.is_dead or not player.is_physics_processing():
		return
	if player.invincible:
		return
	if "current_action" in player and player.current_action != "":
		return

	var old := player
	var pos := old.global_position
	var lives_left: int = old.lives
	var to_worm := not old.is_in_group("worm")

	old.set_physics_process(false)
	old.hide()
	old.queue_free()

	AudioManager.play_transform()
	_spawn_character(worm_scene if to_worm else player_scene, pos, lives_left)
	_on_lives_changed(player.lives)
	_update_hint()


func _update_hint() -> void:
	var key := OS.get_keycode_string(TRANSFORM_KEY)
	if player.is_in_group("worm"):
		hint_label.text = "[%s] Redevenir humain" % key
	else:
		hint_label.text = "[%s] Se transformer en worm" % key

func _on_player_died() -> void:
	if game_over_instance != null:
		return

	HoleScript.reset_progress()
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
