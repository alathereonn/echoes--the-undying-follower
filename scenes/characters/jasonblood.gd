extends CharacterBody2D

class_name jasonblood

@onready var hitbox: Area2D = $Hitbox   # cuma bentuk target serangan (gak dipakai di script ini)

@export var move_speed: float = 100.0
@export var starting_direction: Vector2 = Vector2(0, 1)
@export var run_multiplier: float = 1.6

# --- SPAWN POINT ---
@export var spawn_point: Node2D   # drag PlayerSpawn (Marker2D/Node2D) ke sini

# --- TALISMAN / JIMAT ---
@export var talisman_range: float = 600.0
@export var talisman_cooldown: float = 2.0
@export var prophet: Node2D

# === TAMBAHAN: musuh lain yang bisa kena talisman (contoh: Valac) ===
@export var extra_banish_targets: Array[Node2D] = []  # drag Valac (dan musuh lain) ke list ini

@export var talisman_required_hold: float = 0.4
@export var extra_hold_when_exhausted: float = 0.8

# --- STAMINA SISTEM ---
@export var stamina_max: float = 100.0
@export var stamina_regen_rate: float = 15.0
@export var stamina_cost_talisman: float = 35.0
@export var stamina_extra_cost_step: float = 10.0
@export var stamina_spam_window: float = 6.0
@export var stamina_bar: ProgressBar


var stamina: float = 0.0
var _talisman_ready: bool = true
var _talisman_timer: Timer
var talisman_hold_time: float = 0.0
var talisman_fired_this_hold: bool = false
var last_talisman_time: float = -100.0
var spam_chain: int = 0

# === HEALTH SISTEM ===
@export var health_max: float = 100.0
@export var health_bar: ProgressBar
@export var knockback_force: float = 350.0
@export var knockback_duration: float = 0.18

var health: float = 0.0
var knockback_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO

# === KEYS ===
@export var keys_label: Label
@export var keys_needed_to_win: int = 3
var keys: int = 0
signal keys_changed(new_keys: int)

# === SCENE JUMPSCARE ===
@export_file("*.tscn") var jumpscare_scene_path: String = ""
@export_file("*.tscn") var death_scene_path: String = "res://scenes/ui/death_scene.tscn"


@onready var animation_tree: AnimationTree = $AnimationTree
@onready var anim_state: AnimationNodeStateMachinePlayback = animation_tree.get("parameters/playback")
@onready var sfx_hurt: AudioStreamPlayer = $Sfx

var is_shooting: bool = false

# simpan siapa aja yang lagi blink (biar bisa cancel rapih)
var _blinking_targets: Array[Node2D] = []

# =========================
# DIRECTION BANISH SETTINGS
# =========================
@export var require_direction_for_banish: bool = true

# 4 arah saja (W/A/S/D), diagonal ikut axis dominan
@export var direction_deadzone: float = 0.15  # keyboard enak kecil

var _last_debug_time: float = 0.0
@export var debug_print_interval: float = 0.25


func _ready() -> void:
	print("====== JASONBLOOD READY DIPANGGIL ======")
	add_to_group("player")

	# --- SET POSISI AWAL DARI SPAWN POINT ---
	if spawn_point:
		global_position = spawn_point.global_position
		print("DEBUG SPAWN: pakai spawn_point =", spawn_point.name,
			"pos =", global_position)
	else:
		print("DEBUG SPAWN: spawn_point KOSONG, pakai posisi editor =", global_position)

	stamina = stamina_max
	health = health_max

	animation_tree.active = true
	update_animation_parameters(starting_direction.normalized())
	anim_state.travel("idle")

	_talisman_timer = Timer.new()
	_talisman_timer.one_shot = true
	add_child(_talisman_timer)
	_talisman_timer.timeout.connect(_on_talisman_cooldown_end)

	if prophet:
		print("DEBUG: prophet export terisi -> ", prophet.name)
	else:
		print("DEBUG: prophet export KOSONG di Inspector!")

	_update_stamina_ui()
	_update_health_ui()
	keys_changed.connect(func(_k): _update_keys_ui())
	_update_keys_ui()
	
	# === DEBUG: langsung punya 3 key di awal ===
	#keys = keys_needed_to_win
	#emit_signal("keys_changed", keys)
	#_update_keys_ui()

