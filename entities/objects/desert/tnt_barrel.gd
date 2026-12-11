@tool
class_name TntBarrel
extends StaticBody3D

## Thùng thuốc nổ TNT cũ (thùng gỗ + bó thuốc nổ đỏ có ngòi) – kích hoạt bằng SÚNG.
## - Đạn của Foxy (`PlayerBullet`, lớp va chạm `bullet` = 32) bay vào vùng `ShotDetector` → châm ngòi
##   (`fuse_time` giây: ngòi tóe lửa, thùng nhấp nháy đỏ, phình nhẹ) → NỔ.
##   Kiếm / búa mặc định KHÔNG kích hoạt (bật `melee_can_trigger` nếu muốn).
## - Khi nổ: mọi node trong group `explodable` trong tầm `blast_radius` (tính tới bề mặt nếu node có
##   `get_blast_distance(origin)`) và mọi node trong `targets` nhận `explode(global_position, power)`
##   → phá `BlastRockPile`, kích nổ dây chuyền TNT khác. Foxy đứng trong `player_damage_radius`
##   bị trừ `player_damage` máu (qua node `Health`).
## - Gốc node ở chân thùng (mặt đất y = 0).

signal ignited
signal exploded(origin: Vector3)

## Thời gian cháy ngòi trước khi nổ (s).
@export_range(0.0, 5.0, 0.05, "suffix:s") var fuse_time := 1.4
## Tầm nổ phá vật thể `explodable` (m).
@export_range(1.0, 20.0, 0.25, "suffix:m") var blast_radius := 5.5
## Lực nổ truyền cho `explode()`.
@export var power := 1.0
## Vật luôn bị phá dù ở ngoài tầm (ví dụ đống đá đặt hơi xa).
@export var targets: Array[NodePath] = []
## Sát thương lên Foxy nếu đứng gần (0 = không gây sát thương).
@export var player_damage := 15
@export_range(0.0, 15.0, 0.25, "suffix:m") var player_damage_radius := 3.5
## Lớp va chạm của đạn kích hoạt TNT (mặc định lớp 6 `bullet` = 32).
@export_flags_3d_physics var trigger_layers := 32
## Cho phép đòn cận chiến (group `tail_hittable`) châm ngòi.
@export var melee_can_trigger := false
## Rung camera khi nổ.
@export var camera_shake := 0.35

enum State { IDLE, FUSE, EXPLODED }

var state := State.IDLE
var _visual: Node3D
var _mat: ShaderMaterial
var _sparks: CPUParticles3D
var _fuse_light: OmniLight3D
var _fuse_tip := Vector3.ZERO
var _fuse_timer := 0.0


func _ready() -> void:
	_build_visual()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		state = State.EXPLODED
		queue_free()
		return
	add_to_group("explodable")
	if melee_can_trigger:
		add_to_group("tail_hittable")
	_build_collision()


# ---------------------------------------------------------------------
# Hình
# ---------------------------------------------------------------------

