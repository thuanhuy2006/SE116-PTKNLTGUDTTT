class_name EnemyWaveSpawner
extends Node3D

## Bộ quản lý 10 đợt quái (Wave Spawner) cho scene test Foxy3D.
## - Gồm 3 loại quái Low-Poly:
##   1. SLIME_CRAWLER (Bọ Nhầy Nhiễm - nhỏ, đi theo bầy)
##   2. CRYSTAL_HOPPER (Thỏ Tinh Thể - nhảy nhanh áp sát)
##   3. THORN_BRUTE (Hộ Vệ Gai Khổng Lồ - to xác, máu trâu)
## - Có 10 đợt quái (Wave 1 -> Wave 10), số lượng tăng dần mỗi đợt, tối đa 20 con ở đợt 10.
## - Phím tắt hỗ trợ test nhanh:
##   + Phím N: Chuyển ngay sang đợt tiếp theo
##   + Phím R: Reset lại từ Đợt 1

signal wave_started(wave_index: int, total_enemies: int)
signal wave_cleared(wave_index: int)
signal all_waves_completed()

const TOTAL_WAVES: int = 10
const MAX_ENEMIES_PER_WAVE: int = 20

## Cấu hình 10 đợt quái: [slime_count, hopper_count, brute_count]
## Tổng số quái tăng dần: 4 -> 6 -> 8 -> 10 -> 12 -> 14 -> 16 -> 18 -> 19 -> 20 (tối đa 20 con)
const WAVE_CONFIGS: Array[Array] = [
	[3, 1, 0], # Đợt 1:  4 con
	[4, 2, 0], # Đợt 2:  6 con
	[4, 3, 1], # Đợt 3:  8 con
	[5, 4, 1], # Đợt 4: 10 con
	[5, 5, 2], # Đợt 5: 12 con
	[6, 5, 3], # Đợt 6: 14 con
	[6, 6, 4], # Đợt 7: 16 con
	[7, 7, 4], # Đợt 8: 18 con
	[7, 7, 5], # Đợt 9: 19 con
	[8, 7, 5], # Đợt 10: 20 con (tối đa)
]

@export var auto_start: bool = true
@export var next_wave_delay: float = 1.4
@export var spawn_min_radius: float = 6.5
@export var spawn_max_radius: float = 13.5
@export var arena_half_extent: float = 17.5
@export var status_label_path: NodePath

var current_wave: int = 0
var active_mobs: Array[LowPolyMob] = []
var wave_total_count: int = 0
var is_spawner_active: bool = true
var all_completed: bool = false

var _waiting_next_wave: bool = false
var _next_wave_timer: float = 0.0
var _status_label: Label = null
var _n_was_down: bool = false
var _r_was_down: bool = false


func _ready() -> void:
	if not status_label_path.is_empty():
		_status_label = get_node_or_null(status_label_path) as Label

	# Khi chạy autotest headless, tạm tắt tự động spawn từ đầu để các bài test [1]..[11] chạy độc lập
	if DisplayServer.get_name() == "headless":
		is_spawner_active = false
		_update_hud_text()
		return

	if auto_start and is_spawner_active:
		start_wave(1)


func _process(delta: float) -> void:
	_cleanup_invalid_mobs()
	_handle_debug_hotkeys()

	if not is_spawner_active:
		return

	if _waiting_next_wave:
		_next_wave_timer -= delta
		_update_hud_text()
		if _next_wave_timer <= 0.0:
			_waiting_next_wave = false
			start_wave(current_wave + 1)


func _handle_debug_hotkeys() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var n_down := Input.is_key_pressed(KEY_N)
	if n_down and not _n_was_down:
		is_spawner_active = true
		var next_idx := (current_wave % TOTAL_WAVES) + 1
		start_wave(next_idx)
	_n_was_down = n_down

	var r_down := Input.is_key_pressed(KEY_R)
	if r_down and not _r_was_down:
		is_spawner_active = true
		start_wave(1)
	_r_was_down = r_down


func clear_all_enemies() -> void:
	_waiting_next_wave = false
	for mob in active_mobs:
		if mob != null and is_instance_valid(mob):
			mob.remove_from_group("enemy")
			mob.remove_from_group("tail_hittable")
			mob.queue_free()
	active_mobs.clear()
	_update_hud_text()


func start_wave(wave_number: int) -> void:
	clear_all_enemies()
	current_wave = clampi(wave_number, 1, TOTAL_WAVES)
	all_completed = false
	_waiting_next_wave = false

	var cfg: Array = WAVE_CONFIGS[current_wave - 1]
	var slime_count: int = int(cfg[0])
	var hopper_count: int = int(cfg[1])
	var brute_count: int = int(cfg[2])

	var spawn_list: Array[LowPolyMob.MobType] = []
	for _i in range(slime_count):
		spawn_list.append(LowPolyMob.MobType.SLIME_CRAWLER)
	for _i in range(hopper_count):
		spawn_list.append(LowPolyMob.MobType.CRYSTAL_HOPPER)
	for _i in range(brute_count):
		spawn_list.append(LowPolyMob.MobType.THORN_BRUTE)

	if spawn_list.size() > MAX_ENEMIES_PER_WAVE:
		spawn_list.resize(MAX_ENEMIES_PER_WAVE)

	wave_total_count = spawn_list.size()
	var center := _get_spawn_center()

	for i in range(spawn_list.size()):
		var mtype: LowPolyMob.MobType = spawn_list[i]
		var pos := _compute_spawn_position(center, i, spawn_list.size())
		var mob := _spawn_single_mob(mtype, pos, i)
		active_mobs.append(mob)

	_update_hud_text()
	wave_started.emit(current_wave, wave_total_count)