func _physics_process(delta: float) -> void:
	# PRIORITAS: knockback dulu
	if knockback_timer > 0.0:
		knockback_timer -= delta
		velocity = knockback_velocity
		anim_state.travel("walk")
		_update_stamina_ui()
		_update_health_ui()
		move_and_slide()
		return

	var talisman_pressed := Input.is_action_pressed("use_talisman") \
		or Input.is_action_pressed("attack")

	# ---------- GERAK ----------
	var input_direction: Vector2 = Vector2(
		Input.get_action_strength("right") - Input.get_action_strength("left"),
		Input.get_action_strength("down")  - Input.get_action_strength("up")
	)

	if talisman_pressed:
		# waktu pakai jimat harus diam
		velocity = Vector2.ZERO
		anim_state.travel("idle")
	else:
		var speed: float = move_speed
		if Input.is_action_pressed("run") and not is_shooting:
			speed *= run_multiplier

		if input_direction.length() > 0.0:
			input_direction = input_direction.normalized()
			velocity = input_direction * speed
			update_animation_parameters(input_direction)
			anim_state.travel("walk")
		else:
			velocity = Vector2.ZERO
			anim_state.travel("idle")

	# ---------- STAMINA REGEN ----------
	if stamina < stamina_max:
		stamina += stamina_regen_rate * delta
		if stamina > stamina_max:
			stamina = stamina_max
	_update_stamina_ui()

	# --------- LOGIC HOLD TALISMAN ---------
	var stamina_ratio := stamina / stamina_max
	var current_required_hold := talisman_required_hold + \
		extra_hold_when_exhausted * (1.0 - stamina_ratio)

	if talisman_pressed:
		if stamina < stamina_cost_talisman:
			_cancel_blink_all()
			_debug_throttle(delta, "HOLD: stamina kurang -> cancel blink")
			if not talisman_fired_this_hold:
				print("DEBUG: stamina habis, jimat tidak bisa dipakai")
		else:
			# cek target dalam range
			if _talisman_ready:
				var targets_in_range := _get_targets_in_range()

				# filter by direction (kalau require_direction_for_banish)
				var allowed_targets := _filter_targets_by_direction(targets_in_range)

				# DEBUG: tampilkan alasan kalau gak ada yg lolos
				_debug_direction_report(delta, targets_in_range, allowed_targets)

				# hold time hanya jalan kalau ada target yang lolos arah
				if allowed_targets.size() > 0:
					talisman_hold_time += delta
					_apply_blink_targets(allowed_targets, talisman_hold_time, current_required_hold, delta)
				else:
					_cancel_blink_all()
					talisman_hold_time = 0.0
					talisman_fired_this_hold = false

			# kalau udah cukup hold -> tembak (banish beneran terjadi di repel_from)
			if talisman_hold_time >= current_required_hold and not talisman_fired_this_hold:
				_cancel_blink_all()
				_try_use_talisman_directional() # AOE tapi yang lolos arah doang
				talisman_fired_this_hold = true
	else:
		_cancel_blink_all()
		talisman_hold_time = 0.0
		talisman_fired_this_hold = false

	move_and_slide()

# =========================
# TARGET HELPERS (AOE)
# =========================
func _get_candidate_targets() -> Array[Node2D]:
	var arr: Array[Node2D] = []

	if prophet != null:
		arr.append(prophet)

	for n in extra_banish_targets:
		if n != null and n not in arr:
			arr.append(n)

	return arr


func _get_targets_in_range() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for n in _get_candidate_targets():
		var d := global_position.distance_to(n.global_position)
		if d <= talisman_range:
			result.append(n)
	return result


