extends Control

@onready var items := [
	$VBoxContainer/Begin,
	$VBoxContainer/Options,
	$VBoxContainer/Extras,
	$VBoxContainer/Quit
]
@export var extras_menu_scene: PackedScene

@onready var confirm_sfx: AudioStreamPlayer = $Sfx
@onready var bgm: AudioStreamPlayer = $Bgm

var idx := 0
var locked := false

var normal_color := Color(1, 1, 1)
var select_color := Color(1, 1, 0)

var blink_colors: Array[Color] = [
	Color(1, 1, 0),
	Color(1, 0, 0),
	Color(1, 1, 1)
]

@export var blink_steps: int = 9
@export var blink_interval: float = 0.06
@export var confirm_delay: float = 0.10

@export var wipe_close_time: float = 0.18
@export var wipe_open_time: float = 0.18

# --- BGM settings ---
@export var bgm_target_db: float = -10.0
@export var bgm_fade_in: float = 1.0
@export var bgm_fade_out: float = 0.4

# === ADDED (tanpa ubah flow): simpan text asli dari Inspector ===
var _base_texts: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# cache text asli dari Inspector (biar CAPS gak berubah karena b.name)
	_base_texts.clear()
	for b in items:
		var btn := b as Button
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.flat = true
		_base_texts.append(btn.text)

	_update_visual()

	# --- BGM fade in ---
	if bgm and bgm.stream:
		# (kalau sudah play di _enter_tree, ini cuma fade aja)
		create_tween().tween_property(bgm, "volume_db", bgm_target_db, bgm_fade_in)

	await get_tree().process_frame
	await Transition.wipe_open(0.3)
	MusicPlayer.play_title()

func _enter_tree() -> void:
	# mulai play lebih awal biar nggak telat
	if bgm and bgm.stream:
		bgm.volume_db = -80
		bgm.play()

func _input(event: InputEvent) -> void:
	if locked:
		return

	if event.is_action_pressed("menu_down") or event.is_action_pressed("ui_down"):
		idx = (idx + 1) % items.size()
		_update_visual()
		accept_event()

	elif event.is_action_pressed("menu_up") or event.is_action_pressed("ui_up"):
		idx = (idx - 1 + items.size()) % items.size()
		_update_visual()
		accept_event()

	elif event.is_action_pressed("accept") or event.is_action_pressed("ui_accept"):
		accept_event()
		_confirm_and_activate(idx)

func _update_visual() -> void:
	for i in range(items.size()):
		var b := items[i] as Button

		# pakai text asli (Inspector), bukan b.name
		var base := b.name
		if i < _base_texts.size() and _base_texts[i] != "":
			base = _base_texts[i]

		b.text = ("> " if i == idx else "  ") + base
		b.add_theme_color_override("font_color", select_color if i == idx else normal_color)

func _confirm_and_activate(choice: int) -> void:
	locked = true

	if confirm_sfx and confirm_sfx.stream:
		confirm_sfx.stop()
		confirm_sfx.play()

	var b := items[choice] as Button

	# pakai text asli (Inspector), bukan b.name
	var base_text := b.name
	if choice < _base_texts.size() and _base_texts[choice] != "":
		base_text = _base_texts[choice]

	for step in range(blink_steps):
		var c: Color = blink_colors[step % blink_colors.size()]
		b.add_theme_color_override("font_color", c)
		b.text = "> " + base_text
		await get_tree().create_timer(blink_interval).timeout

	if confirm_delay > 0.0:
		await get_tree().create_timer(confirm_delay).timeout

	# Pakai Transition (autoload) buat wipe + ganti scene + buka lagi
	match choice:
		0:
			# --- BGM fade out sebelum pindah scene ---
			if bgm and bgm.playing:
				await create_tween().tween_property(bgm, "volume_db", -80, bgm_fade_out).finished

			# ADDED: stop BGM global title juga (biar bener-bener berhenti)
			await MusicPlayer.stop(bgm_fade_out)

			await Transition.transition_to("res://scenes/ui/game_scene.tscn", wipe_close_time, wipe_open_time)
		1:
			await Transition.transition_to("res://scenes/ui/option_menu.tscn", wipe_close_time, wipe_open_time)
		2:
			await Transition.transition_to("res://scenes/ui/extras_menu.tscn", wipe_close_time, wipe_open_time)
		3:
			# --- BGM fade out sebelum quit ---
			if bgm and bgm.playing:
				await create_tween().tween_property(bgm, "volume_db", -80, bgm_fade_out).finished

			# ADDED: stop BGM global juga sebelum quit
			await MusicPlayer.stop(bgm_fade_out)

			await Transition.wipe_close(wipe_close_time)
			get_tree().quit()

func _open_extras() -> void:
	if extras_menu_scene == null:
		push_error("TitleScreen: extras_menu_scene belum di-assign di Inspector!")
		return

	# kalau kamu punya cara hide menu title biar gak dobel input:
	visible = false
	set_process_input(false)

	var ex := extras_menu_scene.instantiate()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(ex)

	ex.set_meta("return_to_title", self)

	# pas extras ditutup, balikin title menu
	ex.tree_exited.connect(func() -> void:
		if is_instance_valid(self):
			visible = true
			set_process_input(true)
			# kalau kamu punya update visual selection:
			# _update_visual()
	)

	locked = false
