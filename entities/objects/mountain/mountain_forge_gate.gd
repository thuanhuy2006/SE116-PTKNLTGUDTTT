class_name MountainForgeGate
extends StaticBody3D

## Đại Lò Rèn (`caldera_forge_citadel.tscn` – một model duy nhất: toà lò, bậc thang, cổng, sảnh lò sau cửa). Script lo phần
## cổng: lối vào màn boss, đóng kín tới khi đủ 3 Ấn Ký. Gốc scene = giữa nền lò, mặt trước -Z; toạ độ cổng xem `GATE`.
## Trước 2 cánh cửa là vách phong ấn `SealSlab` (`MountainForgeSeal`, tự tạo trong `_ready` nếu scene chưa có)
## với 3 đĩa I / II / III. `set_seal_lit(i)` thắp đĩa i + hốc ấn trên khung cổng; `reveal` hạ vách xuống
## lòng đất rồi mới mở 2 cánh cửa vào trong và bật `Goal`. API an toàn khi cây đang pause (đạo diễn cắt cảnh
## đặt `process_mode = ALWAYS`): tween tạo trên chính node này, gọi lặp không chạy lại hoạt ảnh.

## Nạp script theo đường dẫn (không dùng tên lớp toàn cục) để autotest `--script` chạy được.
const SealScript := preload("res://entities/objects/mountain/mountain_forge_seal.gd")

## Khung toạ độ cổng trong scene lò: gốc = chân cổng trên chiếu nghỉ (giữa mặt tường lò), +Z hướng ra sân
const GATE := Transform3D(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(0, 2.4, -6.9))

const SOCKET_OFF_COLOR := Color(0.35, 0.2, 0.6)
const SOCKET_ON_COLOR := Color(0.3, 0.95, 1.0)
const SOCKET_OFF_ENERGY := 0.3
const SOCKET_ON_ENERGY := 3.0
## Lửa sau vòm cửa + khe trụ: cùng màu lửa lò rèn; cổng khóa thì âm ỉ, mở thì rực lên bằng các miệng lò hai bên
const LAVA_ALBEDO := Color(0.75, 0.3, 0.05)
const LAVA_COLOR := Color(1.0, 0.42, 0.06)
const LAVA_ENERGY := 0.9
const LAVA_BOOST := 3.0
const DOOR_ANGLE := deg_to_rad(92.0)
const DOOR_TIME := 1.6
const HINT_COOLDOWN_MSEC := 3000

## Màn boss sau cổng: cửa mở rồi, Foxy đi vào sảnh một đoạn ngắn (vùng `Goal`) là chuyển cảnh (như cổng boss Sa mạc)
@export_file("*.tscn") var next_scene := "res://levels/mountain/mountain_boss.tscn"
@export var locked_hint := "Cổng Đại Lò Rèn còn phong ấn – thắp đủ 3 Ấn Ký!"
## Vị trí chân giữa vách phong ấn (khung toạ độ `GATE`): lọt giữa 2 trụ cửa, trước cánh cửa (bản lề z -0,75),
## mặt trước ở z 0,75 – lùi sau mặt trụ 0,35 m.
@export var slab_offset := Vector3(0, 0, 0.15)

## true khi cổng đã mở (đặt ngay lúc `reveal` bắt đầu).
var is_open := false

var _lit_count := 0
var _socket_mats: Array[StandardMaterial3D] = []
var _lava_mat: StandardMaterial3D
var _lava_base := 0.0
var _tween: Tween
var _last_hint_msec := -HINT_COOLDOWN_MSEC
## Ấn nào đã thắp (theo chỉ số) – đếm hốc ấn kể cả khi không có vách
var _seal_flags: Array[bool] = [false, false, false]


func _ready() -> void:
	for i in 3:
		_socket_mats.append(_own_material("Model/GateSocket_%d" % (i + 1), SOCKET_OFF_COLOR, SOCKET_OFF_ENERGY, SOCKET_OFF_COLOR))
	_lava_mat = _own_material("Model/LavaGlow", LAVA_COLOR, LAVA_ENERGY, LAVA_ALBEDO)
	if _lava_mat != null:
		_lava_base = _lava_mat.emission_energy_multiplier
	var goal := get_node_or_null("Goal") as Area3D
	if goal != null:
		goal.set("target_scene_path", next_scene)
	var area := get_node_or_null("LockedArea") as Area3D
	if area != null:
		area.body_entered.connect(_on_locked_entered)
	if get_node_or_null("SealSlab") == null:
		_make_slab()


## Khung toạ độ cổng trong thế giới (gốc = chân cổng, +Z hướng ra sân).
func gate_transform() -> Transform3D:
	return (global_transform if is_inside_tree() else transform) * GATE


## Vách phong ấn (con `SealSlab`), null nếu không có.
func seal_slab() -> Node3D:
	return get_node_or_null("SealSlab") as Node3D


## Thời gian `reveal(false)` từ lúc bắt đầu tới khi cửa mở hẳn (giây): vách hạ rồi cửa xoay.
func reveal_duration() -> float:
	return SealScript.SINK_TIME + DOOR_TIME


