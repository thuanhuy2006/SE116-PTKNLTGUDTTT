@tool
class_name BlastRockPile
extends StaticBody3D

## Đống đá sa thạch chặn lối – chỉ phá được bằng BÚA (Hammer).
## - Gốc node ở giữa chân đống đá (mặt đất y = 0). Đống đá trải theo trục X (bề ngang chắn lối),
##   dày theo trục Z. Hình sinh bằng code theo `random_seed` (script @tool → thấy ngay trong editor).
## - Nằm trong group `tail_hittable` và `weapon_obstacle`: Foxy trang bị Búa chém trúng thì vỡ vụn.
##   Nếu dùng vũ khí khác hoặc chém thường thì rung nhẹ và hiện thông báo gợi ý cần Búa.
##   Không còn bị nổ bởi bom/TNT (không thuộc group `explodable`).
## - Hộp va chạm cao hơn đống đá `extra_block_height` để Foxy không nhảy qua được.

signal destroyed

## Kích thước đống đá: X = bề ngang chắn lối, Y = cao, Z = dày (m).
@export var pile_size := Vector3(7.0, 3.2, 2.6):
	set(v):
		pile_size = v
		_queue_rebuild()
## Số tảng đá.
@export_range(4, 60) var rock_count := 22:
	set(v):
		rock_count = v
		_queue_rebuild()
@export var random_seed := 77:
	set(v):
		random_seed = v
		_queue_rebuild()
## Phần va chạm vô hình phía trên đống đá (chặn nhảy qua).
@export_range(0.0, 6.0, 0.1, "suffix:m") var extra_block_height := 2.5:
	set(v):
		extra_block_height = v
		_queue_rebuild()
## Sau khi nổ còn để lại vài viên đá vụn nằm 2 bên (chỉ trang trí).
@export var leave_rubble := true
## Lực tối thiểu của vụ nổ để phá được (TNT mặc định 1.0).
@export var required_power := 0.5

const DEBRIS_LIFETIME := 1.6
const GRAVITY := 24.0

var is_destroyed := false
var _rebuild_queued := false
var _visual: Node3D
var _shape: CollisionShape3D
var _debris := []   # mảng { node, vel, spin }
var _debris_time := 0.0
var _hint_cd := 0.0


