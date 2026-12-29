class_name StepCollapse
extends Node3D

## Khu 5 (29/12/2026): vừa nhảy từ bậc đá cuối sang bờ bên kia → lưu điểm hồi sinh ngay, rồi bậc đá vừa đứng nứt, rung và đổ sập xuống bão.
## Không đụng camera, không khóa điều khiển, không lời thoại. Gốc = giữa bờ bên kia. Chỉ xảy ra khi Foxy đã đứng trên bậc đó (thử bằng
## DebugStart ngay ở bờ thì bậc vẫn còn).

signal collapsed

const CHUNK := preload("res://assets/models/desert/remake_kit/edge_rock_b_mesh.res")
const STUMP := preload("res://assets/models/desert/remake_kit/edge_rock_a_mesh.res")

@export var enabled := true
@export var pillar: NodePath
@export var checkpoint: NodePath
@export var radius := 9.8
## Mặt bão thấp hơn mặt bờ bao nhiêu (chỗ tung bụi khi đá chìm)
@export var level := 4.4
## Đá đổ về hướng này (xuôi gió)
@export var way := Vector3(0.12, 0, 1)

const WAIT := 0.05
const SHAKE := 0.45
const FALL := 1.35

var stood := false
var done := false


func _physics_process(_delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	var p := get_node_or_null(pillar) as StepPillar
	if done or not enabled or f == null or p == null or not f.is_on_floor():
		return
	var d := f.global_position - p.global_position
	if Vector2(d.x, d.z).length() < p.radius() + 0.4 and absf(d.y) < 1.2:
		stood = true
		return
	var g := f.global_position - global_position
	if stood and Vector2(g.x, g.z).length() < radius and absf(g.y) < 2.0:
		done = true
		var cp := get_node_or_null(checkpoint)
		if cp:
			cp.call("activate", f)
		_run(p)


func _run(p: StepPillar) -> void:
	var from := p.global_transform
	var host := get_parent()
	await get_tree().create_timer(WAIT, false).timeout
	if not is_instance_valid(p):
		return
	# nứt, rung: đá vụn rơi, bụi phụt ở mép
	Sfx.play_3d(&"stone_break", from.origin, 1.0, 0.03, 0.72)
	SandFx.puff(host, from.origin + Vector3(0.6, -0.2, 0.9), 1.5, 14)
	for i in 4:
		_chunk(from.origin, i, 0.5)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var a := 0.022 * (0.4 + k)
		p.global_transform = Transform3D(Basis(Vector3.RIGHT, a * sin(k * 47.0)) * Basis(Vector3.BACK, a * sin(k * 61.0 + 1.0)) * from.basis,
				from.origin + Vector3(0.05 * sin(k * 53.0), -0.10 * k, 0.0)), 0.0, 1.0, SHAKE)
	await tw.finished
	if not is_instance_valid(p):
		return
	# gãy chân rồi đổ theo chiều gió
	for c in p.find_children("*", "CollisionShape3D", true, false) + p.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D):
		(c as CollisionShape3D).set_deferred("disabled", true)
	Sfx.play_3d(&"stone_break", from.origin, 3.0, 0.03, 0.5)
	for i in 7:
		_chunk(from.origin, i + 4, 1.0)
	var dir := (way * Vector3(1, 0, 1)).normalized()
	var axis := Vector3.UP.cross(dir)
	var base := from.origin + Vector3.DOWN * 7.5
	var hit := [false]
	tw = create_tween()
	tw.tween_method(func(t: float) -> void:
		var k := t * t
		var rot := Basis(axis, 1.15 * k)
		var at := base + dir * 1.6 * k + Vector3.DOWN * 5.5 * k * t
		p.global_transform = Transform3D(rot * from.basis, at + rot * (from.origin - base))
		if not hit[0] and p.global_position.y < from.origin.y - level * 0.75:
			hit[0] = true
			var s := Vector3(p.global_position.x, from.origin.y - level + 0.4, p.global_position.z)
			SandFx.puff(host, s, 3.2, 28)
			SandFx.puff(host, s + dir * 1.5, 2.2, 20)
			Sfx.play_3d(&"hammer_slam", s, -1.0, 0.03, 0.6), 0.0, 1.0, FALL)
	await tw.finished
	if is_instance_valid(p):
		p.visible = false
		p.process_mode = Node.PROCESS_MODE_DISABLED
	# gốc đá gãy còn nhô khỏi mặt bão
	var st := MeshInstance3D.new()
	st.mesh = STUMP
	host.add_child(st)
	st.global_transform = Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3(2.0, 1.7, 2.0)), from.origin + Vector3.DOWN * (level + 1.9))
	st.create_tween().tween_property(st, "global_position:y", from.origin.y - level - 0.85, 0.5)
	collapsed.emit()


## Mảnh đá văng ra rồi rơi xuống bão
func _chunk(at: Vector3, i: int, power: float) -> void:
	var c := MeshInstance3D.new()
	c.mesh = CHUNK
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_to_group("xray_ignore")
	get_parent().add_child(c)
	var a := i * 2.4 + 0.5
	var out := Vector3(cos(a), 0, sin(a))
	var start := at + out * 1.9 + Vector3.DOWN * 0.3
	var v := out * (1.2 + 0.5 * (i % 3)) * power + Vector3.UP * (1.0 + 0.8 * (i % 4)) * power
	var s := 0.22 + 0.09 * (i % 4)
	var life := 1.0
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void:
		c.global_transform = Transform3D(Basis.from_euler(Vector3(t * 5.0, a, t * 4.0)).scaled(Vector3.ONE * s), start + v * t + Vector3.DOWN * 7.0 * t * t), 0.0, life, life)
	tw.tween_callback(c.queue_free)
