class_name SwampWaterLevel
extends Node3D

## Mực nước chung của map Đầm lầy: 3 mức `levels` (y mặt nước), đang ở `index`. `set_level(i)` dâng / rút cả mặt nước
## (`water` – node FlowWater) lẫn vùng chết (`kill` – KillZone cao, mặt trên luôn thấp hơn mặt nước `KILL_BELOW` m)
## trong `move_time` giây; rung nhẹ + HUD báo. Vật nổi (FloatingProp), lá súng trang trí (group `water_follow`) đọc
## `water_y()` mỗi khung. Trước khi đổi: điểm hồi sinh đang nằm dưới mực nước mới → chuyển sang checkpoint khô gần
## Foxy nhất (không bao giờ hồi sinh xuống nước). Mức nước giữ nguyên khi Foxy chết.
## NƯỚC DÂNG không giết ngay: trong lúc dâng, vùng chết đứng yên ở mực cũ; Foxy đứng chỗ đang ngập thì lội chậm
## (`wade_slow`) + vòng đỏ dưới chân + HUD nhắc chạy lên cao. Dâng xong mà Foxy vẫn ở dưới mặt nước → được kéo lên
## chỗ đất khô gần nhất trong `rescue_radius` m (mất `rescue_damage` máu); không có thì về checkpoint như rơi nước.
## Nước RÚT: vùng chết đi theo mặt nước.
## `surge(amount, hold)`: nước dâng TẠM thêm `amount` m trong `hold` giây rồi rút về (mắt van dâng tạm – trận Cá sấu
## chúa); vùng chết không đổi theo phần dâng tạm. `set_level(i, time)`: đổi mực với thời gian riêng (lũ dâng màn kết).
## Lưới an toàn: Foxy đang hiện mà ở dưới vùng chết (ví dụ vừa hồi sinh vào chỗ ngập – KillZone không báo lại vì thân đã
## ở sẵn trong vùng) → sửa điểm hồi sinh về chỗ khô rồi đưa về checkpoint như rơi nước. Điểm hồi sinh "khô" = dò tia
## thẳng xuống từ điểm đó gặp mặt đứng (đất, sàn nhà, cầu) cao hơn mặt nước.
## Bản dựng debug: F2 / F3 / F4 = Thấp / Vừa / Cao (thử nhanh).

signal level_changing(from_index: int, to_index: int)
signal level_changed(index: int)

const KILL_BELOW := 0.42
const KILL_HEIGHT := 30.0
const NAMES := ["Thấp", "Vừa", "Cao"]

@export var levels: Array = [0.0, 3.5, 7.0]
@export var index := 1
@export var water: NodePath
@export var kill: NodePath
## Địa hình (ForestTerrain – `height_at`) để tìm chỗ khô khi cứu Foxy khỏi nước dâng
@export var terrain: NodePath
@export var wade_slow := 0.55
@export var rescue_radius := 30.0
@export var rescue_damage := 10
@export var move_time := 4.0
@export var debug_keys := true
## Số hồ trong `SwampLakeMap` (−1 = cả map một mực nước): lưới an toàn / cứu / sửa điểm hồi sinh / vật theo nước chỉ
## xét chỗ thuộc hồ này
@export var lake_id := -1

var moving := false
var surging := false
## LŨ (`flood`): nước dâng liên tục `_flood_speed` m/s tới `_flood_to`; vùng chết dâng theo, ở dưới mặt nước
## `flood_kill_depth` m (ngập quá đầu mới chết) – chạy thoát lũ ở lòng hồ cạn (đảo ③)
var flooding := false
var flood_paused := false
var _flood_to := 0.0
var _flood_speed := 0.0
@export var flood_kill_depth := 1.2
var _y := 0.0
var _surge := 0.0
var _kill_y := 0.0
var _rising := false
var _warned := false
var _ring: MeshInstance3D


