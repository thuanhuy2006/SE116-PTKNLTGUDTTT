class_name LightShafts
extends Node3D

## Cụm tia nắng xiên rọi xuống một bãi trống / gốc cổ thụ (đặt ở tâm cụm, sát mặt đất).
## Mỗi tia là một ống trụ hở (CylinderMesh) nghiêng theo hướng nắng ban ngày, dùng chung một material cộng sáng
## (assets/shaders/light_shaft.gdshader) – ForestMood đổi màu / độ mạnh cho mọi tia cùng lúc (tắt ban đêm).
## Không bóng, không va chạm, vài chục tam giác mỗi tia.

@export var count := 3
@export var radius := 5.0
@export var length := 15.0
@export var width_min := 1.2
@export var width_max := 2.4
@export var seed := 1
## Hướng tia (từ chân lên đỉnh). Nghiêng về phía bắc–tây (xa camera) để tia hiện thành vệt chéo từ mép trên màn
## hình rọi xuống – nghiêng theo đúng hướng mặt trời thì tia chĩa thẳng vào camera nhìn từ trên xuống, gần như không thấy.
@export var lean := Vector3(-0.35, 1.0, -0.45)

static var _material: ShaderMaterial


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://assets/shaders/light_shaft.gdshader")
	return _material


## Đặt màu / độ mạnh cho mọi tia (ForestMood gọi mỗi khung)
static func set_mood(col: Color, strength: float) -> void:
	var m := shared_material()
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("strength", strength)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var up := lean.normalized()
	var basis := _basis_y(up)
	for i in count:
		var w := rng.randf_range(width_min, width_max)
		var h := length * rng.randf_range(0.85, 1.1)
		var mi := MeshInstance3D.new()
		mi.name = "Shaft%d" % i
		mi.mesh = _tube(w, w * 1.35, h)
		mi.material_override = shared_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * radius * sqrt(rng.randf())
		mi.transform = Transform3D(basis, off + up * (h * 0.5 - 3.0))
		add_child(mi)


## Ống hở (không nắp), UV.y = 0 ở đỉnh → 1 ở chân, UV.x quanh ống
static func _tube(r_bottom: float, r_top: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 14
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var n0 := Vector3(cos(a0), 0, sin(a0))
		var n1 := Vector3(cos(a1), 0, sin(a1))
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var t0 := n0 * r_top + Vector3(0, h * 0.5, 0)
		var t1 := n1 * r_top + Vector3(0, h * 0.5, 0)
		var b0 := n0 * r_bottom - Vector3(0, h * 0.5, 0)
		var b1 := n1 * r_bottom - Vector3(0, h * 0.5, 0)
		for v in [[t0, n0, Vector2(u0, 0)], [b0, n0, Vector2(u0, 1)], [t1, n1, Vector2(u1, 0)],
				[t1, n1, Vector2(u1, 0)], [b0, n0, Vector2(u0, 1)], [b1, n1, Vector2(u1, 1)]]:
			st.set_normal(v[1])
			st.set_uv(v[2])
			st.add_vertex(v[0])
	return st.commit()


static func _basis_y(y: Vector3) -> Basis:
	var x := y.cross(Vector3.FORWARD).normalized()
	if x.length_squared() < 0.01:
		x = Vector3.RIGHT
	var z := x.cross(y).normalized()
	return Basis(x, y, z)
