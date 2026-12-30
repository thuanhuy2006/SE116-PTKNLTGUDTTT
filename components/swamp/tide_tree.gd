class_name TideTree
extends Node3D

## ④ Đảo Tổ – BÃI ĐẤU NHỊP TRIỀU. Cây Tổ thở theo nhịp triều; Foxy bước vào giữa lòng chảo lần đầu → điểm hồi
## sinh chuyển về `arena_checkpoint` và chạy chu kỳ (không khóa lối bến):
##   triều rút (`low_y` – nước luôn ngập mắt cá, giữ `low_hold` s) → BÁO TRƯỚC `warn_time` s (nước hút ra thêm `warn_dip` m,
##   lõi cây chớp sáng, rung nhẹ, HUD vài lần đầu) → DÂNG chậm `rise_speed` m/s tới `high_y` (giữ `high_hold` s)
##   → RÚT `fall_speed` m/s → lặp lại.
## Hồ chạy ở chế độ lũ của `SwampWaterLevel` (`flood_set` mỗi khung): chỉ CHẾT khi ngập quá đầu (chân sâu hơn
## `kill_depth` m dưới mặt nước); lội thì chậm theo độ sâu.
## ĐỢT QUÁI THEO NHỊP TRIỀU: `waves[k]` ra ở đầu pha `wave_phases[k]` ("low" = triều vừa rút / trận bắt đầu, "rise" = lúc
## báo triều dâng) khi đợt trước đã hạ hết (EnemyWave nguồn = node này, `source_prop` "w1".."wN"). Hạ đợt cuối (tinh anh)
## → `arena_done`. Ấn 3 rơi giữa nước sâu → nổi, dạt dần vào bờ cao gần nhất (`dry_spots`).
## Quái trong hồ: BƠI (`SWIMMERS`) nổi trên mặt nước, vẫn đánh lên gờ / ván; BAY không ảnh hưởng; ĐẤT ngập sâu hơn
## `freeze_depth` m → ĐỨNG IM + MIỄN SÁT THƯƠNG (tắt xử lý, rời group `enemy`, tắt vùng nhận đòn) tới khi nước rút còn
## dưới `thaw_depth` m. Cá sấu bơi sát ván neo → ván chao (`FloatingProp.jolt`).
## Mặt tượng 3 Ấn `seal_gate` mở (đủ 3 Ấn) → Cây Tổ rút nước khỏi bãi đấu (`drain_y` – thấp hơn mặt bãi, ngoài bãi vẫn là nước), dừng nhịp triều, `is_on` = true (nguồn rễ bịt hầm boss).

const SWIMMERS := ["swamp_leech", "swamp_poison_frog", "swamp_mud_croc"]
const FLYERS := ["bee", "desert_vulture", "desert_sandstorm_wraith", "desert_storm_spirit", "echo_bat"]

@export var ctrl: NodePath
@export var terrain: NodePath
@export var seal_gate: NodePath
@export var seal: NodePath
@export var arena_checkpoint: NodePath
@export var waves: Array[NodePath] = []
@export var wave_phases := PackedStringArray()
@export var dry_spots: Array[Vector3] = []
@export var low_y := 0.7
@export var high_y := 2.5
@export var drain_y := 0.15
@export var low_hold := 14.0
@export var warn_time := 3.0
@export var warn_dip := 0.2
@export var rise_speed := 0.35
@export var high_hold := 8.0
@export var fall_speed := 0.45
@export var kill_depth := 1.6
@export var freeze_depth := 0.6
@export var thaw_depth := 0.35
## Vùng kích hoạt: Foxy vào trong bán kính này quanh `start_center` (x, z), đứng thấp (trong lòng chảo) và thuộc hồ `ctrl`
@export var start_center := Vector2.ZERO
@export var start_radius := 13.0
## Số lần đầu báo bằng HUD
@export var hud_warns := 2

var phase := "idle"   # idle · low · warn · rise · high · fall · drain · done
var tide_y := 0.0
var cycles := 0
var released := 0
var drained := false
var arena_done := false
var is_on: bool:
	get:
		return drained
var _pt := 0.0
var _t := 0.0
var _frozen := {}
var _core_mat: StandardMaterial3D
var _light: OmniLight3D
var _scan_t := 0.0
var _seal_drift := false