## Điểm `p` thuộc hồ của bộ điều khiển này
func owns(p: Vector3) -> bool:
	if lake_id < 0 or not is_inside_tree():
		return true
	var lm := SwampLakeMap.find(get_tree())
	return lm == null or lm.lake_at(p.x, p.z) == lake_id


## Mực nước (y) ở điểm `p` theo hồ chứa nó (bản đồ hồ) – không có hồ thì mực của mình
func water_at(p: Vector3) -> float:
	var lm := SwampLakeMap.find(get_tree()) if is_inside_tree() else null
	if lm:
		var c := lm.ctrl_at(p)
		if c:
			return float(c.get("_y"))
	return _y


func _ready() -> void:
	add_to_group("swamp_water")
	_y = float(levels[index])
	_kill_y = _y
	_apply()


func water_y() -> float:
	return _y + _surge


## Nước dâng tạm `amount` m trong `hold` giây (không đổi mực nước, không đổi vùng chết)
func surge(amount := 0.7, hold := 8.0) -> bool:
	if surging or moving:
		return false
	surging = true
	get_tree().call_group("hud", "flash_message", "Nước tràn vào…", 1.5)
	var tw := create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(_set_surge, 0.0, amount, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(hold)
	tw.tween_method(_set_surge, amount, 0.0, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: surging = false)
	return true


## Bắt đầu lũ: dâng liên tục tới `to_y` với tốc độ `speed` m/s
func flood(to_y: float, speed: float) -> void:
	flooding = true
	flood_paused = false
	_flood_to = to_y
	_flood_speed = speed


## Đặt ngay mặt nước lũ ở `y` (hồi sinh giữa lúc chạy lũ – lùi nước về dưới đá thờ)
func flood_set(y: float) -> void:
	_y = y
	_apply()


func _set_surge(v: float) -> void:
	_surge = v
	_apply()


func level_y(i: int) -> float:
	return float(levels[clampi(i, 0, levels.size() - 1)])


## Đổi mực nước (đang đổi thì bỏ qua). Trả về true nếu bắt đầu đổi.
func set_level(i: int, time := -1.0) -> bool:
	i = clampi(i, 0, levels.size() - 1)
	if moving or surging or i == index:
		return false
	var mt := move_time if time <= 0.0 else time
	var from := index
	var to_y := level_y(i)
	_fix_respawn(to_y)
	moving = true
	level_changing.emit(from, i)
	var up := to_y > _y
	_rising = up
	_warned = false
	get_tree().call_group("hud", "flash_message", "Nước %s… (mực %s)" % ["dâng lên" if up else "rút xuống", NAMES[i] if i < NAMES.size() else str(i)], 2.2)
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("trigger_screen_shake"):
		p.call("trigger_screen_shake", 0.12, mt * 0.6)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_y = v
		_apply(), _y, to_y, mt).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_callback(_finish_move.bind(i))
	return true


func _finish_move(i: int) -> void:
	index = i
	_show_ring(false)
	if _rescue_if_drowned():
		# chờ vật lý cập nhật chỗ Foxy mới dạt lên rồi mới kéo vùng chết lên (tránh bắt nhầm vị trí cũ)
		for k in 3:
			await get_tree().physics_frame
	_rising = false
	_kill_y = _y
	_apply()
	moving = false
	level_changed.emit(i)


## Đặt ngay (không hiệu ứng) – dùng cho test / nạp màn
func set_level_now(i: int) -> void:
	index = clampi(i, 0, levels.size() - 1)
	_y = level_y(index)
	_kill_y = _y
	_fix_respawn(_y)
	_apply()
	level_changed.emit(index)


func _apply() -> void:
	var w := get_node_or_null(water) as Node3D
	if w:
		w.position.y = _y + _surge
	if flooding:
		_kill_y = _y - (flood_kill_depth - KILL_BELOW)
	elif not _rising:
		_kill_y = _y   # nước rút: vùng chết theo mặt nước; nước dâng: đứng ở mực cũ tới khi dâng xong
	var k := get_node_or_null(kill) as Node3D
	if k:
		k.position.y = _kill_y - KILL_BELOW - KILL_HEIGHT * 0.5
	for n in get_tree().get_nodes_in_group("water_follow") if is_inside_tree() else []:
		if owns((n as Node3D).global_position):
			(n as Node3D).position.y = _y + _surge