func _build_visual() -> void:
	if _visual and is_instance_valid(_visual):
		_visual.queue_free()
	_visual = Node3D.new()
	_visual.name = "_Visual"
	add_child(_visual)

	_mat = LowPolyKit.make_material(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var st := LowPolyKit.begin()
	var wood := LowPolyKit.C_WOOD.lerp(LowPolyKit.C_WOOD_GREY, 0.35)
	var wood_dark := LowPolyKit.C_WOOD_DARK

	# Thùng gỗ 0.9 m: các tấm ván ngang + khung góc + nắp
	var s := 0.9
	for k in 4:
		var y := 0.06 + float(k) * 0.21 + 0.1
		var col := wood if k % 2 == 0 else wood.darkened(0.08)
		LowPolyKit.box(st, Transform3D(Basis(), Vector3(0, y, 0)), Vector3(s, 0.19, s), col.darkened(0.1), col)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			LowPolyKit.box(st, Transform3D(Basis(), Vector3(x * (s * 0.5 - 0.02), 0.45, z * (s * 0.5 - 0.02))), Vector3(0.1, 0.92, 0.1), wood_dark, wood_dark)
	LowPolyKit.box(st, Transform3D(Basis(Vector3.UP, 0.04), Vector3(0, 0.93, 0)), Vector3(s + 0.04, 0.07, s + 0.04), wood_dark, wood.lightened(0.05))
	# Băng sơn đỏ quanh thân thùng (cảnh báo)
	LowPolyKit.box(st, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(s + 0.02, 0.2, s + 0.02), Color(0.72, 0.12, 0.08), Color(0.72, 0.12, 0.08))

	# Bó 6 thỏi thuốc nổ đỏ trên nắp, buộc 2 vòng dây
	var red := Color(0.80, 0.14, 0.10)
	var top_y := 0.965
	var sticks := [Vector2(-0.13, -0.08), Vector2(0.0, -0.1), Vector2(0.13, -0.08), Vector2(-0.12, 0.07), Vector2(0.01, 0.06), Vector2(0.14, 0.08)]
	for p: Vector2 in sticks:
		var b := Vector3(p.x, top_y, p.y)
		LowPolyKit.cylinder(st, b, b + Vector3(0, 0.5, 0), 0.075, 0.075, 7, red, true)
		LowPolyKit.cylinder(st, b + Vector3(0, 0.5, 0), b + Vector3(0, 0.53, 0), 0.06, 0.04, 7, Color(0.92, 0.85, 0.7), true)
	for ry in [0.12, 0.38]:
		LowPolyKit.cylinder(st, Vector3(0.0, top_y + ry - 0.03, -0.01), Vector3(0.0, top_y + ry + 0.03, -0.01), 0.25, 0.25, 9, LowPolyKit.C_ROPE.darkened(0.1))
	# Ngòi nổ cong
	var fuse := PackedVector3Array([Vector3(0.01, top_y + 0.53, 0.06), Vector3(0.05, top_y + 0.68, 0.1), Vector3(0.16, top_y + 0.78, 0.12), Vector3(0.26, top_y + 0.8, 0.06)])
	LowPolyKit.rope(st, fuse, 0.018, Color(0.25, 0.22, 0.2), 4)
	_fuse_tip = fuse[fuse.size() - 1]

	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = LowPolyKit.commit(st, _mat)
	_visual.add_child(mi)

	# Chữ TNT trên mặt trước (camera nhìn từ phía nam / +Z) và mặt trên
	for face in [0, 1]:
		var label := Label3D.new()
		label.text = "TNT"
		label.font_size = 96
		label.pixel_size = 0.0032
		label.outline_size = 16
		label.modulate = Color(1.0, 0.92, 0.75)
		label.outline_modulate = Color(0.25, 0.05, 0.02)
		if face == 0:
			label.position = Vector3(0, 0.5, s * 0.5 + 0.025)
		else:
			label.position = Vector3(0, 0.5, -(s * 0.5 + 0.025))
			label.rotation = Vector3(0, PI, 0)
		_visual.add_child(label)


func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.95, 1.5, 0.95)
	cs.shape = box
	cs.position = Vector3(0, 0.75, 0)
	add_child(cs)

	# Vùng nhận đạn rộng hơn thân thùng một chút (dễ bắn trúng)
	var det := HurtArea3D.new()
	det.name = "ShotDetector"
	det.collision_layer = 16   # enemy_hurt: HitArea3D của đạn nhận ra → đạn tự hủy
	det.collision_mask = trigger_layers
	det.monitorable = true
	det.monitoring = true
	var dcs := CollisionShape3D.new()
	var dbox := BoxShape3D.new()
	dbox.size = Vector3(1.5, 2.0, 1.5)
	dcs.shape = dbox
	dcs.position = Vector3(0, 0.9, 0)
	det.add_child(dcs)
	add_child(det)
	det.area_entered.connect(_on_shot)
	det.hurt.connect(func(_d: Vector3, _dmg: float): ignite())


# ---------------------------------------------------------------------
# Kích hoạt
# ---------------------------------------------------------------------

func _on_shot(area: Area3D) -> void:
	if (area.collision_layer & trigger_layers) != 0 or area is HitArea3D:
		ignite()


## Nhận sát thương từ HitArea3D (đạn, vũ khí, hiệu ứng).
func take_damage(_dir: Vector3 = Vector3.ZERO, _dmg: float = 1.0) -> void:
	ignite()


## Khi trúng đạn.
func bullet_hit() -> void:
	ignite()


