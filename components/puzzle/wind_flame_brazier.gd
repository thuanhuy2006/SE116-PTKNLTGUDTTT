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
## Khác rỗng: đang cháy nhưng tạm KHÔNG truyền lửa được (vd còn quái của đợt hiện tại) – thổi vào chỉ hiện dòng này
var relay_lock_message := ""

const JET_HEIGHT := 1.2
const JET_RAYS := 13
const JET_GROW := 0.25
const JET_FADE := 0.35
## Bán kính (ngang) tìm sóng gió Quạt quanh lò để lấy hướng bay của sóng; lốc dùng max(bán kính này, pull_radius).
const WIND_SOURCE_RADIUS := 3.0

## Hướng và độ dài từng tia của lần phụt gần nhất (để test / hình lửa)
var last_jet_dir := Vector3.ZERO
var last_jet_reach := PackedFloat32Array()

var is_on: bool = false
var _flame: Node3D
var _light: OmniLight3D
var _hint_cd: float = 0.0
var _wind_cd: float = 0.0
var _relay_lockout: float = 0.0
var _shake_tween: Tween


func _ready() -> void:
	add_to_group(&"tail_hittable")
	add_to_group(&"wind_pushable")
	add_to_group(&"no_gun_auto_aim")
	add_to_group(&"wind_flame_brazier")
	_flame = get_node_or_null("Visual/FlameCore") as Node3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	is_on = start_lit or (persist and SaveManager.is_cleared(self))
	_update_visual(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd = maxf(_hint_cd - delta, 0.0)
	if _wind_cd > 0.0:
		_wind_cd = maxf(_wind_cd - delta, 0.0)
	if _relay_lockout > 0.0:
		_relay_lockout = maxf(_relay_lockout - delta, 0.0)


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
	if _light == null:
		_light = get_node_or_null("OmniLight3D") as OmniLight3D

	if _flame != null:
		_flame.visible = is_on
		if is_on and not instant:
			_flame.scale = Vector3(0.25, 0.25, 0.25)
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_flame, "scale", Vector3.ONE, 0.28)
	if _light != null:
		_light.light_energy = 2.2 if is_on else 0.0


func _spawn_wind_streak(target: Node) -> void:
	if not is_inside_tree() or not (target is Node3D):
		return
	var t3 := target as Node3D
	var host := get_parent() if get_parent() != null else self
	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.48
	orb.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.12)
	mat.emission_energy_multiplier = 3.0
	orb.material_override = mat
	host.add_child(orb)
	orb.global_position = global_position + Vector3(0.0, 1.85, 0.0)
	var tw := orb.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(orb, "global_position", t3.global_position + Vector3(0.0, 1.85, 0.0), 0.22)
	tw.tween_callback(orb.queue_free)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group(&"player")
	return ps[0] as Node3D if not ps.is_empty() else null


## Hướng phụt (ngang, chuẩn hóa): hướng gió của nguồn đòn > hướng bay của sóng gió / lốc Quạt ở gần lò >
## hướng nhìn Foxy > từ Foxy tới lò. Sóng gió thật gọi `apply_wind_impulse(vel)` (nguồn null, vel tỏa ra không
## phải hướng sóng) rồi `on_tail_hit(vị trí Foxy)` – cả hai không mang hướng sóng nên phải tìm sóng quanh lò.
func _jet_direction(source: Variant) -> Vector3:
	var d := Vector3.ZERO
	if source is Node:
		var cf = (source as Node).get("cast_forward")
		if cf is Vector3:
			d = cf
	if d.length_squared() < 0.0001:
		d = _nearby_wind_dir()
	if d.length_squared() < 0.0001:
		var p := _find_player()
		if p != null:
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


func _jet_origin() -> Vector3:
	return global_position + Vector3(0.0, JET_HEIGHT, 0.0)


## Các lò chưa cháy trong nón phụt và không bị chắn. KHÔNG kiểm prerequisite của đích.
func jet_targets(dir: Vector3) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not is_inside_tree():
		return out
	for n in get_tree().get_nodes_in_group(&"wind_flame_brazier"):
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


## Tia ngang ở độ cao JET_HEIGHT từ tâm lò tới tâm đích; lò khác và Foxy không chắn.
func line_clear(target: Node3D) -> bool:
	if not is_inside_tree():
		return true
	var from := _jet_origin()
	var to := Vector3(target.global_position.x, from.y, target.global_position.z)
	return _ray(from, to, target).is_empty()