func _ready() -> void:
	var existing_rocks := get_node_or_null("_Rocks") as Node3D
	var existing_shape := get_node_or_null("_Shape") as CollisionShape3D
	if existing_rocks != null and existing_shape != null:
		_visual = existing_rocks
		_shape = existing_shape
	else:
		_rebuild()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		is_destroyed = true
		if _shape != null:
			_shape.set_deferred("disabled", true)
		if _visual != null:
			_visual.visible = false
		destroyed.emit.call_deferred()
		return
	add_to_group("tail_hittable")
	add_to_group("weapon_obstacle")


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if is_destroyed:
		return
	var old_col := get_node_or_null("Col")
	if old_col:
		remove_child(old_col)
		old_col.free()
	var old_shape := get_node_or_null("_Shape")
	if old_shape:
		remove_child(old_shape)
		old_shape.free()
	var old_gen := get_node_or_null("_Generated")
	if old_gen:
		remove_child(old_gen)
		old_gen.free()
	var old_rocks := get_node_or_null("_Rocks")
	if old_rocks:
		remove_child(old_rocks)
		old_rocks.free()
	if _visual and is_instance_valid(_visual):
		remove_child(_visual)
		_visual.queue_free()
	if _shape and is_instance_valid(_shape):
		remove_child(_shape)
		_shape.queue_free()

	_visual = Node3D.new()
	_visual.name = "_Rocks"
	add_child(_visual)

	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var colors := [LowPolyKit.C_ROCK_MAIN, LowPolyKit.C_ROCK_MID, LowPolyKit.C_ROCK_HIGH, LowPolyKit.C_ROCK_DARK]
	var hx := pile_size.x * 0.5
	var hz := pile_size.z * 0.5

	# Xếp đá theo hình gò: tầng dưới to & rộng, lên cao nhỏ & dồn vào giữa
	for i in rock_count:
		var layer_t := float(i) / float(rock_count)            # 0 = tầng đáy, 1 = đỉnh
		var spread := 1.0 - layer_t * 0.7
		var size := lerpf(1.25, 0.6, layer_t) * rng.randf_range(0.8, 1.15) * clampf(pile_size.y / 3.2, 0.6, 1.6)
		var pos := Vector3(
				rng.randf_range(-hx, hx) * spread * 0.92,
				lerpf(size * 0.45, pile_size.y - size * 0.4, pow(layer_t, 0.85)),
				rng.randf_range(-hz, hz) * spread * 0.8)
		var radii := Vector3(size * rng.randf_range(0.75, 1.1), size * rng.randf_range(0.55, 0.8), size * rng.randf_range(0.7, 1.0))
		_add_rock(rng, pos, radii, colors[rng.randi() % colors.size()])
	# Vài viên nhỏ lăn ra 2 bên chân đống đá
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pos := Vector3(rng.randf_range(-hx, hx), 0.15, side * (hz + rng.randf_range(0.1, 0.6)))
		_add_rock(rng, pos, Vector3.ONE * rng.randf_range(0.22, 0.38), LowPolyKit.C_ROCK_MID)
	# Tảng chặn đá khắc vạch cảnh báo (gợi ý phải phá) – nét sơn đỏ cũ
	var warn := MeshInstance3D.new()
	var st := LowPolyKit.begin()
	var front := Vector3(rng.randf_range(-hx * 0.3, hx * 0.3), pile_size.y * 0.35, hz * 0.55)
	for k in 3:
		LowPolyKit.box(st, Transform3D(Basis(Vector3.BACK, deg_to_rad(35.0)), front + Vector3(-0.35 + k * 0.35, 0, 0.42)),
				Vector3(0.1, 0.5, 0.04), Color(0.62, 0.16, 0.10), Color(0.7, 0.2, 0.12))
	warn.mesh = LowPolyKit.commit(st)
	warn.name = "WarningMarks"
	_visual.add_child(warn)

	_shape = CollisionShape3D.new()
	_shape.name = "_Shape"
	var box := BoxShape3D.new()
	var total_h := pile_size.y + extra_block_height
	box.size = Vector3(pile_size.x, total_h, pile_size.z)
	_shape.shape = box
	_shape.position = Vector3(0, total_h * 0.5, 0)
	add_child(_shape)


func _add_rock(rng: RandomNumberGenerator, pos: Vector3, radii: Vector3, col: Color) -> void:
	var st := LowPolyKit.begin()
	LowPolyKit.rock(st, Vector3.ZERO, radii, rng, col, 0.28, 4, 7)
	var mi := MeshInstance3D.new()
	mi.mesh = LowPolyKit.commit(st)
	mi.position = pos
	mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
	_visual.add_child(mi)


## Khoảng cách từ tâm vụ nổ tới bề mặt hộp đống đá (TNT dùng để xét tầm nổ).
func get_blast_distance(origin: Vector3) -> float:
	var local := to_local(origin)
	var half := Vector3(pile_size.x, pile_size.y, pile_size.z) * 0.5
	var c := Vector3(0, half.y, 0)
	var d := (local - c).abs() - half
	return Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length()


## Tác động từ đòn đánh cận chiến của Foxy. Chỉ vỡ khi người chơi cầm Búa (WEAPON_HAMMER).
func on_tail_hit(from: Vector3 = Vector3.ZERO, _from_echo: bool = false) -> void:
	if is_destroyed or Engine.is_editor_hint():
		return
	var player := _find_player()
	if player and player.get("current_weapon") == &"Hammer":
		break_pile(from if from != Vector3.ZERO else (player.global_position if player else global_position), 1.2)
		return

	# Không dùng Búa -> rung nhẹ báo hiệu và hiện thông báo trên HUD
	_play_hit_shake()
	if _hint_cd <= 0.0:
		_hint_cd = 3.0
		var tree := get_tree()
		if tree:
			tree.call_group("hud", "flash_message", "Cần Búa để đập vỡ đống đá này!", 2.0)


