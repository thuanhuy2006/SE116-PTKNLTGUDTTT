@tool
class_name WaveShelter
extends StaticBody3D

## Hốc cây chắn sóng sương (P5 map Rừng đêm): gốc cổ thụ rỗng còn nửa thân uốn hình chữ C – lưng quay về phía ĐÔNG (sóng tới),
## miệng mở về phía TÂY, trong lòng có đèn. Vách phía nam thấp để camera không bị che. Gốc node = tâm lòng hốc.
## Chỉ chắn sóng, KHÔNG giữ đom đóm khỏi tàn – việc đó là của đèn đặt trong lòng.
## Hình: assets/models/jungle/tree_variants/hollow_trunk.res, dựng bằng tools/build_hollow_trunk.gd (đọc hằng số ở đây).

const MESH := "res://assets/models/jungle/tree_variants/hollow_trunk.res"
const MAT := "res://assets/models/jungle/tree_variants/hollow_trunk_material.tres"
const INNER_R := 2.35
const WALL := 0.55
## Góc hai đầu chữ C tính từ hướng đông (độ): âm = vòng qua phía bắc, dương = vòng qua phía nam
const ARC_NORTH := -128.0
const ARC_SOUTH := 108.0

@export var glow_color := Color(0.25, 0.62, 1.0)


## Độ cao miệng thân gãy theo góc a (độ): lưng đông cao nhất, phía nam thấp, mép lởm chởm
static func rim_height(a: float) -> float:
	var h := lerpf(3.9, 2.5, clampf(-a / 128.0, 0.0, 1.0)) if a < 0.0 else lerpf(3.9, 1.05, smoothstep(8.0, 62.0, a))
	return h + (0.28 * sin(a * 0.21) + 0.16 * sin(a * 0.53 + 1.0)) * clampf((h - 0.9) / 2.0, 0.15, 1.0)


func _ready() -> void:
	add_to_group("wave_shelter")
	var n := 12
	var step := (ARC_SOUTH - ARC_NORTH) / n
	for i in n:
		var a := ARC_NORTH + step * (i + 0.5)
		var r := INNER_R + WALL * 0.5
		var bx := BoxShape3D.new()
		var h := maxf(rim_height(a), 1.1)
		bx.size = Vector3(WALL, h, deg_to_rad(step) * r * 1.12)
		var cs := CollisionShape3D.new()
		cs.shape = bx
		var rad := deg_to_rad(a)
		cs.position = Vector3(cos(rad) * r, h * 0.5, sin(rad) * r)
		cs.rotation.y = -rad
		add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Trunk"
	mi.mesh = load(MESH)
	mi.material_override = load(MAT)
	add_child(mi)
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.4, 4.8)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(glow_color, 0.55)
	m.albedo_texture = _soft_tex()
	m.render_priority = 3
	var g := MeshInstance3D.new()
	g.name = "LeeGlow"
	g.mesh = pm
	g.material_override = m
	g.position = Vector3(-0.5, 0.07, 0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_to_group("xray_ignore")
	add_child(g)


## Trong lòng hốc, hoặc ngay trước miệng (phía tây) còn khuất sau lưng cây
func shelters(p: Vector3) -> bool:
	var d := Vector2(p.x - global_position.x, p.z - global_position.z)
	return d.length() <= INNER_R + 0.1 or (d.x < 0.0 and d.x >= -3.8 and absf(d.y) <= INNER_R)


static func _soft_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t
