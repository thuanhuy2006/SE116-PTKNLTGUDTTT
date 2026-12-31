@tool
class_name Rooftop
extends StaticBody3D

## Mái nhà nhô khỏi biển cát lún (khu hầm cuối, 30/12/2026). Gốc = giữa mặt mái. Mesh dựng bằng Blender (`rooftop()` trong build_remake_kit.py).
## Quái có nhà trên mái nào thì tự đi chỉ quanh quẩn trên mái đó; đòn lao cũng dừng ở mép. Chỉ bị quạt / bị hất mới rơi (cát nuốt).
## Mọi mái đều đứng yên. Mái gỗ mục (`roof_crack*`) từng sập sau khi giẫm rồi mọc lại – người dùng bỏ 31/12/2026, đừng thêm lại.

const KIT := "res://assets/models/desert/remake_kit/"
const SHOVE := 4.5
## Cỡ mặt mái (m) của từng mesh
const SIZES := {"roof_l": Vector2(8.0, 7.4), "roof_l2": Vector2(8.0, 7.2), "roof_m": Vector2(6.8, 7.6), "roof_s": Vector2(4.6, 4.9), "roof_crack": Vector2(4.3, 4.8), "roof_crack_high": Vector2(4.3, 4.8),
		"roof_high": Vector2(8.0, 6.8), "roof_temple": Vector2(19.0, 19.0)}
const TALL := {"roof_high": 8.0, "roof_crack_high": 8.0}
## Tường bắc còn cao: chặn thật [cao, dày]; mái nào không có thì gờ tường chỉ là hình, bước qua được
const NORTH := {"roof_l": 0.6, "roof_m": 0.6, "roof_high": 0.65}
## Bốn góc mái sụp chéo: tây bắc, đông bắc, đông nam, tây nam (m) – khớp CUT trong build_remake_kit.py
const CUTS := {"roof_temple": [4.6, 2.6, 4.8, 3.2], "roof_l": [0.5, 0.5, 2.3, 0.7], "roof_l2": [2.5, 0.5, 0.6, 1.5], "roof_m": [0.5, 2.0, 0.5, 1.6], "roof_s": [0.4, 1.2, 0.4, 1.1],
		"roof_crack": [0.3, 0.3, 0.3, 0.3], "roof_crack_high": [0.3, 0.3, 0.3, 0.3], "roof_high": [2.6, 0.6, 0.6, 1.2]}

@export_enum("roof_l", "roof_l2", "roof_m", "roof_s", "roof_crack", "roof_crack_high", "roof_high", "roof_temple") var kind := "roof_l"
## Mặt mái dài × rộng (m); mesh co giãn theo
@export var size := Vector2(8.0, 7.6)

var _shoved := {}


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	collision_mask = 0
	var base: Vector2 = SIZES[kind]
	var mi := MeshInstance3D.new()
	mi.name = "Nha"
	mi.set_meta(&"gen", true)
	mi.mesh = load(KIT + kind + "_mesh.res")
	mi.scale = Vector3(size.x / base.x, 1.0, size.y / base.y)
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.set_meta(&"gen", true)
	var tall: float = TALL.get(kind, 4.2)
	var pts := PackedVector3Array()
	var hw := size.x * 0.5 + 0.1
	var hd := size.y * 0.5 + 0.1
	var c: Array = CUTS[kind].map(func(v: float) -> float: return v * (mi.scale.x + mi.scale.z) * 0.5)
	for v: Vector2 in [Vector2(-hw + c[0], -hd), Vector2(hw - c[1], -hd), Vector2(hw, -hd + c[1]), Vector2(hw, hd - c[2]), Vector2(hw - c[2], hd), Vector2(-hw + c[3], hd), Vector2(-hw, hd - c[3]), Vector2(-hw, -hd + c[0])]:
		pts.append(Vector3(v.x, 0, v.y))
		pts.append(Vector3(v.x, -tall, v.y))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	cs.shape = hull
	add_child(cs)
	if NORTH.has(kind):
		var c2 := CollisionShape3D.new()
		c2.set_meta(&"gen", true)
		var bx := BoxShape3D.new()
		var cu: Array = CUTS[kind]
		bx.size = Vector3(size.x - (cu[0] + cu[1]) * mi.scale.x, NORTH[kind], 0.5)
		c2.shape = bx
		c2.position = Vector3((cu[0] - cu[1]) * 0.5 * mi.scale.x, bx.size.y * 0.5, -size.y * 0.5 + 0.25)
		add_child(c2)
	add_to_group("bullet_pass_through")
	if not Engine.is_editor_hint():
		add_to_group("rooftop")


## Điểm p (tọa độ thế giới) có nằm trên mái không; `grow` nới thêm mép
func holds(p: Vector3, grow := 0.0) -> bool:
	var d := to_local(p)
	return absf(d.x) < size.x * 0.5 + grow and absf(d.z) < size.y * 0.5 + grow


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint():
		_keep_foes(delta)


## Quái nhỏ đang bị quạt hất về phía mép (còn cách mép ≤ SHOVE m) → văng hẳn khỏi mái. Trả về true = để yên cho nó văng
func _shove(e: ForestEnemy, delta: float) -> bool:
	if float(e.get("_slam_t")) > 0.44 and not _shoved.has(e) and e.size_class == ForestEnemy.SizeClass.SMALL:
		var k: Vector3 = e.get("_knock")
		k.y = 0.0
		if k.length() > 1.2:
			var d := to_local(e.global_position)
			var v := (global_transform.basis.inverse() * k).normalized()
			var tx := (size.x * 0.5 - signf(v.x) * d.x) / maxf(absf(v.x), 0.001)
			var tz := (size.y * 0.5 - signf(v.z) * d.z) / maxf(absf(v.z), 0.001)
			if minf(tx, tz) < SHOVE:
				_shoved[e] = [k.normalized(), 1.1]
	if not _shoved.has(e):
		return false
	var s: Array = _shoved[e]
	s[1] -= delta
	if s[1] <= 0.0 or (not holds(e.global_position, 1.0) and e.global_position.y < global_position.y - 0.3):
		_shoved.erase(e)
		return true
	var out := (s[0] as Vector3) * 8.0 * delta
	if not e.test_move(e.global_transform, out + Vector3.UP * 0.05):
		e.global_position += out
	return true


## Quái tự đi thì không bước ra khỏi mái
func _keep_foes(delta: float) -> void:
	for n in get_tree().get_nodes_in_group("forest_enemy"):
		var e := n as ForestEnemy
		if e == null or not e.active or e.is_dead() or not holds(e.home) or absf(e.home.y - global_position.y) > 1.5:
			continue
		if _shove(e, delta):
			continue
		if float(e.get("_slam_t")) > 0.0 or bool(e.get("_airborne")) or e.state == ForestEnemy.State.STUN:
			continue
		if e.global_position.y < global_position.y - 0.4 or not holds(e.global_position, 0.6):
			continue
		var m := minf(e.scaled_radius() * 0.7, 0.9)
		var d := to_local(e.global_position)
		var k := Vector3(clampf(d.x, -size.x * 0.5 + m, size.x * 0.5 - m), d.y, clampf(d.z, -size.y * 0.5 + m, size.y * 0.5 - m))
		if not k.is_equal_approx(d):
			e.global_position = to_global(k)
