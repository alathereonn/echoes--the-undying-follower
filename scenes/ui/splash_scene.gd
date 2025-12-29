extends CanvasLayer

@export_file("*.tscn") var title_scene_path: String = "res://scenes/ui/title_screen.tscn"

@export var splash_seconds: float = 4.0
@export var wipe_close_time: float = 0.30
@export var wipe_open_time: float = 0.30

@onready var bgm: AudioStreamPlayer = $Music

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	set_process_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# mulaiin lagu splash
	if bgm and bgm.stream:
		bgm.play()

	# Splash tampil 4 detik
	await get_tree().create_timer(splash_seconds, true).timeout

	# (opsional) stop dulu biar gak kebawa ke title, kalau kamu mau
	if bgm and bgm.playing:
		bgm.stop()

	# Transisi ke Title
	if title_scene_path != "":
		await Transition.transition_to(title_scene_path, wipe_close_time, wipe_open_time)
