@tool
class_name RopePost
extends StaticBody3D

## Cọc dây buộc – chém hoặc bắn trúng thì dây đứt (`is_on` = true, signal `cut`), lia camera tới `focus` (nếu có):
## - `kind` "moor": cọc gỗ trên bờ, dây thừng căng tới vật `rope_to` (bè buộc – FloatingProp có `route_source` = cọc này
##   không chạy được tới khi dây đứt).
## - `kind` "jam": bè gỗ ùn chắn đầu lạch – đống khúc gỗ chất chéo buộc dây, rộng `jam_width` m (trục x cục bộ); dây
##   đứt thì các khúc gỗ đổ tung, trôi đi rồi chìm (gỗ trôi trên sông có `route_source` = đống này bắt đầu trôi xuống).
## Thân cao `hit_height` m để đạn Súng (bay ngang tầm Foxy) trúng ở mọi mực nước. Gốc node ở mặt đất / đáy.

signal cut

@export_enum("moor", "jam") var kind := "moor":
	set(v):
		kind = v
		_rebuild()
@export var rope_to: NodePath
@export var jam_width := 18.0:
	set(v):
		jam_width = v
		_rebuild()
@export var hit_height := 7.0
@export var focus := Vector3.ZERO

var is_on := false
var _rope: MeshInstance3D
var _logs: Array[Node3D] = []
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if not Engine.is_editor_hint():
		add_to_group("tail_hittable")
		add_to_group("gun_target")
	_rebuild()


func is_aimable() -> bool:
	return not is_on


func aim_cone() -> float:
	return 30.0


func can_highlight() -> bool:
	return not is_on


func on_tail_hit(_from: Vector3, _from_echo := false) -> void:
	cut_rope()


func on_shot(_impact: Vector3) -> void:
	cut_rope()


func cut_rope() -> void:
	if is_on:
		return
	is_on = true
	if _rope:
		_rope.visible = false
	remove_from_group("gun_target")
	remove_from_group("tail_hittable")
	if kind == "jam":
		if _shape:
			_shape.disabled = true
		var i := 0
		for lg in _logs:
			i += 1
			var tw := lg.create_tween()
			var drift := Vector3(randf_range(-2.0, 2.0), -2.5, 4.0 + i * 0.8)
			tw.tween_property(lg, "position", lg.position + drift, 2.2).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(lg, "rotation:y", lg.rotation.y + randf_range(-0.8, 0.8), 2.2)
			tw.tween_callback(lg.hide)
		get_tree().call_group("hud", "flash_message", "Bè gỗ ùn vỡ – gỗ bắt đầu trôi xuống!", 2.2)
	else:
		get_tree().call_group("hud", "flash_message", "Dây buộc bè đã đứt!", 1.8)
	if focus != Vector3.ZERO and not Engine.is_editor_hint():
		CameraFocus.show(self, focus, 1.4)
	cut.emit()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or kind != "moor" or is_on or _rope == null:
		return
	var t := get_node_or_null(rope_to) as Node3D
	if t == null:
		_rope.visible = false
		return
	var a := global_position + Vector3(0, 1.1, 0)
	var b := t.global_position + Vector3(0, 0.25, 0)
	var d := b - a
	if d.length() < 0.1:
		return
	_rope.visible = true
	_rope.global_position = (a + b) * 0.5
	_rope.global_basis = Basis.looking_at(d.normalized(), Vector3.UP).scaled(Vector3(1, 1, d.length()))


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	_logs.clear()
	var wood := _bark(Color(0.5, 0.38, 0.26))
	var ropem := StandardMaterial3D.new()
	ropem.albedo_color = Color(0.78, 0.66, 0.42)
	ropem.emission_enabled = true
	ropem.emission = Color(0.5, 0.42, 0.25)
	ropem.emission_energy_multiplier = 0.4
	_shape = CollisionShape3D.new()
	_shape.set_meta("gen", true)
	var bs := BoxShape3D.new()
	if kind == "jam":
		bs.size = Vector3(jam_width, hit_height, 2.4)
	else:
		bs.size = Vector3(0.8, hit_height, 0.8)
	_shape.shape = bs
	_shape.position.y = hit_height * 0.5 - 1.0
	add_child(_shape)
	if kind == "jam":
		# khúc gỗ chất chéo thành đống chắn lạch
		var n := int(jam_width / 2.2)
		for i in n:
			for layer in 2:
				var lg := MeshInstance3D.new()
				lg.set_meta("gen", true)
				var cm := CylinderMesh.new()
				cm.top_radius = 0.42
				cm.bottom_radius = 0.48
				cm.height = 5.5
				cm.radial_segments = 10
				lg.mesh = cm
				lg.material_override = wood
				lg.rotation = Vector3(PI * 0.5, 0, 0)
				lg.rotation.y = randf_range(-0.6, 0.6)
				lg.position = Vector3(-jam_width * 0.5 + 1.1 + i * 2.2 + layer * 0.9, 0.4 + layer * 0.75, randf_range(-0.4, 0.4))
				add_child(lg)
				_logs.append(lg)
		# dây quấn ngang cả đống, buộc 2 cọc hai đầu
		_rope = MeshInstance3D.new()
		_rope.set_meta("gen", true)
		var rm := BoxMesh.new()
		rm.size = Vector3(jam_width + 1.0, 0.12, 0.12)
		_rope.mesh = rm
		_rope.material_override = ropem
		_rope.position = Vector3(0, 1.4, 0.6)
		add_child(_rope)
		for sx in [-1.0, 1.0]:
			var p := MeshInstance3D.new()
			p.set_meta("gen", true)
			var pm := BoxMesh.new()
			pm.size = Vector3(0.3, 3.4, 0.3)
			p.mesh = pm
			p.material_override = wood
			p.position = Vector3(sx * (jam_width * 0.5 + 0.5), 1.0, 0.6)
			add_child(p)
	else:
		var post := MeshInstance3D.new()
		post.set_meta("gen", true)
		var pm := CylinderMesh.new()
		pm.top_radius = 0.18
		pm.bottom_radius = 0.22
		pm.height = 1.5
		post.mesh = pm
		post.material_override = wood
		post.position.y = 0.75
		add_child(post)
		for k in 3:
			var wrap := MeshInstance3D.new()
			wrap.set_meta("gen", true)
			var wm := CylinderMesh.new()
			wm.top_radius = 0.24
			wm.bottom_radius = 0.24
			wm.height = 0.07
			wrap.mesh = wm
			wrap.material_override = ropem
			wrap.position.y = 0.9 + k * 0.12
			add_child(wrap)
		_rope = MeshInstance3D.new()
		_rope.set_meta("gen", true)
		var rm := BoxMesh.new()
		rm.size = Vector3(0.08, 0.08, 1.0)
		_rope.mesh = rm
		_rope.material_override = ropem
		_rope.top_level = true
		add_child(_rope)


## Gỗ mục (texture ván – components/swamp/swamp_plank_kit.gd); chưa bake thì vỏ cây sơn tay như cũ
func _bark(tint: Color) -> StandardMaterial3D:
	if ResourceLoader.exists(SwampPlankKit.DIR + "planks_wood_tile.png"):
		return SwampPlankKit.wood_material(tint).duplicate() as StandardMaterial3D
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
	m.albedo_color = tint
	m.roughness = 0.95
	return m
