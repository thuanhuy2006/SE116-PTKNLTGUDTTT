class_name DrainDebris
extends StaticBody3D

## Cửa xả trên vành chảo bùn (đảo ②): miệng cống đá cổ cắm vào gò bờ (`assets/models/swamp/props/culvert.tscn` –
## `tools/swamp_culvert_builder.gd`; song chắn gỗ trong lòng vòm) bị **đống rác kẹt trước miệng cống**: khúc gỗ nằm
## ngang chồng lên nhau, ván gãy, bó lau, lá súng – nửa chìm, buộc dây vào 2 vòng sắt trên tường đầu (nút dây sáng).
## Bắn (Súng) hoặc chém trúng → dây đứt, rác dạt ra giữa ao rồi chìm, nước bị hút vào cống (xoáy) và cửa thoát phía
## ngoài bờ đổ thành thác (`is_on`); trước đó cửa thoát chỉ rỉ một dòng mảnh.
## Gốc node = giữa mặt miệng cống, ngang mực nước Vừa; trục +z cục bộ = vào lòng cống (hướng ra ngoài chảo).
## Group `tail_hittable` + `gun_target` (Súng ưu tiên nhắm trong nón ±`aim_cone()` khi chưa thông). Sàn đá trên nóc
## cống có va chạm riêng (node `Deck` – đi qua được, bắn trúng không tính).

signal cleared

const CULVERT := "res://assets/models/swamp/props/culvert.tscn"
const FALL_SCENE := "res://entities/objects/water/flow_waterfall.tscn"
const FALL_COLORS := {"color_deep": Color(0.2, 0.25, 0.16), "color_mid": Color(0.34, 0.4, 0.27),
	"color_light": Color(0.74, 0.78, 0.62), "color_foam": Color(0.92, 0.94, 0.86)}

## cỡ miệng cống (đơn vị gốc của SwampCulvertBuilder)
@export var culvert_scale := 0.75
## chỗ cửa thoát phía ngoài bờ (cục bộ – mặt đất mép bờ cao); ZERO = không có
@export var outlet := Vector3.ZERO
## mực đáy chỗ thác cửa thoát đổ xuống (cục bộ, y)
@export var outlet_floor := -2.0

