extends CanvasLayer

@export var shader_path: String = "res://shaders/wipe_black.gdshader"
@export var softness: float = 0.04

var wipe: ColorRect
var mat: ShaderMaterial = null
var has_shader := false
var busy := false

func _ready() -> void:
	layer = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS  # <-- TAMBAH INI

	wipe = ColorRect.new()
	wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wipe.z_index = 9999
	wipe.color = Color(0, 0, 0, 0)
	add_child(wipe)

func _ensure_shader() -> void:
	if mat != null:
		return

	var sh: Shader = load(shader_path)
	if sh == null:
		push_error("Transition: shader tidak ketemu: %s" % shader_path)
		has_shader = false
		mat = null
		wipe.material = null
		return

	mat = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("softness", softness)

	has_shader = true
	wipe.material = mat

func _set_progress(v: float) -> void:
	if mat:
		mat.set_shader_parameter("progress", v)

func _fade_to_black(duration: float) -> void:
	wipe.material = null
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) # <-- TAMBAH INI
	tw.tween_property(wipe, "color", Color(0,0,0,1), duration)
	await tw.finished

func _fade_from_black(duration: float) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) # <-- TAMBAH INI
	tw.tween_property(wipe, "color", Color(0,0,0,0), duration)
	await tw.finished

func wipe_close(duration: float = 0.18) -> void:
	_ensure_shader()

	if not has_shader:
		await _fade_to_black(duration)
		return

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) # <-- TAMBAH INI
	tw.tween_method(_set_progress, float(mat.get_shader_parameter("progress")), 1.0, duration)
	await tw.finished

func wipe_open(duration: float = 0.18) -> void:
	_ensure_shader()

	if not has_shader:
		await _fade_from_black(duration)
		return

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS) # <-- TAMBAH INI
	tw.tween_method(_set_progress, float(mat.get_shader_parameter("progress")), 0.0, duration)
	await tw.finished

func transition_to(scene_path: String, close_time: float = 0.18, open_time: float = 0.18) -> void:
	if busy:
		return
	busy = true

	await wipe_close(close_time)
	await get_tree().process_frame

	get_tree().change_scene_to_file(scene_path)

	await get_tree().process_frame
	await get_tree().process_frame

	await wipe_open(open_time)
	busy = false