## Đòn cận chiến (chỉ khi `melee_can_trigger`).
func on_tail_hit(_attacker_pos: Vector3 = Vector3.ZERO, _from_echo := false) -> void:
	if melee_can_trigger:
		ignite()


## Châm ngòi (gọi từ code khác cũng được, ví dụ súng của Foxy3D sau này).
func ignite() -> void:
	if state != State.IDLE or Engine.is_editor_hint():
		return
	state = State.FUSE
	_fuse_timer = fuse_time
	ignited.emit()
	_start_fuse_fx()
	if fuse_time <= 0.0:
		_explode()


## Bị vụ nổ khác chạm tới → nổ dây chuyền sau một nhịp ngắn.
func explode(_origin: Vector3, _power: float = 1.0) -> void:
	if state == State.EXPLODED:
		return
	if state == State.IDLE:
		state = State.FUSE
		_fuse_timer = 0.15
		_start_fuse_fx()


func get_blast_distance(origin: Vector3) -> float:
	return maxf(global_position.distance_to(origin) - 0.6, 0.0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or state != State.FUSE:
		return
	_fuse_timer -= delta
	# Nhấp nháy đỏ – trắng, nhanh dần khi sắp nổ
	var urgency := 1.0 - clampf(_fuse_timer / maxf(fuse_time, 0.01), 0.0, 1.0)
	var freq := lerpf(5.0, 18.0, urgency)
	var on := sin(Time.get_ticks_msec() * 0.001 * freq * TAU) > 0.0
	_mat.set_shader_parameter("tint", Color(2.2, 0.7, 0.55) if on else Color(1, 1, 1))
	var pulse := 1.0 + urgency * 0.12 + (0.04 if on else 0.0)
	_visual.scale = Vector3(pulse, pulse, pulse)
	if _fuse_light:
		_fuse_light.light_energy = randf_range(1.2, 2.6)
	if _fuse_timer <= 0.0:
		_explode()


func _start_fuse_fx() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.amount = 24
	_sparks.lifetime = 0.35
	_sparks.position = _fuse_tip
	_sparks.direction = Vector3.UP
	_sparks.spread = 80.0
	_sparks.initial_velocity_min = 1.5
	_sparks.initial_velocity_max = 3.5
	_sparks.gravity = Vector3(0, -6, 0)
	_sparks.scale_amount_min = 0.05
	_sparks.scale_amount_max = 0.1
	_sparks.mesh = _particle_mesh(Vector2(1, 1), false)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.5))
	g.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	_sparks.color_ramp = g
	_visual.add_child(_sparks)
	_sparks.emitting = true

	_fuse_light = OmniLight3D.new()
	_fuse_light.light_color = Color(1.0, 0.6, 0.25)
	_fuse_light.omni_range = 3.0
	_fuse_light.position = _fuse_tip
	_visual.add_child(_fuse_light)


func _explode() -> void:
	if state == State.EXPLODED:
		return
	state = State.EXPLODED
	SaveManager.mark_cleared(self)
	var origin := global_position + Vector3(0, 0.6, 0)

	# Tắt va chạm, ẩn thùng
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
		elif c is Area3D:
			c.set_deferred("monitoring", false)
			c.set_deferred("monitorable", false)
	_visual.visible = false

	_spawn_explosion_fx(origin)
	_apply_blast(origin)
	_damage_player(origin)
	_shake_camera()
	exploded.emit(origin)
	get_tree().create_timer(2.5).timeout.connect(queue_free)


func _apply_blast(origin: Vector3) -> void:
	var hit := {}
	for path in targets:
		var n := get_node_or_null(path)
		if n and n.has_method("explode"):
			hit[n] = true
	for n in get_tree().get_nodes_in_group("explodable"):
		if n == self or not (n is Node3D) or not n.has_method("explode"):
			continue
		var dist: float = n.get_blast_distance(origin) if n.has_method("get_blast_distance") else (n as Node3D).global_position.distance_to(origin)
		if dist <= blast_radius:
			hit[n] = true
	for n in hit:
		n.explode(origin, power)


func _damage_player(origin: Vector3) -> void:
	if player_damage <= 0:
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and (p as Node3D).global_position.distance_to(origin) <= player_damage_radius:
			var health := p.get_node_or_null("Health")
			if health and health.has_method("damage"):
				health.damage(player_damage, origin)


