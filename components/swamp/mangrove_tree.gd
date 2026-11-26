@tool
class_name MangroveTree
extends StaticBody3D

## Cây đước khổng lồ giữa giếng nước (câu đố "căn tầm"): thân tròn bán kính `trunk_r` từ đáy lên `canopy_y` (gốc node ở
## mặt nước Thấp, y = 0 thế giới), tán là sàn tròn bán kính `canopy_r` có va chạm, mặt sàn ở `canopy_y`. Rễ chống tỏa
## quanh gốc (chỉ hình). Cành thấp `branch` nằm gấp trong tán; mọi mắt van `eyes` (WaterLever mode "mark") sáng → cành
## hạ xuống `branch_y` (bậc nhảy từ bè lên tán khi nước Cao).

@export var trunk_r := 1.6:
	set(v):
		trunk_r = v
		_rebuild()
@export var canopy_y := 8.0:
	set(v):
		canopy_y = v
		_rebuild()
@export var canopy_r := 3.6:
	set(v):
		canopy_r = v
		_rebuild()
@export var branch_y := 6.2
@export var branch_at := Vector2(2.4, 1.8)
@export var eyes: Array[NodePath] = []

var branch_down := false
var _branch: Node3D
var _branch_cs: CollisionShape3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or branch_down or eyes.is_empty() or _branch == null:
		return
	for e in eyes:
		var n := get_node_or_null(e)
		if n == null or not bool(n.get("lit")):
			return
	lower_branch()


func lower_branch() -> void:
	if branch_down:
		return
	branch_down = true
	_branch_cs.disabled = false
	var tw := create_tween()
	tw.tween_property(_branch, "position:y", branch_y - 0.15, 1.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_branch_cs, "position:y", branch_y - 0.15, 1.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	get_tree().call_group("hud", "flash_message", "Cành đước hạ xuống!", 2.0)
	CameraFocus.show(self, global_position + Vector3(0, canopy_y, 0), 1.4)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var bark := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		bark.albedo_texture = tex
		bark.uv1_triplanar = true
		bark.uv1_scale = Vector3.ONE * 0.4
	bark.albedo_color = Color(0.52, 0.42, 0.32)
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.3, 0.42, 0.2)
	leaf.roughness = 1.0
	var bottom := -2.0
	var h := canopy_y - bottom
	_cyl(trunk_r, trunk_r * 1.25, h, Vector3(0, bottom + h * 0.5, 0), bark, true)
	# rễ chống
	for i in 8:
		var a := i * TAU / 8.0 + 0.3
		var r := MeshInstance3D.new()
		r.set_meta("gen", true)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.18
		cm.bottom_radius = 0.28
		cm.height = 4.2
		r.mesh = cm
		r.material_override = bark
		r.position = Vector3(cos(a) * (trunk_r + 1.0), 0.6, sin(a) * (trunk_r + 1.0))
		r.rotation = Vector3(sin(a) * 0.55, 0, -cos(a) * 0.55)
		add_child(r)
	# sàn tán (mặt trên ở canopy_y)
	_cyl(canopy_r, canopy_r, 0.5, Vector3(0, canopy_y - 0.25, 0), bark, true)
	for i in 9:
		var a := i * TAU / 9.0
		var m := MeshInstance3D.new()
		m.set_meta("gen", true)
		var sm := SphereMesh.new()
		sm.radius = 2.4
		sm.height = 2.6
		m.mesh = sm
		m.material_override = leaf
		m.position = Vector3(cos(a) * (canopy_r + 0.8), canopy_y + 1.6 + 0.4 * sin(i * 1.7), sin(a) * (canopy_r + 0.8)) if i < 8 else Vector3(0, canopy_y + 4.2, -1.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	# cành thấp (gấp trong tán – hạ xuống khi mọi mắt sáng)
	_branch = Node3D.new()
	_branch.set_meta("gen", true)
	_branch.position = Vector3(branch_at.x, branch_y - 0.15 if branch_down else canopy_y + 0.6, branch_at.y)
	add_child(_branch)
	var bm := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(2.6, 0.3, 2.4)
	bm.mesh = bx
	bm.material_override = bark
	_branch.add_child(bm)
	for k in 3:
		var lf := MeshInstance3D.new()
		var lsm := SphereMesh.new()
		lsm.radius = 0.7
		lsm.height = 0.5
		lf.mesh = lsm
		lf.material_override = leaf
		lf.position = Vector3(-0.9 + k * 0.9, -0.2, 1.0)
		_branch.add_child(lf)
	_branch_cs = CollisionShape3D.new()
	_branch_cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.6, 0.3, 2.4)
	_branch_cs.shape = bs
	_branch_cs.position = _branch.position
	_branch_cs.disabled = not branch_down
	add_child(_branch_cs)


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, col: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		cs.set_meta("gen", true)
		var c := CylinderShape3D.new()
		c.radius = maxf(r_top, r_bot)
		c.height = h
		cs.shape = c
		cs.position = pos
		add_child(cs)
