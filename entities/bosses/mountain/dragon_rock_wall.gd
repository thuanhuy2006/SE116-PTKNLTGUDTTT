class_name DragonRockWall
extends StaticBody3D

## Tảng đá chắn của Búa. Foxy đập búa đòn 2 (Attack_hammer2) hoặc chém lướt búa → tảng đá trồi lên phía trước:
## màn boss Rồng (levels/mountain/mountain_boss.tscn) – MountainBossController nhận signal `hammer_ground_slam`;
## mọi màn khác (12/2026) – Foxy3D tự dựng khi đang giao chiến (`_on_hammer_ground_slam_rock`). Chặn đạn quái (va chạm
## layer 1), quái lao húc (Lợn, Bọ sừng…) đâm vào thì choáng.
## - Chắn lửa (phun dưới đất / trên không) – khi nằm giữa rồng và Foxy (`shelters`).
## - Chịu được đúng 1 đòn của rồng: đòn nào được nó chắn thì hết đòn đó đá vỡ vụn (`mark_blocked` → boss gọi `shatter`).
## - Không chắn gì thì tự tan sau `lifetime` (10 s). Tối đa `MAX_ROCKS` (2) tảng – tảng thứ 3 thay tảng cũ nhất.
## - Trồi lên trúng thân rồng → vỡ ngay + gây thêm `bonk_damage` cho rồng. Quái nhỏ đứng chỗ đá trồi bị hất lên.
## Group "dragon_rock".

const MAX_ROCKS := 2
## preload: giữ scene trong bộ nhớ – nạp lại từ đĩa mỗi lần dựng đá làm khựng 10–30 ms trên điện thoại
const VISUAL := preload("res://entities/objects/mountain/mountain_slate_boulder.tscn")
static var _dust_mesh: BoxMesh

@export var lifetime := 10.0
@export var half_width := 2.0
## 4,5 m (12/2026, trước 2,8): cao hơn tầm nhảy của Foxy (đỉnh ~3 m) → không dùng làm bệ nhảy được
@export var height := 4.5
@export var bonk_damage := 60.0

var blocked := false
var _age := 0.0
var _broken := false
var _visual: Node3D
var _born := 0


## Dựng tảng đá ở `pos` (mặt đất), mặt rộng vuông góc với `facing`. Trả về null nếu không dựng được.
static func spawn(parent: Node, pos: Vector3, facing: Vector3, caster: Node3D = null) -> DragonRockWall:
	if parent == null or not parent.is_inside_tree():
		return null
	var tree := parent.get_tree()
	var rocks: Array = tree.get_nodes_in_group("dragon_rock")
	var live: Array = []
	for r in rocks:
		if is_instance_valid(r) and not bool(r.get("_broken")):
			live.append(r)
	live.sort_custom(func(a, b) -> bool: return int(a.get("_born")) < int(b.get("_born")))
	while live.size() >= MAX_ROCKS:
		(live.pop_front() as DragonRockWall).shatter()
	var rock := DragonRockWall.new()
	rock.name = "DragonRock"
	rock._born = Time.get_ticks_msec()
	parent.add_child(rock)
	rock.global_position = pos
	facing.y = 0.0
	if facing.length_squared() > 0.0001:
		rock.look_at(pos + facing.normalized(), Vector3.UP)
	rock._rise(caster)
	return rock


func _ready() -> void:
	add_to_group("dragon_rock")
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(half_width * 2.0, height, 1.4)
	cs.shape = bs
	cs.position.y = height * 0.5
	add_child(cs)
	var ps := VISUAL as PackedScene
	if ps:
		_visual = ps.instantiate() as Node3D
		if _visual is CollisionObject3D:
			(_visual as CollisionObject3D).collision_layer = 0
			(_visual as CollisionObject3D).collision_mask = 0
			for sh in _visual.find_children("*", "CollisionShape3D", true, false):   # chỉ lấy hình (Jolt báo lỗi khi phóng lệch)
				sh.free()
		# boulder gốc ~2,4 × 1,7 × 2 m → kéo rộng, cao thành bức chắn
		_visual.scale = Vector3(half_width * 2.0 / 2.4, height / 1.7, 0.75)
		_visual.position.y = -0.3
		add_child(_visual)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.position.y = height * 0.5
		_visual = mi
		add_child(mi)


