extends CharacterBody2D

@export var base_speed: float = 150.0
@export var max_speed: float = 210.0
@export var speed_boost_distance: float = 350.0
@export var stop_distance: float = 8.0

# --- tambahan biar nggak "kesedot" ---
@export var accel: float = 900.0            # seberapa cepat ngejar desired velocity
@export var slow_radius: float = 140.0      # jarak mulai ngerem sebelum stop_distance
@export var min_chase_ratio: float = 0.35   # biar nggak kelamaan "ngesot" jauh

# --- BLINK SAAT PLAYER HOLD TALISMAN ---
@export var blink_interval_start: float = 0.25
@export var blink_interval_end: float = 0.05
@export var blink_progress_curve_power: float = 0.55

# === TAMBAHAN: BLINK WARNA (kuning/putih/merah) ===
@export var blink_colors: Array[Color] = [
	Color(1.0, 1.0, 0.0, 1.0), # kuning
	Color(1.0, 1.0, 1.0, 1.0), # putih
	Color(1.0, 0.0, 0.0, 1.0)  # merah
]

# Durasi banish normal (pendek) dari jimat
@export var banish_duration: float = 5.0

# Banish spesial tiap 5x jimat: lama & jauh
@export var long_banish_min: float = 10.0      # detik
@export var long_banish_max: float = 18.0     # detik
@export var far_respawn_min: float = 800.0    # jarak min dari player
@export var far_respawn_max: float = 1200.0   # jarak max dari player

# Respawn normal (dekat player) – dipakai jimat
@export var respawn_min_distance: float = 200.0
@export var respawn_max_distance: float = 500.0

# VANISH KETIKA BERHASIL MENYERANG
@export var hit_vanish_duration: float = 0.7          # berapa lama hilang setelah hit
@export var hit_respawn_min_distance: float = 160.0   # jarak respawn minimal saat serang
@export var hit_respawn_max_distance: float = 260.0   # jarak respawn maksimal saat serang

# Cooldown biar sekali tabrak cuma ngasih damage 1x
@export var touch_damage_cooldown: float = 0.3

@export var player: CharacterBody2D    # drag jasonblood ke sini di Inspector

@onready var anim_tree: AnimationTree = $AnimationTree
@onready var anim_state: AnimationNodeStateMachinePlayback = anim_tree.get("parameters/playback")
@onready var agent: NavigationAgent2D = $NavigationAgent2D

# === TAMBAHAN: referensi sprite untuk modulate ===
@onready var sprite: Sprite2D = $Sprite2D

@export var voice_spawn: Array[AudioStream] = []   # isi 3 file (spawn)
@export var voice_banish: Array[AudioStream] = []  # isi 3 file (banish)
@export var voice_max_hear_distance: float = 900.0 # di jarak ini hampir ga kedengeran
@export var voice_min_db: float = -24.0            # paling pelan (jauh)
@export var voice_max_db: float = 0.0              # paling kenceng (dekat)
@export var voice_curve_power: float = 1.4         # >1 bikin lebih cepat drop saat jauh

@onready var voice_player: AudioStreamPlayer = $Voice
@onready var sfx_hurt: AudioStreamPlayer = $Sfx

var is_banished: bool = false         # dipakai untuk jimat & vanish serangan
var is_attacking: bool = false        # khusus fase habis nyerang

var _orig_layer: int
var _orig_mask: int
var _banish_timer: Timer

# === AVOIDANCE (ADDED) ===
var _safe_velocity: Vector2 = Vector2.ZERO

var nav_update_interval: float = 0.25  # update path tiap 0.25 s
var nav_update_timer: float = 0.0

var banish_count: int = 0              # berapa kali sudah dibanish jimat
var _last_banish_was_long: bool = false

var _touch_cd: float = 0.0             # internal cooldown tabrakan

# blink internals
var _blink_timer: float = 0.0
var _blink_state: bool = true
var _is_blinking: bool = false

# === TAMBAHAN: index warna + simpan warna asli ===
var _blink_color_idx: int = 0
var _base_sprite_modulate: Color = Color.WHITE


func _ready() -> void:
	randomize()

	anim_tree.active = true

	# simpan warna awal sprite (buat restore setelah blink)
	_base_sprite_modulate = sprite.modulate

	_orig_layer = collision_layer
	_orig_mask  = collision_mask

	_banish_timer = Timer.new()
	_banish_timer.one_shot = true
	add_child(_banish_timer)
	_banish_timer.timeout.connect(_on_banish_timeout)

	# === AVOIDANCE (ADDED) ===
	if agent:
		agent.velocity_computed.connect(_on_velocity_computed)

	if player == null:
		push_warning("Prophet: export 'player' belum di-assign!")


