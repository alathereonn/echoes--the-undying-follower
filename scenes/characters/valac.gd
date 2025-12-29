extends CharacterBody2D

@export var player: CharacterBody2D

# =========================
# SPEED (NAIK TIAP BANISH)
# =========================
@export var base_speed: float = 170.0
@export var speed_boost_per_banish: float = 0.15
@export var max_speed_multiplier: float = 1.5   # <= maksimal 2x

@export var accel: float = 160.0
@export var stop_distance: float = 10.0

# =========================
# SPAWN STYLE (FAITH)
# =========================
@export var spawn_distance_min: float = 520.0
@export var spawn_distance_max: float = 900.0
@export var spawn_perp_jitter: float = 180.0

# ZONA AMAN: valac tidak boleh muncul di radius ini dari player
@export var no_spawn_radius: float = 420.0

# =========================
# TIMING (NAPAS)
# =========================
@export var first_spawn_delay_min: float = 4.0
@export var first_spawn_delay_max: float = 8.0

# setelah dibanish talisman: tunggu lama baru muncul lagi
@export var respawn_after_banish_min: float = 5.0
@export var respawn_after_banish_max: float = 10.0

# setelah berhasil HIT player: bisa beda (biasanya lebih singkat)
@export var respawn_after_hit_min: float = 4.0
@export var respawn_after_hit_max: float = 8.0

# vanish duration (hilang sesaat)
@export var banish_duration: float = 3.0
@export var hit_vanish_duration: float = 0.8

# =========================
# BLINK SAAT HOLD TALISMAN
# =========================
@export var blink_interval_start: float = 0.30
@export var blink_interval_end: float = 0.06
@export var blink_progress_curve_power: float = 0.60

# === TAMBAHAN: BLINK WARNA (kuning/putih/merah) ===
@export var blink_colors: Array[Color] = [
	Color(1.0, 1.0, 0.0, 1.0), # kuning
	Color(1.0, 1.0, 1.0, 1.0), # putih
	Color(1.0, 0.0, 0.0, 1.0)  # merah
]

# =========================
# DAMAGE
# =========================
@export var touch_damage_cooldown: float = 0.3

# =========================
# NAVMESH SNAP (opsional)
# =========================
@export var snap_to_navmesh: bool = true

# biar gak pernah keliatan di awal walau node-nya nempel player di editor
@export var force_hide_in_enter_tree: bool = true
@export var offscreen_offset: Vector2 = Vector2(999999, 999999)

# fallback collision kalau _orig_layer/_orig_mask kebetulan 0
@export var fallback_collision_layer: int = 1
@export var fallback_collision_mask: int = 1

@onready var anim_tree: AnimationTree = $AnimationTree
@onready var anim_state: AnimationNodeStateMachinePlayback = anim_tree.get("parameters/playback")
@onready var agent: NavigationAgent2D = $NavigationAgent2D
@export var nav_update_interval: float = 0.2

# =========================
# VOICELINES
# =========================
@export var voice_spawn: Array[AudioStream] = []   # isi 3 audio spawn
@export var voice_banish: Array[AudioStream] = []  # isi 3 audio banish
@export var voice_max_hear_distance: float = 900.0 # makin besar = makin jauh masih kedengeran
@export var voice_min_db: float = -28.0            # volume kalau jauh
@export var voice_max_db: float = 0.0              # volume kalau dekat
@export var voice_curve_power: float = 1.4         # >1 drop lebih cepat saat jauh

@export var voice_volume_db: float = 0.0
@export var voice_cooldown: float = 0.25  # biar ga kepotong-ulang terlalu cepat
var _voice_cd: float = 0.0
@onready var voice_player: AudioStreamPlayer = $Voice
@onready var sfx_hurt: AudioStreamPlayer = $Sfx

var _nav_timer: float = 0.0

enum ValacState { HIDDEN, ACTIVE, BANISHED }
var _state: ValacState = ValacState.HIDDEN

var banish_count: int = 0
var _touch_cd: float = 0.0

var _timer: Timer

# simpan layer/mask asli (biar restore bener)
var _orig_layer: int = 0
var _orig_mask: int = 0

# blink internals
var _blink_timer: float = 0.0
var _blink_state: bool = true
var _is_blinking: bool = false

# === TAMBAHAN: index warna + simpan modulate asli ===
var _blink_color_idx: int = 0
var _base_modulate: Color = Color.WHITE

# delay hidden setelah keluar dari BANISHED (dibedakan banish vs hit)
var _post_banish_hidden_min: float = 4.0
var _post_banish_hidden_max: float = 9.0

# =========================================================
# GATE: musuh baru jalan setelah trigger tile
# =========================================================
var hunt_enabled: bool = false


