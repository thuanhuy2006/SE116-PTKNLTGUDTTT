@tool
class_name BlowableSandPile
extends StaticBody3D

## Đụn cát có thể thổi bay bằng Quạt (Area 3 Terrace 3):
## - Thuộc nhóm tail_hittable, wind_pushable và no_gun_auto_aim.
## - Chặn đường trượt của khối đá (collision_layer = 1 | 4) khi chưa bị thổi bay.
## - Khi nhận luồng gió từ Quạt qua apply_wind_impulse() hoặc on_tail_hit() với current_weapon == &"Fan":
##   lập tức tắt collision_layer = 0 để giải phóng ô lưới, bung hạt cát và thu nhỏ biến mất.
## - Khi bị đánh bằng vũ khí khác (Tay không, Kiếm, Búa, Súng): chỉ rung nhẹ, không tan biến.

const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")
const GLB_SAND_PILE_PATH := "res://assets/models/puzzles/desert/desert_blowable_sand_pile.glb"

@export var restore_on_reset: bool = false
@export var block_size: Vector3 = Vector3(1.80, 1.80, 1.80)
@export var visual_scale: Vector3 = Vector3.ONE

var is_blown: bool = false
## Nguồn cho cổng / cầu (`RootGate.sources`…): bật khi đã bị thổi bay
var is_on: bool:
	get:
		return is_blown
var _anim_player: AnimationPlayer
var _tween: Tween
var _last_hint_ms: int = -10000


func _init() -> void:
	collision_layer = 1 | 4
	collision_mask = 0
	# Không tạo CollisionShape3D ở đây: lúc _init node con lưu trong scene chưa được thêm → tạo sớm sẽ trùng tên
	# "CollisionShape3D" (lỗi "incoming node's name clashes" khi mở map). _ready / builder gọi _ensure_collision_shape().


func _ready() -> void:
	if Engine.is_editor_hint():
		if get_node_or_null("Visuals") == null:
			_build_visuals()
		return
	if not restore_on_reset and SaveManager.is_cleared(self):
		is_blown = true
		collision_layer = 0
		var col0 := get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col0 != null:
			col0.disabled = true
		var vis0 := get_node_or_null("Visuals") as Node3D
		if vis0 != null:
			vis0.visible = false
		return
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if not is_in_group(&"wind_pushable"):
		add_to_group(&"wind_pushable")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")

	collision_layer = 1 | 4
	collision_mask = 0

	_ensure_collision_shape()
	var existing_vis := get_node_or_null("Visuals") as Node3D
	if existing_vis == null:
		_build_visuals()
	else:
		existing_vis.scale = visual_scale
		_anim_player = _find_animation_player(existing_vis)
		if _anim_player and _anim_player.has_animation(&"blow_away"):
			_anim_player.play(&"blow_away")
			_anim_player.seek(0.0, true)
			_anim_player.pause()


## Tạo hình khối va chạm chặn đường khối đá đẩy ở cả tầm thấp (0.5m) và tầm giữa (1.5m)
func _ensure_collision_shape() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		add_child(col)

	var box: BoxShape3D
	if col.shape is BoxShape3D:
		box = col.shape as BoxShape3D
	else:
		box = BoxShape3D.new()
		col.shape = box

	box.size = block_size
	col.position = Vector3(0.0, block_size.y * 0.5, 0.0)
	col.disabled = is_blown


## Dựng đồ họa cồn cát (Ưu tiên mô hình 3D Blender GLB kèm Animation)
func _build_visuals() -> void:
	_anim_player = null
	for c in get_children():
		if c.name == "_MoundRoot" or c.name == "Visuals" or c is CollisionShape3D:
			remove_child(c)
			c.free()

	_ensure_collision_shape()
	var vis := Node3D.new()
	vis.name = "Visuals"
	vis.scale = visual_scale
	add_child(vis)

	# 1. Thử nạp mô hình 3D chất lượng cao từ Blender (.glb)
	if ResourceLoader.exists(GLB_SAND_PILE_PATH):
		var model_scene := load(GLB_SAND_PILE_PATH) as PackedScene
		if model_scene:
			var instance := model_scene.instantiate()
			vis.add_child(instance)
			_anim_player = _find_animation_player(instance)
			if _anim_player and _anim_player.has_animation(&"blow_away"):
				_anim_player.play(&"blow_away")
				_anim_player.seek(0.0, true)
				_anim_player.pause()
			return

	# 2. Fallback: Dựng đồ họa LowPolyKit dự phòng
	# Lớp 1: Chân cồn cát rộng trải sát mặt đất
	_KIT.add_mesh(
		vis,
		_KIT.cyl(0.74, 0.98, 0.45, 9, _KIT.C_SAND.darkened(0.06), 0.08, 301),
		Vector3(0.0, 0.225, 0.0)
	)
	# Lớp 2: Thân cồn cát xếp tầng giữa hơi lệch tâm tự nhiên
	_KIT.add_mesh(
		vis,
		_KIT.cyl(0.46, 0.76, 0.44, 8, _KIT.C_SAND, 0.08, 302),
		Vector3(0.04, 0.56, -0.03),
		Vector3(0.0, 0.35, 0.0)
	)
	# Lớp 3: Đỉnh cồn cát thuôn mềm mại
	_KIT.add_mesh(
		vis,
		_KIT.cone(0.48, 0.42, 7, _KIT.C_SAND.lightened(0.06), 0.06, 303),
		Vector3(-0.02, 0.92, 0.02),
		Vector3(0.0, 0.80, 0.0)
	)

	# Các viên sỏi sa thạch nhỏ rải rác quanh chân đụn cát
	var pebble_offsets: Array[Vector3] = [
		Vector3(0.78, 0.09, 0.32),
		Vector3(-0.74, 0.08, 0.40),
		Vector3(0.28, 0.08, -0.82),
		Vector3(-0.52, 0.09, -0.68),
		Vector3(0.65, 0.07, -0.48),
		Vector3(-0.22, 0.08, 0.84)
	]
	for i in pebble_offsets.size():
		var col := _KIT.C_ROCK_MAIN if (i % 2 == 0) else _KIT.C_ROCK_DARK
		var sz := Vector3(0.22, 0.16, 0.20) if (i % 2 == 0) else Vector3(0.18, 0.14, 0.22)
		_KIT.add_mesh(
			vis,
			_KIT.box(sz, col, 0.08, 310 + i),
			pebble_offsets[i],
			Vector3(0.0, float(i) * 0.95, 0.0)
		)


