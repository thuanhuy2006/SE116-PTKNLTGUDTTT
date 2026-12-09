@tool
class_name MountainForgeRuinProp
extends StaticBody3D

## Đồ trang trí xưởng rèn cổ đổ nát quanh sân Ấn 3 (Tiền Sảnh Đỉnh, map Núi). Dựng hình bằng khối cơ bản lúc
## `_ready` (cả trong editor – `@tool`), không lưu lưới vào scene: sắt rỉ sẫm, đá ám khói, gỗ cháy sém, vải đỏ
## rách; máng xỉ có xỉ nguội phát sáng đỏ rất mờ. Gốc = chân giữa vật trên mặt đất, mặt trước quay +Z cục bộ.
## Vật thấp (đe, ống thổi, máng xỉ, lò than) có hộp va chạm thấp; vật cao mảnh (cờ, cột xích, giá vũ khí) đặt ở
## mép Bắc sân, không va chạm. Nhóm `xray_ignore` (camera không làm mờ).

const STONE_TEX := preload("res://assets/textures/mountain/cooled_basalt_albedo.png")
const WOOD_TEX := preload("res://assets/textures/wood_texture.png")

const IRON := Color(0.2, 0.17, 0.15)
const RUST := Color(0.36, 0.18, 0.09)
const STONE := Color(0.42, 0.39, 0.37)
const SOOT := Color(0.16, 0.15, 0.15)
const WOOD := Color(0.3, 0.2, 0.13)
const CHAR := Color(0.1, 0.08, 0.07)
const LEATHER := Color(0.26, 0.15, 0.09)
const CLOTH := Color(0.55, 0.08, 0.06)
const GOLD := Color(0.62, 0.48, 0.2)
const ASH := Color(0.22, 0.21, 0.2)
const SLAG := Color(0.14, 0.1, 0.1)
const SLAG_GLOW := Color(1.0, 0.25, 0.05)
## Phát sáng của xỉ nguội – rất mờ
const SLAG_GLOW_ENERGY := 0.35

## Kiểu vật. Đổi trong editor → dựng lại hình.
@export_enum("anvil", "bellows", "weapon_rack", "chain_post", "banner", "slag_trough", "cold_hearth") var kind := "anvil":
	set(v):
		kind = v
		if is_inside_tree():
			_build()

var _mats := {}


func _init() -> void:
	# Builder Núi (chưa vào cây) nhận ra vật này để đồ trang trí rải ngẫu nhiên tránh ra.
	add_to_group(&"forge_ruin")


func _ready() -> void:
	add_to_group(&"xray_ignore")
	_build()


## Kiểu vật có hộp va chạm thấp (vật cao mảnh thì không).
static func has_collision(k: String) -> bool:
	return k in ["anvil", "bellows", "slag_trough", "cold_hearth"]


func _build() -> void:
	for c in get_children():
		if c.name == "Visual" or c.name == "Col":
			remove_child(c)
			c.free()
	var vis := Node3D.new()
	vis.name = "Visual"
	add_child(vis)
	match kind:
		"anvil":
			_anvil(vis)
		"bellows":
			_bellows(vis)
		"weapon_rack":
			_weapon_rack(vis)
		"chain_post":
			_chain_post(vis)
		"banner":
			_banner(vis)
		"slag_trough":
			_slag_trough(vis)
		"cold_hearth":
			_cold_hearth(vis)


# =====================================================================
# Các kiểu vật
# =====================================================================

## Đe sắt rỉ trên khối đá ám khói, búa rèn gãy cán dựa bên cạnh.
func _anvil(v: Node3D) -> void:
	_box(v, Vector3(0.95, 0.55, 0.75), Vector3(0, 0.275, 0), _stone(SOOT))
	_box(v, Vector3(0.6, 0.12, 0.5), Vector3(0, 0.6, 0), _iron(IRON))
	_box(v, Vector3(0.34, 0.24, 0.26), Vector3(0, 0.78, 0), _iron(IRON))
	_box(v, Vector3(0.95, 0.2, 0.36), Vector3(-0.05, 0.99, 0), _iron(RUST.lerp(IRON, 0.55)))
	var horn := _cyl(v, 0.02, 0.15, 0.5, Vector3(0.65, 1.0, 0), _iron(IRON))
	horn.rotation.z = -PI * 0.5
	# búa gãy cán dựa vào khối đá
	var head := _box(v, Vector3(0.18, 0.14, 0.14), Vector3(0.32, 0.12, 0.5), _iron(RUST))
	head.rotation.y = 0.5
	var handle := _box(v, Vector3(0.05, 0.05, 0.5), Vector3(0.18, 0.06, 0.72), _wood(CHAR))
	handle.rotation.y = 0.5
	_col(Vector3(1.1, 0.95, 0.8), Vector3(0, 0.475, 0))