var is_on := false
## Thông sẵn từ lượt chơi trước (chơi tiếp từ checkpoint) – DrainSet không báo HUD
var restored := false
var _debris: Node3D
var _ropes: Array[Node3D] = []
var _knot: MeshInstance3D
var _knot_mat: StandardMaterial3D
var _swirl: MeshInstance3D
var _fall: Node3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("tail_hittable")
	add_to_group("gun_target")
	var s := culvert_scale
	var ps := load(CULVERT) as PackedScene
	if ps:
		var c: Node3D = ps.instantiate()
		c.scale = Vector3.ONE * s
		add_child(c)
	var mouth := SwampShapes.CULVERT_R * s
	var side := (SwampShapes.CULVERT_R + SwampShapes.CULVERT_RING) * s
	var wood := _forest_wood()
	var dark := _flat(Color(0.18, 0.17, 0.15))
	# vòng sắt 2 bên miệng cống (buộc dây)
	var rings: Array[Vector3] = []
	for sd: float in [-1.0, 1.0]:
		var rp := Vector3(sd * (side + 0.12), 0.75, -0.42)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.06
		tm.outer_radius = 0.12
		ring.mesh = tm
		ring.material_override = dark
		ring.position = rp
		ring.rotation.x = PI * 0.5
		add_child(ring)
		rings.append(rp)
	# đống rác kẹt TRƯỚC miệng cống (phía ao), nửa chìm
	_debris = Node3D.new()
	_debris.name = "Debris"
	add_child(_debris)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var logs := [[0.05, -0.55, 2.5, 0.19], [0.36, -0.7, 2.2, 0.16], [0.62, -0.58, 1.9, 0.14], [0.12, -1.05, 1.7, 0.15]]
	for i in logs.size():
		var lg: Array = logs[i]
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(lg[3]) * rng.randf_range(0.85, 1.0)
		cm.bottom_radius = float(lg[3])
		cm.height = float(lg[2])
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = wood
		mi.rotation = Vector3(0.0, rng.randf_range(-0.18, 0.18), PI * 0.5 + rng.randf_range(-0.1, 0.1))
		mi.position = Vector3(rng.randf_range(-0.2, 0.2), float(lg[0]), float(lg[1]))
		_debris.add_child(mi)
	# khúc gỗ chống chéo vào tường
	var lean := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = 0.09
	lc.bottom_radius = 0.13
	lc.height = 2.1
	lc.radial_segments = 8
	lean.mesh = lc
	lean.material_override = wood
	lean.position = Vector3(0.55, 0.55, -0.62)
	lean.rotation = Vector3(-0.35, 0.0, 0.75)
	_debris.add_child(lean)
	# ván gãy (gói ván mục) dựng nghiêng
	var pm := SwampPlankKit.material()
	for k in 2:
		var mesh := SwampPlankKit.mesh("plank_06" if k == 0 else "plank_03")
		if mesh == null:
			break
		var pl := MeshInstance3D.new()
		pl.mesh = mesh
		pl.material_override = pm
		var ab := mesh.get_aabb()
		pl.scale = Vector3(0.32 / maxf(ab.size.x, 0.01), 0.07 / maxf(ab.size.y, 0.01), 1.4 / maxf(ab.size.z, 0.01))
		pl.position = Vector3(-0.55 + k * 1.0, 0.45, -0.95 + k * 0.15)
		pl.rotation = Vector3(-1.05 + k * 0.2, 0.5 - k * 1.1, 0.15)
		_debris.add_child(pl)
	# bó lau mắc giữa các khúc gỗ
	var reed := _flat(Color(0.55, 0.5, 0.3))
	for k in 9:
		var r := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.015
		cm.bottom_radius = 0.035
		cm.height = rng.randf_range(0.9, 1.4)
		cm.radial_segments = 5
		r.mesh = cm
		r.material_override = reed
		r.position = Vector3(-0.9 + k * 0.22 + rng.randf_range(-0.05, 0.05), 0.45, -0.95 + rng.randf_range(-0.1, 0.1))
		r.rotation = Vector3(rng.randf_range(-0.4, 0.2), 0.0, rng.randf_range(-0.6, 0.6))
		_debris.add_child(r)
	# lá súng dạt vào đống rác
	var lily := load("res://assets/models/jungle/flora/lily.tscn") as PackedScene
	if lily:
		for k in 4:
			var l: Node3D = lily.instantiate()
			l.position = Vector3(rng.randf_range(-1.1, 1.1), 0.03, rng.randf_range(-1.6, -1.1))
			l.rotation.y = rng.randf() * TAU
			l.scale = Vector3.ONE * rng.randf_range(0.7, 1.1)
			_debris.add_child(l)
	# nút dây sáng giữa đống rác + 2 dây kéo về 2 vòng sắt
	_knot_mat = StandardMaterial3D.new()
	_knot_mat.albedo_color = Color(0.85, 0.7, 0.4)
	_knot_mat.emission_enabled = true
	_knot_mat.emission = Color(1.0, 0.75, 0.3)
	_knot_mat.emission_energy_multiplier = 1.2
	_knot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	_knot.mesh = sm
	_knot.material_override = _knot_mat
	var kp := Vector3(0, 0.85, -0.95)
	_knot.position = kp
	_debris.add_child(_knot)
	var rope_mat := _flat(Color(0.62, 0.52, 0.34))
	for rp in rings:
		var rope := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, kp.distance_to(rp))
		rope.mesh = bm
		rope.material_override = rope_mat
		rope.transform = Transform3D(Basis.looking_at(rp - kp), (kp + rp) * 0.5)
		add_child(rope)
		_ropes.append(rope)
	# va chạm đống rác (đạn bay ngang trúng, chắn miệng cống)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	# cao tới trên nóc cống: đứng trên sàn đá / gò cạnh lạch bắn xuống (đạn bay ngang tầm Foxy) vẫn trúng
	bs.size = Vector3(2.6, 3.4, 1.4)
	cs.shape = bs
	cs.position = Vector3(0, 1.3, -0.85)
	cs.name = "DebrisShape"
	add_child(cs)
	# sàn đá lát trên nóc cống: va chạm riêng (đất dưới nóc bị khoét thấp – xem SwampBuilder._apply_drain_berms)
	var deck := StaticBody3D.new()
	deck.name = "Deck"
	deck.collision_layer = 1
	deck.collision_mask = 0
	add_child(deck)
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	var top := (SwampShapes.CULVERT_WALL_TOP - 0.16) * s
	var plen := SwampShapes.CULVERT_PAVE_LEN * s
	dbs.size = Vector3(SwampShapes.CULVERT_PAVE_W * 2.0 * s, 1.2, plen + 0.3)
	dcs.shape = dbs
	dcs.position = Vector3(0, top - 0.6, plen * 0.5)
	deck.add_child(dcs)
	# xoáy nước trước miệng cống (hiện khi thông – nước bị hút vào cống)
	_swirl = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.45
	tor.outer_radius = 1.05
	tor.rings = 24
	_swirl.mesh = tor
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.72, 0.8, 0.7, 0.35)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swirl.material_override = wm
	_swirl.scale = Vector3(1, 0.04, 1)
	_swirl.position = Vector3(0, 0.03, -1.1)
	_swirl.visible = false
	add_child(_swirl)
	_build_outlet()
	_set_fall(false)
	if mouth <= 0.0:
		push_warning("DrainDebris: cỡ cống không hợp lệ")
	if _was_cleared(self):
		restored = true
		clear.call_deferred()