# === AVOIDANCE (ADDED) ===
func _on_velocity_computed(safe_velocity: Vector2) -> void:
	_safe_velocity = safe_velocity


func _physics_process(delta: float) -> void:
	if not hunt_enabled:
		return
	if is_banished or player == null:
		return

	# ==== UPDATE TARGET NAVIGASI TIDAK SETIAP FRAME ====
	nav_update_timer -= delta
	if nav_update_timer <= 0.0:
		agent.target_position = player.global_position
		nav_update_timer = nav_update_interval

	# ambil titik berikutnya dari path
	var next_point: Vector2 = agent.get_next_path_position()
	var dir: Vector2 = next_point - global_position

	var dist_to_target := dir.length()
	var dist_player := global_position.distance_to(player.global_position)

	# === AVOIDANCE: pastiin selalu ada nilai (biar gak undefined) ===
	var desired_vel: Vector2 = Vector2.ZERO

	# --- gerak versi "nggak kesedot": arrival + acceleration ---
	if dist_player <= stop_distance:
		# targetnya 0 (ngerem)
		var target_vel := Vector2.ZERO
		desired_vel = velocity.move_toward(target_vel, accel * delta)
	else:
		if dist_to_target <= 1.0:
			dir = player.global_position - global_position
			dist_to_target = dir.length()

		if dist_to_target > 0.001:
			var move_speed := base_speed
			if dist_player > speed_boost_distance:
				move_speed = max_speed

			var t: float = clampf((dist_player - stop_distance) / slow_radius, 0.0, 1.0)
			var target_speed: float = lerpf(0.0, move_speed, t)
			target_speed = maxf(target_speed, base_speed * min_chase_ratio)

			var desired_raw: Vector2 = (dir / dist_to_target) * target_speed
			# smoothing tetap kepake (sesuai kode lama)
			desired_vel = velocity.move_toward(desired_raw, accel * delta)
		else:
			desired_vel = velocity.move_toward(Vector2.ZERO, accel * delta)

	# animasi (tetap pakai velocity final nanti)
	# (biar gak berubah feel, kita set setelah velocity final)

	# === AVOIDANCE APPLY ===
	# IMPORTANT: avoidance baru bekerja kalau kita kirim desired_vel ke agent,
	# lalu pakai _safe_velocity dari signal velocity_computed.
	if agent:
		agent.set_velocity(desired_vel)

		# kalau avoidance aktif, pakai safe vel; kalau tidak, pakai desired_vel
		if agent.avoidance_enabled:
			velocity = _safe_velocity
		else:
			velocity = desired_vel
	else:
		velocity = desired_vel

	# animasi (pakai velocity yang beneran dipakai)
	if velocity.length() > 5.0:
		anim_state.travel("walk")
	else:
		anim_state.travel("idle")

	move_and_slide()

	# === COOLDOWN SENTUHAN ===
	if _touch_cd > 0.0:
		_touch_cd -= delta

	# === CEK TUBRUKAN BODY DENGAN PLAYER ===
	_check_touch_damage()


# ---------------------------------
# BLINK CONTROL (dipanggil dari player)
# ---------------------------------
func banish_blink_update(progress: float, delta: float) -> void:
	# ===== ADDED: jangan bisa kebuka/kelihatan sebelum trigger hunt =====
	if not hunt_enabled:
		return

	if is_banished:
		return

	# blink warna butuh list warna
	if blink_colors.is_empty():
		return

	progress = clampf(progress, 0.0, 1.0)
	progress = pow(progress, blink_progress_curve_power) # < 1.0 = lebih lambat naik kecepatannya

	if not _is_blinking:
		_is_blinking = true
		_blink_timer = 0.0
		_blink_state = true
		_blink_color_idx = 0
		visible = true
		sprite.modulate = blink_colors[_blink_color_idx]

	var interval: float = lerpf(blink_interval_start, blink_interval_end, progress)

	_blink_timer += delta
	if _blink_timer >= interval:
		_blink_timer = 0.0
		_blink_state = not _blink_state
		_blink_color_idx = (_blink_color_idx + 1) % blink_colors.size()
		sprite.modulate = blink_colors[_blink_color_idx]