func _ready() -> void:
	process_physics_priority = 20   # sau quái: đặt lại độ cao quái bơi sau khi chúng tự di chuyển
	tide_y = low_y
	add_to_group("arena")
	var core := get_node_or_null("Core") as MeshInstance3D
	if core:
		_core_mat = core.material_override as StandardMaterial3D
	_light = get_node_or_null("CoreLight") as OmniLight3D


## Đợt `wN` được phép ra (EnemyWave đọc qua `source_prop`)
func _get(property: StringName) -> Variant:
	var s := str(property)
	if s.length() >= 2 and s.begins_with("w") and s.substr(1).is_valid_int():
		return released >= int(s.substr(1))
	return null


func _c() -> Node:
	return get_node_or_null(ctrl)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _ground(x: float, z: float) -> float:
	var t := get_node_or_null(terrain)
	return float(t.call("height_at", x, z)) if t and t.has_method("height_at") else 0.0


## Vào lại map khi miệng tượng đã mở (SealFace._restore): bãi đấu đã xong, nước đã rút, không ra quái
func restore_done() -> void:
	phase = "done"
	drained = true
	arena_done = true
	tide_y = drain_y
	var c := _c()
	if c:
		c.set("flooding", false)
		c.set("flood_paused", false)
		c.call("set_level_now", 0)


## Nhảy thẳng tới pha (test / debug)
func force_phase(p: String) -> void:
	phase = p
	_pt = 0.0
	match p:
		"low", "warn":
			tide_y = low_y
		"high":
			tide_y = high_y
	_on_phase(p)
	_drive()


var _roaring := false


## Tiếng nước dâng ở bãi đấu nhịp triều
func _tide_sfx(on: bool) -> void:
	if on == _roaring:
		return
	_roaring = on
	if on:
		Sfx.start_loop(&"flood_rush", -5.0, 0.85)
	else:
		Sfx.stop_loop(&"flood_rush", 1.5)


func _exit_tree() -> void:
	_tide_sfx(false)


func _physics_process(delta: float) -> void:
	_t += delta
	_tide_sfx(phase == "rise")
	var c := _c()
	if c == null:
		return
	var p := _player()
	match phase:
		"idle":
			if p and p.visible and p.global_position.y < low_y + 1.2 and bool(c.call("owns", p.global_position)) \
					and Vector2(p.global_position.x, p.global_position.z).distance_to(start_center) < start_radius:
				_start()
		"done":
			pass
		"drain":
			tide_y = move_toward(tide_y, drain_y, 1.4 * delta)
			_drive()
			if is_equal_approx(tide_y, drain_y):
				phase = "done"
				c.set("flooding", false)
				c.set("flood_paused", false)
				c.call("set_level_now", 0)
				_thaw_all()
		_:
			_step_cycle(delta)
			_drive()
			_wade(p)
			_check_arena()
			_check_seal()
	_update_core()
	_drift_seal(delta)
	if phase != "idle" and phase != "done":
		_scan_t -= delta
		_enemies(_scan_t <= 0.0)
		if _scan_t <= 0.0:
			_scan_t = 0.2


func _start() -> void:
	var c := _c()
	c.set("flood_kill_depth", kill_depth)
	c.set("flooding", true)
	c.set("flood_paused", true)
	tide_y = float(c.call("water_y"))
	phase = "low"
	_pt = 0.0
	# chơi tiếp từ checkpoint: các đợt đã hạ từ lượt trước coi như đã ra, vào thẳng đợt kế
	while released < waves.size():
		var w := get_node_or_null(waves[released])
		if w == null or not bool(w.get("is_on")):
			break
		released += 1
	var cp := get_node_or_null(arena_checkpoint) as Node3D
	var lv := _level()
	if cp and lv:
		var r: Vector3 = cp.call("get_respawn_position") if cp.has_method("get_respawn_position") else cp.global_position + Vector3.UP * 0.5
		lv.set("respawn_position", r)
	get_tree().call_group("hud", "flash_message", "Cây Tổ đang thở – nước sẽ dâng theo nhịp. Nghe báo thì chạy lên chỗ cao!", 3.0)
	_on_phase("low")


func _level() -> Node:
	var n: Node = self
	while n:
		if "respawn_position" in n:
			return n
		n = n.get_parent()
	return null


