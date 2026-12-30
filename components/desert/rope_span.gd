@tool
class_name RopeSpan
extends Node3D

## Sợi dây thừng cũ căng từ gốc node tới `to`, võng xuống, có vài mảnh vải rách mắc trên dây bay theo gió bắc → nam (khu 5, 29/12/2026).
## Chỉ là hình: không va chạm. Hình dựng bằng code một lần lúc vào cây (1 bề mặt).

const MAT := preload("res://assets/models/desert/remake_kit/tatter_material.tres")
const ROPE := Color(0.66, 0.545, 0.385)
const ROPE_D := Color(0.47, 0.365, 0.25)
const CLOTH := [Color(0.36, 0.61, 0.565), Color(0.83, 0.765, 0.63)]

@export var to := Vector3(8, 0, 0)
@export var sag := 1.6
## Vải rách: vị trí dọc dây (0..1)
@export var rags := PackedFloat32Array([0.3, 0.55])
@export var thickness := 0.05
@export var seed_ := 1


func _ready() -> void:
	var mi := get_node_or_null("Hinh") as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Hinh"
		add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.mesh = _build()
	mi.material_override = MAT
	mi.add_to_group("xray_ignore")


func point(t: float) -> Vector3:
	return to * t + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)


func _build() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var steps := maxi(8, int(to.length() / 0.30))
	var side := to.cross(Vector3.UP).normalized()
	for i in steps:
		var a := point(float(i) / steps)
		var b := point(float(i + 1) / steps)
		var up := side.cross(b - a).normalized()
		var col := (ROPE if i % 2 == 0 else ROPE.lerp(ROPE_D, 0.6)).srgb_to_linear()
		for q in 5:
			var d0 := side * cos(TAU * q / 5.0) + up * sin(TAU * q / 5.0)
			var d1 := side * cos(TAU * (q + 1) / 5.0) + up * sin(TAU * (q + 1) / 5.0)
			for e: Array in [[a, d0], [b, d0], [b, d1], [a, d0], [b, d1], [a, d1]]:
				v.append(e[0] + e[1] * thickness)
				n.append(e[1])
				c.append(col)
	var along := to.normalized()
	var wind := global_basis.inverse() * Vector3(0.12, 0, 1).normalized() if is_inside_tree() else Vector3.BACK
	for k in rags.size():
		var o := point(rags[k])
		var w := rng.randf_range(0.7, 1.05)
		var l := rng.randf_range(1.3, 1.9)
		var col: Color = CLOTH[(k + seed_) % 2]
		var cuts: Array[float] = [rng.randf_range(0.55, 1.0), rng.randf_range(0.55, 1.0)]
		for x in 4:
			var cut: float = cuts[x / 2]                           # đuôi rách so le
			for y in 6:
				var f := func(u: float, t: float) -> Vector3:
					var s := l * t * cut
					return o + along * w * (u - 0.5) * (1.0 - 0.3 * t) + wind * s * 0.72 + Vector3.DOWN * (0.05 + 0.62 * s) + along * 0.06 * sin(s * 6.0 + u * 4.0)
				var p := [f.call(x / 4.0, y / 6.0), f.call((x + 1) / 4.0, y / 6.0), f.call((x + 1) / 4.0, (y + 1) / 6.0), f.call(x / 4.0, (y + 1) / 6.0)]
				var nn: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
				for q: int in [0, 1, 2, 0, 2, 3]:
					var t: float = (y + (1 if q >= 2 else 0)) / 6.0
					v.append(p[q])
					n.append(nn)
					var s := col.darkened(0.18 * absf(sin(x * 1.7 + y)) + 0.10 * t).srgb_to_linear()
					s.a = 1.0 - t * 0.9
					c.append(s)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
