class_name WindFlameBrazier
extends StaticBody3D

## Đài Lửa Dẫn Gió (`WindFlameBrazier`):
## - Thuộc nhóm `tail_hittable`, `wind_pushable`, `no_gun_auto_aim`.
## - Chỉ kích hoạt / truyền lửa khi bị đánh bằng Quạt (`Fan`, `fan_wind_wave`, `fan_tornado`).
## - Khi chưa cháy (`is_on == false`): kiểm tra `prerequisite_brazier` (nếu có) đã cháy thì thắp sáng (`ignite()`).
## - Khi đã cháy (`is_on == true`): thổi Quạt vào sẽ truyền lửa sang `linked_target`.

signal lit(brazier: WindFlameBrazier)

@export var start_lit: bool = false
@export var prerequisite_brazier: NodePath
@export var linked_target: NodePath
## false: không lưu trạng thái cháy (đài thuộc thử thách có nhiều bước – controller tự khôi phục khi đã thắng)
@export var persist: bool = true
## true: lò đang cháy bị Quạt thổi sẽ phụt lửa hình quạt theo hướng nhìn của Foxy / hướng gió,
## bén vào mọi lò chưa cháy trong nón (không cần `linked_target`). false: cách cũ (`linked_target`).
@export var jet_mode: bool = false
@export var jet_length: float = 6.0
@export var jet_half_angle_deg: float = 25.0
@export var jet_damage: int = 5
## true: trụ bắn cầu lửa đường thẳng (tầm = `fireball_length` hoặc `2 * jet_length` nếu <= 0).
@export var fireball_mode: bool = false
@export var fireball_length: float = 0.0
@export var fireball_half_width: float = 0.52
@export var fireball_hit_radius: float = 0.85
@export var fireball_speed: float = 20.0
## Vùng ngắm vàng/cam hiện khi Foxy đứng gần lò đang cháy trong bán kính `aim_preview_radius`.
@export var aim_preview_radius: float = 3.5
@export var aim_preview_enabled: bool = true
## Khác rỗng: đang cháy nhưng tạm KHÔNG truyền lửa được (vd còn quái của đợt hiện tại) – thổi vào chỉ hiện dòng này
var relay_lock_message := ""

const AIM_PREVIEW_SCRIPT := preload("res://components/fx/flame_aim_preview.gd")
const FIREBALL_SCRIPT := preload("res://components/fx/flame_brazier_fireball.gd")

const JET_HEIGHT := 1.2
const JET_RAYS := 13
## Lửa lan hết `jet_length` trong chừng này giây – lò đích bén trễ theo khoảng cách (hình lửa: xem FlameJet)
const JET_GROW := 0.25
## Độ cao mặt than trong lò (m) – gốc ngọn lửa, miệng luồng lửa phụt
const FIRE_HEIGHT := 1.68
## Bán kính (ngang) tìm sóng gió Quạt quanh lò để lấy hướng bay của sóng; lốc dùng max(bán kính này, pull_radius).
const WIND_SOURCE_RADIUS := 3.0

## Hướng và độ dài từng tia của lần phụt gần nhất (để test / hình lửa)
var last_jet_dir := Vector3.ZERO
var last_jet_reach := PackedFloat32Array()
var last_fireball_reach := 0.0

var is_on: bool = false
var _flame: Node3D
var _turret: Node3D
var _aim_preview: Node3D
var _aim_alpha := 0.0
var _hint_cd: float = 0.0
var _wind_cd: float = 0.0
var _relay_lockout: float = 0.0
var _shake_tween: Tween
var _recoil_tween: Tween


