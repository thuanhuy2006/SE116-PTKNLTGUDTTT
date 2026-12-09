@tool
class_name DestructibleContainer
extends StaticBody3D

## Vật thể thùng gỗ hoặc bình gốm có thể phá hủy (dùng cho map Sa mạc).
## - Chém bằng quất đuôi/kiếm (group tail_hittable) hoặc bắn bằng súng -> vỡ tung mảnh vụn,
##   bụi cát bốc lên, tắt va chạm và tự hủy.
## - Có sẵn hook `_drop_loot()` để bổ sung rơi bình máu (HealthPickup) hoặc nguyên liệu sau này.

signal destroyed

enum Kind {
	CLAY_POT,     ## Bình gốm đất nung sa mạc
	WOODEN_CRATE, ## Thùng gỗ sa mạc cũ
}

@export var kind: Kind = Kind.CLAY_POT:
	set(v):
		kind = v
		_queue_rebuild()

@export_range(0.5, 2.5, 0.05) var model_scale: float = 1.0:
	set(v):
		model_scale = v
		_queue_rebuild()

## Cho phép rơi vật phẩm (mặc định false theo yêu cầu hiện tại, bật true khi cần).
@export var enable_drop: bool = false
@export_range(0.0, 1.0, 0.05) var drop_chance: float = 1.0

const C_CLAY := Color(0.78, 0.45, 0.26)       # Đất nung sa mạc
const C_CLAY_DARK := Color(0.55, 0.30, 0.16)
const C_CLAY_LIP := Color(0.85, 0.52, 0.32)
const C_POT_PATTERN := Color(0.35, 0.20, 0.12)

const DEBRIS_LIFETIME := 1.2
const GRAVITY := 18.0

var is_destroyed := false
var _rebuild_queued := false
var _visual: Node3D
var _col_shape: CollisionShape3D
var _debris: Array[Dictionary] = []
var _debris_time := 0.0


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		is_destroyed = true
		queue_free()
		return
	add_to_group("tail_hittable")
	_setup_shot_detector()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if is_destroyed:
		return
	if _visual and is_instance_valid(_visual):
		remove_child(_visual)
		_visual.queue_free()
	if _col_shape and is_instance_valid(_col_shape):
		remove_child(_col_shape)
		_col_shape.queue_free()

	_visual = Node3D.new()
	_visual.name = "_Visual"
	add_child(_visual)

	var st := LowPolyKit.begin()
	var col_shape_3d: Shape3D

	if kind == Kind.CLAY_POT:
		col_shape_3d = _build_clay_pot(st)
	else:
		col_shape_3d = _build_wooden_crate(st)

	var mi := MeshInstance3D.new()
	mi.name = "ContainerMesh"
	mi.mesh = LowPolyKit.commit(st)
	_visual.add_child(mi)

	_col_shape = CollisionShape3D.new()
	_col_shape.name = "_ColShape"
	_col_shape.shape = col_shape_3d
	add_child(_col_shape)


