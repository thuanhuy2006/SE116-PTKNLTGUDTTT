class_name MothOrb
extends Node3D

## Quả cầu bóng tối – đòn tầm xa duy nhất của MothShade: đứng ở ngọn đèn nó giữ bắn vào Foxy, ở tối hay sáng đều bắn. Bay THẲNG và chậm, né ngang là qua.
## Trúng: đòn nhẹ (không đẩy lùi) + mất một phần ánh sáng (`MothArena.foxy_struck`). Ánh đèn KHÔNG chặn được nó. Quạt thổi trả lại
## (group "enemy_projectile"): bay ngược về bóng đã bắn, trúng thì bóng tan.

const SHADER := preload("res://assets/shaders/moth_orb.gdshader")
const DEFLECT := preload("res://entities/enemies/projectile_deflect.gd")
const SIZE := 0.46

var arena: Node
var shooter: Node3D
var damage := 8
var dim_part := 0.2
var velocity := Vector3.ZERO
var max_dist := 17.0
var deflected := false
var _dist := 0.0
var _hit := false


static var _mat: ShaderMaterial
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.render_priority = 22
	return _mat


static func warm_materials() -> Array[Material]:
	return [material()]


## Hình quả cầu (bóng dùng lại lúc đang gom): cầu đen viền tím + quầng
static func make_ball() -> Node3D:
	var n := Node3D.new()
	var s := SphereMesh.new()
	s.radius = SIZE
	s.height = SIZE * 2.0
	s.radial_segments = 16
	s.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in ["no_highlight", "no_hit_flash", "xray_ignore"]:
		mi.add_to_group(g)
	n.add_child(MothInk.make_glow(SIZE * 6.5))
	n.add_child(mi)
	return n


func _ready() -> void:
	add_to_group("enemy_projectile")
	add_to_group("moth_dust")      # MothArena._clear_dust dọn cùng; sóng lớn chờ nó bay xong
	add_child(make_ball())
	var t := MothInk.make_smoke(22, 0.4)
	add_child(t)
	t.emitting = true


func fan_deflect(from: Vector3) -> void:
	if deflected:
		return
	deflected = true
	var t: Vector3 = shooter.global_position + Vector3.UP if shooter != null and is_instance_valid(shooter) and bool(shooter.call("is_solid")) \
			else global_position + (global_position - from)
	var d := t - global_position
	d.y = 0.0
	velocity = (d.normalized() if d.length() > 0.05 else Vector3.BACK) * velocity.length() * 1.7
	_dist = 0.0
	DEFLECT.mark(self)


func _physics_process(delta: float) -> void:
	if _hit:
		return
	var from := global_position
	var to := from + velocity * delta
	if deflected:
		for e in get_tree().get_nodes_in_group("enemy"):
			var en := e as ForestEnemy
			if en == null or not en.active or en.is_dead() or _gap(en.global_position, from, to) > 1.3:
				continue
			en.take_hit(maxf(damage * 3.0, 15.0), velocity.normalized())
			_pop()
			return
	else:
		for p in get_tree().get_nodes_in_group("player"):
			var pn := p as Node3D
			if pn and absf(pn.global_position.y + 0.8 - from.y) < 1.5 and _gap(pn.global_position, from, to) < 0.75:
				if arena:
					arena.call("foxy_struck", global_position, damage, dim_part, 0.0, true)
				_pop()
				return
	global_position = to
	_dist += velocity.length() * delta
	if _dist >= max_dist:
		_pop()


## Khoảng cách ngang từ `p` tới quãng bay của bước này
static func _gap(p: Vector3, a: Vector3, b: Vector3) -> float:
	return Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(Vector2(p.x, p.z))


func _pop() -> void:
	_hit = true
	ForestEnemy.SUPPORT_FX.burst(get_parent(), global_position, Color(0.6, 0.25, 1.0), 16, 3.5, 0.28)
	Sfx.play_3d(&"stamina_empty", global_position, -5.0, 0.05, 1.3)
	queue_free()