func _ready() -> void:
	add_to_group(&"tail_hittable")
	add_to_group(&"wind_pushable")
	add_to_group(&"no_gun_auto_aim")
	add_to_group(&"wind_flame_brazier")
	_flame = get_node_or_null("Visual/FlameCore") as Node3D
	if _flame == null:
		_flame = get_node_or_null("Visual/TurretHead/FlameCore") as Node3D
	_turret = get_node_or_null("Visual/TurretHead") as Node3D
	_aim_preview = AIM_PREVIEW_SCRIPT.new() as Node3D
	add_child(_aim_preview)
	is_on = start_lit or (persist and SaveManager.is_cleared(self))
	_update_visual(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd = maxf(_hint_cd - delta, 0.0)
	if _wind_cd > 0.0:
		_wind_cd = maxf(_wind_cd - delta, 0.0)
	if _relay_lockout > 0.0:
		_relay_lockout = maxf(_relay_lockout - delta, 0.0)
	_update_aim_preview(delta)


func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	_handle_fan_hit(null)


func on_tail_hit(source: Variant = null, _from_echo: bool = false) -> void:
	if _is_fan_attack(source):
		_handle_fan_hit(source)
	else:
		_wrong_weapon()


func _handle_fan_hit(source: Variant = null) -> void:
	if _wind_cd > 0.0:
		return
	_wind_cd = 0.12

	if not is_on:
		if jet_mode:
			if _hint_cd <= 0.0 and is_inside_tree():
				_hint_cd = 2.0
				_shake()
				get_tree().call_group("hud", "flash_message", "Lò chưa cháy – thổi lửa từ lò đang cháy sang!", 2.0)
		elif _prerequisite_satisfied():
			ignite()
		elif _hint_cd <= 0.0 and is_inside_tree():
			_hint_cd = 2.0
			_shake()
			get_tree().call_group("hud", "flash_message", "Hãy thổi gió nối từ đài lửa đang cháy trước!", 2.0)
	elif relay_lock_message != "":
		if _hint_cd <= 0.0 and is_inside_tree():
			_hint_cd = 2.0
			_shake()
			get_tree().call_group("hud", "flash_message", relay_lock_message, 2.0)
	elif jet_mode:
		if _relay_lockout <= 0.0:
			_wind_cd = 0.35
			_fire_jet(_jet_direction(source))
	elif _relay_lockout <= 0.0 and not linked_target.is_empty():
		var target := get_node_or_null(linked_target)
		if target != null and target.has_method("ignite") and not bool(target.get("is_on")):
			_spawn_wind_streak(target)
			target.call("ignite")


func ignite() -> void:
	if is_on:
		return
	is_on = true
	if persist:
		SaveManager.mark_cleared(self)
	_relay_lockout = 0.25
	_update_visual(false)
	Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.05, 1.15)
	lit.emit(self)


func _prerequisite_satisfied() -> bool:
	if prerequisite_brazier.is_empty():
		return true
	var prereq := get_node_or_null(prerequisite_brazier)
	return prereq != null and bool(prereq.get("is_on")) == true and str(prereq.get("relay_lock_message")) in ["", "<null>"]


func _is_fan_attack(source: Variant) -> bool:
	if source is Node:
		var src := source as Node
		if src.is_in_group(&"fan_wind_wave") or src.is_in_group(&"fan_tornado"):
			return true
		var cw = src.get("current_weapon")
		if cw != null and String(cw).to_lower() == "fan":
			return true
	var p := _find_player()
	if p != null:
		var pcw = p.get("current_weapon")
		if pcw != null and String(pcw).to_lower() == "fan":
			return true
	return false


func _wrong_weapon() -> void:
	_shake()
	if _hint_cd <= 0.0 and is_inside_tree():
		_hint_cd = 2.0
		get_tree().call_group("hud", "flash_message", "Cần Quạt Gió để thổi truyền ngọn lửa!", 2.0)


func _shake() -> void:
	var vis := get_node_or_null("Visual") as Node3D
	if vis == null:
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_shake_tween.tween_property(vis, "position:x", 0.06, 0.04)
	_shake_tween.tween_property(vis, "position:x", -0.06, 0.04)
	_shake_tween.tween_property(vis, "position:x", 0.0, 0.04)


func _update_visual(instant: bool) -> void:
	if _flame == null:
		_flame = get_node_or_null("Visual/FlameCore") as Node3D
	if _flame == null:
		_flame = get_node_or_null("Visual/TurretHead/FlameCore") as Node3D

	if _flame != null:
		_flame.visible = is_on
		if is_on and not instant:
			_flame.scale = Vector3(0.25, 0.25, 0.25)
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_flame, "scale", Vector3.ONE, 0.28)


## Truyền lửa kiểu cũ (`linked_target`): một luồng lửa hẹp phụt thẳng sang đài đích.
func _spawn_wind_streak(target: Node) -> void:
	if not is_inside_tree() or not (target is Node3D):
		return
	var host := get_parent() if get_parent() != null else self
	var diff := (target as Node3D).global_position - global_position
	var rise := diff.y
	diff.y = 0.0
	if diff.length() < 0.1:
		return
	var dir := diff.normalized()
	var reach := PackedFloat32Array()
	reach.resize(JET_RAYS)
	reach.fill(diff.length())
	var from := global_position + Vector3(0.0, FIRE_HEIGHT, 0.0)
	FlameJet.spawn(host, from + Vector3(0, rise, 0), dir, reach, deg_to_rad(4.0), diff.length(),
		Vector3(0, -rise, 0), 1.1)
	_gust(dir)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group(&"player")
	return ps[0] as Node3D if not ps.is_empty() else null


