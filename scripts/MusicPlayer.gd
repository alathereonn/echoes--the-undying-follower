extends Node

var title_bgm: AudioStream = preload("res://assets/music/main_theme.wav")

var player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.bus = "Music" # kalau kamu sudah bikin bus Music
	player.autoplay = false
	add_child(player)

func play_title() -> void:
	if title_bgm == null:
		return
	# kalau lagi main title bgm yang sama, jangan restart
	if player.playing and player.stream == title_bgm:
		return
	player.stream = title_bgm
	player.play()

func stop(fade: float = 0.0) -> void:
	if fade <= 0.0:
		player.stop()
		return
	var tw := create_tween()
	tw.tween_property(player, "volume_db", -80.0, fade)
	await tw.finished
	player.stop()
	player.volume_db = 0.0
