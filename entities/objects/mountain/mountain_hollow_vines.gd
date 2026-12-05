class_name MountainHollowVines
extends StaticBody3D

## Màn dây leo che hốc cây giữ cọc Búa của Ấn 1. Chỉ Kiếm chém đứt được.
## Cọc đọc màn này qua `cover_source` (cần `is_on` và `blocked_hint`).
## Khung chung của các vật che Ấn (tro bụi – Quạt, chuông xích – Súng): đúng vũ khí thì
## đếm nhát rồi `set_cleared`, sai vũ khí thì rung + nhắc HUD.

## Phát đúng 1 lần khi vật che được gỡ.
signal cleared

@export var required_weapon: StringName = &"Sword"
@export var hits_needed: int = 2
@export var blocked_hint: String = "Cọc bị dây leo che kín – dùng Kiếm chém đứt!"
@export var wrong_hint: String = "Dây leo dai quá – phải chém bằng Kiếm!"

## true = đã gỡ che.
var is_on: bool = false

const WILT_COLOR := Color(0.55, 0.45, 0.3)
const FALL_DROP := 0.6
const FALL_TIME := 0.7

var _hits: int = 0
var _hint_cd: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		set_cleared(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight() -> bool:
	return not is_on


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if is_on:
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake()
		_show_wrong_hint()
		return
	_hits += 1
	if _hits >= hits_needed:
		set_cleared(false)
	else:
		_shake()
		_burst_leaves()


## Gỡ che. `instant` = bỏ hiệu ứng (nạp lại từ save).
func set_cleared(instant: bool) -> void:
	if is_on:
		return
	is_on = true
	var col := get_node_or_null("Col") as CollisionShape3D
	if col != null:
		col.disabled = true
	_wilt_crown()
	for part_name in ["Curtain", "Blooms"]:
		var n := get_node_or_null("Model/%s" % part_name) as Node3D
		if n == null:
			continue
		if instant or not is_inside_tree():
			n.visible = false
			continue
		var tw := create_tween().set_parallel(true)
		tw.tween_property(n, "position:y", n.position.y - FALL_DROP, FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "scale", Vector3.ONE * 0.01, FALL_TIME)
		tw.chain().tween_callback(n.set_visible.bind(false))
	if not instant:
		_burst_leaves()
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	cleared.emit()


## Tán Crown ngả màu héo (material nhân bản, không đụng resource dùng chung).
func _wilt_crown() -> void:
	var crown := get_node_or_null("Model/Crown") as MeshInstance3D
	if crown == null or crown.mesh == null:
		return
	for i in crown.mesh.get_surface_count():
		var m := crown.get_active_material(i) as StandardMaterial3D
		if m == null:
			continue
		var dup := m.duplicate() as StandardMaterial3D
		dup.albedo_color = dup.albedo_color * WILT_COLOR
		crown.set_surface_override_material(i, dup)


func _shake() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(model, "position:x", 0.06, 0.04)
	tw.tween_property(model, "position:x", -0.06, 0.04)
	tw.tween_property(model, "position:x", 0.0, 0.04)


## Vụn lá bắn ra phía trước màn.
func _burst_leaves() -> void:
	if not is_inside_tree():
		return
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.emitting = true
	fx.amount = 14
	fx.lifetime = 0.7
	fx.explosiveness = 1.0
	fx.direction = Vector3(0, 0.6, 1)
	fx.spread = 60.0
	fx.initial_velocity_min = 1.5
	fx.initial_velocity_max = 3.0
	fx.gravity = Vector3(0, -6, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.55, 0.22)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	fx.mesh = quad
	add_child(fx)
	fx.position = Vector3(0, 1.9, 0.4)
	get_tree().create_timer(1.2).timeout.connect(fx.queue_free)


func _show_wrong_hint() -> void:
	if _hint_cd > 0.0:
		return
	_hint_cd = 2.2
	if is_inside_tree() and get_tree() != null:
		get_tree().call_group("hud", "flash_message", wrong_hint, 2.2)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
