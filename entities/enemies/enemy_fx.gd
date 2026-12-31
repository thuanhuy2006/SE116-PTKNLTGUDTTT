class_name EnemyFx
extends RefCounted

## Công cụ chung cho đòn của quái (12/2026, bộ moveset mới): dò mặt đất, kiểm tra Foxy đang nhảy (đòn sát đất né
## bằng nhảy), vòng báo rồi nổ trễ (`Blast`), vật ném vòng cung (`Lob`), vòng / vệt vẽ trên đất.

const RED := Color(1, 0.15, 0.1)


## Độ cao mặt đất (layer 1) dưới `p`; không có thì trả `fallback` (mặc định p.y)
static func ground_y(node: Node3D, p: Vector3, fallback := INF) -> float:
	if node == null or not node.is_inside_tree():
		return p.y if fallback == INF else fallback
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 6.0, 1)
	# bỏ qua Foxy (thân Foxy có layer 1 – dò ngay trên đầu Foxy sẽ ra mặt đất ở độ cao vai)
	var ex: Array[RID] = []
	for pl in node.get_tree().get_nodes_in_group("player"):
		if pl is CollisionObject3D:
			ex.append((pl as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := node.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else (p.y if fallback == INF else fallback)


## Foxy đang ở trên không cao hơn mặt đất dưới chân ít nhất `min_h` m (nhảy qua tia quét / dây điện / vệt lửa)
static func player_airborne(node: Node3D, player: Node3D, min_h := 0.6) -> bool:
	if player == null:
		return false
	var cb := player as CharacterBody3D
	if cb != null and cb.is_on_floor():
		return false
	return player.global_position.y - ground_y(node, player.global_position) >= min_h


## Tên state hiện tại của Foxy3D (chữ thường; "" nếu không đọc được)
static func player_state(player: Node) -> String:
	if player == null:
		return ""
	var f: Variant = player.get("fsm")
	if f == null or not (f is Object) or (f as Object).get("current_state") == null:
		return ""
	return String(((f as Object).get("current_state") as Node).name).to_lower()


## Gây sát thương lên Foxy thay mặt quái (quái đã chết thì trừ thẳng vào Health). `knock_if_unowned`: không có chủ (bẫy) mà vẫn muốn đẩy lùi
static func hurt(owner_enemy: Node, player: Node3D, amount: int, from: Vector3, knock_if_unowned := false) -> void:
	if player == null:
		return
	if is_instance_valid(owner_enemy) and owner_enemy is ForestEnemy and not (owner_enemy as ForestEnemy).is_dead():
		owner_enemy.set("_player", player)
		owner_enemy.call("hurt_player", amount)
		return
	var h := player.get_node_or_null("Health")
	if h:
		var heavy: bool = (owner_enemy as ForestEnemy).knocks_player() if is_instance_valid(owner_enemy) and owner_enemy is ForestEnemy else knock_if_unowned
		if heavy:
			h.damage(amount, from)
		else:
			h.damage_light(amount, from)


static func first_player(node: Node) -> Node3D:
	if node == null or not node.is_inside_tree():
		return null
	var ps := node.get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null


static func unshaded(color: Color, alpha := 1.0, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 1.0 or additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Vòng tròn mỏng nằm trên đất (top_level) – bán kính `radius`
static func ground_ring(radius: float, color := RED, alpha := 0.85) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.name = "GroundRing"
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 28
	t.ring_segments = 4
	r.mesh = t
	r.material_override = unshaded(color, alpha)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.top_level = true
	r.scale = Vector3(radius, 0.05, radius)
	return r


static var _fill_mesh: CylinderMesh

## Phủ màu mờ kín bên trong một vòng báo đòn diện rộng (con của vòng nên tự to nhỏ / ẩn hiện theo). Luôn nhạt hơn viền.
static func add_ring_fill(ring: MeshInstance3D, color := Color(1.0, 0.08, 0.05), alpha := 0.34) -> void:
	if _fill_mesh == null:
		_fill_mesh = CylinderMesh.new()
		_fill_mesh.top_radius = 0.9
		_fill_mesh.bottom_radius = 0.9
		_fill_mesh.height = 0.02
		_fill_mesh.radial_segments = 24
		_fill_mesh.cap_bottom = false
	var d := MeshInstance3D.new()
	d.name = "RingFill"
	d.mesh = _fill_mesh
	d.material_override = unshaded(color, alpha)
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_to_group("no_hit_flash")
	ring.add_child(d)


## Đĩa tô nhạt trên đất (vùng sẽ bị đánh)
static func ground_disc(radius: float, color := RED, alpha := 0.25) -> MeshInstance3D:
	var d := MeshInstance3D.new()
	d.name = "GroundDisc"
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 0.02
	c.radial_segments = 24
	d.mesh = c
	d.material_override = unshaded(color, alpha)
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.top_level = true
	d.scale = Vector3(radius, 1, radius)
	return d


static func burst(parent: Node, at: Vector3, color: Color, count := 10, speed := 3.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.12
	bm.material = unshaded(color)
	p.mesh = bm
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	parent.get_tree().create_timer(1.0).timeout.connect(p.queue_free)


static func scene_parent(node: Node) -> Node:
	var cs := node.get_tree().current_scene
	return cs if cs != null else node.get_parent()



const SUPPORT := preload("res://entities/enemies/support_fx.gd")
const ROCK_MESHES := ["res://assets/models/jungle/rock/rock_a_mesh.tres", "res://assets/models/jungle/rock/rock_b_mesh.tres",
	"res://assets/models/jungle/rock/rock_c_mesh.tres"]


## Va chạm mạnh xuống đất (đập, rơi, nổ – 12/2026: nhiều chiêu quái trước đây chỉ có vài hạt nhỏ, nhìn từ camera
## top-down gần như không thấy): chớp đĩa sáng, vòng sóng lan, bụi mềm cuộn lên, mảnh đá văng. `dust` = màu bụi.
static func impact(parent: Node, at: Vector3, radius: float, color: Color, dust := Color(0.82, 0.74, 0.6)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var disc := ground_disc(radius * 0.4, color.lightened(0.5), 0.75)
	parent.add_child(disc)
	disc.global_position = at + Vector3.UP * 0.04
	var ring := ground_ring(radius * 0.3, color.lightened(0.25), 0.95)
	parent.add_child(ring)
	ring.global_position = at + Vector3.UP * 0.06
	(ring.mesh as TorusMesh).inner_radius = 0.7
	var tw := parent.create_tween().set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(radius, 1, radius), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(disc.material_override, "albedo_color:a", 0.0, 0.3)
	tw.tween_property(ring, "scale", Vector3(radius * 1.35, 0.08, radius * 1.35), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(func() -> void:
		disc.queue_free()
		ring.queue_free())
	# bụi mềm (quầng tròn mờ) cuộn lên + mảnh đá văng
	SUPPORT.burst(parent, at + Vector3.UP * 0.4, dust, int(10 + radius * 6), 2.5 + radius, 0.9 + radius * 0.25, &"dot")
	burst(parent, at + Vector3.UP * 0.3, dust.darkened(0.35), int(8 + radius * 4), 4.0 + radius)


## Hình một tảng đá thật (mesh đá rừng) cỡ `size` m, tô màu `col` – cho đá ném / rơi
static func rock_visual(size: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var path: String = ROCK_MESHES[randi() % ROCK_MESHES.size()]
	var mesh := load(path) as Mesh
	if mesh == null:
		var sm := SphereMesh.new()
		sm.radial_segments = 12   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
		sm.rings = 6
		sm.radius = size * 0.5
		sm.height = size
		mesh = sm
	mi.mesh = mesh
	var aabb := mesh.get_aabb()
	var k := size / maxf(maxf(aabb.size.x, aabb.size.y), maxf(aabb.size.z, 0.01))
	mi.scale = Vector3.ONE * k
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	mi.material_override = m
	return mi


## Vệt bụi bám theo vật bay (top_level = false, tọa độ thế giới) – gắn làm con của vật
static func dust_trail(host: Node3D, col: Color, size := 0.5) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.45
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3.ZERO
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = SUPPORT._sprite_mat(SUPPORT.texture(&"dot"), col, false)
	host.add_child(p)
	p.emitting = true
	return p


## Sóng cát / bụi lan tròn trên đất (Golem đập đất…): vành dày + bụi cuộn dọc vành, lớn dần tới `radius` trong
## `secs` giây rồi tan. Chỉ là hình – lớp gọi tự tính trúng đòn.
class DustWave:
	extends Node3D

	var radius := 4.0
	var secs := 0.6
	var color := Color(0.9, 0.78, 0.55)
	var _t := 0.0
	var _ring: MeshInstance3D
	var _inner: MeshInstance3D
	var _dust: CPUParticles3D

	static func spawn(parent: Node, at: Vector3, r: float, time: float, col: Color) -> DustWave:
		var w := DustWave.new()
		w.radius = r
		w.secs = time
		w.color = col
		parent.add_child(w)
		w.global_position = at
		return w

	func _ready() -> void:
		_ring = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.62
		t.outer_radius = 1.0
		t.rings = 36
		t.ring_segments = 6
		_ring.mesh = t
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		m.emission_enabled = true
		m.emission = color * 0.35
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)
		_inner = EnemyFx.ground_disc(0.5, color.darkened(0.25), 0.4)
		_inner.top_level = false
		add_child(_inner)
		_dust = CPUParticles3D.new()
		_dust.amount = 60
		_dust.lifetime = 0.55
		_dust.local_coords = false
		_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		_dust.emission_ring_axis = Vector3.UP
		_dust.emission_ring_height = 0.1
		_dust.emission_ring_radius = 0.5
		_dust.emission_ring_inner_radius = 0.3
		_dust.direction = Vector3.UP
		_dust.spread = 35.0
		_dust.initial_velocity_min = 1.5
		_dust.initial_velocity_max = 3.0
		_dust.gravity = Vector3(0, -3, 0)
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.6))
		curve.add_point(Vector2(0.4, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
		_dust.scale_amount_curve = curve
		var q := QuadMesh.new()
		q.size = Vector2(0.8, 0.8)
		_dust.mesh = q
		_dust.material_override = SUPPORT._sprite_mat(SUPPORT.texture(&"dot"), color.lightened(0.1), false)
		add_child(_dust)
		_dust.emitting = true

	func _process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / maxf(secs, 0.01), 0.0, 1.0)
		var r := lerpf(0.5, radius, 1.0 - pow(1.0 - k, 2.0))
		_ring.scale = Vector3(r, 0.9, r)
		_inner.scale = Vector3(r * 0.9, 1, r * 0.9)
		(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.95 * (1.0 - k * k)
		(_inner.material_override as StandardMaterial3D).albedo_color.a = 0.35 * (1.0 - k)
		_dust.emission_ring_radius = r
		_dust.emission_ring_inner_radius = maxf(r - 0.35, 0.0)
		if k >= 1.0:
			_dust.emitting = false
			_ring.visible = false
			_inner.visible = false
			if _t > secs + 0.7:
				queue_free()

## Vòng báo dưới đất lớn dần trong `delay` giây rồi NỔ: Foxy trong `radius` (và không nhảy cao nếu `jump_safe`)
## mất `damage`. `on_blast(pos)` gọi lúc nổ (thêm hiệu ứng riêng).
class Blast:
	extends Node3D

	var owner_enemy: Node
	var radius := 1.2
	var delay := 0.6
	var damage := 10
	var color := RED
	var jump_safe := false
	var on_blast: Callable
	## Vật rơi từ trên xuống trúng đúng lúc nổ (xương của Kền kền…) – đặt trước khi vào cây: `drop_visual`, `drop_height`
	var drop_visual: Node3D
	var drop_height := 3.0
	var _t := 0.0
	var _ring: MeshInstance3D
	var _disc: MeshInstance3D
	var _done := false

	static func spawn(enemy: Node3D, at: Vector3, r: float, wait: float, dmg: int, col := RED) -> Blast:
		var b := Blast.new()
		b.owner_enemy = enemy
		b.radius = r
		b.delay = wait
		b.damage = dmg
		b.color = col
		EnemyFx.scene_parent(enemy).add_child(b)
		b.global_position = Vector3(at.x, EnemyFx.ground_y(enemy, at) + 0.05, at.z)
		return b

	func _ready() -> void:
		_ring = EnemyFx.ground_ring(radius, color)
		add_child(_ring)
		_disc = EnemyFx.ground_disc(radius * 0.1, color, 0.32)
		add_child(_disc)
		if drop_visual:
			add_child(drop_visual)
			drop_visual.position = Vector3.UP * drop_height

	func _physics_process(delta: float) -> void:
		if _done:
			return
		_t += delta
		var k := clampf(_t / maxf(delay, 0.01), 0.0, 1.0)
		_ring.global_position = global_position
		_disc.global_position = global_position
		_disc.scale = Vector3(radius * k, 1, radius * k)
		(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.45 + 0.25 * k
		if drop_visual:
			drop_visual.position = Vector3.UP * (drop_height * (1.0 - k * k) + 0.15)
			drop_visual.rotation += Vector3(7.0, 4.0, 0.0) * delta
		if _t < delay:
			return
		_done = true
		var pl := EnemyFx.first_player(self)
		if pl and damage > 0:
			var d := pl.global_position - global_position
			var up := d.y
			d.y = 0.0
			if d.length() <= radius and up > -1.0 and up < 1.8 and not (jump_safe and EnemyFx.player_airborne(self, pl)):
				EnemyFx.hurt(owner_enemy, pl, damage, global_position)
		if on_blast.is_valid():
			on_blast.call(global_position)
		EnemyFx.impact(get_parent(), global_position, radius, color, color.lightened(0.45))
		Sfx.play_3d(&"hammer_slam", global_position, -8.0, 0.1)
		queue_free()


## Vật ném vòng cung từ `from` tới `to` trong `secs` giây, đỉnh cao `height`; `visual` là hình (tự xoay);
## tới nơi gọi `on_land(pos)` rồi biến mất.
class Lob:
	extends Node3D

	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var secs := 0.8
	var height := 3.0
	var visual: Node3D
	var on_land: Callable
	var spin := 8.0
	var _t := 0.0

	static func launch(enemy: Node3D, a: Vector3, b: Vector3, flight: float, h: float, vis: Node3D, landed: Callable) -> Lob:
		var l := Lob.new()
		l.from = a
		l.to = b
		l.secs = flight
		l.height = h
		l.visual = vis
		l.on_land = landed
		EnemyFx.scene_parent(enemy).add_child(l)
		l.global_position = a
		return l

	func _ready() -> void:
		if visual:
			add_child(visual)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / maxf(secs, 0.01), 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * height
		global_position = p
		if visual:
			visual.rotate_x(delta * spin)
		if k >= 1.0:
			if on_land.is_valid():
				on_land.call(to)
			queue_free()