# ---------------------------------------------------------------------
# Tạo hình Bình gốm (Clay Pot)
# ---------------------------------------------------------------------
func _build_clay_pot(st: SurfaceTool) -> Shape3D:
	var s := model_scale
	var segs := 10
	var rings: Array[Dictionary] = [
		{"y": 0.0 * s, "r": 0.22 * s, "col": C_CLAY_DARK},
		{"y": 0.22 * s, "r": 0.42 * s, "col": C_CLAY},
		{"y": 0.45 * s, "r": 0.48 * s, "col": C_CLAY_LIP},
		{"y": 0.65 * s, "r": 0.38 * s, "col": C_POT_PATTERN}, # Vành đai hoa văn
		{"y": 0.78 * s, "r": 0.24 * s, "col": C_CLAY},         # Cổ bình thắt lại
		{"y": 0.88 * s, "r": 0.30 * s, "col": C_CLAY_LIP},     # Miệng bình loe
	]

	# Các tầng thân bình
	for i in rings.size() - 1:
		var r0: Dictionary = rings[i]
		var r1: Dictionary = rings[i + 1]
		LowPolyKit.cylinder(st, Vector3(0, r0.y, 0), Vector3(0, r1.y, 0), r0.r, r1.r, segs, r0.col)

	# Đáy bình
	var b_y: float = rings[0].y
	var b_r: float = rings[0].r
	for k in segs:
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var p0 := Vector3(cos(a0) * b_r, b_y, sin(a0) * b_r)
		var p1 := Vector3(cos(a1) * b_r, b_y, sin(a1) * b_r)
		LowPolyKit.tri(st, Vector3(0, b_y, 0), p1, p0, C_CLAY_DARK)

	# Miệng bình (khoét lõm vào trong)
	var t_y: float = rings[rings.size() - 1].y
	var t_r: float = rings[rings.size() - 1].r
	for k in segs:
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var p0 := Vector3(cos(a0) * t_r, t_y, sin(a0) * t_r)
		var p1 := Vector3(cos(a1) * t_r, t_y, sin(a1) * t_r)
		var i0 := Vector3(cos(a0) * t_r * 0.6, t_y - 0.12 * s, sin(a0) * t_r * 0.6)
		var i1 := Vector3(cos(a1) * t_r * 0.6, t_y - 0.12 * s, sin(a1) * t_r * 0.6)
		LowPolyKit.quad(st, p0, p1, i1, i0, C_CLAY_DARK.darkened(0.2))

	var shape := CylinderShape3D.new()
	shape.radius = 0.46 * s
	shape.height = 0.88 * s
	_col_shape_pos = Vector3(0, 0.44 * s, 0)
	return shape


# ---------------------------------------------------------------------
# Tạo hình Thùng gỗ (Wooden Crate)
# ---------------------------------------------------------------------
func _build_wooden_crate(st: SurfaceTool) -> Shape3D:
	var s := model_scale * 0.8
	var wood := LowPolyKit.C_WOOD.lerp(LowPolyKit.C_WOOD_GREY, 0.3)
	var wood_dark := LowPolyKit.C_WOOD_DARK

	# Thân thùng chính
	LowPolyKit.box(st, Transform3D(Basis(), Vector3(0, s * 0.5, 0)), Vector3(s, s, s), wood.darkened(0.08), wood)

	# Các nẹp góc kim loại rỉ sét & thanh chéo gia cố
	var iron := Color(0.38, 0.32, 0.28)
	var b_t := s * 0.08
	# 4 nẹp cạnh đứng
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			LowPolyKit.box(st, Transform3D(Basis(), Vector3(x * (s * 0.5 - b_t * 0.4), s * 0.5, z * (s * 0.5 - b_t * 0.4))),
					Vector3(b_t, s * 1.02, b_t), iron, iron.lightened(0.05))

	# Nẹp viền trên và dưới
	for y in [b_t * 0.5, s - b_t * 0.5]:
		LowPolyKit.box(st, Transform3D(Basis(), Vector3(0, y, 0)), Vector3(s + 0.02, b_t, s + 0.02), iron.darkened(0.05), iron)

	var shape := BoxShape3D.new()
	shape.size = Vector3(s, s, s)
	_col_shape_pos = Vector3(0, s * 0.5, 0)
	return shape

var _col_shape_pos := Vector3.ZERO


func _setup_shot_detector() -> void:
	# Vùng nhận đạn súng (HurtArea3D layer 16)
	var det := HurtArea3D.new()
	det.name = "ShotDetector"
	det.collision_layer = 16
	det.collision_mask = 32 # bullet layer
	det.monitorable = true
	det.monitoring = true
	var dcs := CollisionShape3D.new()
	var dbox := BoxShape3D.new()
	var s := model_scale
	dbox.size = Vector3(1.2 * s, 1.3 * s, 1.2 * s)
	dcs.shape = dbox
	dcs.position = Vector3(0, 0.5 * s, 0)
	det.add_child(dcs)
	add_child(det)
	det.area_entered.connect(_on_shot)
	det.hurt.connect(func(_d: Vector3, _dmg: float): smash())