## Đầu mỗi pha: mở đợt quái kế tiếp nếu đúng pha và đợt trước đã hạ hết
func _on_phase(p: String) -> void:
	var key := "rise" if p == "warn" else p
	if released >= waves.size() or released >= wave_phases.size():
		return
	if wave_phases[released] != key:
		return
	if released > 0:
		var prev := get_node_or_null(waves[released - 1])
		if prev and not bool(prev.get("is_on")):
			return
	released += 1


func _step_cycle(delta: float) -> void:
	_pt += delta
	match phase:
		"low":
			tide_y = move_toward(tide_y, low_y, fall_speed * delta)
			if _pt >= low_hold:
				phase = "warn"
				_pt = 0.0
				if cycles < hud_warns:
					get_tree().call_group("hud", "flash_message", "Cây Tổ rung lên – TRIỀU SẮP DÂNG! Chạy lên chỗ cao!", 2.6)
				var p := _player()
				if p and p.has_method("trigger_screen_shake"):
					p.call("trigger_screen_shake", 0.08, warn_time * 0.8, 18.0)
				_on_phase("warn")
			elif released > 0 and released < waves.size():
				# đợt trước vừa hạ hết giữa lúc triều rút → đợt "low" kế tiếp ra luôn
				_on_phase("low")
		"warn":
			# nước hút ra trước khi dâng
			tide_y = move_toward(tide_y, low_y - warn_dip, warn_dip / maxf(warn_time * 0.5, 0.1) * delta)
			if _pt >= warn_time:
				phase = "rise"
				_pt = 0.0
		"rise":
			tide_y = move_toward(tide_y, high_y, rise_speed * delta)
			if is_equal_approx(tide_y, high_y):
				phase = "high"
				_pt = 0.0
		"high":
			if _pt >= high_hold:
				phase = "fall"
				_pt = 0.0
		"fall":
			tide_y = move_toward(tide_y, low_y, fall_speed * delta)
			if is_equal_approx(tide_y, low_y):
				phase = "low"
				_pt = 0.0
				cycles += 1
				_on_phase("low")


func _drive() -> void:
	var c := _c()
	if c == null:
		return
	c.set("flooding", true)
	c.set("flood_paused", true)
	c.call("flood_set", tide_y)


func _check_arena() -> void:
	if arena_done or waves.is_empty() or released < waves.size():
		return
	var last := get_node_or_null(waves[waves.size() - 1])
	if last and bool(last.get("is_on")):
		arena_done = true
		_seal_drift = true
		get_tree().call_group("hud", "flash_message", "Kẻ canh Cây Tổ đã gục – nhặt Ấn 3!", 3.2)


func _check_seal() -> void:
	var g := get_node_or_null(seal_gate)
	if g and bool(g.get("is_open")) and not drained:
		drained = true
		phase = "drain"
		get_tree().call_group("hud", "flash_message", "Đủ 3 Ấn – Cây Tổ hút nước khỏi bãi, rễ dưới gốc cây cuộn mở lối xuống hầm!", 3.0)


## Ấn 3 rơi giữa chỗ nước sâu → nổi trên mặt nước, dạt dần vào bờ cao gần nhất
func _drift_seal(delta: float) -> void:
	if not _seal_drift:
		return
	var s := get_node_or_null(seal) as Node3D
	if s == null or not s.visible or bool(s.get("_done")):
		if s == null or bool(s.get("_done")):
			_seal_drift = false
		return
	var gp := s.global_position
	var gy := _ground(gp.x, gp.z)
	if tide_y < gy + 0.3 or dry_spots.is_empty():
		gp.y = maxf(gy, gp.y - 2.0 * delta) if gp.y > gy else gy
		s.global_position = gp
		return
	var best := dry_spots[0]
	for d in dry_spots:
		if Vector2(d.x - gp.x, d.z - gp.z).length() < Vector2(best.x - gp.x, best.z - gp.z).length():
			best = d
	var to := Vector2(best.x - gp.x, best.z - gp.z)
	if to.length() > 0.2:
		var st := to.normalized() * minf(1.4 * delta, to.length())
		gp.x += st.x
		gp.z += st.y
	gp.y = tide_y - 0.9   # hình Ấn lơ lửng 1,5 m trên gốc → nổi ngay mặt nước
	s.global_position = gp


