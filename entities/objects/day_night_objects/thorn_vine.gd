class_name ThornVine
extends DayNightObject

## Dây leo gai: ban ngày mọc ra, ban đêm rút lại. Chạm vào khi đang mọc: Foxy mất máu và bị đẩy lùi
## theo `push_dir` (giống trúng đòn quái). Không phá Echo (gai là địa hình, không phải đòn đánh).
## Trước khi mọc (lúc trời sắp sáng) nụ gai phát sáng để cảnh báo.
##
## Hai dạng (tạo bằng ThornVine.make_wall / make_ground):
## - WALL: dải gai treo trên mặt vách, gốc node ở mép trên vách.
## - GROUND: thảm gai bò trên mặt đất, gốc node ở tâm thảm, sát mặt đất.

enum Kind { WALL, GROUND }

@export var kind: Kind = Kind.GROUND
@export var damage := 1
## Hướng đẩy Foxy ra khi trúng gai
@export var push_dir := Vector3(0, 0, 1)
@export var grown_scale := 1.0
@export var retracted_scale := 0.12
## Sát thương lên quái (ForestEnemy.trap_hit) khi gai mọc lên dưới chân nó. 0 = không đâm quái
@export var enemy_damage := 0.0

var _grow := 1.0
var _grow_tween: Tween
var _hurt: Area3D
var _hit_enemies: Array[Node] = []


func _ready() -> void:
	_hurt = get_node_or_null("Hurt")
	if _hurt:
		_hurt.collision_layer = 0
		_hurt.collision_mask = 0xFFFF
		_hurt.monitorable = false
	add_to_group("thorn_vine")
	super()
	DayNight.time_changing.connect(_warn)


func _process(_delta: float) -> void:
	if not is_active or _grow < 0.8 or _hurt == null:
		return
	for b in _hurt.get_overlapping_bodies():
		if enemy_damage > 0.0 and b.has_method("trap_hit") and not _hit_enemies.has(b):
			_hit_enemies.append(b)
			b.trap_hit(enemy_damage, global_position)
			continue
		if b.is_in_group("player"):
			var h := b.get_node_or_null("Health")
			if h:
				var dir := push_dir
				dir.y = 0.0
				h.damage(damage, b.global_position - dir.normalized())


func _on_state_changed(active: bool, instant: bool) -> void:
	if not active:
		_hit_enemies.clear()
	var target := 1.0 if active else 0.0
	if _grow_tween:
		_grow_tween.kill()
	if instant:
		_set_grow(target)
		return
	_grow_tween = create_tween().set_trans(Tween.TRANS_BACK)
	_grow_tween.tween_method(_set_grow, _grow, target, maxf(transition_time, 0.5))


func _set_grow(v: float) -> void:
	_grow = v
	if _visual == null:
		return
	var s := lerpf(retracted_scale, grown_scale, v)
	if kind == Kind.WALL:
		_visual.scale = Vector3(1, s, 1)
	else:
		_visual.scale = Vector3(1, s, 1) * Vector3(lerpf(0.6, 1.0, v), 1, lerpf(0.6, 1.0, v))


func _warn(to_night: bool) -> void:
	if is_active or _should_be_active(to_night) == false:
		return
	for m in _materials:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.3, 0.8)
		m.emission_energy_multiplier = 1.5
	var t := create_tween()
	t.tween_interval(maxf(DayNight.warning_time, 0.3) + 0.6)
	t.tween_callback(func():
		for m in _materials:
			m.emission_enabled = false)


static func _mats() -> Array:
	var stem := StandardMaterial3D.new()
	stem.albedo_color = Color(0.42, 0.12, 0.35)
	var spike := StandardMaterial3D.new()
	spike.albedo_color = Color(0.85, 0.3, 0.7)
	return [stem, spike]


static func _spike(parent: Node3D, n: String, pos: Vector3, rot: Vector3, mat: Material, size := 0.35) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = size * 0.3
	cm.height = size
	cm.radial_segments = 4
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.set_surface_override_material(0, mat)
	parent.add_child(mi)