func _shake_camera() -> void:
	var settings := get_node_or_null("/root/SettingsManager")
	var amount: float = camera_shake * (settings.screen_shake if settings else 1.0)  # Cài đặt → Độ rung màn hình
	if amount <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var tw := cam.create_tween()
	for i in 8:
		var k := amount * (1.0 - float(i) / 8.0)
		tw.tween_property(cam, "h_offset", randf_range(-k, k), 0.03)
		tw.parallel().tween_property(cam, "v_offset", randf_range(-k, k), 0.03)
	tw.tween_property(cam, "h_offset", 0.0, 0.05)
	tw.parallel().tween_property(cam, "v_offset", 0.0, 0.05)


# ---------------------------------------------------------------------
# Hiệu ứng nổ (node độc lập, tự hủy)
# ---------------------------------------------------------------------

func _spawn_explosion_fx(origin: Vector3) -> void:
	var fx := Node3D.new()
	fx.name = "TntExplosionFx"
	var host := get_parent() if get_parent() else self
	host.add_child(fx)
	fx.global_position = origin

	# Quả cầu lửa
	var fire := _make_burst(36, 0.7, 0.98, 3.0, 9.0, 1.4, 2.8,
			[Color(1.0, 0.95, 0.6), Color(1.0, 0.55, 0.12), Color(0.55, 0.15, 0.05, 0.0)], Vector3(0, 1.5, 0))
	fx.add_child(fire)
	# Khói
	var smoke := _make_burst(28, 1.8, 0.85, 1.5, 4.5, 1.8, 3.5,
			[Color(0.45, 0.38, 0.32, 0.85), Color(0.35, 0.3, 0.27, 0.5), Color(0.3, 0.27, 0.25, 0.0)], Vector3(0, 1.2, 0))
	smoke.damping_min = 1.5
	smoke.damping_max = 2.5
	fx.add_child(smoke)
	# Mảnh gỗ văng
	var chips := _make_burst(20, 1.0, 1.0, 6.0, 12.0, 0.12, 0.25,
			[LowPolyKit.C_WOOD, LowPolyKit.C_WOOD_DARK, Color(LowPolyKit.C_WOOD_DARK, 0.0)], Vector3(0, -18, 0))
	chips.mesh = _particle_mesh(Vector2(1, 1), false)
	fx.add_child(chips)

	# Vòng sóng xung kích
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 0.85, 0.55, 0.8)
	torus.material = ring_mat
	ring.mesh = torus
	ring.position = Vector3(0, -0.4, 0)
	ring.scale = Vector3(0.3, 0.3, 0.3)
	fx.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(blast_radius, 1.0, blast_radius), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring_mat, "albedo_color:a", 0.0, 0.4)

	# Ánh chớp
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 8.0
	light.omni_range = blast_radius * 2.0
	fx.add_child(light)
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.6).set_ease(Tween.EASE_OUT)

	for c in fx.get_children():
		if c is CPUParticles3D:
			c.emitting = true
	fx.get_tree().create_timer(3.0).timeout.connect(fx.queue_free)


func _make_burst(amount: int, lifetime: float, explosiveness: float, v_min: float, v_max: float,
		s_min: float, s_max: float, colors: Array, gravity: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = explosiveness
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.damping_min = 4.0
	p.damping_max = 6.0
	p.gravity = gravity
	p.scale_amount_min = s_min
	p.scale_amount_max = s_max
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	p.mesh = _particle_mesh(Vector2(1, 1), true)
	var g := Gradient.new()
	g.set_color(0, colors[0])
	g.set_color(1, colors[colors.size() - 1])
	if colors.size() > 2:
		g.add_point(0.4, colors[1])
	p.color_ramp = g
	return p


func _particle_mesh(size: Vector2, billboard: bool) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		var q := QuadMesh.new()
		q.size = size
		q.material = mat
		return q
	var b := BoxMesh.new()
	b.size = Vector3(size.x, size.y, size.x)
	b.material = mat
	return b


## Huy hiệu InteractHighlight: icon vũ khí cần dùng (12/2026)
func interact_weapon() -> StringName:
	return &"Gun"
