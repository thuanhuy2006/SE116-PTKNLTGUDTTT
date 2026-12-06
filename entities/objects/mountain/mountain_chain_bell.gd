class_name MountainChainBell
extends StaticBody3D

## Giá chuông xích: chuông sắt chụp kín một cọc Búa của Ấn 3. Bắn Súng trúng bia
## để vỡ khóa xích → đối trọng rơi, chuông nâng lên. Cọc đọc màn này qua
## `cover_source` (cần `is_on` và `blocked_hint`). Cùng khung với `MountainAshHeap`.

## Phát đúng 1 lần khi vật che được gỡ.
signal cleared

@export var required_weapon: StringName = &"Gun"
@export var blocked_hint: String = "Cọc bị chuông sắt chụp kín – bắn vỡ khóa xích bằng Súng!"
@export var wrong_hint: String = "Khóa xích ở trên cao – dùng Súng bắn vào bia!"

## true = đã gỡ che.
var is_on: bool = false

const WEIGHT_DROP_TIME := 0.5
const WEIGHT_DROP := 1.9
const BELL_RISE := 2.6
const BELL_RISE_TIME := 1.2
const PULLEY_TURNS := 2.0
const TARGET_TILT := deg_to_rad(80.0)
const SHARD_COUNT := 40

var _hint_cd: float = 0.0
var _weight: Node3D = null
var _weight_y0: float = 0.0
## Đoạn xích thẳng đứng treo đối trọng (tách từ `WeightChain` lúc gỡ che) – kéo dài từ
## đầu trên theo quãng rơi của đối trọng. Đoạn vắt qua ròng rọc giữ nguyên.
var _hang: MeshInstance3D = null
var _hang_base: Transform3D = Transform3D.IDENTITY
var _hang_top: float = 0.0
var _hang_len: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		set_cleared(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight() -> bool:
	return not is_on


## Gọi từ `MountainHitPart` con (bia). Chỉ Súng mới phá khóa xích.
func on_part_hit(part_id: StringName, _from: Vector3, _from_echo: bool) -> void:
	if is_on or part_id != &"target":
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake()
		_show_wrong_hint()
		return
	set_cleared(false)


## Gỡ che. `instant` = bỏ hiệu ứng (nạp lại từ save).
func set_cleared(instant: bool) -> void:
	if is_on:
		return
	is_on = true
	var bell_col := get_node_or_null("BellCol") as CollisionShape3D
	if bell_col != null:
		bell_col.disabled = true
	var lock := get_node_or_null("Model/ChainLock") as Node3D
	var weight := get_node_or_null("Model/Counterweight") as Node3D
	var bell := get_node_or_null("Model/Bell") as Node3D
	var bell_chain := get_node_or_null("Model/BellChain") as Node3D
	var target_pivot := get_node_or_null("Model/TargetPivot") as Node3D
	var pulleys: Array[Node3D] = []
	for pn in ["Pulley", "Pulley2"]:
		var pl := get_node_or_null("Model/%s" % pn) as Node3D
		if pl != null:
			pulleys.append(pl)
	if lock != null:
		lock.visible = false
	# Bia đã ngả: tắt hộp va chạm đứng để không còn "bia vô hình" nuốt đạn Súng.
	var target_col := get_node_or_null("TargetBody/Col") as CollisionShape3D
	if target_col != null:
		target_col.set_deferred("disabled", true)
	_prepare_weight_chain(weight)
	_weight_y0 = weight.position.y if weight != null else 0.0
	if instant or not is_inside_tree():
		_set_weight_drop(WEIGHT_DROP)
		if bell != null:
			bell.position.y += BELL_RISE
		if bell_chain != null:
			bell_chain.position.y += BELL_RISE
		if target_pivot != null:
			target_pivot.rotation.x = TARGET_TILT
	else:
		var tw := create_tween().set_parallel(true)
		# Đối trọng và đoạn xích treo nó đi cùng một tham số → xích luôn dính đối trọng.
		tw.tween_method(_set_weight_drop, 0.0, WEIGHT_DROP, WEIGHT_DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		for n in [bell, bell_chain]:
			if n != null:
				tw.tween_property(n, "position:y", n.position.y + BELL_RISE, BELL_RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for pl in pulleys:
			tw.tween_property(pl, "rotation:z", pl.rotation.z + TAU * PULLEY_TURNS, BELL_RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if target_pivot != null:
			tw.tween_property(target_pivot, "rotation:x", TARGET_TILT, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_burst_lock()
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	cleared.emit()


## Hạ đối trọng `d` mét (so với chỗ ban đầu) và kéo dài đoạn xích treo nó tương ứng.
func _set_weight_drop(d: float) -> void:
	if _weight != null:
		_weight.position.y = _weight_y0 - d
	if _hang != null and _hang_len > 0.001:
		var s := (_hang_len + d) / _hang_len
		_hang.transform = _hang_base * Transform3D(Basis.from_scale(Vector3(1.0, s, 1.0)), Vector3(0.0, _hang_top * (1.0 - s), 0.0))


## Tách `Model/WeightChain` (một mesh gồm đoạn vắt qua 2 ròng rọc + đoạn treo thẳng
## xuống đối trọng) thành 2 mesh: mặt nào có tâm nằm trong bề ngang đối trọng là đoạn
## treo (`WeightChainHang`), còn lại giữ ở `WeightChain`. Không tách được → kéo dài cả xích.
func _prepare_weight_chain(weight: Node3D) -> void:
	_weight = weight
	if _hang != null:
		return
	var chain := get_node_or_null("Model/WeightChain") as MeshInstance3D
	if chain == null or chain.mesh == null or weight == null:
		return
	var src := chain.mesh
	var wbox: AABB = chain.transform.affine_inverse() * weight.transform * (weight as VisualInstance3D).get_aabb()
	var x0 := wbox.position.x - 0.05
	var x1 := wbox.end.x + 0.05
	var top_mesh := ArrayMesh.new()
	var hang_mesh := ArrayMesh.new()
	var split_ok := true
	for si in src.get_surface_count():
		var arrays: Array = src.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in verts.size():
				idx.append(i)
		var top_idx := PackedInt32Array()
		var hang_idx := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var cx := (verts[idx[t]].x + verts[idx[t + 1]].x + verts[idx[t + 2]].x) / 3.0
			# PackedInt32Array là kiểu giá trị – phải append thẳng vào biến đích.
			if cx >= x0 and cx <= x1:
				hang_idx.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
			else:
				top_idx.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
		if top_idx.is_empty() or hang_idx.is_empty():
			split_ok = false
			break
		var mat := chain.get_surface_override_material(si)
		if mat == null:
			mat = src.surface_get_material(si)
		for pair: Array in [[top_mesh, top_idx], [hang_mesh, hang_idx]]:
			var a := arrays.duplicate()
			a[Mesh.ARRAY_INDEX] = pair[1]
			var m: ArrayMesh = pair[0]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.surface_set_material(m.get_surface_count() - 1, mat)
	if split_ok and src.get_surface_count() > 0:
		chain.mesh = top_mesh
		_hang = MeshInstance3D.new()
		_hang.name = "WeightChainHang"
		_hang.mesh = hang_mesh
		_hang.material_override = chain.material_override
		_hang.cast_shadow = chain.cast_shadow
		_hang.transform = chain.transform
		chain.get_parent().add_child(_hang)
	else:
		_hang = chain
	_hang_base = _hang.transform
	var box := _hang.mesh.get_aabb()
	_hang_top = box.end.y
	_hang_len = box.size.y


func _shake() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(model, "position:x", 0.05, 0.04)
	tw.tween_property(model, "position:x", -0.05, 0.04)
	tw.tween_property(model, "position:x", 0.0, 0.04)


## Mảnh khóa xích tím vỡ tung; tự giải phóng khi phát xong.
func _burst_lock() -> void:
	if not is_inside_tree():
		return
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = SHARD_COUNT
	fx.lifetime = 0.9
	fx.explosiveness = 1.0
	fx.direction = Vector3.UP
	fx.spread = 180.0
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 5.0
	fx.gravity = Vector3(0, -9.0, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.35, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	fx.mesh = quad
	fx.finished.connect(fx.queue_free)
	add_child(fx)
	var lock := get_node_or_null("Model/ChainLock") as Node3D
	fx.global_position = lock.global_position if lock != null else global_position + Vector3(-1.5, 2.3, 0)
	fx.emitting = true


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