# =========================
# DIRECTION GATE
# =========================
func _current_dir_pressed() -> StringName:
	var x := Input.get_action_strength("right") - Input.get_action_strength("left")
	var y := Input.get_action_strength("down") - Input.get_action_strength("up")

	# deadzone total
	if absf(x) < direction_deadzone and absf(y) < direction_deadzone:
		return &""

	# pilih axis dominan (diagonal ikut yang paling besar)
	if absf(x) >= absf(y):
		return &"right" if x > 0.0 else &"left"
	else:
		return &"down" if y > 0.0 else &"up"

func _required_dir_for_target(t: Node2D) -> StringName:
	var d := t.global_position - global_position

	# pilih axis dominan (diagonal ikut yang paling besar)
	if absf(d.x) >= absf(d.y):
		return &"right" if d.x >= 0.0 else &"left"
	else:
		# y+ = bawah
		return &"down" if d.y >= 0.0 else &"up"

func _filter_targets_by_direction(targets: Array[Node2D]) -> Array[Node2D]:
	if not require_direction_for_banish:
		return targets

	var pressed := _current_dir_pressed()
	if pressed == &"":
		return []

	var out: Array[Node2D] = []
	for t in targets:
		var need := _required_dir_for_target(t)
		if need == pressed:
			out.append(t)

	return out


# =========================
# BLINK MANAGEMENT
# =========================
func _apply_blink_targets(targets: Array[Node2D], hold_time: float, required_hold: float, delta: float) -> void:
	# cancel blink yang kemarin tapi sekarang udah gak termasuk
	for old in _blinking_targets:
		if old != null and old not in targets and "cancel_banish_blink" in old:
			old.call("cancel_banish_blink")

	_blinking_targets = targets

	if _blinking_targets.is_empty():
		return

	var p: float = clampf(hold_time / required_hold, 0.0, 1.0)

	for t in _blinking_targets:
		if t != null and "banish_blink_update" in t:
			t.call("banish_blink_update", p, delta)


func _cancel_blink_all() -> void:
	for t in _blinking_targets:
		if t != null and "cancel_banish_blink" in t:
			t.call("cancel_banish_blink")
	_blinking_targets.clear()


# =========================
# TALISMAN CAST (AOE, DIRECTIONAL)
# =========================
func _try_use_talisman_directional() -> void:
	if not _talisman_ready:
		print("DEBUG: talisman belum ready (cooldown)")
		return

	var now: float = Time.get_ticks_msec() / 1000.0

	# spam cost
	if now - last_talisman_time <= stamina_spam_window:
		spam_chain += 1
	else:
		spam_chain = 0

	last_talisman_time = now

	var this_cost: float = stamina_cost_talisman + stamina_extra_cost_step * spam_chain
	print("DEBUG: spam_chain =", spam_chain, " | this_cost =", this_cost)

	if stamina < this_cost:
		print("DEBUG: stamina tidak cukup (butuh", this_cost, ", punya", stamina, ")")
		return

	# bayar stamina
	stamina -= this_cost
	if stamina < 0.0:
		stamina = 0.0
	_update_stamina_ui()

	# target dalam range
	var targets_in_range := _get_targets_in_range()
	var allowed_targets := _filter_targets_by_direction(targets_in_range)

	print("DEBUG DIR CAST: pressed =", _current_dir_pressed(),
		" | in_range =", targets_in_range.size(),
		" | allowed =", allowed_targets.size())

	if allowed_targets.is_empty():
		print("DEBUG DIR CAST: tidak ada target yg sesuai arah (stamina tetap kepakai)")
	else:
		for t in allowed_targets:
			if t != null and "repel_from" in t:
				print("DEBUG DIR CAST: memanggil", t.name, ".repel_from() need=", _required_dir_for_target(t))
				t.call("repel_from", global_position)
			else:
				if t != null:
					print("DEBUG:", t.name, "tidak punya fungsi 'repel_from'")

	_talisman_ready = false
	_talisman_timer.start(talisman_cooldown)
	print("DEBUG: talisman dipakai, mulai cooldown")


func _on_talisman_cooldown_end() -> void:
	_talisman_ready = true
	print("DEBUG: talisman ready lagi")