func _on_shot(area: Area3D) -> void:
	if area.collision_layer & 32: # trúng đạn bullet
		smash()


## Nhận đòn đánh cận chiến (quất đuôi / kiếm Foxy)
func on_tail_hit(_attacker_pos: Vector3 = Vector3.ZERO, _from_echo := false) -> void:
	smash()


func take_damage(_dir: Vector3 = Vector3.ZERO, _dmg: float = 1.0) -> void:
	smash()


func bullet_hit() -> void:
	smash()


## Kích hoạt phá vỡ thùng/bình
func smash() -> void:
	if is_destroyed or Engine.is_editor_hint():
		return
	is_destroyed = true
	SaveManager.mark_cleared(self)

	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.set_deferred("disabled", true)

	var det := get_node_or_null("ShotDetector")
	if det:
		det.set_deferred("monitoring", false)
		det.set_deferred("monitorable", false)

	# Lắc nhẹ rồi phát nổ mảnh vụn
	var tw := create_tween()
	tw.tween_property(_visual, "position:x", 0.06, 0.03)
	tw.tween_property(_visual, "position:x", -0.06, 0.03)
	tw.tween_callback(_burst_debris)


func _burst_debris() -> void:
	_visual.visible = false
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var count := 10 if kind == Kind.CLAY_POT else 8
	var debris_col := C_CLAY if kind == Kind.CLAY_POT else LowPolyKit.C_WOOD
	for i in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := rng.randf_range(0.08, 0.18) * model_scale
		bm.size = Vector3(sz, sz * rng.randf_range(0.4, 1.2), sz)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = debris_col.lightened(rng.randf_range(-0.1, 0.1))
		mat.roughness = 0.9
		bm.material = mat
		mi.mesh = bm
		mi.position = _col_shape_pos + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.15, 0.15))
		add_child(mi)

		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.5, 1.5), rng.randf_range(-1.0, 1.0)).normalized()
		var vel := dir * rng.randf_range(3.0, 6.5)
		var spin := Vector3(rng.randf_range(-10, 10), rng.randf_range(-10, 10), rng.randf_range(-10, 10))
		_debris.append({"node": mi, "vel": vel, "spin": spin})

	_spawn_dust()
	_drop_loot()
	destroyed.emit()


func _physics_process(delta: float) -> void:
	if _debris.is_empty():
		return
	_debris_time += delta
	var fade := clampf((_debris_time - DEBRIS_LIFETIME * 0.6) / (DEBRIS_LIFETIME * 0.4), 0.0, 1.0)
	for d: Dictionary in _debris:
		var node: Node3D = d["node"]
		if not is_instance_valid(node):
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= GRAVITY * delta
		d["vel"] = vel
		node.position += vel * delta
		node.rotation += (d["spin"] as Vector3) * delta
		node.scale = Vector3.ONE * maxf(1.0 - fade, 0.01)

	if _debris_time >= DEBRIS_LIFETIME:
		for d: Dictionary in _debris:
			if is_instance_valid(d["node"]):
				d["node"].queue_free()
		_debris.clear()
		queue_free()


func _spawn_dust() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 16
	p.lifetime = 0.7
	p.explosiveness = 0.95
	p.position = _col_shape_pos
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0, -2.5, 0)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.22
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.4, 0.4)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var grad := Gradient.new()
	grad.set_color(0, Color(LowPolyKit.C_SAND, 0.8))
	grad.set_color(1, Color(LowPolyKit.C_ROCK_MID, 0.0))
	p.color_ramp = grad
	add_child(p)
	p.emitting = true


## Hook rơi đồ (máu / nguyên liệu) - đã thiết kế sẵn sàng
func _drop_loot() -> void:
	if not enable_drop:
		return
	if randf() > drop_chance:
		return
	var pickup_script = load("res://components/pickups/health_pickup.gd")
	if pickup_script:
		var p: Area3D = Area3D.new()
		p.set_script(pickup_script)
		p.top_level = true
		p.position = global_position + Vector3.UP * 0.35
		get_parent().add_child.call_deferred(p)