## Ống thổi bễ gãy: khung gỗ cháy, 2 tấm ván (tấm trên bung lệch), túi da rách, vòi sắt.
func _bellows(v: Node3D) -> void:
	for x in [-0.6, 0.6]:
		_box(v, Vector3(0.1, 0.35, 0.1), Vector3(x, 0.175, -0.25), _wood(CHAR))
		_box(v, Vector3(0.1, 0.35, 0.1), Vector3(x, 0.175, 0.25), _wood(CHAR))
	_box(v, Vector3(1.4, 0.08, 0.7), Vector3(0, 0.38, 0), _wood(WOOD))
	_box(v, Vector3(1.0, 0.22, 0.6), Vector3(0.05, 0.53, 0), _mat_plain("leather", LEATHER, 0.95))
	var top := _box(v, Vector3(1.3, 0.07, 0.66), Vector3(0.1, 0.78, 0.04), _wood(WOOD))
	top.rotation = Vector3(0.08, 0.15, -0.32)
	var nozzle := _cyl(v, 0.05, 0.1, 0.55, Vector3(-0.92, 0.42, 0), _iron(RUST))
	nozzle.rotation.z = PI * 0.5
	_box(v, Vector3(0.08, 0.05, 0.5), Vector3(0.95, 0.75, 0.0), _wood(CHAR))
	_col(Vector3(1.7, 0.85, 0.8), Vector3(0, 0.425, 0))


## Giá vũ khí gỗ cháy sém: 2 cột + 2 xà, 3 kiếm gỉ dựng + 1 rìu cán dài, 1 kiếm rơi dưới đất.
func _weapon_rack(v: Node3D) -> void:
	for x in [-0.95, 0.95]:
		_box(v, Vector3(0.13, 1.75, 0.13), Vector3(x, 0.875, 0), _wood(CHAR))
		_box(v, Vector3(0.18, 0.08, 0.5), Vector3(x, 0.04, 0), _wood(CHAR))
	_box(v, Vector3(2.1, 0.1, 0.12), Vector3(0, 1.55, 0), _wood(WOOD))
	var low := _box(v, Vector3(2.0, 0.08, 0.1), Vector3(0, 0.45, 0.06), _wood(WOOD))
	low.rotation.z = 0.06 # xà dưới cong vênh
	for i in 3:
		var x := -0.55 + 0.45 * float(i)
		_sword(v, Vector3(x, 0.08, 0.1), Vector3(-0.14, 0, 0.04 * float(i - 1)), 1.25)
	# rìu cán dài dựa chéo
	var pole := _box(v, Vector3(0.06, 1.9, 0.06), Vector3(0.62, 0.95, 0.12), _wood(WOOD))
	pole.rotation = Vector3(-0.12, 0, -0.18)
	var axe := _box(v, Vector3(0.36, 0.3, 0.04), Vector3(0.82, 1.72, 0.0), _iron(RUST))
	axe.rotation = Vector3(-0.12, 0, -0.18)
	# kiếm rơi dưới đất
	var fallen := _sword(v, Vector3(-0.3, 0.03, 0.55), Vector3(PI * 0.5, 0.7, 0), 1.1)
	fallen.position.y = 0.04


## Cột xích: trụ đá ám khói có đai sắt, cần treo, 2 sợi xích rủ (1 sợi đứt nằm dưới đất), móc sắt.
func _chain_post(v: Node3D) -> void:
	_box(v, Vector3(0.55, 0.3, 0.55), Vector3(0, 0.15, 0), _stone(SOOT))
	_box(v, Vector3(0.36, 2.6, 0.36), Vector3(0, 1.45, 0), _stone(STONE))
	for y in [0.9, 1.9]:
		_box(v, Vector3(0.42, 0.1, 0.42), Vector3(0, y, 0), _iron(RUST))
	_box(v, Vector3(1.4, 0.14, 0.16), Vector3(0.55, 2.62, 0), _iron(IRON))
	_chain(v, Vector3(1.05, 2.55, 0), 9)
	_chain(v, Vector3(0.45, 2.55, 0), 5)
	var hook := _torus(v, 0.09, 0.13, Vector3(0.45, 2.55 - 5 * 0.15 - 0.05, 0), _iron(RUST))
	hook.rotation.x = PI * 0.5
	# đoạn xích đứt nằm dưới đất
	for i in 6:
		var link := _torus(v, 0.05, 0.08, Vector3(0.6 + 0.14 * float(i), 0.04, 0.45 + 0.05 * sin(float(i))), _iron(RUST))
		link.rotation = Vector3(0, float(i) * 1.1, PI * 0.5 * float(i % 2))


