@tool
class_name WaterLever
extends StaticBody3D

## Cần gạt của Tháp điều thủy (`WaterTower`): `dir` −1 = HẠ một nấc (mũi tên ▼ màu nâu bùn), +1 = DÂNG một nấc (▲ xanh
## nước). Chém hoặc bắn trúng (group `tail_hittable` + `gun_target`) → `SwampWaterLevel.set_level(index + dir)`; đã ở
## mức thấp / cao nhất thì chỉ nảy tia lửa + HUD. `locked`: ổ bánh răng trống nhấp nháy, gạt không được; `unlock()`
## (bánh răng / bánh lái `GaugeGear` gọi) → bánh răng hiện trong ổ. Gốc node ở chân cần, trên mặt đất.
## `station`: checkpoint của Trạm điều thủy – cần khóa tới khi Foxy chạm checkpoint đó (signal `reached`).
## `mode` "surge": van dâng TẠM (`SwampWaterLevel.surge`) thay vì đổi mực. `look` "eye": mắt van tròn phát sáng màu
## mực nước `color_level` (nâu / xanh lá / xanh nước) gắn trên cọc / thân cây; `only_at` ≥ 0 – chỉ tác dụng khi nước
## đang ở mức đó (đạn bay ngang tầm Foxy nên đứng trên bè đúng mực mới bắn trúng). `hit_height`: chiều cao vùng nhận
## đòn tính từ gốc (đạn từ nhiều độ cao).

signal operated(to_index: int)

const COL_DOWN := Color(0.62, 0.42, 0.24)
const COL_UP := Color(0.3, 0.62, 0.95)

@export var ctrl: NodePath
@export_range(-1, 1, 2) var dir := -1:
	set(v):
		dir = -1 if v < 0 else 1
		_rebuild()
@export var locked := true:
	set(v):
		locked = v
		_rebuild()
@export var station: NodePath
@export_enum("step", "surge", "mark") var mode := "step":
	set(v):
		mode = v
		_rebuild()
## "pillar": không tự dựng hình – cần gạt là một nửa của trụ điều thủy `pillar` (`WaterPillar`), node này chỉ giữ
## va chạm / nhận đòn đặt đúng chỗ cần và chạy hoạt cảnh gạt (cần đổ về phía trước) trên pivot cần của trụ
@export_enum("lever", "eye", "pillar") var look := "lever":
	set(v):
		look = v
		_rebuild()
@export var color_level := 1:
	set(v):
		color_level = v
		_rebuild()
@export var only_at := -1
@export var hit_height := 2.6:
	set(v):
		hit_height = v
		_rebuild()
@export var surge_amount := 0.7
@export var surge_hold := 8.0
## Van dâng tạm: bắn xong phải chờ chừng này giây mới dùng lại (vòng đếm ngược quanh van)
@export var cooldown := 0.0
## Chặn hạ nước xuống mực `block_level` (và thấp hơn) tới khi nút `block_source` bật (`is_on`) – ví dụ cửa xả chảo
## bùn còn tắc. Nguồn có `blocked_text()` thì HUD báo theo đó.
@export var block_level := -1
@export var block_source: NodePath
## look "pillar": trụ điều thủy chứa cần này
@export var pillar: NodePath

## Van bị phá hỏng hẳn (`break_lever()` – cá sấu quật đuôi): không dùng được nữa
var broken := false
var _cd := 0.0
var _cd_ring: MeshInstance3D

## mode "mark": đã bắn trúng đúng mực (mắt sáng hẳn) – cây đước đọc
var lit := false
var _iris_mat: StandardMaterial3D
var _arm: Node3D
var _socket: MeshInstance3D
var _gear: Node3D
var _cool := 0.0
var _t := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if not Engine.is_editor_hint():
		# mắt van: chỉ đạn chạm đúng tầm (truy vấn vật lý theo độ cao viên đạn) – không vào nhóm quét ngang của đạn / đòn chém
		if look != "eye":
			add_to_group("tail_hittable")
		add_to_group("gun_target")
	_rebuild()
	if not Engine.is_editor_hint() and not station.is_empty():
		var cp := get_node_or_null(station)
		if cp and cp.has_signal("reached"):
			cp.connect("reached", func(_c: Node) -> void:
				if locked:
					unlock())