## Thắp Ấn i (0..2): đĩa i của vách + hốc ấn trên khung (theo số ấn đã thắp). Gọi lặp không chạy lại.
func set_seal_lit(i: int, instant: bool) -> void:
	if i < 0 or i >= 3:
		return
	_seal_flags[i] = true
	var s := seal_slab()
	if s != null:
		s.call("set_disc_lit", i, instant)
	set_sockets_lit(_seal_flags.count(true))


## Thắp hốc ấn 1..count (xanh lơ). Chỉ tăng, gọi count nhỏ hơn không tắt hốc đã sáng.
func set_sockets_lit(count: int) -> void:
	count = clampi(count, 0, 3)
	if count <= _lit_count:
		return
	for i in range(_lit_count, count):
		var m: StandardMaterial3D = _socket_mats[i]
		if m != null:
			m.emission = SOCKET_ON_COLOR
			m.emission_energy_multiplier = SOCKET_ON_ENERGY
	_lit_count = count


## Mở cổng: thắp đủ 3 đĩa + 3 hốc, vách hạ xuống đất (va chạm vách tắt ngay), xong mới xoay 2 cánh vào trong,
## tắt va chạm cửa, dung nham sáng ×3, bật `Goal`. `instant` (hoặc ngoài cây) = chốt trạng thái cuối ngay.
func reveal(instant: bool) -> void:
	if is_open:
		if instant and _tween != null and _tween.is_valid():
			_finish_open()
		return
	is_open = true
	var direct := instant or not is_inside_tree()
	for i in 3:
		if not _seal_flags[i]:
			set_seal_lit(i, true)
	set_sockets_lit(3)
	_set_door_collision(false)
	if _lava_mat != null:
		_lava_mat.emission_energy_multiplier = _lava_base * LAVA_BOOST
	var s := seal_slab()
	if s != null:
		s.call("sink", direct)
	if direct:
		_finish_open()
		return
	Sfx.play_3d(&"stone_door", global_position, 0.0, 0.03, 0.8)
	_tween = create_tween()
	_tween.tween_interval(float(s.call("sink_duration")) if s != null else 0.0)
	_tween.tween_callback(func() -> void: Sfx.play_3d(&"stone_door", global_position, 0.0, 0.03, 0.8))
	_tween.tween_property(_door("DoorLeft"), "rotation:y", -DOOR_ANGLE, DOOR_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(_door("DoorRight"), "rotation:y", DOOR_ANGLE, DOOR_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_finish_open)


## Chốt vách đã chìm, cửa ở góc mở cuối và bật đích.
func _finish_open() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	var s := seal_slab()
	if s != null:
		s.call("sink", true)
	var l := _door("DoorLeft")
	var r := _door("DoorRight")
	if l != null:
		l.rotation.y = -DOOR_ANGLE
	if r != null:
		r.rotation.y = DOOR_ANGLE
	var goal := get_node_or_null("Goal") as Area3D
	if goal != null:
		goal.call("activate")


## Tạo vách phong ấn phủ kín khẩu độ 2 cánh cửa: rộng + 0,6 m, cao tới đỉnh cửa + 0,4 m (tính từ chân cổng).
func _make_slab() -> void:
	var s := SealScript.new() as Node3D
	s.name = "SealSlab"
	var ab := _doors_aabb()
	if ab.size != Vector3.ZERO:
		s.set("size", Vector3(ab.size.x + 0.6, ab.end.y + 0.4, 1.2))
	s.transform = GATE * Transform3D(Basis.IDENTITY, slab_offset)
	add_child(s)


## AABB gộp mesh 2 cánh cửa (khung toạ độ `GATE`, lúc cửa đóng).
func _doors_aabb() -> AABB:
	var out := AABB()
	var first := true
	for n in ["DoorLeft", "DoorRight"]:
		var d := _door(n)
		if d == null:
			continue
		for c in d.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			if mi.mesh == null:
				continue
			var box := GATE.affine_inverse() * _xform_to_self(mi) * mi.get_aabb()
			out = box if first else out.merge(box)
			first = false
	return out


## Transform của node con theo toạ độ scene lò (không cần ở trong cây).
func _xform_to_self(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != self:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _door(door_name: String) -> Node3D:
	return get_node_or_null("Model/%s" % door_name) as Node3D


func _set_door_collision(on: bool) -> void:
	for n in ["DoorLeft", "DoorRight"]:
		var d := _door(n) as CollisionObject3D
		if d == null:
			continue
		d.collision_layer = 1 if on else 0
		var cs := d.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs != null:
			cs.set_deferred("disabled", not on)


func _on_locked_entered(body: Node3D) -> void:
	if is_open or not body.is_in_group("player"):
		return
	var now := Time.get_ticks_msec()
	if now - _last_hint_msec < HINT_COOLDOWN_MSEC:
		return
	_last_hint_msec = now
	if is_inside_tree():
		get_tree().call_group("hud", "flash_message", locked_hint, 2.6)


## Nhân bản material của mesh để đổi emission không ảnh hưởng resource dùng chung.
func _own_material(path: String, emit_color: Color, energy: float, albedo: Color) -> StandardMaterial3D:
	var mi := get_node_or_null(path) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return null
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var mat := (src.duplicate() as StandardMaterial3D) if src != null else StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emit_color
	mat.emission_energy_multiplier = energy
	mi.material_override = mat
	return mat