func _physics_process(_delta: float) -> void:
	if flooding:
		if not flood_paused:
			_y = move_toward(_y, _flood_to, _flood_speed * _delta)
			_apply()
			if is_equal_approx(_y, _flood_to):
				flooding = false
				var best := 0
				for i in levels.size():
					if absf(float(levels[i]) - _y) < absf(float(levels[best]) - _y):
						best = i
				index = best
				_kill_y = _y
				_apply()
		_check_submerged()
		return
	if not _rising:
		_check_submerged()
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.visible or not owns(p.global_position):
		_show_ring(false)
		return
	var under := p.global_position.y < _y - 0.15 and not _on_float(p)
	_show_ring(under, p)
	if under:
		if p.has_method("apply_player_slow"):
			p.call("apply_player_slow", wade_slow, 0.2)
		if not _warned:
			_warned = true
			get_tree().call_group("hud", "flash_message", "Nước đang dâng – chạy lên chỗ cao!", 2.0)


var _sub_t := 0.0


## Foxy ở dưới vùng chết mà không bị bắt (KillZone không báo lại khi thân đã ở sẵn trong vùng) → đưa về checkpoint khô
func _check_submerged() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var lv := _level()
	if p == null or lv == null or not p.visible or moving or bool(lv.get("is_respawning")) or not owns(p.global_position):
		_sub_t = 0.0
		return
	if p.global_position.y >= _kill_y - KILL_BELOW - 0.05 or _on_float(p):
		_sub_t = 0.0
		return
	_sub_t += get_physics_process_delta_time()
	if _sub_t < 0.1:
		return
	_sub_t = 0.0
	if not flooding:
		_fix_respawn(_y)
	var k := get_node_or_null(kill)
	if k and k.has_signal("player_fell"):
		Sfx.play_3d(&"water_splash", p.global_position, 0.0, 0.06)
		# hiệu ứng rơi xuống NƯỚC (nước bắn tung + Foxy chìm – FallDeathFx), không phải rơi vực
		p.set_meta(&"fall_kind", "water")
		k.emit_signal("player_fell", p)