func _play_hit_shake() -> void:
	if _visual == null:
		return
	var t := create_tween()
	t.tween_property(_visual, "position:x", 0.08, 0.04)
	t.tween_property(_visual, "position:x", -0.08, 0.04)
	t.tween_property(_visual, "position:x", 0.0, 0.04)


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null


## Phá vỡ đống đá: đá văng tứ phía, bụi mù, tắt va chạm và phát signal `destroyed`.
func break_pile(origin: Vector3, power: float = 1.0) -> void:
	if is_destroyed or Engine.is_editor_hint():
		return
	is_destroyed = true
	SaveManager.mark_cleared(self)
	if _shape != null:
		_shape.set_deferred("disabled", true)
	remove_from_group("tail_hittable")
	remove_from_group("weapon_obstacle")

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var children := _visual.get_children()
	for i in children.size():
		var node: Node3D = children[i]
		var keep := leave_rubble and i % 5 == 0 and node.name != "WarningMarks"
		if keep:
			# Đá vụn văng nhẹ ra 2 bên rồi nằm lại
			var tw := create_tween()
			var side := Vector3(signf(node.position.x) * rng.randf_range(0.6, 1.5), 0, rng.randf_range(-1.0, 1.0))
			tw.tween_property(node, "position", Vector3(node.position.x, 0.2, node.position.z) + side, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(node, "scale", Vector3.ONE * 0.45, 0.45)
			continue
		var dir := global_transform.basis * node.position + global_position - origin
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var vel := dir * rng.randf_range(5.0, 11.0) * power + Vector3.UP * rng.randf_range(5.0, 10.0)
		var spin := Vector3(rng.randf_range(-8, 8), rng.randf_range(-8, 8), rng.randf_range(-8, 8))
		_debris.append({"node": node, "vel": global_transform.basis.inverse() * vel, "spin": spin})
	_spawn_dust()
	destroyed.emit()


## Đã vô hiệu hóa việc nổ bởi bom/TNT theo yêu cầu cơ chế mới (chỉ dùng Búa đập vỡ).
func explode(_origin: Vector3, _power: float = 1.0) -> void:
	pass


func _physics_process(delta: float) -> void:
	if _debris.is_empty():
		return
	_debris_time += delta
	var fade := clampf((_debris_time - DEBRIS_LIFETIME * 0.6) / (DEBRIS_LIFETIME * 0.4), 0.0, 1.0)
	for d in _debris:
		var node: Node3D = d.node
		if not is_instance_valid(node):
			continue
		var vel: Vector3 = d.vel
		vel.y -= GRAVITY * delta
		d.vel = vel
		node.position += vel * delta
		node.rotation += d.spin * delta
		node.scale = Vector3.ONE * maxf(1.0 - fade, 0.01)
	if _debris_time >= DEBRIS_LIFETIME:
		for d in _debris:
			if is_instance_valid(d.node):
				d.node.queue_free()
		_debris.clear()


func _spawn_dust() -> void:
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.one_shot = true
	p.amount = 40
	p.lifetime = 1.4
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = pile_size * 0.5
	p.position = Vector3(0, pile_size.y * 0.5, 0)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -2.0, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.2, 1.2)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var grad := Gradient.new()
	grad.set_color(0, Color(LowPolyKit.C_SAND, 0.9))
	grad.set_color(1, Color(LowPolyKit.C_ROCK_MID, 0.0))
	p.color_ramp = grad
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.2).timeout.connect(p.queue_free)


## Huy hiệu InteractHighlight: icon vũ khí cần dùng (12/2026)
func interact_weapon() -> StringName:
	return &"Hammer"