## Cờ rách: cán sắt + xà ngang, tấm vải đỏ rách nhiều dải dài ngắn khác nhau, hình thoi vàng sẫm, ngọn cán gãy.
func _banner(v: Node3D) -> void:
	_box(v, Vector3(0.45, 0.25, 0.45), Vector3(0, 0.125, 0), _stone(SOOT))
	_box(v, Vector3(0.1, 3.4, 0.1), Vector3(0, 1.95, 0), _iron(IRON))
	_box(v, Vector3(1.3, 0.07, 0.07), Vector3(0, 3.45, 0.06), _iron(IRON))
	var cloth := _mat_plain("cloth", CLOTH, 0.9)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var strips := [1.85, 1.35, 1.7, 1.05, 1.55]
	var w := 1.15 / float(strips.size())
	for i in strips.size():
		var h := float(strips[i])
		var s := _box(v, Vector3(w * 0.96, h, 0.02), Vector3(-0.575 + w * (float(i) + 0.5), 3.42 - h * 0.5, 0.08), cloth)
		s.rotation = Vector3(0.04 * float(i % 2), 0, 0.03 * float(i - 2))
	var emblem := _box(v, Vector3(0.34, 0.34, 0.025), Vector3(0, 2.85, 0.1), _mat_plain("gold", GOLD, 0.6))
	emblem.rotation.z = PI * 0.25
	var tip := _box(v, Vector3(0.08, 0.5, 0.08), Vector3(0.25, 3.75, 0), _iron(RUST))
	tip.rotation.z = -0.6


## Máng xỉ đá ám khói đầy xỉ nguội, kẽ xỉ còn le lói đỏ rất mờ.
func _slag_trough(v: Node3D) -> void:
	var s := _stone(SOOT)
	_box(v, Vector3(2.2, 0.12, 0.8), Vector3(0, 0.06, 0), s)
	_box(v, Vector3(2.2, 0.45, 0.14), Vector3(0, 0.29, -0.33), s)
	_box(v, Vector3(2.2, 0.45, 0.14), Vector3(0, 0.29, 0.33), s)
	_box(v, Vector3(0.14, 0.45, 0.8), Vector3(-1.03, 0.29, 0), s)
	var broken := _box(v, Vector3(0.14, 0.3, 0.8), Vector3(1.03, 0.2, 0), s) # đầu máng vỡ thấp
	broken.rotation.z = 0.12
	var glow := StandardMaterial3D.new()
	glow.albedo_color = SLAG_GLOW * 0.5
	glow.emission_enabled = true
	glow.emission = SLAG_GLOW
	glow.emission_energy_multiplier = SLAG_GLOW_ENERGY
	_box(v, Vector3(1.9, 0.05, 0.5), Vector3(0, 0.33, 0), glow)
	var slag := _mat_plain("slag", SLAG, 0.95)
	var lumps := [Vector3(-0.7, 0.38, -0.05), Vector3(-0.25, 0.4, 0.1), Vector3(0.2, 0.37, -0.12),
		Vector3(0.6, 0.39, 0.08), Vector3(0.0, 0.41, -0.02), Vector3(-0.5, 0.36, 0.14), Vector3(0.85, 0.35, -0.1)]
	for i in lumps.size():
		var b := _box(v, Vector3(0.32, 0.16, 0.24) * (0.8 + 0.1 * float(i % 3)), lumps[i], slag)
		b.rotation = Vector3(0.2 * float(i % 2), float(i) * 0.9, 0.15)
	# vài cục xỉ rơi vãi ngoài máng
	for p in [Vector3(1.35, 0.06, 0.3), Vector3(-1.3, 0.05, -0.25)]:
		var b := _box(v, Vector3(0.2, 0.1, 0.16), p, slag)
		b.rotation.y = p.x
	_col(Vector3(2.3, 0.6, 0.85), Vector3(0, 0.3, 0))