## Hướng phụt (ngang, chuẩn hóa): hướng gió của nguồn đòn (`source.cast_forward`) > hướng từ tọa độ Foxy qua lò
## khi Foxy đứng trong `aim_preview_radius` (khớp tuyệt đối với vùng ngắm cam) > hướng bay sóng gió / lốc ở gần lò >
## hướng nhìn Foxy > từ Foxy tới lò.
func _jet_direction(source: Variant) -> Vector3:
	var d := Vector3.ZERO
	if source is Node:
		var cf = (source as Node).get("cast_forward")
		if cf is Vector3:
			d = cf
	if d.length_squared() < 0.0001:
		var p := _find_player()
		if aim_preview_enabled and p != null and _xz_dist(global_position, p.global_position) <= aim_preview_radius:
			return _player_aim_dir(p)
		d = _nearby_wind_dir()
		if d.length_squared() < 0.0001 and p != null:
			if p.has_method("forward"):
				d = p.call("forward")
			if d.length_squared() < 0.0001:
				d = global_position - p.global_position
	d.y = 0.0
	if d.length_squared() < 0.0001:
		d = Vector3(0, 0, -1)
	return d.normalized()


## `cast_forward` (ngang) của sóng gió / lốc Quạt gần lò nhất trong bán kính; không có → Vector3.ZERO.
func _nearby_wind_dir() -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var best := Vector3.ZERO
	var best_d := INF
	for grp in [&"fan_wind_wave", &"fan_tornado"]:
		for n in get_tree().get_nodes_in_group(grp):
			var w := n as Node3D
			if w == null or not is_instance_valid(w) or w.is_queued_for_deletion():
				continue
			var cf = w.get("cast_forward")
			if not (cf is Vector3):
				continue
			var flat := Vector3((cf as Vector3).x, 0.0, (cf as Vector3).z)
			if flat.length_squared() < 0.0001:
				continue
			var radius := WIND_SOURCE_RADIUS
			if grp == &"fan_tornado":
				var pr = w.get("pull_radius")
				if pr is float or pr is int:
					radius = maxf(radius, float(pr))
			var diff := w.global_position - global_position
			diff.y = 0.0
			var dist := diff.length()
			if dist <= radius and dist < best_d:
				best_d = dist
				best = flat.normalized()
	return best


func effective_fireball_length() -> float:
	return fireball_length if fireball_length > 0.0 else jet_length * 2.0


func is_aim_preview_visible() -> bool:
	return _aim_preview != null and bool(_aim_preview.call("is_preview_visible"))


func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _player_aim_dir(p: Node3D) -> Vector3:
	var d := global_position - p.global_position
	d.y = 0.0
	if d.length_squared() < 0.0001 and p.has_method("forward"):
		var f = p.call("forward")
		if f is Vector3:
			d = f
			d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)


func _is_closest_aim_brazier(p: Node3D) -> bool:
	var my_d := _xz_dist(global_position, p.global_position)
	for n in get_tree().get_nodes_in_group(&"wind_flame_brazier"):
		var b := n as WindFlameBrazier
		if b == null or b == self or not b.aim_preview_enabled or not b.is_on or not b.jet_mode or b.relay_lock_message != "":
			continue
		var d := _xz_dist(b.global_position, p.global_position)
		if d <= b.aim_preview_radius and (d < my_d - 0.01 or (absf(d - my_d) <= 0.01 and get_instance_id() > b.get_instance_id())):
			return false
	return true


func _turret_yaw_for_world_dir(dir: Vector3) -> float:
	if _turret == null:
		return 0.0
	var parent_n := _turret.get_parent() as Node3D
	var local_dir := (parent_n.global_transform.basis.inverse() * dir) if parent_n != null else dir
	local_dir.y = 0.0
	if local_dir.length_squared() < 0.0001:
		return _turret.rotation.y
	local_dir = local_dir.normalized()
	return atan2(-local_dir.x, -local_dir.z)


