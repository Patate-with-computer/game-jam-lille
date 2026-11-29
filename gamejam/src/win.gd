extends CanvasLayer

const HoleScript := preload("res://src/hole.gd")

@export var game_font: Font
@export var title_size: int = 72
@export var text_size: int = 28
@export var bg_color: Color = Color(0, 0, 0, 0.75)
@export var title_color: Color = Color(1.0, 0.82, 0.2)

@onready var title: Label = $Title
@onready var question: Label = $Question
@onready var buttons: Control = $Buttons
@onready var yes_button: Button = $Buttons/YesButton
@onready var no_button: Button = $Buttons/NoButton

var background: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100

	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)

	_build_layout()
	_hide_all()

	await get_tree().process_frame
	_play_intro()


func _build_layout() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	move_child(root, 0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var game_theme := Theme.new()
	if game_font != null:
		game_theme.default_font = game_font
	game_theme.default_font_size = text_size
	root.theme = game_theme

	background = ColorRect.new()
	background.color = bg_color
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	center.add_child(box)

	title.reparent(box, false)
	question.reparent(box, false)
	buttons.reparent(box, false)

	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", title_size)
	title.add_theme_color_override("font_color", title_color)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 10)

	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if buttons is BoxContainer:
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		buttons.add_theme_constant_override("separation", 24)

	yes_button.custom_minimum_size = Vector2(140, 52)
	no_button.custom_minimum_size = Vector2(140, 52)


func _hide_all() -> void:
	title.modulate.a = 0.0
	question.modulate.a = 0.0
	buttons.modulate.a = 0.0
	background.color.a = 0.0
	yes_button.disabled = true
	no_button.disabled = true


func _play_intro() -> void:
	title.pivot_offset = title.size / 2.0
	title.scale = Vector2(2.5, 2.5)

	var t := create_tween()
	t.set_ignore_time_scale(true)

	t.tween_property(background, "color:a", bg_color.a, 0.8)

	t.tween_property(title, "modulate:a", 1.0, 0.4)
	t.parallel().tween_property(title, "scale", Vector2.ONE, 0.6) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	t.tween_property(question, "modulate:a", 1.0, 0.4)
	t.tween_property(buttons, "modulate:a", 1.0, 0.4)

	t.tween_callback(func():
		yes_button.disabled = false
		no_button.disabled = false
		yes_button.grab_focus()
		_start_title_pulse()
	)


func _start_title_pulse() -> void:
	var p := create_tween().set_loops()
	p.set_ignore_time_scale(true)
	p.tween_property(title, "scale", Vector2(1.06, 1.06), 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	p.tween_property(title, "scale", Vector2.ONE, 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_yes_pressed() -> void:
	HoleScript.reset_progress()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_no_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().quit()