func _ray(from: Vector3, to: Vector3, extra: Node3D = null) -> Dictionary:
	var ex: Array[RID] = []
	for n in get_tree().get_nodes_in_group(&"wind_flame_brazier"):
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	for n in get_tree().get_nodes_in_group(&"player"):
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	if extra is CollisionObject3D:
		ex.append((extra as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, ex)
	return get_world_3d().direct_space_state.intersect_ray(q)


func _fire_jet(dir: Vector3) -> void:
	last_jet_dir = dir
	last_jet_reach = PackedFloat32Array()
	var from := _jet_origin()
	var half := deg_to_rad(jet_half_angle_deg)
	for i in JET_RAYS:
		var a := lerpf(-half, half, float(i) / float(JET_RAYS - 1))
		var rd := dir.rotated(Vector3.UP, a)
		var hit := _ray(from, from + rd * jet_length)
		last_jet_reach.append(jet_length if hit.is_empty() else from.distance_to(hit.position as Vector3))
	_spawn_flame_jet(dir)
	for t in jet_targets(dir):
		var tb := t as WindFlameBrazier
		if tb == null or not tb._prerequisite_satisfied():
			continue
		var dist := Vector2(t.global_position.x - global_position.x, t.global_position.z - global_position.z).length()
		var delay := dist / jet_length * JET_GROW
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(tb):
				tb.ignite())
	_damage_enemies(dir)


func _damage_enemies(dir: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Node3D
		if e == null or not is_instance_valid(e):
			continue
		if e.has_method("is_dead") and bool(e.call("is_dead")):
			continue
		if not _in_cone(e.global_position, dir):
			continue
		var from := _jet_origin()
		if not _ray(from, Vector3(e.global_position.x, from.y, e.global_position.z), e).is_empty():
			continue
		var hurt := e.get_node_or_null("HurtArea3D")
		if hurt != null and hurt.has_method("take_damage"):
			hurt.call("take_damage", dir, jet_damage)
		elif e.has_method("take_damage"):
			e.call("take_damage", jet_damage)


## Hình lửa quạt: tam giác theo last_jet_reach, cộng sáng, lớn dần rồi mờ.
func _spawn_flame_jet(dir: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := get_parent() if get_parent() != null else self
	var root_n := Node3D.new()
	root_n.name = "FlameJet"
	# Lưới lửa dựng theo trục thế giới (dir là hướng thế giới) → không nhận xoay / phóng của node cha.
	root_n.top_level = true
	host.add_child(root_n)
	root_n.global_transform = Transform3D(Basis(), _jet_origin())

	var half := deg_to_rad(jet_half_angle_deg)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var core := Color(1.0, 0.5, 0.1, 0.95)
	var edge := Color(1.0, 0.92, 0.55, 0.0)
	for i in JET_RAYS - 1:
		var a0 := lerpf(-half, half, float(i) / float(JET_RAYS - 1))
		var a1 := lerpf(-half, half, float(i + 1) / float(JET_RAYS - 1))
		verts.append(Vector3.ZERO)
		cols.append(core)
		verts.append(dir.rotated(Vector3.UP, a0) * last_jet_reach[i])
		cols.append(edge)
		verts.append(dir.rotated(Vector3.UP, a1) * last_jet_reach[i + 1])
		cols.append(edge)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(mi)

	var sparks := CPUParticles3D.new()
	sparks.emitting = true
	sparks.one_shot = true
	sparks.amount = 24
	sparks.lifetime = 0.5
	sparks.explosiveness = 0.9
	sparks.direction = dir
	sparks.spread = jet_half_angle_deg
	sparks.initial_velocity_min = 3.0
	sparks.initial_velocity_max = jet_length
	sparks.gravity = Vector3(0, -2.0, 0)
	sparks.scale_amount_min = 0.05
	sparks.scale_amount_max = 0.12
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sparks.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.7, 0.25)
	sparks.material_override = smat
	root_n.add_child(sparks)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.2)
	light.light_energy = 3.0
	light.omni_range = jet_length * 0.8
	root_n.add_child(light)

	root_n.scale = Vector3(0.1, 1.0, 0.1)
	var tw := root_n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root_n, "scale", Vector3.ONE, JET_GROW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(light, "light_energy", 0.0, JET_GROW + JET_FADE)
	# Lớn dần JET_GROW rồi mờ JET_FADE – bắt đầu mờ ngay lúc JET_GROW (song song với đèn tắt dần).
	tw.tween_property(mat, "albedo_color:a", 0.0, JET_FADE).set_delay(JET_GROW)
	tw.chain().tween_callback(root_n.queue_free)