## cửa thoát nhỏ phía ngoài bờ cao (cống đá thu nhỏ, quay ra ngoài, không song) + thác đổ xuống
func _build_outlet() -> void:
	if outlet == Vector3.ZERO:
		return
	var o := Node3D.new()
	o.name = "Outlet"
	var os := 0.42
	# gốc = mực nước trong cống, mặt cửa ngang vách bờ ngoài (SwampBuilder dò sẵn); đỉnh tường ≈ mặt bờ
	o.position = outlet
	o.rotation.y = PI
	add_child(o)
	var ps := load(CULVERT) as PackedScene
	if ps:
		var c: Node3D = ps.instantiate()
		c.scale = Vector3.ONE * os
		o.add_child(c)
		var g := c.get_node_or_null("Grate") as Node3D
		if g:
			g.visible = false
	var wf: Node3D = (load(FALL_SCENE) as PackedScene).instantiate()
	o.add_child(wf)
	# thác chảy theo +z cục bộ của nó: quay 180° để đổ ra phía ngoài bờ
	wf.rotation.y = PI
	wf.position = Vector3(0, 0.05, -0.15)
	wf.set("height", maxf(o.position.y - outlet_floor, 0.8))
	wf.set("lip_length", 0.25)
	wf.set("bend_radius", 0.25)
	wf.set("flow_speed", 2.0)
	wf.set("pool_spread", 1.2)
	wf.set("splash_enabled", false)
	for mi in wf.find_children("*", "MeshInstance3D", true, false):
		var mm := (mi as MeshInstance3D).mesh
		var sm := (mm.surface_get_material(0) if mm else null) as ShaderMaterial
		if sm:
			for key in FALL_COLORS:
				sm.set_shader_parameter(key, FALL_COLORS[key])
	_fall = wf


## thác cửa thoát: rỉ một dòng mảnh khi còn tắc, đổ rộng khi thông
func _set_fall(open: bool) -> void:
	if _fall == null:
		return
	_fall.set("width", 0.75 if open else 0.14)
	_fall.set("splash_enabled", open)


func _forest_wood() -> Material:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/wood.gdshader")
	m.set_shader_parameter(&"wood_texture", load("res://assets/textures/wood_texture.png"))
	m.set_shader_parameter(&"uv_scale", Vector2(1.0, 1.0))
	m.set_shader_parameter(&"rotate_uv_90", true)
	m.set_shader_parameter(&"simplify_blur", 1.5)
	m.set_shader_parameter(&"saturation", 0.6)
	m.set_shader_parameter(&"brightness", 0.7)
	return m


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m


func _process(delta: float) -> void:
	_t += delta
	if not is_on and _knot_mat:
		_knot_mat.emission_energy_multiplier = 0.8 + 0.8 * (0.5 + 0.5 * sin(_t * 4.0))
	if _swirl.visible:
		_swirl.rotation.y -= delta * 3.0


func clear() -> void:
	if is_on:
		return
	is_on = true
	_remember_cleared()
	remove_from_group("gun_target")
	remove_from_group("tail_hittable")
	(get_node("DebrisShape") as CollisionShape3D).set_deferred("disabled", true)
	_knot.visible = false
	for r in _ropes:
		r.visible = false
	# dây đứt → rác dạt ra giữa ao, xoay, rồi chìm
	var tw := create_tween()
	tw.tween_property(_debris, "position", _debris.position + Vector3(0.3, 0.05, -3.2), 1.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_debris, "rotation:y", 0.7, 1.6)
	tw.tween_property(_debris, "position:y", -1.4, 1.0)
	tw.tween_callback(_debris.hide)
	_swirl.visible = true
	_set_fall(true)
	cleared.emit()


func on_shot(_impact: Vector3) -> void:
	clear()


func on_tail_hit(_from: Vector3, _echo := false) -> void:
	clear()


## InteractHighlight: chỉ sáng viền đống rác (không sáng cả miệng cống)
func highlight_root() -> Node:
	return _debris


func is_aimable() -> bool:
	return not is_on


func aim_cone() -> float:
	return 25.0


## SaveManager lúc chạy (không gọi thẳng tên autoload: test `--script` biên dịch trước khi autoload đăng ký)
func _was_cleared(n: Node) -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	return sm != null and bool(sm.call("is_cleared", n))


func _remember_cleared() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		sm.call("mark_cleared", self)