# =========================================================
# PENTING: dipanggil SEBELUM _ready() dan sebelum frame pertama.
# Simpan collision asli dulu, baru hide.
# =========================================================
func _enter_tree() -> void:
	# simpan layer/mask yang ada di scene editor
	if _orig_layer == 0 and collision_layer != 0:
		_orig_layer = collision_layer
	if _orig_mask == 0 and collision_mask != 0:
		_orig_mask = collision_mask

	if force_hide_in_enter_tree:
		_state = ValacState.HIDDEN
		visible = false
		collision_layer = 0
		collision_mask = 0
		velocity = Vector2.ZERO
		global_position = global_position + offscreen_offset


func _ready() -> void:
	randomize()
	anim_tree.active = true

	# simpan modulate awal biar bisa di-restore setelah blink
	_base_modulate = modulate

	# kalau belum tersimpan di enter_tree, simpan di sini juga
	if _orig_layer == 0 and collision_layer != 0:
		_orig_layer = collision_layer
	if _orig_mask == 0 and collision_mask != 0:
		_orig_mask = collision_mask

	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timer_timeout)

	# kalau belum diaktifkan dari trigger tile, tetap hidden dan jangan mulai timer
	if not hunt_enabled:
		_state = ValacState.HIDDEN
		visible = false
		collision_layer = 0
		collision_mask = 0
		velocity = Vector2.ZERO
		return

	_enter_hidden(randf_range(first_spawn_delay_min, first_spawn_delay_max))


# =========================================================
# DIPANGGIL DARI game_scene.gd saat injek tile trigger
# =========================================================
func set_hunt_enabled(v: bool) -> void:
	hunt_enabled = v

	if not hunt_enabled:
		_state = ValacState.HIDDEN
		cancel_banish_blink()
		visible = false
		collision_layer = 0
		collision_mask = 0
		velocity = Vector2.ZERO
		if _timer:
			_timer.stop()
		return

	# mulai dari hidden + delay awal (napas)
	_enter_hidden(randf_range(first_spawn_delay_min, first_spawn_delay_max))


func _physics_process(delta: float) -> void:
	if not hunt_enabled:
		return
	if player == null:
		return
	
	if _voice_cd > 0.0:
		_voice_cd -= delta

	if _touch_cd > 0.0:
		_touch_cd -= delta

	match _state:
		ValacState.ACTIVE:
			_do_chase(delta)
			_check_touch_damage()

		ValacState.HIDDEN:
			pass

		ValacState.BANISHED:
			pass

func _play_random_voice(list: Array[AudioStream]) -> void:
	if voice_player == null or player == null:
		return
	if list.is_empty():
		return
	if _voice_cd > 0.0:
		return

	var stream: AudioStream = list[randi() % list.size()]
	if stream == null:
		return

	# === volume berdasarkan jarak ===
	var dist := global_position.distance_to(player.global_position)
	var t := clampf(dist / voice_max_hear_distance, 0.0, 1.0) # 0 dekat, 1 jauh
	var near := 1.0 - t                                       # 1 dekat, 0 jauh
	near = pow(near, voice_curve_power)

	var vol := lerpf(voice_min_db, voice_max_db, near)

	voice_player.stop()
	voice_player.stream = stream
	voice_player.volume_db = vol
	voice_player.play()

	_voice_cd = voice_cooldown

# =========================
# STATE CONTROL
# =========================
func _enter_hidden(delay: float) -> void:
	_state = ValacState.HIDDEN
	cancel_banish_blink()

	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO

	_timer.start(delay)


func _enter_active() -> void:
	_state = ValacState.ACTIVE
	cancel_banish_blink()

	global_position = _pick_spawn_position_safe()

	visible = true
	_restore_collision()
	velocity = Vector2.ZERO
	_play_random_voice(voice_spawn)

func _enter_banished(duration: float) -> void:
	_state = ValacState.BANISHED
	cancel_banish_blink()

	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO

	_timer.start(duration)


func _on_timer_timeout() -> void:
	if not hunt_enabled:
		return
	if player == null:
		return

	match _state:
		ValacState.HIDDEN:
			_enter_active()
		ValacState.BANISHED:
			_enter_hidden(randf_range(_post_banish_hidden_min, _post_banish_hidden_max))
		_:
			pass


func _restore_collision() -> void:
	var layer := _orig_layer
	var mask := _orig_mask

	if layer == 0:
		layer = fallback_collision_layer
	if mask == 0:
		mask = fallback_collision_mask

	collision_layer = layer
	collision_mask = mask


# =========================
# SPEED
# =========================
func _current_speed() -> float:
	var mult := clampf(1.0 + float(banish_count) * speed_boost_per_banish, 1.0, max_speed_multiplier)
	return base_speed * mult


