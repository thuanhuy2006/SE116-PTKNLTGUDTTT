class_name FellTree
extends StaticBody3D

## Cây khô sắp đổ (map Rừng đêm – P2): thân xoắn bạc ấm nghiêng sẵn về phía suối, ngang tầm kiếm có VẾT ĐẼO DỞ lộ gỗ vàng
## tươi (không dùng màu tím – tím là gai bóng tối, P1 vừa dạy "tím thì chém không đứt"), một vệt trăng rọi vào gốc.
## Chém bằng KIẾM `hits_required` nhát: vết đẽo sâu thêm, dăm gỗ văng, cây nghiêng thêm; nhát cuối cây đổ về hướng +Z cục bộ
## (xoay node để chọn hướng) thành cầu: gốc còn lại + thân nằm gác hai bờ, bước lên được từ gốc (rễ thoải), không cần nhảy.
## Hình dựng sẵn bằng tools/build_fell_tree.gd (đổi hằng số dưới thì chạy lại).

signal felled

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const CAMERA_FOCUS := preload("res://components/camera_focus.gd")
const DIR := "res://assets/models/jungle/fell_tree/"
const STUMP := preload(DIR + "stump.res")
const TRUNKS := [preload(DIR + "trunk_0.res"), preload(DIR + "trunk_1.res"), preload(DIR + "trunk_2.res")]
const MOUND := preload(DIR + "mound.res")
const BARK := preload(DIR + "bark_material.tres")
const WOOD := preload(DIR + "wood_material.tres")
const SHAFT := preload("res://assets/shaders/light_shaft.gdshader")

const CUT_H := 0.66          ## độ cao mặt cắt = mặt gốc còn lại (m)
const R_BASE := 0.95
const R_TOP := 0.66
const LENGTH := 18.4         ## suối rộng 16,5 m
const NOTCH_SLOPE := 0.95    ## độ há của vết đẽo
const HINGES := [-0.12, 0.22, 0.58]   ## vị trí bản lề vết đẽo theo z sau 0 / 1 / 2 nhát (gốc bán kính 0,95)
const LEANS := [0.17, 0.21, 0.27]    ## góc nghiêng (rad) tương ứng
const TOP_Y := 0.68          ## mặt cầu
const WALK_W := 1.5          ## bề rộng đi được (hẹp hơn thân nhìn thấy)

const C_CHIP := Color(1.0, 0.78, 0.42)
const C_DUST := Color(0.62, 0.55, 0.45)
const C_WATER := Color(0.6, 0.8, 1.0)

@export var hits_required := 3

var _hits := 0
var _done := false
var _pivot: Node3D
var _trunk: MeshInstance3D
var _moon: Node3D
var _shape: CollisionShape3D
var _tw: Tween


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		_done = true
		_shape.disabled = true
		_moon.visible = false
		_pivot.rotation.x = _rest_angle()
		_pivot.position = _rest_pos()
		_make_bridge()
		return
	add_to_group("tail_hittable")