## Lò than tắt: bệ đá, 3 vách ám khói, ống khói sập lệch, lòng lò đầy tro + than tắt, đá đổ quanh chân.
func _cold_hearth(v: Node3D) -> void:
	var s := _stone(STONE)
	var sooty := _stone(SOOT)
	_box(v, Vector3(2.1, 0.6, 1.5), Vector3(0, 0.3, 0), s)
	_box(v, Vector3(2.1, 1.3, 0.3), Vector3(0, 1.25, -0.6), sooty)
	_box(v, Vector3(0.3, 1.0, 1.2), Vector3(-0.9, 1.1, -0.15), sooty)
	var right := _box(v, Vector3(0.3, 0.7, 1.0), Vector3(0.9, 0.95, -0.25), sooty) # vách phải vỡ thấp
	right.rotation.z = -0.05
	var hood := _box(v, Vector3(1.6, 0.5, 0.9), Vector3(-0.15, 2.05, -0.35), sooty)
	hood.rotation = Vector3(0.06, 0.05, 0.14)
	var chimney := _box(v, Vector3(0.7, 1.0, 0.6), Vector3(-0.35, 2.75, -0.5), s)
	chimney.rotation = Vector3(0.08, 0.1, 0.22) # ống khói sập nghiêng
	_box(v, Vector3(1.4, 0.06, 0.9), Vector3(0, 0.63, 0.05), _mat_plain("ash", ASH, 1.0))
	var coal := _mat_plain("coal", CHAR, 1.0)
	for p in [Vector3(-0.35, 0.69, 0.1), Vector3(0.1, 0.7, -0.05), Vector3(0.4, 0.68, 0.2), Vector3(-0.05, 0.68, 0.3)]:
		var c := _box(v, Vector3(0.18, 0.1, 0.14), p, coal)
		c.rotation.y = p.x * 3.0
	# đá đổ quanh chân lò
	for p in [Vector3(1.3, 0.15, 0.4), Vector3(1.15, 0.12, -0.5), Vector3(-1.3, 0.13, 0.55)]:
		var r := _box(v, Vector3(0.4, 0.3, 0.35), p, sooty)
		r.rotation = Vector3(0.3, p.z * 2.0, 0.2)
	_col(Vector3(2.2, 0.9, 1.55), Vector3(0, 0.45, 0))


# =====================================================================
# Khối dựng hình
# =====================================================================

## Kiếm gỉ: lưỡi + chắn tay + chuôi. Gốc = mũi kiếm.
func _sword(v: Node3D, pos: Vector3, rot: Vector3, length: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	v.add_child(n)
	var blade_len := length * 0.72
	_box(n, Vector3(0.07, blade_len, 0.02), Vector3(0, blade_len * 0.5, 0), _iron(RUST.lerp(IRON, 0.4)))
	_box(n, Vector3(0.28, 0.05, 0.06), Vector3(0, blade_len, 0), _iron(IRON))
	_box(n, Vector3(0.045, length * 0.24, 0.045), Vector3(0, blade_len + length * 0.12, 0), _wood(CHAR))
	return n


## Xích treo rủ thẳng xuống từ `top`: `n` mắt xích vuông góc xen kẽ.
func _chain(v: Node3D, top: Vector3, n: int) -> void:
	for i in n:
		var link := _torus(v, 0.045, 0.075, top - Vector3(0, 0.15 * float(i) + 0.08, 0), _iron(IRON))
		link.rotation = Vector3(PI * 0.5, PI * 0.5 * float(i % 2), 0)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(parent, m, pos, mat)


func _cyl(parent: Node3D, top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	return _mesh(parent, m, pos, mat)


func _torus(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 10
	m.ring_segments = 6
	return _mesh(parent, m, pos, mat)


func _mesh(parent: Node3D, m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _col(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = pos
	add_child(cs)


# =====================================================================
# Vật liệu (dùng chung trong một vật)
# =====================================================================

func _stone(tint: Color) -> StandardMaterial3D:
	return _tex_mat("stone_%s" % tint.to_html(), STONE_TEX, tint * 1.6, 0.6, 0.0, 0.95)


func _wood(tint: Color) -> StandardMaterial3D:
	return _tex_mat("wood_%s" % tint.to_html(), WOOD_TEX, tint * 1.8, 1.2, 0.0, 0.9)


func _iron(tint: Color) -> StandardMaterial3D:
	var key := "iron_%s" % tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.55
	m.roughness = 0.75
	_mats[key] = m
	return m


func _tex_mat(key: String, tex: Texture2D, tint: Color, uv_scale: float, metal: float, rough: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(minf(tint.r, 1.0), minf(tint.g, 1.0), minf(tint.b, 1.0))
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.metallic = metal
	m.roughness = rough
	_mats[key] = m
	return m


func _mat_plain(key: String, c: Color, rough: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m