## Điểm `rp` đứng được và khô ở mực nước `y`: tia dò xuống gặp mặt đứng cao hơn mặt nước
func respawn_ok(rp: Vector3, y: float) -> bool:
	if not is_inside_tree():
		return rp.y > y + 0.3
	var q := PhysicsRayQueryParameters3D.create(rp + Vector3.UP * 1.0, rp + Vector3.DOWN * 4.0, 1)
	var p := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if p:
		q.exclude = [p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var hy: float = (hit["position"] as Vector3).y
	return hy > y + 0.1 and not (hit.get("collider") is FloatingProp)


## Foxy đang đứng trên vật nổi (bè, lá sen, khúc gỗ…) – nổi theo nước, không bị ngập
func _on_float(p: Node3D) -> bool:
	if p is CharacterBody3D and (p as CharacterBody3D).is_on_floor():
		for i in (p as CharacterBody3D).get_slide_collision_count():
			var c := (p as CharacterBody3D).get_slide_collision(i).get_collider()
			if c is FloatingProp:
				return true
	return false


## Dâng xong mà Foxy còn dưới mặt nước → kéo lên chỗ khô gần nhất (hoặc để vùng chết đưa về checkpoint)
func _rescue_if_drowned() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.visible or p.global_position.y > _y - KILL_BELOW or _on_float(p) or not owns(p.global_position):
		return false
	var spot := find_dry_spot(p.global_position, _y)
	if spot == Vector3.INF:
		return false
	p.global_position = spot
	if p is CharacterBody3D:
		(p as CharacterBody3D).velocity = Vector3.ZERO
	var h := p.get_node_or_null("Health")
	if h and "hp" in h and rescue_damage > 0:
		# trừ máu trực tiếp (không bật lùi – tránh hất Foxy khỏi chỗ vừa dạt lên); không bao giờ chết vì bị cuốn
		h.set("hp", maxi(int(h.get("hp")) - rescue_damage, 1))
		if h.has_signal("changed"):
			h.emit_signal("changed", h.get("hp"), h.get("max_hp"))
	get_tree().call_group("hud", "flash_message", "Bị nước cuốn – dạt lên bờ gần nhất.", 2.0)
	return true


## Chỗ đất phẳng khô (cao hơn mặt nước `y` ≥ 0,35 m) gần `from` nhất trong `rescue_radius`; INF nếu không có
func find_dry_spot(from: Vector3, y: float) -> Vector3:
	var t := get_node_or_null(terrain)
	if t == null or not t.has_method("height_at"):
		return Vector3.INF
	var r := 1.0
	while r <= rescue_radius:
		var best := Vector3.INF
		var best_d := INF
		var n := maxi(8, int(TAU * r / 1.0))
		for k in n:
			var a := k * TAU / n
			var x := from.x + cos(a) * r
			var z := from.z + sin(a) * r
			var h := float(t.call("height_at", x, z))
			if h < y + 0.35:
				continue
			# đủ phẳng, có chỗ đứng quanh (không phải mép vách)
			var ok := true
			for o in [Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
				if absf(float(t.call("height_at", x + o.x, z + o.y)) - h) > 0.4:
					ok = false
					break
			if ok:
				var d := Vector2(x - from.x, z - from.z).length()
				if d < best_d:
					best_d = d
					best = Vector3(x, h + 0.4, z)
		if best != Vector3.INF:
			# đẩy vào trong 1 m thêm cho chắc chân
			var dir := Vector3(best.x - from.x, 0, best.z - from.z).normalized()
			var h2 := float(t.call("height_at", best.x + dir.x, best.z + dir.z))
			if absf(h2 - (best.y - 0.4)) < 0.3:
				best = Vector3(best.x + dir.x, h2 + 0.4, best.z + dir.z)
			return best
		r += 1.0
	return Vector3.INF


func _show_ring(on: bool, p: Node3D = null) -> void:
	if not on:
		if _ring:
			_ring.visible = false
		return
	if _ring == null:
		_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.75
		tm.outer_radius = 0.95
		tm.rings = 24
		_ring.mesh = tm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.25, 0.2, 0.75)
		m.no_depth_test = true
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.top_level = true
		add_child(_ring)
	_ring.visible = true
	_ring.global_position = Vector3(p.global_position.x, _y + 0.05, p.global_position.z)
	var s := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.012)
	_ring.scale = Vector3(s, 1, s)


func _unhandled_input(e: InputEvent) -> void:
	if not debug_keys or not OS.is_debug_build():
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and not owns(pl.global_position):
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).keycode:
			KEY_F2:
				set_level(0)
			KEY_F3:
				set_level(1)
			KEY_F4:
				set_level(2)


## Điểm hồi sinh của Level đang ở dưới mực nước `y` → chuyển sang checkpoint khô gần Foxy nhất
func _fix_respawn(y: float) -> void:
	var lv := _level()
	if lv == null:
		return
	var rp: Vector3 = lv.get("respawn_position")
	if not owns(rp) or respawn_ok(rp, y):
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var from := p.global_position if p else rp
	var best := Vector3.ZERO
	var best_d := INF
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		var c := cp as Node3D
		var r: Vector3 = c.call("get_respawn_position") if c.has_method("get_respawn_position") else c.global_position + Vector3.UP * 0.5
		if not respawn_ok(r, y if owns(r) else water_at(r)):
			continue
		var d := r.distance_to(from)
		if d < best_d:
			best_d = d
			best = r
	if best_d < INF:
		lv.set("respawn_position", best)


func _level() -> Node:
	var n: Node = self
	while n:
		if "respawn_position" in n:
			return n
		n = n.get_parent()
	return null