func cancel_banish_blink() -> void:
	# ===== ADDED: kalau hunt off, paksa tetap hidden =====
	if not hunt_enabled:
		_is_blinking = false
		_blink_timer = 0.0
		_blink_state = true
		_blink_color_idx = 0
		sprite.modulate = _base_sprite_modulate
		visible = false
		return

	if not _is_blinking:
		return
	_is_blinking = false
	_blink_timer = 0.0
	_blink_state = true
	_blink_color_idx = 0
	sprite.modulate = _base_sprite_modulate
	visible = true


# ---------------------------------
# KENA JIMAT (dari player)
# ---------------------------------
func repel_from(origin: Vector2) -> void:
	# ===== ADDED: jangan bisa dibanish sebelum hunt aktif =====
	if not hunt_enabled:
		return

	if is_banished:
		return

	banish_count += 1
	print("DEBUG PROPHET BANISH HIT: pos =", global_position,
		" player_pos =", origin,
		" banish_count =", banish_count)
	_last_banish_was_long = (banish_count % 5 == 0)

	var away_dir: Vector2 = (global_position - origin).normalized()
	global_position += away_dir * 32.0
	
	# ✅ VOICE BANISH (random 1 dari 3)
	_play_voice_random(voice_banish)
	if sfx_hurt:
		sfx_hurt.play()

	_start_banish_from_talisman()


func _start_banish_from_talisman() -> void:
	is_banished = true
	is_attacking = false
	_touch_cd = 0.0

	# pastiin blink stop dulu
	cancel_banish_blink()

	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO

	var duration := banish_duration
	if _last_banish_was_long:
		duration = randf_range(long_banish_min, long_banish_max)

	_banish_timer.start(duration)


# ---------------------------------
# VANISH KETIKA BERHASIL MENYERANG
# ---------------------------------
func _start_hit_vanish() -> void:
	is_banished = true
	is_attacking = true
	_touch_cd = 0.0

	# pastiin blink stop dulu
	cancel_banish_blink()

	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO

	_banish_timer.start(hit_vanish_duration)


func _on_banish_timeout() -> void:
	is_banished = false
	visible = true
	collision_layer = _orig_layer
	collision_mask = _orig_mask

	if player == null:
		return

	if is_attacking:
		_respawn_near_player_for_hit()
	else:
		if _last_banish_was_long:
			_respawn_far_from_player()
		else:
			_respawn_random_near_player()

	is_attacking = false
	# ✅ VOICE SPAWN (random 1 dari 3)
	_play_voice_random(voice_spawn)

# ---------------------------------
# HELPER: ambil titik random DI NAVMESH dengan batas jarak (donat)
# (biar gak "ketarik" ke spot yang sama oleh closest_point)
# ---------------------------------
func _nav_random_point_in_band(min_d: float, max_d: float, tries: int = 60) -> Vector2:
	if player == null:
		return global_position
	if agent == null:
		return player.global_position + Vector2(0, -min_d)

	var nav_map: RID = agent.get_navigation_map()
	if nav_map == RID():
		return player.global_position + Vector2(0, -min_d)

	var best_pos := player.global_position + Vector2(0, -min_d)
	var best_score := 999999999.0

	for i in range(tries):
		# random point yang memang valid di navmesh
		var p := NavigationServer2D.map_get_random_point(nav_map, 1, false)
		var d := p.distance_to(player.global_position)

		# pas di band jarak? langsung pakai
		if d >= min_d and d <= max_d:
			return p

		# fallback: simpan yang "paling dekat" ke band
		var score := 0.0
		if d < min_d:
			score = min_d - d
		elif d > max_d:
			score = d - max_d

		if score < best_score:
			best_score = score
			best_pos = p

	return best_pos


# ---------------------------------
# RESPAWN DEKAT (banish jimat)
# ---------------------------------
func _respawn_random_near_player() -> void:
	var nav_map: RID = agent.get_navigation_map()
	var has_nav := nav_map != RID()

	var best_pos := global_position
	var found := false

	# === UBAH: ambil titik random langsung dari navmesh + filter jarak ===
	if has_nav:
		best_pos = _nav_random_point_in_band(respawn_min_distance * 0.5, respawn_max_distance * 1.3, 70)
		found = true
		print("nav_random=", best_pos, " d=", best_pos.distance_to(player.global_position))
	else:
		# fallback kalau navmap gak ada
		best_pos = player.global_position + Vector2(0, -respawn_min_distance)
		found = true

	if not found:
		best_pos = player.global_position + Vector2(0, -respawn_min_distance)

	global_position = best_pos
	print("DEBUG PROPHET: respawn DEKAT di", global_position,
		"dist =", global_position.distance_to(player.global_position))