# =========================
# DEBUG HELPERS
# =========================
func _debug_throttle(delta: float, msg: String) -> void:
	_last_debug_time -= delta
	if _last_debug_time > 0.0:
		return
	_last_debug_time = debug_print_interval
	print("DEBUG TALISMAN:", msg)


func _debug_direction_report(delta: float, in_range: Array[Node2D], allowed: Array[Node2D]) -> void:
	_last_debug_time -= delta
	if _last_debug_time > 0.0:
		return
	_last_debug_time = debug_print_interval

	var pressed := _current_dir_pressed()

	if not require_direction_for_banish:
		print("DEBUG TALISMAN: require_direction_for_banish = false | in_range =", in_range.size())
		return

	if pressed == &"":
		print("DEBUG TALISMAN: HOLD tapi TIDAK ada arah ditekan | in_range =", in_range.size(),
			" | (tekan W/A/S/D sesuai posisi musuh)")
		return

	if in_range.is_empty():
		print("DEBUG TALISMAN: HOLD arah =", pressed, " tapi tidak ada target dalam range")
		return

	if allowed.is_empty():
		# tampilkan kebutuhan arah tiap target
		var parts: Array[String] = []
		for t in in_range:
			parts.append("%s need=%s" % [t.name, String(_required_dir_for_target(t))])
		print("DEBUG TALISMAN: HOLD arah =", pressed, " tapi TIDAK cocok. Targets:", ", ".join(parts))
		return

	# ada yang lolos
	var ok_parts: Array[String] = []
	for t2 in allowed:
		ok_parts.append("%s need=%s" % [t2.name, String(_required_dir_for_target(t2))])
	print("DEBUG TALISMAN: HOLD arah =", pressed, " OK. Allowed:", ", ".join(ok_parts),
		"| progress =", snappedf(talisman_hold_time, 0.01))


# ----------------------------------
# HEALTH & KNOCKBACK
# ----------------------------------
func take_damage(from_pos: Vector2, attacker: StringName = &"") -> void:
	if health <= 0.0:
		return

	var dmg: float = health_max * 0.2
	health -= dmg
	if health < 0.0:
		health = 0.0
		
	if sfx_hurt:
		sfx_hurt.play()

	print("DEBUG: player kena hit, HP =", health, "/", health_max, " attacker=", attacker)

	_update_health_ui()

	var dir := (global_position - from_pos).normalized()
	knockback_velocity = dir * knockback_force
	knockback_timer = knockback_duration

	if health <= 0.0:
		# pilih scene berdasarkan attacker
		var target_scene := death_scene_path # default: Valac / normal death

		if attacker == &"prophet":
			target_scene = jumpscare_scene_path # prophet jumpscare

		if target_scene == "":
			push_warning("GAME OVER tapi path scene kosong! (death_scene_path / jumpscare_scene_path)")
			return

		# aman: ganti scene setelah frame ini selesai
		call_deferred("_go_game_over_scene", target_scene)

func _go_game_over_scene(scene_path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)


func _update_health_ui() -> void:
	if health_bar:
		health_bar.max_value = health_max
		health_bar.value = health

func _update_stamina_ui() -> void:
	if stamina_bar:
		stamina_bar.max_value = stamina_max
		stamina_bar.value = stamina
		
func _update_keys_ui() -> void:
	if keys_label:
		keys_label.text = str(keys) + "/" + str(keys_needed_to_win)
	else:
		print("DEBUG KEY: keys_label belum di-assign di Inspector!")

func update_animation_parameters(move_input: Vector2) -> void:
	animation_tree.set("parameters/walk/blend_position", move_input)
	animation_tree.set("parameters/idle/blend_position", move_input)
	# animation_tree.set("parameters/gun/blend_position", move_input)

func add_key(amount: int = 1) -> void:
	keys += amount
	emit_signal("keys_changed", keys)
	_update_keys_ui()
	print("DEBUG KEY: keys =", keys, "/", keys_needed_to_win)

	if keys >= keys_needed_to_win:
		print("DEBUG KEY: ALL KEYS COLLECTED!")
