@tool
class_name Rooftop
extends StaticBody3D

## Mái nhà nhô khỏi biển cát lún (khu hầm cuối, 30/12/2026). Gốc = giữa mặt mái. Mesh dựng bằng Blender (`rooftop()` trong build_remake_kit.py).
## Quái có nhà trên mái nào thì tự đi chỉ quanh quẩn trên mái đó; đòn lao cũng dừng ở mép. Chỉ bị quạt / bị hất mới rơi (cát nuốt).
## `cracked`: mái nứt – giẫm lên thì rung, `hold` giây sau sập xuống cát, `regrow` giây sau trồi lại (hoặc ngay khi Foxy hồi sinh).

const KIT := "res://assets/models/desert/remake_kit/"
const SHOVE := 4.5
const CHUNK := preload("res://assets/models/desert/remake_kit/edge_rock_b_mesh.res")
## Cỡ mặt mái (m) của từng mesh
const SIZES := {"roof_l": Vector2(8.0, 7.4), "roof_l2": Vector2(8.0, 7.2), "roof_m": Vector2(6.8, 7.6), "roof_s": Vector2(4.6, 4.9), "roof_crack": Vector2(4.3, 4.8), "roof_crack_high": Vector2(4.3, 4.8),
		"roof_high": Vector2(8.0, 6.8), "roof_tower": Vector2(4.4, 4.2), "roof_temple": Vector2(19.0, 19.0)}
const TALL := {"roof_high": 8.0, "roof_crack_high": 8.0, "roof_tower": 6.0}
## Tường bắc còn cao: chặn thật [cao, dày]; mái nào không có thì gờ tường chỉ là hình, bước qua được
const NORTH := {"roof_l": 0.6, "roof_m": 0.6, "roof_high": 0.65}
## Bốn góc mái sụp chéo: tây bắc, đông bắc, đông nam, tây nam (m) – khớp CUT trong build_remake_kit.py
const CUTS := {"roof_temple": [4.6, 2.6, 4.8, 3.2], "roof_l": [0.5, 0.5, 2.3, 0.7], "roof_l2": [2.5, 0.5, 0.6, 1.5], "roof_m": [0.5, 2.0, 0.5, 1.6], "roof_s": [0.4, 1.2, 0.4, 1.1],
		"roof_crack": [0.3, 0.3, 0.3, 0.3], "roof_crack_high": [0.3, 0.3, 0.3, 0.3], "roof_high": [2.6, 0.6, 0.6, 1.2], "roof_tower": [0.5, 0.5, 0.5, 0.5]}

@export_enum("roof_l", "roof_l2", "roof_m", "roof_s", "roof_crack", "roof_crack_high", "roof_high", "roof_tower", "roof_temple") var kind := "roof_l"
## Mặt mái dài × rộng (m); mesh co giãn theo
@export var size := Vector2(8.0, 7.6)
@export var cracked := false
@export var hold := 1.25
@export var regrow := 2.6

var fallen := false
var stood := 0.0
var _mi: MeshInstance3D
var _cs: CollisionShape3D
var _tw: Tween
var _back := 0.0
var _shoved := {}


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	collision_mask = 0
	var base: Vector2 = SIZES[kind]
	_mi = MeshInstance3D.new()
	_mi.name = "Nha"
	_mi.set_meta(&"gen", true)
	_mi.mesh = load(KIT + kind + "_mesh.res")
	_mi.scale = Vector3(size.x / base.x, 1.0, size.y / base.y)
	add_child(_mi)
	_cs = CollisionShape3D.new()
	_cs.set_meta(&"gen", true)
	var tall: float = TALL.get(kind, 4.2)
	var pts := PackedVector3Array()
	var hw := size.x * 0.5 + 0.1
	var hd := size.y * 0.5 + 0.1
	var c: Array = CUTS[kind]
	for v: Vector2 in [Vector2(-hw + c[0], -hd), Vector2(hw - c[1], -hd), Vector2(hw, -hd + c[1]), Vector2(hw, hd - c[2]), Vector2(hw - c[2], hd), Vector2(-hw + c[3], hd), Vector2(-hw, hd - c[3]), Vector2(-hw, -hd + c[0])]:
		pts.append(Vector3(v.x, 0, v.y))
		pts.append(Vector3(v.x, -tall, v.y))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	_cs.shape = hull
	add_child(_cs)
	if NORTH.has(kind):
		var c2 := CollisionShape3D.new()
		c2.set_meta(&"gen", true)
		var bx := BoxShape3D.new()
		var cu: Array = CUTS[kind]
		bx.size = Vector3(size.x - (cu[0] + cu[1]) * _mi.scale.x, NORTH[kind], 0.5)
		c2.shape = bx
		c2.position = Vector3((cu[0] - cu[1]) * 0.5 * _mi.scale.x, bx.size.y * 0.5, -size.y * 0.5 + 0.25)
		add_child(c2)
	add_to_group("bullet_pass_through")
	if not Engine.is_editor_hint():
		add_to_group("rooftop")