func is_aimable() -> bool:
	return true


func aim_cone() -> float:
	return 30.0


func can_highlight() -> bool:
	return true


## look "pillar": node này chỉ có va chạm (hình cần gạt nằm trong trụ điều thủy) → sáng viền đúng cần gạt của trụ
func highlight_root() -> Node:
	if look == "pillar":
		return _pillar_arm()
	return self


func on_tail_hit(_attacker_pos: Vector3, _from_echo := false) -> void:
	_operate()


func on_shot(_impact: Vector3) -> void:
	_operate()


func unlock() -> void:
	locked = false
	if _gear:
		_gear.scale = Vector3.ONE * 0.2
		create_tween().tween_property(_gear, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _operate() -> void:
	if _cool > 0.0:
		return
	_cool = 1.0
	var c := get_node_or_null(ctrl)
	if c == null:
		return
	if locked:
		_jiggle()
		_flash(Color(1.0, 0.55, 0.25))
		get_tree().call_group("hud", "flash_message", "Trạm chưa kích hoạt – chạm đá checkpoint bên cạnh trước." if not station.is_empty() else "Cần gạt còn khóa.", 2.2)
		return
	if broken:
		_flash(Color(0.3, 0.3, 0.3))
		return
	if _cd > 0.0:
		_flash(Color(0.6, 0.6, 0.6))
		return
	if bool(c.get("moving")) or bool(c.get("surging")):
		return
	if only_at >= 0 and int(c.get("index")) != only_at:
		_flash(Color(0.6, 0.6, 0.6))
		return
	if mode == "mark":
		if lit:
			return
		lit = true
		_flash([COL_DOWN, Color(0.38, 0.72, 0.32), COL_UP][clampi(color_level, 0, 2)])
		if _iris_mat:
			_iris_mat.emission_energy_multiplier = 3.0
		get_tree().call_group("hud", "flash_message", "Mắt van sáng lên!", 1.6)
		operated.emit(int(c.get("index")))
		return
	if mode == "surge":
		if c.call("surge", surge_amount, surge_hold):
			_flash(COL_UP)
			_cd = cooldown
			operated.emit(int(c.get("index")))
		return
	var to := int(c.get("index")) + dir
	if dir < 0 and block_level >= 0 and to <= block_level and not block_source.is_empty():
		var bs := get_node_or_null(block_source)
		if bs != null and not bool(bs.get("is_on")):
			_jiggle()
			_flash(Color(1.0, 0.55, 0.25))
			var msg: String = bs.call("blocked_text") if bs.has_method("blocked_text") else "Nước không rút được nữa."
			get_tree().call_group("hud", "flash_message", msg, 2.4)
			return
	var n: int = (c.get("levels") as Array).size()
	if to < 0 or to >= n:
		_jiggle()
		_flash(Color(0.8, 0.8, 0.8))
		get_tree().call_group("hud", "flash_message", "Nước đã ở mức %s nhất." % ("thấp" if dir < 0 else "cao"), 1.8)
		return
	if c.call("set_level", to):
		_flash(COL_DOWN if dir < 0 else COL_UP)
		operated.emit(to)
		if look == "pillar":
			_pull()
		elif _arm:
			var tw := create_tween()
			tw.tween_property(_arm, "rotation:x", -0.9 * dir, 0.18).set_trans(Tween.TRANS_BACK)
			tw.tween_interval(0.5)
			tw.tween_property(_arm, "rotation:x", 0.0, 0.6)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	_cool = maxf(_cool - delta, 0.0)
	if cooldown > 0.0:
		_cd = maxf(_cd - delta, 0.0)
		_update_cd_ring()
	if _socket and locked:
		var m := _socket.material_override as StandardMaterial3D
		m.emission_energy_multiplier = 0.4 + 0.8 * (0.5 + 0.5 * sin(_t * 5.0))


## look "pillar": pivot cần của trụ (tìm muộn – trụ dựng hình lúc _ready của nó)
func _pillar_arm() -> Node3D:
	if _arm == null and look == "pillar":
		var p := get_node_or_null(pillar)
		if p and p.has_method("arm"):
			_arm = p.call("arm", dir)
	return _arm


var _arm_tw: Tween


## gạt thành công: cần đổ mạnh về phía trước (nảy quá đà), giữ một nhịp, rồi từ từ dựng lại + rung camera nhẹ
func _pull() -> void:
	Sfx.play_3d(&"lever_gate", global_position, -1.0, 0.06)
	var a := _pillar_arm()
	if a == null:
		return
	if _arm_tw:
		_arm_tw.kill()
	_arm_tw = create_tween()
	_arm_tw.tween_property(a, "rotation:x", SwampWaterPillarBuilder.PULL, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_arm_tw.tween_interval(0.45)
	_arm_tw.tween_property(a, "rotation:x", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("shake_camera"):
		pl.call("shake_camera", 0.08, 0.2)


## gạt không được (khóa / bị chặn / hết nấc): cần giật nửa chừng rồi bật lại
func _jiggle() -> void:
	var a := _pillar_arm()
	if a == null or look != "pillar":
		return
	if _arm_tw:
		_arm_tw.kill()
	_arm_tw = create_tween()
	_arm_tw.tween_property(a, "rotation:x", SwampWaterPillarBuilder.PULL * 0.3, 0.1).set_trans(Tween.TRANS_SINE)
	_arm_tw.tween_property(a, "rotation:x", -0.05, 0.12)
	_arm_tw.tween_property(a, "rotation:x", 0.0, 0.18)


## Cá sấu quật đuôi làm van nứt hẳn
func break_lever() -> void:
	if broken:
		return
	broken = true
	_flash(Color(0.4, 0.35, 0.3))
	if _arm:
		var tw := create_tween()
		tw.tween_property(_arm, "rotation:z", 1.1, 0.4).set_trans(Tween.TRANS_BOUNCE)
	for ch in get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is StandardMaterial3D:
			var m := ((ch as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.emission_enabled = false
			m.albedo_color = m.albedo_color.darkened(0.55)
			(ch as MeshInstance3D).material_override = m
	if _cd_ring:
		_cd_ring.visible = false


## Vòng sáng quanh chân van: đầy = sẵn sàng, mỏng dần theo thời gian chờ
func _update_cd_ring() -> void:
	if broken:
		return
	if _cd_ring == null:
		_cd_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.0
		tm.outer_radius = 1.15
		_cd_ring.mesh = tm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.35, 0.85, 0.8)
		_cd_ring.material_override = m
		_cd_ring.position.y = 0.06
		add_child(_cd_ring)
	var k := 1.0 - _cd / maxf(cooldown, 0.01)
	(_cd_ring.material_override as StandardMaterial3D).albedo_color = Color(0.35, 0.85, 0.8) if _cd <= 0.0 else Color(0.5, 0.5, 0.5).lerp(Color(0.35, 0.85, 0.8), k)
	_cd_ring.scale = Vector3.ONE * (0.4 + 0.6 * k)


func _flash(col: Color) -> void:
	for i in 8:
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sp.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		sp.material_override = m
		add_child(sp)
		sp.position = Vector3(0, 1.9 if look != "eye" else 0.0, 0)
		var a := i * TAU / 8.0
		var tw := sp.create_tween()
		tw.tween_property(sp, "position", Vector3(cos(a) * 1.0, 2.3 + randf() * 0.5, sin(a) * 1.0), 0.35)
		tw.tween_callback(sp.queue_free)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	if look == "eye":
		_build_eye()
		return
	if look == "pillar":
		_build_pillar_hit()
		return
	var col := COL_DOWN if dir < 0 else COL_UP
	if mode == "surge":
		col = Color(0.35, 0.85, 0.8)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.46, 0.47, 0.42)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.4
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, hit_height, 1.0)
	cs.shape = bs
	cs.position.y = hit_height * 0.5
	add_child(cs)
	_mesh(_boxm(Vector3(1.3, 1.1, 1.0)), Vector3(0, 0.55, 0), stone)
	# tay cần (xoay khi gạt) + mũi tên to màu
	_arm = Node3D.new()
	_arm.set_meta("gen", true)
	_arm.position = Vector3(0, 1.1, 0)
	add_child(_arm)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.3, 0.2)
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.09
	cm.height = 1.2
	shaft.mesh = cm
	shaft.material_override = wood
	shaft.position.y = 0.6
	_arm.add_child(shaft)
	var am := StandardMaterial3D.new()
	am.albedo_color = col
	am.emission_enabled = true
	am.emission = col
	am.emission_energy_multiplier = 0.9
	var arrow := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.9, 0.7, 0.22)
	arrow.mesh = pm
	arrow.material_override = am
	arrow.position.y = 1.55
	arrow.rotation.z = 0.0 if dir > 0 else PI
	_arm.add_child(arrow)
	# vạch màu chạy quanh bệ
	_mesh(_boxm(Vector3(1.34, 0.12, 1.04)), Vector3(0, 0.9, 0), am)
	# ổ bánh răng (mặt nam của bệ)
	_socket = MeshInstance3D.new()
	_socket.set_meta("gen", true)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.32
	_socket.mesh = tm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(1.0, 0.75, 0.3)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.65, 0.25)
	sm.emission_energy_multiplier = 0.8
	_socket.material_override = sm
	_socket.rotation.x = PI * 0.5
	_socket.position = Vector3(0, 0.55, 0.52)
	add_child(_socket)
	_gear = Node3D.new()
	_gear.set_meta("gen", true)
	_gear.position = _socket.position + Vector3(0, 0, 0.02)
	_gear.visible = not locked
	add_child(_gear)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.68, 0.3)
	gm.metallic = 0.6
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.2
	dm.bottom_radius = 0.2
	dm.height = 0.08
	disc.mesh = dm
	disc.material_override = gm
	disc.rotation.x = PI * 0.5
	_gear.add_child(disc)