func _update_aim_preview(delta: float) -> void:
	if _aim_preview == null or not is_inside_tree():
		return
	var p := _find_player()
	var eligible := aim_preview_enabled and is_on and jet_mode and relay_lock_message == "" \
		and p != null and _xz_dist(global_position, p.global_position) <= aim_preview_radius \
		and _is_closest_aim_brazier(p)
	if not eligible:
		_aim_alpha = 0.0
		_aim_preview.call("hide_preview")
		return
	var cw = p.get("current_weapon")
	var holding_fan := cw != null and String(cw).to_lower() == "fan"
	var target_alpha := 0.88 if holding_fan else 0.44
	_aim_alpha = target_alpha if _aim_alpha <= 0.01 else lerpf(_aim_alpha, target_alpha, clampf(12.0 * delta, 0.0, 1.0))
	var dir := _player_aim_dir(p)
	if _turret != null:
		_turret.rotation.y = lerp_angle(_turret.rotation.y, _turret_yaw_for_world_dir(dir), clampf(14.0 * delta, 0.0, 1.0))
	if fireball_mode:
		var hit := compute_fireball_hit(dir)
		_aim_preview.call("set_line", global_position, dir, float(hit.dist), fireball_half_width, effective_fireball_length(), _aim_alpha, hit.target != null)
	else:
		var reach := compute_jet_reach(dir)
		_aim_preview.call("set_cone", global_position, dir, reach, deg_to_rad(jet_half_angle_deg), jet_length, _aim_alpha)


func _jet_origin() -> Vector3:
	return global_position + Vector3(0.0, JET_HEIGHT, 0.0)


func compute_jet_reach(dir: Vector3) -> PackedFloat32Array:
	var reach := PackedFloat32Array()
	var from := _jet_origin()
	var half := deg_to_rad(jet_half_angle_deg)
	for i in JET_RAYS:
		var a := lerpf(-half, half, float(i) / float(JET_RAYS - 1))
		var rd := dir.rotated(Vector3.UP, a)
		var hit := _ray(from, from + rd * jet_length)
		reach.append(jet_length if hit.is_empty() else from.distance_to(hit.position as Vector3))
	return reach


func compute_fireball_hit(dir: Vector3) -> Dictionary:
	var max_len := effective_fireball_length()
	var from := _jet_origin()
	var side := Vector3(-dir.z, 0.0, dir.x).normalized() * 0.20
	var wall_dist := max_len
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var hit := _ray(from + off, from + off + dir * max_len)
		if not hit.is_empty():
			wall_dist = minf(wall_dist, from.distance_to(hit.position as Vector3))
	var best_target: Node3D = null
	var best_along := INF
	if is_inside_tree():
		for grp in [&"wind_flame_brazier", &"puzzle_ball"]:
			for n in get_tree().get_nodes_in_group(grp):
				var b := n as Node3D
				if b == null or b == self or bool(b.get("is_on")):
					continue
				var diff := b.global_position - global_position
				diff.y = 0.0
				var along := diff.dot(dir)
				if along <= 0.2 or along > wall_dist:
					continue
				var lateral := (diff - dir * along).length()
				if lateral <= fireball_hit_radius and along < best_along and line_clear(b):
					best_along = along
					best_target = b
	if best_target != null:
		return {"dist": best_along, "target": best_target, "blocked": false}
	return {"dist": wall_dist, "target": null, "blocked": wall_dist < max_len - 0.05}


## Các lò / quả cầu nguội chưa cháy trong nón phụt và không bị chắn. KHÔNG kiểm prerequisite của đích.
func jet_targets(dir: Vector3) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not is_inside_tree():
		return out
	for grp in [&"wind_flame_brazier", &"puzzle_ball"]:
		for n in get_tree().get_nodes_in_group(grp):
			var b := n as Node3D
			if b == null or b == self or bool(b.get("is_on")):
				continue
			if _in_cone(b.global_position, dir) and line_clear(b):
				out.append(b)
	return out


func _in_cone(pos: Vector3, dir: Vector3) -> bool:
	var diff := pos - global_position
	diff.y = 0.0
	var dist := diff.length()
	if dist > jet_length:
		return false
	if dist < 0.01:
		return true
	return diff.normalized().dot(dir) >= cos(deg_to_rad(jet_half_angle_deg))


## Tia ngang ở độ cao JET_HEIGHT từ tâm lò tới tâm đích; lò khác, quả cầu và Foxy không chắn.
func line_clear(target: Node3D) -> bool:
	if not is_inside_tree():
		return true
	var from := _jet_origin()
	var to := Vector3(target.global_position.x, from.y, target.global_position.z)
	return _ray(from, to, target).is_empty()