# =========================
# CHASE (PERSISTENT)
# Ngejar terus sampai HIT atau dibanish
# =========================
func _do_chase(delta: float) -> void:
	# update target nav gak tiap frame
	_nav_timer -= delta
	if _nav_timer <= 0.0:
		agent.target_position = player.global_position
		_nav_timer = nav_update_interval

	# ambil next point dari path navmesh
	var next_point: Vector2 = agent.get_next_path_position()
	var dir: Vector2 = next_point - global_position

	# fallback kalau path point kepotong/terlalu dekat
	if dir.length() < 1.0:
		dir = player.global_position - global_position

	if dir.length() > 0.001:
		var desired := dir.normalized() * _current_speed()
		velocity = velocity.move_toward(desired, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, accel * delta)

	if velocity.length() > 5.0:
		anim_state.travel("walk")
	else:
		anim_state.travel("idle")

	move_and_slide()


# =========================
# SPAWN PICK (FRONT/BACK/LEFT/RIGHT) + SAFE
# =========================
func _pick_spawn_position_safe() -> Vector2:
	var ppos := player.global_position
	var nav_map: RID = agent.get_navigation_map()
	var has_nav := (nav_map != RID())

	var best_pos := ppos
	var best_d := -1.0

	for attempt in range(40):
		var candidate := _pick_spawn_position_raw()

		if snap_to_navmesh and has_nav:
			candidate = NavigationServer2D.map_get_closest_point(nav_map, candidate)

		var d := candidate.distance_to(ppos)
		if d > best_d:
			best_d = d
			best_pos = candidate

		if d >= no_spawn_radius and d >= spawn_distance_min * 0.85:
			return candidate

	return best_pos


func _pick_spawn_position_raw() -> Vector2:
	var ppos := player.global_position

	# depan = arah gerak player, kalau diam -> random
	var fwd := Vector2.RIGHT
	if player is CharacterBody2D and player.velocity.length() > 5.0:
		fwd = player.velocity.normalized()
	else:
		fwd = Vector2.RIGHT.rotated(randf() * TAU)

	var right := Vector2(-fwd.y, fwd.x)

	var side := randi() % 4
	var dir := fwd
	match side:
		0: dir = fwd
		1: dir = -fwd
		2: dir = -right
		3: dir = right

	var dist := randf_range(spawn_distance_min, spawn_distance_max)
	var jitter := right * randf_range(-spawn_perp_jitter, spawn_perp_jitter)

	return ppos + dir * dist + jitter


# =========================
# TALISMAN BLINK (GANTI WARNA)
# =========================
func banish_blink_update(progress: float, delta: float) -> void:
	if _state != ValacState.ACTIVE:
		return
	if blink_colors.is_empty():
		return

	progress = clampf(progress, 0.0, 1.0)
	progress = pow(progress, blink_progress_curve_power)

	if not _is_blinking:
		_is_blinking = true
		_blink_timer = 0.0
		_blink_state = true
		_blink_color_idx = 0
		visible = true
		modulate = blink_colors[_blink_color_idx]

	var interval: float = lerpf(blink_interval_start, blink_interval_end, progress)

	_blink_timer += delta
	if _blink_timer >= interval:
		_blink_timer = 0.0
		_blink_color_idx = (_blink_color_idx + 1) % blink_colors.size()
		modulate = blink_colors[_blink_color_idx]


func cancel_banish_blink() -> void:
	if not _is_blinking:
		return
	_is_blinking = false
	_blink_timer = 0.0
	_blink_state = true
	_blink_color_idx = 0

	# restore warna normal
	modulate = _base_modulate

	if _state == ValacState.ACTIVE:
		visible = true


# =========================
# KENA TALISMAN (BANISH)
# =========================
func repel_from(origin: Vector2) -> void:
	if _state != ValacState.ACTIVE:
		return

	banish_count += 1

	_post_banish_hidden_min = respawn_after_banish_min
	_post_banish_hidden_max = respawn_after_banish_max

	var away_dir: Vector2 = (global_position - origin).normalized()
	global_position += away_dir * 24.0
	
	_play_random_voice(voice_banish)

	_enter_banished(banish_duration)

# =========================
# TOUCH DAMAGE (BODY COLLISION)
# =========================
func _check_touch_damage() -> void:
	if _touch_cd > 0.0:
		return
	if _state != ValacState.ACTIVE:
		return

	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is jasonblood and "take_damage" in collider:
			collider.take_damage(global_position, &"valac")
			_touch_cd = touch_damage_cooldown

			_post_banish_hidden_min = respawn_after_hit_min
			_post_banish_hidden_max = respawn_after_hit_max

			_enter_banished(hit_vanish_duration)
			break