## Lội nước: chậm dần theo độ sâu (mắt cá ~0,92, tới gối ~0,85, tới ngực ~0,6)
func _wade(p: Node3D) -> void:
	if p == null or not p.visible or not p.has_method("apply_player_slow"):
		return
	if not bool(_c().call("owns", p.global_position)):
		return
	var depth := tide_y - p.global_position.y
	if depth > 0.1:
		p.call("apply_player_slow", clampf(1.0 - depth * 0.3, 0.55, 0.92), 0.2)


func _kind(e: Node) -> String:
	var s := e.get_script() as Script
	return s.resource_path.get_file().get_basename() if s else ""


func _enemies(rescan: bool) -> void:
	var c := _c()
	# quái bơi: nổi trên mặt nước (mỗi khung); cá sấu sát ván neo → ván chao
	for e in get_tree().get_nodes_in_group("enemy"):
		var b := e as CharacterBody3D
		if b == null:
			continue
		var k := _kind(b)
		if not (k in SWIMMERS):
			continue
		if b.has_method("is_dead") and bool(b.call("is_dead")):
			continue
		if not bool(c.call("owns", b.global_position)):
			continue
		var top := tide_y - 0.3
		if b.global_position.y < top:
			b.global_position.y = top
			b.velocity.y = maxf(b.velocity.y, 0.0)
			if k == "swamp_mud_croc" and rescan:
				for f in get_tree().get_nodes_in_group("tide_plank"):
					if (f as Node3D).global_position.distance_to(b.global_position) < 3.0 and f.has_method("jolt"):
						f.call("jolt", 1.0)
	if not rescan:
		return
	# quái đất: ngập → đứng im, miễn sát thương; nước rút → tiếp tục
	for e in get_tree().get_nodes_in_group("enemy"):
		var b := e as Node3D
		if b == null or _frozen.has(b) or not (b is CharacterBody3D):
			continue
		var k := _kind(b)
		if k in SWIMMERS or k in FLYERS:
			continue
		if b.has_method("is_dead") and bool(b.call("is_dead")):
			continue
		if not bool(c.call("owns", b.global_position)):
			continue
		if tide_y - b.global_position.y > freeze_depth:
			_freeze(b)
	for b in _frozen.keys():
		if not is_instance_valid(b):
			_frozen.erase(b)
			continue
		if tide_y - (b as Node3D).global_position.y < thaw_depth:
			_thaw(b)


func _freeze(b: Node3D) -> void:
	_frozen[b] = b.process_mode
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.remove_from_group("enemy")
	var ha := b.get_node_or_null("HurtArea3D") as Area3D
	if ha:
		ha.set_deferred("monitorable", false)
	if b is CharacterBody3D:
		(b as CharacterBody3D).velocity = Vector3.ZERO


func _thaw(b: Node3D) -> void:
	b.process_mode = _frozen[b]
	_frozen.erase(b)
	b.add_to_group("enemy")
	var ha := b.get_node_or_null("HurtArea3D") as Area3D
	if ha:
		ha.set_deferred("monitorable", true)


func _thaw_all() -> void:
	for b in _frozen.keys():
		if is_instance_valid(b):
			_thaw(b)
	_frozen.clear()


## Quái đất đang bị nước giữ (test)
func is_frozen(b: Node) -> bool:
	return _frozen.has(b)


## Foxy hồi sinh (Level gọi qua group "arena"): quái đang bị nước giữ được thả để đợt quái đưa về chỗ cũ
func on_player_respawned() -> void:
	_thaw_all()


func _update_core() -> void:
	if _core_mat == null:
		return
	var e := 0.9 + 0.3 * sin(_t * 1.2)
	var col := Color(0.45, 1.0, 0.55)
	match phase:
		"warn":
			e = 2.2 + 1.6 * (0.5 + 0.5 * sin(_t * 14.0))
			col = Color(0.6, 1.0, 0.8)
		"rise", "high":
			e = 1.8 + 0.4 * sin(_t * 3.0)
			col = Color(0.4, 0.85, 1.0)
		"drain":
			e = 3.0
			col = Color(1.0, 0.9, 0.5)
		"done":
			e = 0.35
	_core_mat.emission = col
	_core_mat.emission_energy_multiplier = e
	if _light:
		_light.light_color = col
		_light.light_energy = e * 0.9
