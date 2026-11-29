extends Node

const MUSIC_STREAM: AudioStream = preload("res://assets/music/game_music.mp3")
const HURT_SFX: AudioStream = preload("res://assets/sounds/hitHurt.wav")
const TRANSFORM_SFX: AudioStream = preload("res://assets/sounds/transform.mp3")
const DEATH_SFX: AudioStream = preload("res://assets/sounds/death.wav")

@onready var music_player: AudioStreamPlayer = AudioStreamPlayer.new()
@onready var sfx_player: AudioStreamPlayer = AudioStreamPlayer.new()

func _ready() -> void:
	music_player.name = "MusicPlayer"
	sfx_player.name = "SfxPlayer"
	music_player.bus = "Master"
	sfx_player.bus = "Master"
	add_child(music_player)
	add_child(sfx_player)

	play_music(MUSIC_STREAM)

func play_music(stream: AudioStream) -> void:
	if stream == null:
		return
	if "loop" in stream:
		stream.loop = true
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	music_player.play()

func stop_music() -> void:
	music_player.stop()

func play_sfx(stream: AudioStream, pitch_randomness := 0.05) -> void:
	if stream == null:
		return
	sfx_player.stream = stream
	if pitch_randomness > 0.0:
		sfx_player.pitch_scale = randf_range(1.0 - pitch_randomness, 1.0 + pitch_randomness)
	else:
		sfx_player.pitch_scale = 1.0
	sfx_player.play()

func play_hurt() -> void:
	play_sfx(HURT_SFX)

func play_transform() -> void:
	play_sfx(TRANSFORM_SFX, 0.02)

func play_death() -> void:
	play_sfx(DEATH_SFX, 0.0)
