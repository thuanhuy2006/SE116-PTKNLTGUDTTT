@tool
class_name AmberPickup
extends Area3D

## Hổ phách rừng – nguyên liệu nâng cấp vũ khí (GDD 3.7). Foxy chạm vào thì nhặt: cộng vào `AmberPickup.total`,
## HUD hiện "+N Hổ phách rừng". Tạm giữ tổng trong biến tĩnh (chưa có ProgressionManager / SaveManager) –
## khi có hệ thống lưu thì đổi `_collect()` sang gọi manager.
## Tạo bằng code: `AmberPickup.spawn(parent, vị_trí, số_lượng)` (văng nhẹ ra rồi rơi xuống), hoặc đặt sẵn trong màn.

signal collected(amount: int)

static var total := 0

@export var amount := 1
## Văng ra khi xuất hiện (rương mở, sóc đánh rơi…)
@export var pop_out := false

var _taken := false
var _vis: Node3D
var _visual_root: Node3D
var _t := 0.0
var _vel := Vector3.ZERO
var _ground_y := 0.0
var _flying := false


func _ready() -> void:
	if Engine.is_editor_hint():
		_build_visuals()
		return
	if not pop_out and SaveManager.is_cleared(self):
		_taken = true
		queue_free()
		return
	collision_layer = 0
	collision_mask = 0xFFFF
	monitoring = true
	monitorable = false
	add_to_group("amber_pickup")
	_build_visuals()
	body_entered.connect(_on_body)
	_t = randf() * TAU
	if pop_out:
		_flying = true
		_ground_y = global_position.y
		_vel = Vector3(randf_range(-1.5, 1.5), randf_range(5.0, 7.0), randf_range(-1.5, 1.5))


func _build_visuals() -> void:
	if get_node_or_null("VisualRoot") != null:
		_visual_root = get_node_or_null("VisualRoot")
		_vis = _visual_root
		return
	if get_node_or_null("Visual") != null:
		_vis = get_node_or_null("Visual")
		return
	if get_node_or_null("Shape") == null and get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = Vis.sphere_shape(0.75)
		cs.position.y = 0.5
		add_child(cs)
	_vis = _build_visual(amount)
	add_child(_vis)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if _flying:
		_vel.y -= 20.0 * delta
		global_position += _vel * delta
		if global_position.y <= _ground_y and _vel.y < 0.0:
			global_position.y = _ground_y
			_flying = false
			# Rơi trúng chỗ Foxy đang đứng: body_entered đã qua lúc còn bay → nhặt luôn
			for b in get_overlapping_bodies():
				if b.is_in_group("player") and not _taken:
					_collect()
	if _vis:
		_vis.rotation.y += delta * 1.8
		_vis.position.y = 0.55 + sin(_t * 2.6) * 0.12


func _on_body(b: Node3D) -> void:
	if _taken or _flying or not b.is_in_group("player"):
		return
	_collect()


func _collect() -> void:
	_taken = true
	Sfx.play(&"pickup_material", -2.5, 0.08)
	if not pop_out:
		SaveManager.mark_cleared(self)
	total += amount
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "progress", "amber", total)
	collected.emit(amount)
	get_tree().call_group("hud", "add_amber", amount, total)
	var t := create_tween().set_parallel()
	t.tween_property(_vis, "position:y", 2.2, 0.35).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_vis, "scale", Vector3.ONE * 0.1, 0.35)
	t.chain().tween_callback(queue_free)


static func _build_visual(n: int) -> Node3D:
	var v := Node3D.new()
	v.name = "Visual"
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.68, 0.18)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.1)
	m.emission_energy_multiplier = 1.4
	m.metallic_specular = 0.9
	m.roughness = 0.2
	var k := clampf(0.8 + n * 0.04, 0.8, 1.6)
	var gem := Vis.node(v, "Gem", Vis.sphere(0.28 * k, 0.5 * k), m, Vector3.ZERO)
	gem.scale = Vector3(0.85, 1.15, 0.85)
	gem.rotation = Vector3(0.3, 0.0, 0.25)
	# Không dùng OmniLight3D (renderer Compatibility tính đèn theo từng vật thể – nhiều viên sẽ rất nặng); phát sáng bằng emission
	return v


## Thả Hổ phách tại `pos` (thế giới): chia thành vài viên (tối đa 5 điểm / viên) văng ra xung quanh.
static func spawn(parent: Node, pos: Vector3, total_amount: int) -> void:
	var left := total_amount
	while left > 0:
		var a := mini(left, 5)
		left -= a
		var p := AmberPickup.new()
		p.amount = a
		p.pop_out = true
		p.top_level = true
		p.position = pos
		parent.add_child.call_deferred(p)
