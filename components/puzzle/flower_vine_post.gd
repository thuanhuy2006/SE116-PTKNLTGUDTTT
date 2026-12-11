class_name FlowerVinePost
extends StaticBody3D

## Cọc dây leo hoa (câu đố của Kiếm – màn Rừng): cọc gỗ có xà ngang, mành dây leo nở hoa (`flower`) rủ xuống.
## Trên đỉnh xà có chùm hoa cùng màu cho dễ nhận. Chém 1 nhát → dây đứt rơi xuống (phát `cut`). `regrow()` → dây mọc lại. Thứ tự chém do VinePuzzle kiểm tra.
## `bloomed = false`: dây leo đang khép nụ (mành lá xanh không hoa), co cứng – chém không đứt.
##   `restore_item()` (Foxy mang nụ hoa về, xem BeehiveTrap) → dây nở hoa, chém được.
## Gốc node ở chân cọc; mành treo ở xà, mặt trước quay +Z.

signal cut(post: FlowerVinePost)
signal bloomed_now

const VINE_DIR := "res://assets/models/jungle/vine/"

## Màu hoa: yellow / pink / blue (tên đuôi của model vine_curtain_small_<màu>)
@export var flower := "pink"
@export var bloomed := true
@export_multiline var closed_text := "Dây leo khép nụ, co cứng – chém không đứt. Thiếu nụ hoa!"

const FLOWER_COLORS := {"yellow": Color(1.0, 0.85, 0.25), "pink": Color(1.0, 0.5, 0.75), "blue": Color(0.45, 0.6, 1.0), "white": Color(0.95, 0.95, 0.95), "red": Color(1.0, 0.35, 0.3)}

var is_cut := false
## Hốc nụ hoa trống trên xà (khi khép nụ): bóng nụ hoa mờ nhấp nháy – báo "cọc này đang thiếu nụ hoa"
var _socket: Node3D
var _socket_mat: StandardMaterial3D
var _t := 0.0
var _vine: Node3D
var _crown: Node3D
var _vine_root: Node3D
var _area: Area3D
var _tween: Tween
var _msg_cd := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.27, 0.15)
	_mesh(Vis.box(Vector3(0.3, 3.2, 0.3)), wood, Vector3(-0.85, 1.6, -0.1))
	_mesh(Vis.box(Vector3(0.3, 3.2, 0.3)), wood, Vector3(0.85, 1.6, -0.1))
	_mesh(Vis.box(Vector3(2.1, 0.25, 0.3)), wood, Vector3(0, 3.1, -0.1))
	var cs := CollisionShape3D.new()
	cs.shape = Vis.box_shape(Vector3(2.0, 3.2, 0.4))
	cs.position = Vector3(0, 1.6, -0.1)
	add_child(cs)
	_vine_root = Node3D.new()
	_vine_root.name = "VineRoot"
	_vine_root.position = Vector3(0, 3.0, 0.05)
	add_child(_vine_root)
	if SaveManager.is_cleared(self):
		bloomed = true
	_set_vine(flower if bloomed else "green")
	_build_socket()
	# Vùng chém: trước mặt cọc, ngang tầm chém đứng của Foxy
	_area = Area3D.new()
	_area.collision_layer = 1
	_area.collision_mask = 0
	_area.monitoring = false
	add_child(_area)
	var a := CollisionShape3D.new()
	a.shape = Vis.box_shape(Vector3(1.6, 2.2, 0.8))
	a.position = Vector3(0, 1.6, 0.3)
	_area.add_child(a)


func _process(delta: float) -> void:
	_msg_cd = maxf(_msg_cd - delta, 0.0)
	_t += delta
	if _socket:
		_socket.visible = not bloomed
	if _socket and _socket.visible:
		_socket_mat.albedo_color.a = 0.35 + (sin(_t * 3.5) * 0.5 + 0.5) * 0.4
		_socket.rotation.y += delta * 1.2
		_socket.position.y = 3.65 + sin(_t * 2.0) * 0.06


func flower_color() -> Color:
	return FLOWER_COLORS.get(flower, Color(0.9, 0.9, 0.9))


## Bóng nụ hoa (trong suốt, không bị tán lá che) trên đỉnh xà + vòng hốc
func _build_socket() -> void:
	_socket = Node3D.new()
	_socket.name = "BudSocket"
	_socket.position = Vector3(0, 3.65, -0.1)
	add_child(_socket)
	_socket_mat = StandardMaterial3D.new()
	_socket_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_socket_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_socket_mat.no_depth_test = true
	_socket_mat.render_priority = 8
	var c := flower_color()
	_socket_mat.albedo_color = Color(c.r, c.g, c.b, 0.5)
	var bud := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.62
	sm.radial_segments = 10
	sm.rings = 6
	bud.mesh = sm
	bud.material_override = _socket_mat
	bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_socket.add_child(bud)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.34
	tm.outer_radius = 0.42
	tm.rings = 20
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = _socket_mat
	ring.position.y = -0.28
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_socket.add_child(ring)
	_socket.visible = not bloomed


func _mesh(m: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _set_vine(color: String) -> void:
	if _vine:
		_vine.queue_free()
	# Chùm hoa nở trên đỉnh xà – nhìn từ camera dễ nhận màu (cọc khép nụ thì không có)
	if _crown:
		_crown.queue_free()
		_crown = null
	if color != "green":
		_crown = (load("res://assets/models/jungle/flower/flower_bush_%s_bloom.tscn" % color) as PackedScene).instantiate()
		_crown.position = Vector3(0, 3.15, -0.1)
		_crown.scale = Vector3(1.4, 0.8, 1.0)
		add_child(_crown)
	_vine = (load(VINE_DIR + "vine_curtain_small_%s.tscn" % color) as PackedScene).instantiate()
	_vine.scale = Vector3(1.3, 1.05, 1.0)
	_vine_root.add_child(_vine)


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if is_cut:
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	if not bloomed:
		_shake(0.06)
		if _msg_cd <= 0.0:
			_msg_cd = 2.5
			get_tree().call_group("hud", "flash_message", closed_text, 2.0)
		return
	is_cut = true
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_vine_root, "position:y", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_vine_root, "scale", Vector3(1.0, 0.08, 1.0), 0.35)
	_tween.chain().tween_callback(func() -> void: _vine_root.visible = false)
	cut.emit(self)


func regrow() -> void:
	if not is_cut:
		return
	is_cut = false
	if _tween:
		_tween.kill()
	_vine_root.visible = true
	_vine_root.position.y = 3.0
	_vine_root.scale = Vector3(1.0, 0.05, 1.0)
	_tween = create_tween()
	_tween.tween_property(_vine_root, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Gắn nụ hoa (gọi từ BeehiveTrap khi Foxy nhặt nụ hoa) → dây leo nở hoa, chém được
func restore_item() -> void:
	if bloomed:
		return
	bloomed = true
	SaveManager.mark_cleared(self)
	if _socket:
		_socket.visible = false
	_set_vine(flower)
	_vine_root.scale = Vector3(1.0, 0.3, 1.0)
	var t := create_tween()
	t.tween_property(_vine_root, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bloomed_now.emit()


## Rung nhẹ (chém sai / chém khi chưa nở)
func _shake(a: float) -> void:
	var t := create_tween()
	t.tween_property(_vine_root, "rotation:z", a, 0.05)
	t.tween_property(_vine_root, "rotation:z", -a, 0.08)
	t.tween_property(_vine_root, "rotation:z", 0.0, 0.08)


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
