extends Node2D

@export_file("*.tscn") var target_scene: String = ""
@export var prompt_text: String = "Appuie sur E pour entrer dans le trou"
@export var action_name: String = "interact"

static var last_hole_id := -1
static var saved_lives := -1
static var keys_collected := 0
static var key_just_earned := false
static var keys_done: Array[int] = []

var hole_id := -1

var player: CharacterBody2D
var prompt: Label
var entering := false




static func earn_key() -> void:
	if keys_collected >= 3 or last_hole_id in keys_done:
		return
	keys_done.append(last_hole_id)
	keys_collected += 1
	key_just_earned = true


func _ready() -> void:
	_ensure_action()

	var tex := load("res://img/hole.png") as Texture2D
	var sprite := Sprite2D.new()
	sprite.texture = tex
	add_child(sprite)

	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 1 << 0
	area.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = max(tex.get_width(), tex.get_height()) * 0.4
	shape.shape = circle
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	_build_prompt()


func _ensure_action() -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	InputMap.action_add_event(action_name, ev)


func _build_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)

	prompt = Label.new()
	prompt.text = prompt_text
	prompt.visible = false
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 24)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 8)
	layer.add_child(prompt)

	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.offset_top -= 60.0
	prompt.offset_bottom -= 60.0

static func reset_progress() -> void:
	keys_collected = 0
	key_just_earned = false
	keys_done.clear()
	last_hole_id = -1
	saved_lives = -1

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("worm"):
		player = body as CharacterBody2D
		prompt.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player = null
		prompt.visible = false


func _process(_delta: float) -> void:
	if player == null or entering or player.is_dead or not player.can_move:
		return
	if Input.is_action_just_pressed(action_name):
		_enter()


func _enter() -> void:
	if target_scene == "":
		push_warning("Ce trou n'a pas de scène cible.")
		return

	entering = true
	prompt.visible = false

	var worm = player
	worm.set_physics_process(false)
	worm.velocity = Vector2.ZERO

	var t := create_tween()
	t.tween_property(worm, "global_position", global_position, 0.25)
	await t.finished

	worm.burrow_in()
	await worm.burrowed

	last_hole_id = hole_id
	saved_lives = worm.lives
	get_tree().change_scene_to_file(target_scene)
