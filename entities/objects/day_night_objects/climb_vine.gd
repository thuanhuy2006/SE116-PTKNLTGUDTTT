class_name ClimbVine
extends DayNightObject

## Dây leo trên vách: ban ngày rủ dài xuống và mọc thành các BẬC LÁ (vật rắn) để Foxy nhảy lên từng bậc.
## Ban đêm cuộn lên sát mép vách, các bậc biến mất (đang đứng thì rơi).
## Bậc đầu tiên cách mép vách 2 m, các bậc sau cách nhau 2 m, thấp nhất tới khoảng 1,6 m dưới đầu dây
## (step_spacing, step_reach). Các bậc so le trái / phải (step_offset) để Foxy nhảy lên không bị bậc
## phía trên chắn đầu. Foxy nhảy cao khoảng 3 m nên nhảy được từ bậc này lên bậc kia.
## (Bản demo cũ cho Foxy bám trèo – state VineClimb; project này không dùng trèo dây leo.)
##
## Gốc của node nằm ở MÉP TRÊN của vách, ngay trên mặt vách; dây rủ xuống theo -Y.
## `facing` là hướng mặt vách nhìn ra (vd. vách quay về nam: (0, 0, 1)).
## Tạo nhanh bằng ClimbVine.make(...) (dùng trong tools/forest_region_builder.gd).

## Chiều dài khi mọc hết (m)
@export var length := 4.0
## Bề ngang vùng bám được (m)
@export var width := 1.6
## Hướng mặt vách nhìn ra
@export var facing := Vector3(0, 0, 1)
## Tỉ lệ chiều dài khi cuộn lại
@export var curled_scale := 0.12
## Khoảng cách dọc giữa các bậc lá (m)
@export var step_spacing := 2.0
## Bậc thấp nhất được phép nằm dưới đầu dây bao nhiêu mét
@export var step_reach := 1.6
## Bậc lệch sang trái / phải mép dây bao nhiêu mét (so le), và bề ngang mỗi bậc
@export var step_offset := 0.55
@export var step_width := 0.7

var _grow := 1.0
var _grow_tween: Tween


func _ready() -> void:
	add_to_group("climb_vine")
	_build_steps()
	super()


## Tạo các bậc lá: StaticBody "Steps" (DayNightObject tự bật/tắt va chạm theo ngày/đêm)
## và hình bậc trong Visual (tự mờ đi ban đêm).
func _build_steps() -> void:
	if has_node("Steps"):
		return
	var n := wall_normal()
	var body := StaticBody3D.new()
	body.name = "Steps"
	add_child(body)
	var vis := get_node_or_null("Visual")
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.36, 0.72, 0.28)
	var yaw := atan2(n.x, n.z)
	var side := Vector3(-n.z, 0.0, n.x)
	var k := 1
	while length - step_spacing * k >= -step_reach or k == 1:
		var y := -step_spacing * k
		if -y > length + step_reach:
			break
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(step_width, 0.3, 1.0)
		cs.shape = box
		var lateral := step_offset * (1.0 if k % 2 == 1 else -1.0)
		cs.position = n * 0.5 + side * lateral + Vector3(0, y - 0.15, 0)
		cs.rotation.y = yaw
		body.add_child(cs)
		if vis:
			var mi := MeshInstance3D.new()
			mi.name = "StepPad%d" % k
			var bm := BoxMesh.new()
			bm.size = Vector3(step_width + 0.1, 0.25, 1.0)
			mi.mesh = bm
			mi.position = cs.position
			mi.rotation.y = yaw
			mi.set_surface_override_material(0, pad_mat)
			vis.add_child(mi)
		k += 1


func _on_state_changed(active: bool, instant: bool) -> void:
	var target := 1.0 if active else 0.0
	if _grow_tween:
		_grow_tween.kill()
	if instant:
		_set_grow(target)
		return
	_grow_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_grow_tween.tween_method(_set_grow, _grow, target, maxf(transition_time, 0.6))


func _set_grow(v: float) -> void:
	_grow = v
	if _visual:
		_visual.scale.y = lerpf(curled_scale, 1.0, v)


func wall_normal() -> Vector3:
	var n := facing
	n.y = 0.0
	return n.normalized()


func top_y() -> float:
	return global_position.y


func bottom_y() -> float:
	return top_y() - length * lerpf(curled_scale, 1.0, _grow)


func is_grabbable() -> bool:
	return is_active and _grow > 0.95


## Foxy (gốc ở chân, cao 2 m) đang ở vị trí p có bám được dây leo không
func can_hold(p: Vector3) -> bool:
	var n := wall_normal()
	var side := Vector3(-n.z, 0.0, n.x)
	var d := p - global_position
	var out := d.dot(n)
	if out < -0.3 or out > 1.0:
		return false
	if absf(d.dot(side)) > width / 2.0 + 0.15:
		return false
	return p.y + 2.0 >= bottom_y() - 0.2 and p.y <= top_y() + 0.2


## Tạo một dây leo hoàn chỉnh (node + Visual). pos: mép trên vách, đúng mặt vách.
static func make(n: String, pos: Vector3, normal: Vector3, length_m: float, width_m := 1.6) -> ClimbVine:
	var v := ClimbVine.new()
	v.name = n
	v.position = pos
	v.length = length_m
	v.width = width_m
	v.facing = normal
	var vis := Node3D.new()
	vis.name = "Visual"
	v.add_child(vis)
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.25, 0.55, 0.2)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.4, 0.78, 0.3)
	var side := Vector3(-normal.z, 0, normal.x)
	var out := normal * 0.12
	var stems := 3
	for s in stems:
		var x := (s - (stems - 1) / 2.0) * (width_m / stems)
		var seg := 0.5
		var count := int(ceil(length_m / seg))
		for i in count:
			var y := -seg * (i + 0.5)
			var wob := sin(i * 1.3 + s) * 0.12
			var mi := MeshInstance3D.new()
			mi.name = "Stem%d_%d" % [s, i]
			var cm := CylinderMesh.new()
			cm.top_radius = 0.06
			cm.bottom_radius = 0.06
			cm.height = seg + 0.05
			cm.radial_segments = 5
			mi.mesh = cm
			mi.position = side * (x + wob) + out + Vector3(0, y, 0)
			mi.set_surface_override_material(0, stem_mat)
			vis.add_child(mi)
			if i % 2 == 0:
				var leaf := MeshInstance3D.new()
				leaf.name = "Leaf%d_%d" % [s, i]
				var sm := SphereMesh.new()
				sm.radius = 0.22
				sm.height = 0.2
				sm.radial_segments = 6
				sm.rings = 3
				leaf.mesh = sm
				leaf.position = side * (x + wob + (0.15 if i % 4 == 0 else -0.15)) + out * 1.6 + Vector3(0, y, 0)
				leaf.set_surface_override_material(0, leaf_mat)
				vis.add_child(leaf)
	# Búi lá trên mép vách
	var crown := MeshInstance3D.new()
	crown.name = "Crown"
	var bm := BoxMesh.new()
	bm.size = Vector3(width_m + 0.4, 0.35, 0.5)
	crown.mesh = bm
	crown.position = out + Vector3(0, -0.1, 0)
	crown.rotation.y = atan2(normal.x, normal.z)
	crown.set_surface_override_material(0, leaf_mat)
	vis.add_child(crown)
	return v