# ---------------------------------
# RESPAWN JAUH (5x banish)
# ---------------------------------
func _respawn_far_from_player() -> void:
	var nav_map: RID = agent.get_navigation_map()
	var has_nav := nav_map != RID()

	var best_pos := global_position
	var best_dist := 0.0
	var found := false

	# === UBAH: random point dari navmesh, pilih yang paling jauh (tetap "feel" lama) ===
	if has_nav:
		for i in range(120):
			var p := NavigationServer2D.map_get_random_point(nav_map, 1, false)
			var d_to_player := p.distance_to(player.global_position)

			# pakai band jauh yang kamu set
			if d_to_player >= far_respawn_min * 0.8 and d_to_player <= far_respawn_max * 1.3:
				if d_to_player > best_dist:
					best_dist = d_to_player
					best_pos = p
					found = true

	if not found:
		best_pos = player.global_position + Vector2(0, -far_respawn_max)

	global_position = best_pos
	print("DEBUG PROPHET: respawn JAUH (banish ke-", banish_count, ") di", global_position,
		"dist =", global_position.distance_to(player.global_position))


# ---------------------------------
# RESPAWN DEKAT SETELAH SERANG
# ---------------------------------
func _respawn_near_player_for_hit() -> void:
	var nav_map: RID = agent.get_navigation_map()
	var has_nav := nav_map != RID()

	var best_pos := global_position
	var found := false

	# === UBAH: ambil titik random langsung dari navmesh + filter jarak hit ===
	if has_nav:
		best_pos = _nav_random_point_in_band(hit_respawn_min_distance * 0.5, hit_respawn_max_distance * 1.4, 70)
		found = true
	else:
		best_pos = player.global_position + Vector2(0, hit_respawn_min_distance)
		found = true

	if not found:
		best_pos = player.global_position + Vector2(0, hit_respawn_min_distance)

	global_position = best_pos
	print("DEBUG PROPHET: respawn SETELAH HIT di", global_position,
		"dist =", global_position.distance_to(player.global_position))


# ---------------------------------
# LOGIC DAMAGE PAKAI BODY COLLISION
# ---------------------------------
func _check_touch_damage() -> void:
	if _touch_cd > 0.0:
		return
	if is_banished:
		return

	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is jasonblood and "take_damage" in collider:
			print("DEBUG PROPHET: body menyentuh player -> kasih damage")
			collider.take_damage(global_position, &"prophet")
			_touch_cd = touch_damage_cooldown
			_start_hit_vanish()
			break

# --- SAFE SPAWN SAAT TRIGGER ON ---
@export var activation_no_spawn_radius: float = 260.0   # minimal jarak spawn pertama dari player
@export var activation_damage_grace: float = 0.7        # detik: setelah spawn pertama, tidak bisa damage dulu

var hunt_enabled: bool = true

func set_hunt_enabled(v: bool) -> void:
	hunt_enabled = v
	if not hunt_enabled:
		# ===== ADDED: pastiin blink dimatiin juga biar gak bisa "muncul" =====
		cancel_banish_blink()

		visible = false
		collision_layer = 0
		collision_mask = 0
		velocity = Vector2.ZERO
	else:
		is_banished = false
		is_attacking = false
		cancel_banish_blink()

		visible = true
		collision_layer = _orig_layer
		collision_mask = _orig_mask

		# ==== GRACE DAMAGE: biar gak instahit pas baru aktif ====
		_touch_cd = maxf(_touch_cd, activation_damage_grace)

		# ==== SPAWN PERTAMA: paksa minimal jarak aman ====
		if player != null:
			var min_d := maxf(respawn_min_distance, activation_no_spawn_radius)
			var max_d := maxf(respawn_max_distance, min_d + 40.0)
			global_position = _nav_random_point_in_band(min_d, max_d, 90)

# ===== ADDED: helper buat player filter target =====
func is_hunt_enabled() -> bool:
	return hunt_enabled
	
func _play_voice_random(list: Array[AudioStream]) -> void:
	if voice_player == null or player == null:
		return
	if list.is_empty():
		return

	var stream := list[randi() % list.size()]
	if stream == null:
		return

	# === volume berdasarkan jarak ===
	var dist := global_position.distance_to(player.global_position)
	var t := clampf(dist / voice_max_hear_distance, 0.0, 1.0) # 0 dekat, 1 jauh
	# balikkan supaya dekat = 1, jauh = 0
	var near := 1.0 - t
	# bikin falloff lebih natural
	near = pow(near, voice_curve_power)

	voice_player.volume_db = lerpf(voice_min_db, voice_max_db, near)

	voice_player.stream = stream
	voice_player.play()