## Điểm p (tọa độ thế giới) có nằm trên mái không; `grow` nới thêm mép
func holds(p: Vector3, grow := 0.0) -> bool:
	var d := to_local(p)
	return absf(d.x) < size.x * 0.5 + grow and absf(d.z) < size.y * 0.5 + grow


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_keep_foes(delta)
	if not cracked:
		return
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	if fallen:
		_back += delta
		var away := not holds(f.global_position, 1.0) or f.global_position.y < global_position.y - 1.0
		if _back >= regrow and away:
			_rise()
		return
	var on: bool = f.is_on_floor() and holds(f.global_position, 0.3) and absf(f.global_position.y - global_position.y) < 0.5
	if on and stood == 0.0:
		Sfx.play_3d(&"stone_break", global_position, -3.0, 0.04, 1.2)
		SandFx.puff(get_parent(), global_position + Vector3(0, -0.2, size.y * 0.5), 1.0, 8)
	if stood > 0.0 or on:
		stood += delta                    # đã nứt thì không dừng lại nữa
		var a := 0.012 + 0.02 * stood / hold
		_mi.rotation = Vector3(a * sin(stood * 47.0), 0, a * sin(stood * 61.0 + 1.0))
		_mi.position.y = -0.06 * stood / hold
		if stood >= hold:
			_fall()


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


func _fall() -> void:
	fallen = true
	_back = 0.0
	_cs.set_deferred("disabled", true)
	Sfx.play_3d(&"stone_break", global_position, 2.0, 0.03, 0.6)
	for i in 3:
		SandFx.puff(get_parent(), global_position + Vector3((i - 1) * size.x * 0.35, -0.7, size.y * 0.3), 1.6, 12)
	for i in 5:
		_chunk(i)
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(_mi, "position:y", -4.2, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.tween_property(_mi, "rotation", Vector3(0.24, 0.05, -0.18), 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.chain().tween_callback(func() -> void: _mi.visible = false)


## Trồi lại từ dưới cát; `now` = có ngay (Foxy vừa hồi sinh)
func _rise(now := false) -> void:
	fallen = false
	stood = 0.0
	if _tw:
		_tw.kill()
	_mi.visible = true
	_mi.rotation = Vector3.ZERO
	_cs.set_deferred("disabled", false)
	if now:
		_mi.position.y = 0.0
		return
	SandFx.puff(get_parent(), global_position + Vector3(0, -1.2, size.y * 0.45), 1.8, 14)
	Sfx.play_3d(&"fan_wind_wave", global_position, -8.0, 0.05, 0.5)
	_tw = create_tween()
	_tw.tween_property(_mi, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func on_player_respawned() -> void:
	if cracked:
		_rise(true)


func _chunk(i: int) -> void:
	var c := MeshInstance3D.new()
	c.mesh = CHUNK
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_to_group("xray_ignore")
	get_parent().add_child(c)
	var a := i * 2.4 + 0.5
	var out := Vector3(cos(a), 0, sin(a))
	var start := global_position + out * 1.6
	var v := out * 1.8 + Vector3.UP * (1.4 + 0.6 * (i % 3))
	var s := 0.24 + 0.08 * (i % 3)
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void:
		c.global_transform = Transform3D(Basis.from_euler(Vector3(t * 5.0, a, t * 4.0)).scaled(Vector3.ONE * s), start + v * t + Vector3.DOWN * 7.0 * t * t), 0.0, 0.9, 0.9)
	tw.tween_callback(c.queue_free)