func _mesh(parent: Node3D, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.set_surface_override_material(0, BARK)
	if m.get_surface_count() > 1:
		mi.set_surface_override_material(1, WOOD)
	parent.add_child(mi)
	return mi


func _build() -> void:
	_mesh(self, STUMP)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_pivot.position.y = CUT_H
	_pivot.rotation.x = LEANS[0]
	add_child(_pivot)
	_trunk = _mesh(_pivot, TRUNKS[0])
	# gốc + rễ: nón cụt thoải, đi bộ lên được
	var pts := PackedVector3Array()
	for i in 14:
		var d := Vector3(cos(TAU * i / 14.0), 0, sin(TAU * i / 14.0))
		pts.append(d * 2.2 + Vector3.DOWN * 0.1)
		pts.append(d * R_BASE + Vector3.UP * CUT_H)
	_hull(pts)
	_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R_BASE
	cyl.height = 5.0
	_shape.shape = cyl
	_shape.position = Vector3(0, CUT_H + 2.45, 0.42)
	_shape.rotation.x = LEANS[0]
	add_child(_shape)
	_build_moon()


func _hull(pts: PackedVector3Array) -> void:
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	add_child(cs)


## Vệt trăng rọi vào gốc cây + vũng sáng trên cỏ (tắt khi cây đã đổ)
func _build_moon() -> void:
	_moon = Node3D.new()
	_moon.name = "Moon"
	add_child(_moon)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 2.1
	tube.height = 7.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 20
	var m := ShaderMaterial.new()
	m.shader = SHAFT
	m.set_shader_parameter("color", Color(0.72, 0.85, 1.0))
	m.set_shader_parameter("strength", 2.2)
	var mi := MeshInstance3D.new()
	mi.mesh = tube
	mi.material_override = m
	mi.position = Vector3(0, 3.4, -0.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_highlight")
	mi.add_to_group("xray_ignore")
	_moon.add_child(mi)
	var q := PlaneMesh.new()
	q.size = Vector2(7.5, 7.5)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_texture = SUPPORT_FX.texture(&"dot")
	pm.albedo_color = Color(0.6, 0.75, 1.0, 0.75)
	pm.disable_receive_shadows = true
	var pool := MeshInstance3D.new()
	pool.mesh = q
	pool.material_override = pm
	pool.position = Vector3(0, 0.2, -0.8)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.add_to_group("no_highlight")
	pool.add_to_group("xray_ignore")
	_moon.add_child(pool)


func interact_weapon() -> StringName:
	return &"Sword"


func can_highlight() -> bool:
	return not _done


func highlight_point(_from: Vector3) -> Vector3:
	return global_position + Vector3.UP * 1.2


func on_tail_hit(from: Vector3, _from_echo := false) -> void:
	if _done:
		return
	if not WeaponGate.check(self, &"Sword", from):
		return
	_hits += 1
	var side := from - global_position
	side.y = 0.0
	var at := global_position + side.normalized() * 0.8 + Vector3.UP * 0.95
	SUPPORT_FX.burst(get_parent(), at, C_CHIP, 16, 4.0, 0.14)
	Sfx.play_3d(&"object_cut", global_position, 0.0, 0.08)
	if _tw:
		_tw.kill()
	if _hits >= hits_required:
		_done = true
		SaveManager.mark_cleared(self)
		remove_from_group("tail_hittable")
		_fall()
		return
	var k := clampi(_hits * TRUNKS.size() / hits_required, 0, TRUNKS.size() - 1)
	_trunk.mesh = TRUNKS[k]
	Sfx.play_3d(&"plank_creak_break", global_position, -6.0, 0.08, 0.75)
	_tw = create_tween()
	_tw.tween_property(_pivot, "rotation:x", LEANS[k] + 0.07, 0.09)
	_tw.tween_property(_pivot, "rotation:x", LEANS[k], 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _rest_angle() -> float:
	return PI * 0.5 - atan2(R_BASE - R_TOP, LENGTH)     # mặt trên nằm ngang


func _rest_pos() -> Vector3:
	return Vector3(0, TOP_Y - R_BASE, 0.7)


func _fall() -> void:
	# cây dài hơn khung hình: lia theo ngọn cây sang bờ bên kia để thấy cầu đã nối tới đâu
	CAMERA_FOCUS.show(self, to_global(Vector3(0, 0, LENGTH - 3.0)), 1.0)
	_shape.set_deferred("disabled", true)
	Sfx.play_3d(&"plank_creak_break", global_position, 1.0, 0.0, 0.6)
	_tw = create_tween()
	_tw.tween_property(_pivot, "rotation:x", 0.42, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tw.tween_property(_pivot, "rotation:x", _rest_angle(), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.parallel().tween_property(_pivot, "position", _rest_pos(), 0.3).set_delay(0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.tween_callback(_land)
	_tw.tween_property(_pivot, "position:y", _rest_pos().y + 0.09, 0.08)
	_tw.tween_property(_pivot, "position:y", _rest_pos().y, 0.12)
	var fade := create_tween()
	fade.tween_property(_moon, "scale", Vector3(0.01, 1, 0.01), 0.6)
	fade.tween_callback(_moon.hide)


func _land() -> void:
	_make_bridge()
	Sfx.play_3d(&"wood_break", to_global(Vector3(0, 0.5, LENGTH * 0.5)), 3.0, 0.0, 0.7)
	Sfx.play_3d(&"water_splash", to_global(Vector3(0, 0, LENGTH * 0.5)), 3.0, 0.0, 0.8)
	for z: float in [3.0, 5.0, 7.0, 9.0, 11.0, 13.0, 15.0, 16.8]:
		for s: float in [-0.9, 0.9]:
			SUPPORT_FX.burst(get_parent(), to_global(Vector3(s, 0.0, z)), C_WATER, 14, 5.0, 0.22)
	SUPPORT_FX.burst(get_parent(), to_global(Vector3(0, 0.4, LENGTH + 0.4)), C_DUST, 22, 4.0, 0.4)
	SUPPORT_FX.burst(get_parent(), to_global(Vector3(0, CUT_H, 0.6)), C_CHIP, 14, 3.5, 0.14)
	get_tree().call_group("player", "trigger_screen_shake", 0.28, 0.45)
	get_tree().call_group("firefly_guide", "on_step")
	felled.emit()
	# đổ đè quái
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and e.has_method("take_damage"):
			var lp: Vector3 = to_local((e as Node3D).global_position)
			if absf(lp.x) < 1.5 and lp.z > 0.0 and lp.z < LENGTH:
				e.call("take_damage", 40)


func _make_bridge() -> void:
	_trunk.mesh = TRUNKS[TRUNKS.size() - 1]
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(WALK_W, 0.6, LENGTH - 0.1)
	cs.shape = bs
	cs.position = Vector3(0, TOP_Y - 0.3, 0.5 + (LENGTH - 0.1) * 0.5)
	add_child(cs)
	# đầu bên kia: ụ đất, dốc thoải xuống bờ
	var ze := LENGTH + 0.35
	var md := _mesh(self, MOUND)
	md.position = Vector3(0, 0, ze + 0.1)
	var pts := PackedVector3Array()
	for x: float in [-1.0, 1.0]:
		pts.append(Vector3(x * 0.8, TOP_Y, ze - 0.4))
		pts.append(Vector3(x * 0.8, TOP_Y - 0.6, ze - 0.4))
		pts.append(Vector3(x * 0.8, TOP_Y, ze))
		pts.append(Vector3(x * 1.2, -0.1, ze + 1.75))
	_hull(pts)