func _spawn_single_mob(mtype: LowPolyMob.MobType, spawn_pos: Vector3, idx: int) -> LowPolyMob:
	var mob := LowPolyMob.new()
	mob.name = "Wave%d_Mob%d" % [current_wave, idx + 1]
	mob.mob_type = mtype
	add_child(mob)
	mob.global_position = spawn_pos
	mob.died.connect(_on_mob_died)

	# Hiệu ứng trồi lên từ mặt đất khi xuất hiện
	mob.scale = Vector3(0.05, 0.05, 0.05)
	var tw := mob.create_tween()
	tw.tween_property(mob, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return mob


func _get_spawn_center() -> Vector3:
	if get_tree() != null:
		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if p is Node3D and is_instance_valid(p):
				var ppos := (p as Node3D).global_position
				return Vector3(clampf(ppos.x, -8.0, 8.0), 0.0, clampf(ppos.z, -8.0, 8.0))
	return Vector3.ZERO


func _compute_spawn_position(center: Vector3, index: int, total: int) -> Vector3:
	# Phân bố quái thành các cụm/vòng cung quanh người chơi để dễ gom chém & test Ultimate
	var cluster_count := maxi(1, ceili(float(total) / 5.0))
	var cluster_idx := index % cluster_count
	var in_cluster_idx := int(floor(float(index) / float(cluster_count)))

	var base_angle := (TAU * float(cluster_idx) / float(cluster_count)) + float(current_wave) * 0.45
	var angle_jitter := float(in_cluster_idx - 2) * 0.16
	var angle := base_angle + angle_jitter
	var radius := lerpf(spawn_min_radius, spawn_max_radius, float(in_cluster_idx % 4) / 3.0)

	var candidate := Vector3(
		center.x + cos(angle) * radius,
		0.05,
		center.z + sin(angle) * radius
	)
	candidate.x = clampf(candidate.x, -arena_half_extent, arena_half_extent)
	candidate.z = clampf(candidate.z, -arena_half_extent, arena_half_extent)

	# Tránh spawn đè vào bức tường thử nghiệm ở x = -6, z in [-4, 4]
	if absf(candidate.x - (-6.0)) < 1.5 and absf(candidate.z) < 4.8:
		candidate.x = -3.8
	# Tránh spawn đè vào bệ nhảy ở x = 6, z in [-9, -1]
	if absf(candidate.x - 6.0) < 2.8 and candidate.z < -0.5 and candidate.z > -9.5:
		candidate.x = 2.2

	return candidate


func _on_mob_died(mob: LowPolyMob) -> void:
	active_mobs.erase(mob)
	_cleanup_invalid_mobs()
	if not is_spawner_active:
		_update_hud_text()
		return

	if active_mobs.is_empty() and not _waiting_next_wave:
		wave_cleared.emit(current_wave)
		if current_wave < TOTAL_WAVES:
			_waiting_next_wave = true
			_next_wave_timer = next_wave_delay
		else:
			all_completed = true
			all_waves_completed.emit()
	_update_hud_text()


func _cleanup_invalid_mobs() -> void:
	for i in range(active_mobs.size() - 1, -1, -1):
		var m := active_mobs[i]
		if m == null or not is_instance_valid(m) or m.is_dead():
			active_mobs.remove_at(i)


func get_Wave_config_total(wave_number: int) -> int:
	var idx := clampi(wave_number, 1, TOTAL_WAVES) - 1
	var cfg: Array = WAVE_CONFIGS[idx]
	return int(cfg[0]) + int(cfg[1]) + int(cfg[2])


func _update_hud_text() -> void:
	if _status_label == null:
		return
	if all_completed:
		_status_label.text = "ĐỢT QUÁI: 10 / 10 (HOÀN THÀNH!)   |   Bấm R: Chơi lại từ Đợt 1   |   Bấm N: Chọn đợt"
		return
	if _waiting_next_wave:
		_status_label.text = "ĐỢT %d / %d ĐÃ DIỆT XONG!   |   Đợt %d (%d quái) sau %.1fs...   (N: Qua đợt · R: Reset)" % [
			current_wave,
			TOTAL_WAVES,
			current_wave + 1,
			get_Wave_config_total(current_wave + 1),
			maxf(_next_wave_timer, 0.0),
		]
		return
	var cfg: Array = WAVE_CONFIGS[clampi(current_wave, 1, TOTAL_WAVES) - 1] if current_wave > 0 else [0, 0, 0]
	_status_label.text = "ĐỢT QUÁI: %d / %d   |   Còn sống: %d / %d (Bọ Nhầy: %d · Thỏ Điên: %d · Golem Gai: %d)   |   N: Đợt kế · R: Reset" % [
		current_wave,
		TOTAL_WAVES,
		active_mobs.size(),
		wave_total_count,
		int(cfg[0]),
		int(cfg[1]),
		int(cfg[2]),
	]