## look "pillar": chỉ va chạm / vùng nhận đòn quanh bệ + cần (hình do trụ `pillar` dựng)
func _build_pillar_hit() -> void:
	_arm = null
	_socket = null
	_gear = null
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, hit_height, 1.4)
	cs.shape = bs
	cs.position = Vector3(0, hit_height * 0.5, 0.15)
	add_child(cs)


## Mắt van: đĩa đồng + tròng phát sáng màu mực nước `color_level`, mũi tên nhỏ ▲ / ▼; gốc node ở tâm mắt
func _build_eye() -> void:
	var col: Color = [Color(0.62, 0.42, 0.24), Color(0.38, 0.72, 0.32), Color(0.3, 0.62, 0.95)][clampi(color_level, 0, 2)]
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var sh := SphereShape3D.new()
	sh.radius = 0.55
	cs.shape = sh
	add_child(cs)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.7, 0.55, 0.3)
	brass.metallic = 0.6
	var rim := MeshInstance3D.new()
	rim.set_meta("gen", true)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.38
	tm.outer_radius = 0.55
	rim.mesh = tm
	rim.material_override = brass
	rim.rotation.x = PI * 0.5
	add_child(rim)
	var em := StandardMaterial3D.new()
	em.albedo_color = col
	em.emission_enabled = true
	em.emission = col
	em.emission_energy_multiplier = 0.35 if mode == "mark" and not lit else 1.4
	_iris_mat = em
	var iris := MeshInstance3D.new()
	iris.set_meta("gen", true)
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.4
	iris.mesh = sm
	iris.material_override = em
	add_child(iris)
	var ar := MeshInstance3D.new()
	ar.set_meta("gen", true)
	var pm := PrismMesh.new()
	pm.size = Vector3(0.36, 0.3, 0.1)
	ar.mesh = pm
	ar.material_override = em
	ar.position = Vector3(0, 0.78, 0.05)
	ar.rotation.z = 0.0 if dir > 0 else PI
	add_child(ar)
	_socket = null
	_gear = null
	_arm = null


func _boxm(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _mesh(m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
