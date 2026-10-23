# Lớp cha cho mọi vật thể thay đổi theo ngày/đêm (hoa súng, dây leo, nấm...).
# Yêu cầu cấu trúc scene:
#   - Node con "Visual" chứa các MeshInstance3D (phần hình ảnh)
#   - Các CollisionShape3D nằm bất kỳ đâu bên trong (sẽ tự bật/tắt)
class_name DayNightObject
extends Node3D

enum ActiveTime { DAY, NIGHT }

## Vật thể "tồn tại" vào ban ngày hay ban đêm
@export var active_time: ActiveTime = ActiveTime.DAY
## Độ trong suốt khi ở trạng thái không hoạt động (hiện mờ để người chơi đoán trước)
@export_range(0.0, 1.0) var ghost_alpha := 0.25
## Thời gian chuyển trạng thái (giây)
@export var transition_time := 0.4

var is_active := true
var _pending_solid := false   # đang chờ player rời đi

var _visual: Node3D			  # Phần hình ảnh của object đặt trong node Visual
var _materials: Array[StandardMaterial3D] = []
var _shapes: Array[CollisionShape3D] = []
var _alpha_tween: Tween


func _ready() -> void:
	_visual = get_node_or_null("Visual")
	if _visual:
		_collect_materials(_visual)
	_collect_shapes(self)
	add_to_group("day_night_object")
	DayNight.time_changing.connect(_on_time_changing)
	DayNight.time_changed.connect(_on_time_changed)
	_apply(_should_be_active(DayNight.is_night_at(global_position)), true)

func _physics_process(_delta: float) -> void:
	if _pending_solid and not _overlaps_player():
		_pending_solid = false
		set_physics_process(false)
		_set_body_shapes(true)
		_set_alpha(1.0, false)

func _should_be_active(night: bool) -> bool:
	return night == (active_time == ActiveTime.NIGHT)


func _on_time_changing(to_night: bool) -> void:
	# Vật nằm trong vùng đèn đảo nghịch thì giờ của nó ngược với giờ toàn màn
	var local_night := to_night != (DayNight.is_night_at(global_position) != DayNight.is_night)
	if is_active and not _should_be_active(local_night):
		_shake()


func _on_time_changed(_night: bool) -> void:
	_apply(_should_be_active(DayNight.is_night_at(global_position)), false)


## Gọi lại khi giờ tại chỗ có thể đã đổi mà giờ toàn màn không đổi (đèn đảo nghịch bật / tắt / di chuyển)
func refresh_local_time() -> void:
	if not is_inside_tree() or DayNight.is_switching:
		return
	var want := _should_be_active(DayNight.is_night_at(global_position))
	if want != is_active:
		_apply(want, false)


func _apply(active: bool, instant: bool) -> void:
	is_active = active
	_pending_solid = false
	set_physics_process(false)

	if active and _overlaps_player():
		# Player đang đứng trong khối → chưa bật va chạm, hiện bán trong suốt
		_pending_solid = true
		set_physics_process(true)
		_set_body_shapes(false)
		_set_alpha(0.55, instant)
	else:
		_set_body_shapes(active)
		_set_alpha(1.0 if active else ghost_alpha, instant)

	for s in _shapes:
		if s.get_parent() is Area3D:
			s.set_deferred("disabled", not active)
	_on_state_changed(active, instant)

func _set_body_shapes(enabled: bool) -> void:
	for s in _shapes:
		if not s.get_parent() is Area3D:
			s.set_deferred("disabled", not enabled)


func _overlaps_player() -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	for s in _shapes:
		if s.get_parent() is Area3D or s.shape == null:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = s.shape
		q.transform = s.global_transform
		for hit in space.intersect_shape(q, 8):
			if hit.collider and hit.collider.is_in_group("player"):
				return true
	return false


## Ghi đè hàm này ở script con để làm animation riêng
func _on_state_changed(_active: bool, _instant: bool) -> void:
	pass


# ---------- Hàm hỗ trợ ----------

func _collect_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var mat := mi.get_surface_override_material(i)
			if mat is StandardMaterial3D:
				# Nhân bản material để mỗi vật thể mờ/rõ độc lập
				var copy := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				# Vẽ sau mặt nước (sea_water dùng render_priority 20), nếu không nước sẽ phủ lên vật thể
				copy.render_priority = 21
				mi.set_surface_override_material(i, copy)
				_materials.append(copy)
	for c in node.get_children():
		_collect_materials(c)


func _collect_shapes(node: Node) -> void:
	if node is CollisionShape3D:
		_shapes.append(node)
	for c in node.get_children():
		_collect_shapes(c)


func _set_alpha(alpha: float, instant: bool) -> void:
	if _alpha_tween:
		_alpha_tween.kill()
	if instant:
		for m in _materials:
			m.albedo_color.a = alpha
		return
	_alpha_tween = create_tween().set_parallel()
	for m in _materials:
		_alpha_tween.tween_property(m, "albedo_color:a", alpha, transition_time)


func _shake() -> void:
	if not _visual:
		return
	var t := create_tween()
	for i in 4:
		t.tween_property(_visual, "position:x", 0.06, 0.05)
		t.tween_property(_visual, "position:x", -0.06, 0.05)
	t.tween_property(_visual, "position:x", 0.0, 0.05)