static func _hurt_area(v: Node3D, size: Vector3, center: Vector3) -> void:
	var a := Area3D.new()
	a.name = "Hurt"
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	a.add_child(cs)
	v.add_child(a)


## Dải gai trên vách. pos: mép trên vách (đúng mặt vách), dài `height_m` xuống dưới, rộng `width_m`.
static func make_wall(n: String, pos: Vector3, normal: Vector3, height_m: float, width_m := 1.4) -> ThornVine:
	var v := ThornVine.new()
	v.name = n
	v.kind = Kind.WALL
	v.position = pos
	v.push_dir = normal
	var vis := Node3D.new()
	vis.name = "Visual"
	v.add_child(vis)
	var mats := _mats()
	var side := Vector3(-normal.z, 0, normal.x)
	var yaw := atan2(normal.x, normal.z)
	for s in 2:
		var x := (s - 0.5) * width_m * 0.5
		var count := int(ceil(height_m / 0.5))
		for i in count:
			var y := -0.5 * (i + 0.5)
			var wob := sin(i * 1.7 + s * 2.0) * 0.18
			var base := side * (x + wob) + normal * 0.15 + Vector3(0, y, 0)
			var mi := MeshInstance3D.new()
			mi.name = "Stem%d_%d" % [s, i]
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = 0.08
			cm.height = 0.55
			cm.radial_segments = 5
			mi.mesh = cm
			mi.position = base
			mi.set_surface_override_material(0, mats[0])
			vis.add_child(mi)
			_spike(vis, "Sp%d_%d" % [s, i], base + normal * 0.15, Vector3(PI / 2, yaw, 0), mats[1])
			if i % 2 == 0:
				_spike(vis, "Sq%d_%d" % [s, i], base + side * 0.15, Vector3(0, 0, -PI / 2).rotated(Vector3.UP, yaw), mats[1])
	_hurt_area(v, Vector3(width_m, height_m, 1.2).abs() if absf(normal.z) > 0.5 else Vector3(1.2, height_m, width_m),
		Vector3(0, -height_m / 2.0, 0) + normal * 0.5)
	return v


## Thảm gai trên nền. pos: tâm thảm trên mặt đất. size_xz: kích thước (m). push: hướng đẩy ra.
static func make_ground(n: String, pos: Vector3, size_xz: Vector2, push: Vector3) -> ThornVine:
	var v := ThornVine.new()
	v.name = n
	v.kind = Kind.GROUND
	v.position = pos
	v.push_dir = push
	var vis := Node3D.new()
	vis.name = "Visual"
	v.add_child(vis)
	var mats := _mats()
	var nx := maxi(1, int(size_xz.x / 0.7))
	var nz := maxi(1, int(size_xz.y / 0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 31 + pos.z * 17)
	for ix in nx:
		for iz in nz:
			var p := Vector3((ix + 0.5) / nx * size_xz.x - size_xz.x / 2.0, 0, (iz + 0.5) / nz * size_xz.y - size_xz.y / 2.0)
			p += Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
			_spike(vis, "S%d_%d" % [ix, iz], p + Vector3(0, 0.3, 0), Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), mats[1], 0.6)
			if (ix + iz) % 2 == 0:
				var mi := MeshInstance3D.new()
				mi.name = "Coil%d_%d" % [ix, iz]
				var tm := TorusMesh.new()
				tm.inner_radius = 0.18
				tm.outer_radius = 0.3
				tm.rings = 6
				tm.ring_segments = 4
				mi.mesh = tm
				mi.position = p + Vector3(0, 0.1, 0)
				mi.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, 0)
				mi.set_surface_override_material(0, mats[0])
				vis.add_child(mi)
	_hurt_area(v, Vector3(size_xz.x, 0.9, size_xz.y), Vector3(0, 0.45, 0))
	return v