func _find_animation_player(root: Node) -> AnimationPlayer:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is AnimationPlayer:
			return cur as AnimationPlayer
		for child in cur.get_children():
			stack.append(child)
	return null


## Được gọi tự động bởi FanWindWave hoặc FanTornado khi luồng gió Quạt chạm vào
func apply_wind_impulse(_velocity: Vector3 = Vector3.ZERO) -> void:
	blow_away()


## Kháng đạn súng (chỉ rung nhẹ, không tan biến)
func on_shot(_impact_pos: Variant = null) -> void:
	if not is_blown:
		_shake()


## Nhận đòn đánh cận chiến hoặc quét vũ khí
func on_tail_hit(source: Variant = null, _from_echo: bool = false) -> void:
	if is_blown:
		return

	if source is Node:
		var src_node := source as Node
		if src_node.is_in_group(&"fan_wind_wave") or src_node.is_in_group(&"fan_tornado"):
			blow_away()
			return
		if src_node.get("current_weapon") == &"Fan":
			blow_away()
			return
		_shake()
		return

	# Khi Foxy3D truyền Vector3 vị trí đánh (strike_objects / sweep_fan_hitbox)
	var player := _find_player()
	if player != null and player.get("current_weapon") == &"Fan":
		blow_away()
		return

	_shake()


## Thổi bay đụn cát: tắt ngay va chạm để giải phóng ô lưới, phát animation thổi bay và thu nhỏ biến mất
func blow_away() -> void:
	if is_blown:
		return
	is_blown = true
	if not restore_on_reset:
		SaveManager.mark_cleared(self)
	collision_layer = 0

	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.disabled = true

	if is_in_group(&"tail_hittable"):
		remove_from_group(&"tail_hittable")

	_spawn_sand_burst()
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.0, 0.06, 0.95)

	var vis := get_node_or_null("Visuals") as Node3D
	if _anim_player != null and _anim_player.has_animation(&"blow_away"):
		_anim_player.play(&"blow_away")
		var anim_len: float = _anim_player.current_animation_length
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_interval(maxf(anim_len, 0.4))
		_tween.tween_callback(func():
			if is_instance_valid(vis):
				vis.visible = false
		)
	elif vis != null:
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(vis, "scale", Vector3(1.45, 0.04, 1.45), 0.26)
		_tween.tween_callback(func():
			if is_instance_valid(vis):
				vis.visible = false
		)


## Khôi phục lại đụn cát khi người chơi kích hoạt trụ Reset (nếu restore_on_reset == true)
func reset_to_spawn() -> void:
	if not restore_on_reset:
		return
	is_blown = false
	collision_layer = 1 | 4
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.disabled = false
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")

	var vis := get_node_or_null("Visuals") as Node3D
	if vis != null:
		if _tween and _tween.is_valid():
			_tween.kill()
		vis.position = Vector3.ZERO
		vis.scale = visual_scale
		vis.visible = true

	if _anim_player != null and _anim_player.has_animation(&"blow_away"):
		_anim_player.play(&"blow_away")
		_anim_player.seek(0.0, true)
		_anim_player.pause()


## Rung nhẹ khi bị đánh bằng vũ khí khác ngoài Quạt
func _shake() -> void:
	if is_inside_tree():
		var now := Time.get_ticks_msec()
		if now - _last_hint_ms >= 2000:
			_last_hint_ms = now
			get_tree().call_group("hud", "flash_message", "Cần Quạt để thổi bay đụn cát này!", 2.0)
	var vis := get_node_or_null("Visuals") as Node3D
	if vis == null:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(vis, "position:x", 0.08, 0.04)
	_tween.tween_property(vis, "position:x", -0.08, 0.04)
	_tween.tween_property(vis, "position:x", 0.0, 0.04)


## Tạo hiệu ứng bung hạt cát khi bị thổi bay
func _spawn_sand_burst() -> void:
	if not is_inside_tree():
		return
	var host := get_parent() if get_parent() != null else self
	var burst := Node3D.new()
	burst.name = "SandBurstEffect"
	host.add_child(burst)
	burst.global_position = global_position + Vector3(0.0, 0.45, 0.0)

	for i in 6:
		var angle := TAU * float(i) / 6.0
		var puff := _KIT.add_mesh(
			burst,
			_KIT.box(Vector3(0.28, 0.22, 0.28), _KIT.C_SAND, 0.1, 330 + i),
			Vector3(cos(angle) * 0.25, 0.1, sin(angle) * 0.25)
		)
		var target_offset := Vector3(cos(angle) * 1.35, 0.55 + float(i % 2) * 0.25, sin(angle) * 1.35)
		var tw := burst.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "position", target_offset, 0.28)
		tw.parallel().tween_property(puff, "scale", Vector3.ONE * 0.05, 0.28)

	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.32)
	cleanup.tween_callback(burst.queue_free)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var players := get_tree().get_nodes_in_group(&"player")
	return players[0] as Node3D if not players.is_empty() else null