func _ray(from: Vector3, to: Vector3, extra: Node3D = null) -> Dictionary:
	var ex: Array[RID] = []
	for grp in [&"wind_flame_brazier", &"player", &"puzzle_ball"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is CollisionObject3D:
				ex.append((n as CollisionObject3D).get_rid())
	if extra is CollisionObject3D:
		ex.append((extra as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, ex)
	return get_world_3d().direct_space_state.intersect_ray(q)


func _fire_jet(dir: Vector3) -> void:
	last_jet_dir = dir
	if fireball_mode:
		_fire_fireball(dir)
		return
	last_jet_reach = compute_jet_reach(dir)
	_spawn_flame_jet(dir)
	for t in jet_targets(dir):
		if t is WindFlameBrazier and not (t as WindFlameBrazier)._prerequisite_satisfied():
			continue
		if not t.has_method("ignite"):
			continue
		var dist := Vector2(t.global_position.x - global_position.x, t.global_position.z - global_position.z).length()
		var delay := dist / jet_length * JET_GROW
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(t):
				t.call("ignite"))
	_damage_enemies(dir)


func _fire_fireball(dir: Vector3) -> void:
	var hit := compute_fireball_hit(dir)
	var dist := float(hit.dist)
	last_fireball_reach = dist
	if _turret != null:
		_turret.rotation.y = _turret_yaw_for_world_dir(dir)
		if _recoil_tween != null and _recoil_tween.is_valid():
			_recoil_tween.kill()
		var kick_local := (_turret.get_parent() as Node3D).global_transform.basis.inverse() * (-dir * 0.14) \
			if _turret.get_parent() is Node3D else (-dir * 0.14)
		var base_pos := Vector3(0.0, _turret.position.y, 0.0)
		_turret.position = base_pos + Vector3(kick_local.x, 0.0, kick_local.z)
		_recoil_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_recoil_tween.tween_property(_turret, "position", base_pos, 0.22)
	var host := get_parent() if get_parent() != null else self
	var muzzle := global_position + Vector3(0.0, 1.32, 0.0) + dir * 0.85
	FIREBALL_SCRIPT.spawn(host, muzzle, dir, maxf(dist - 0.55, 0.15), fireball_speed)
	_gust(dir)
	var target: Node3D = hit.target as Node3D
	if target != null and target.has_method("ignite"):
		var ok := true
		if target is WindFlameBrazier:
			ok = (target as WindFlameBrazier)._prerequisite_satisfied()
		if ok:
			var delay := clampf(dist / maxf(fireball_speed, 1.0), 0.04, 0.65)
			get_tree().create_timer(delay).timeout.connect(func() -> void:
				if is_instance_valid(target):
					target.call("ignite"))
	_damage_enemies_line(dir, dist)


func _damage_enemies(dir: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Node3D
		if e != null and _in_cone(e.global_position, dir):
			_damage_if_clear(e, dir)


func _damage_enemies_line(dir: Vector3, max_dist: float) -> void:
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Node3D
		if e == null:
			continue
		var diff := e.global_position - global_position
		diff.y = 0.0
		var along := diff.dot(dir)
		if along >= 0.0 and along <= max_dist and (diff - dir * along).length() <= fireball_hit_radius:
			_damage_if_clear(e, dir)


func _damage_if_clear(e: Node3D, dir: Vector3) -> void:
	if not is_instance_valid(e) or (e.has_method("is_dead") and bool(e.call("is_dead"))):
		return
	var from := _jet_origin()
	if not _ray(from, Vector3(e.global_position.x, from.y, e.global_position.z), e).is_empty():
		return
	var hurt := e.get_node_or_null("HurtArea3D")
	if hurt != null and hurt.has_method("take_damage"):
		hurt.call("take_damage", dir, jet_damage)
	elif e.has_method("take_damage"):
		e.call("take_damage", jet_damage)


## Hình luồng lửa theo last_jet_reach + ngọn lửa trên lò bị gió xô theo.
func _spawn_flame_jet(dir: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := get_parent() if get_parent() != null else self
	FlameJet.spawn(host, _jet_origin(), dir, last_jet_reach, deg_to_rad(jet_half_angle_deg), jet_length,
		Vector3(0.0, FIRE_HEIGHT - JET_HEIGHT, 0.0))
	_gust(dir)


func _gust(dir: Vector3) -> void:
	var fire := _flame as StylizedFire
	if fire != null:
		fire.gust(dir * 1.1 - Vector3(0, 0.35, 0), FlameJet.STREAM * 0.8)