func _rise(caster: Node3D) -> void:
	if _visual:
		var target_y := _visual.position.y
		_visual.position.y = target_y - height
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_visual, "position:y", target_y, 0.22)
	_dust(14)
	Sfx.play_3d(&"hammer_shockwave", global_position, -2.0, 0.06)
	# trồi trúng rồng → vỡ ngay, rồng mất thêm chút máu
	var boss := get_tree().get_first_node_in_group("red_dragon")
	if boss and boss.has_method("rock_overlaps") and bool(boss.call("rock_overlaps", global_position, half_width)):
		boss.call("take_hit", bonk_damage, -global_basis.z, null)
		shatter.call_deferred()
		return
	# quái nhỏ đứng chỗ đá trồi → hất lên
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node3D
		if n == null or n is DragonHitPart or not is_instance_valid(n):
			continue
		var d := n.global_position - global_position
		d.y = 0.0
		if d.length() > half_width + 1.0:
			continue
		var push := d.normalized() if d.length() > 0.05 else -global_basis.z
		if caster and caster.has_method("apply_enemy_displacement"):
			caster.call("apply_enemy_displacement", n, push * 6.0 + Vector3.UP * 10.0, 0.6, &"hammer_launch")


func _physics_process(delta: float) -> void:
	if _broken:
		return
	_age += delta
	if _age >= lifetime:
		shatter()


## Có chắn đường đi thẳng (mặt phẳng XZ) từ `from` tới `to` không (đá nằm giữa, lệch ngang ≤ nửa bề rộng)
func shelters(from: Vector3, to: Vector3) -> bool:
	if _broken:
		return false
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var p := Vector2(global_position.x, global_position.z)
	var ab := b - a
	var L2 := ab.length_squared()
	if L2 < 0.01:
		return false
	var t := (p - a).dot(ab) / L2
	if t <= 0.0 or t >= 1.0:
		return false
	# đá phải ở trước Foxy, không quá sát (Foxy đứng ngay sau đá ≥ 0,4 m)
	if (b - p).length() < 0.4:
		return false
	var lateral := (a + ab * t).distance_to(p)
	return lateral <= half_width + 0.35


## Đá vừa chắn 1 đòn – hết đòn thì vỡ (boss gọi shatter)
func mark_blocked() -> void:
	blocked = true


func is_broken() -> bool:
	return _broken


func shatter() -> void:
	if _broken:
		return
	_broken = true
	remove_from_group("dragon_rock")
	collision_layer = 0
	_dust(22)
	Sfx.play_3d(&"stone_break", global_position, -0.5, 0.08)
	if _visual:
		var tw := create_tween()
		tw.tween_property(_visual, "scale", _visual.scale * Vector3(1.15, 0.05, 1.15), 0.35)
		tw.tween_callback(queue_free)
	else:
		queue_free()


## Mảnh vụn bay lên (dùng chung mọi tảng đá)
static func dust_mesh() -> BoxMesh:
	if _dust_mesh == null:
		_dust_mesh = BoxMesh.new()
		_dust_mesh.size = Vector3.ONE * 0.25
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.2, 0.2)
		_dust_mesh.material = mat
	return _dust_mesh


## ShaderWarmup vẽ trước bản instancing (CPUParticles3D) – thiếu thì đòn Búa đầu tiên khựng ~0,4 s trên Chrome
static func warm_instanced_materials() -> Array[Material]:
	return [dust_mesh().material]


func _dust(n: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = n
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -12, 0)
	p.mesh = dust_mesh()
	var host: Node = get_parent() if get_parent() != null else self
	host.add_child(p)
	p.global_position = global_position + Vector3.UP * 0.5
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)
