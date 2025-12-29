extends Control

@export_file("*.tscn") var splash_scene_path: String = "res://scenes/ui/splash_scene.tscn"

@export var black_seconds: float = 3.0
@export var wipe_close_time: float = 0.30
@export var wipe_open_time: float = 0.30

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	set_process_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# Pastikan mulai dari layar hitam (wipe tertutup)
	# (pakai 0.01 biar tween kepanggil bener)
	await Transition.wipe_close(0.01)

	# 3 detik hitam
	await get_tree().create_timer(black_seconds, true).timeout

	# Transisi masuk ke SplashScene (close->ganti->open)
	if splash_scene_path != "":
		await Transition.transition_to(splash_scene_path, wipe_close_time, wipe_open_time)
