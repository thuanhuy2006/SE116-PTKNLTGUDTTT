class_name BeehiveTrap
extends Node3D

## Tổ ong treo trên cây giữ một món đồ cần cho câu đố (ví dụ nụ hoa do sóc trộm ném lên).
## Gốc node = điểm cành treo tổ (tổ treo xuống khoảng 1 m, thân tổ ngang tầm chém của Foxy).
##   1. Chưa có đồ (`armed = false`): chém thì tổ chỉ rung rinh, không có gì xảy ra.
##   2. `receive_item()` (sóc ném đồ lên) → tổ phát sáng, chém `hits_to_drop` nhát thì tổ rơi vỡ.
##   3. Cái giá: ong tràn ra theo từng đợt `waves` (đợt sau ra khi đợt trước bị hạ hết, không tính giờ).
##   4. Hạ hết bầy ong → món đồ rơi xuống đất (+ sáp ong = `reward_amber` Hổ phách). Foxy nhặt món đồ thì
##      gọi `restore_item()` của node `target` (ví dụ FlowerVinePost: dây leo nở hoa).
## Foxy ngã giữa chừng thì bầy ong vẫn còn đó – quay lại đánh tiếp.

signal dropped
signal cleared
signal item_picked

const BEE := preload("res://entities/enemies/forest/bee.gd")
const HIVE_SCENE := "res://assets/models/jungle/beehive/beehive_a.tscn"

## Node nhận lại món đồ (có hàm restore_item())
@export var target: NodePath
## Tên món đồ dùng trong các câu báo
@export var item_name := "nụ hoa"
@export var item_color := Color(0.4, 0.55, 1.0)
@export_multiline var picked_text := "Đã lấy lại nụ hoa – mang tới cọc dây leo số 3!"
@export var armed := false
@export var hits_to_drop := 2
@export var waves: PackedInt32Array = PackedInt32Array([3, 4, 5])
@export var spawn_radius := 5.0
@export var reward_amber := 5
## Độ cao mặt đất dưới tổ (so với gốc node) – nơi tổ rơi xuống, ong và món đồ xuất hiện
@export var ground_drop := 2.7
## Chân thân cây treo tổ (so với gốc node, tính ở mặt đất) – chỗ sóc leo lên cành
@export var trunk_offset := Vector3(0, 0, -1.7)

enum State { HANGING, FALLING, SWARM, CLEARED, DONE }

var state := State.HANGING
var running := false
var _hits := 0
var _wave := 0
var _bees: Array[Node3D] = []
var _hive: Node3D
var _area: Area3D
var _glow_mat: StandardMaterial3D
var _halo: MeshInstance3D
var _icon: Node3D
var _arrow: EdgeArrow
var _t := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("challenge")
	var ps: PackedScene = load(HIVE_SCENE)
	_hive = ps.instantiate()
	_hive.name = "Hive"
	add_child(_hive)
	_area = Area3D.new()
	_area.name = "HitArea"
	_area.collision_layer = 1
	_area.collision_mask = 0
	_area.monitoring = false
	add_child(_area)
	var cs := CollisionShape3D.new()
	cs.shape = Vis.box_shape(Vector3(1.1, 1.0, 1.1))
	cs.position = Vector3(0, -0.6, 0)
	_area.add_child(cs)
	# Vầng sáng báo "có đồ bên trong" (màu món đồ, dùng unshaded, không dùng đèn cho nhẹ)
	var glow := item_color.lerp(Color.WHITE, 0.35)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(glow.r, glow.g, glow.b, 0.0)
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_halo = MeshInstance3D.new()
	_halo.name = "Halo"
	_halo.mesh = Vis.sphere(0.75, 1.5)
	_halo.material_override = _glow_mat
	_halo.position = Vector3(0, -0.6, 0)
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	_build_icon()
	_arrow = EdgeArrow.new()
	_arrow.name = "Arrow"
	_arrow.color = glow
	add_child(_arrow)


func status_text() -> String:
	return "Bầy ong từ tổ vỡ – đợt %d/%d · còn %d ong" % [_wave, waves.size(), _remaining()]


## Điểm sóc ném đồ tới (thân tổ)
func item_point() -> Vector3:
	return global_position + Vector3(0, -0.6, 0)


## Chỗ sóc ngồi trên cành, ngay trên tổ
func perch_point() -> Vector3:
	return global_position + Vector3(0, 0.12, 0)


## Chân thân cây (mặt đất) – sóc chạy tới đây rồi leo lên
func climb_base() -> Vector3:
	return global_position + Vector3(0, -ground_drop, 0) + trunk_offset


## Dùng cho InteractHighlight: tổ còn treo thì chém được
func can_highlight() -> bool:
	return state == State.HANGING


func highlight_point(_from: Vector3) -> Vector3:
	return item_point()


func receive_item(_from: Vector3) -> void:
	if state != State.HANGING:
		return
	armed = true
	_wobble(0.25)


func _process(delta: float) -> void:
	_t += delta
	var marked := state == State.HANGING and armed
	if marked:
		_glow_mat.albedo_color.a = 0.32 + sin(_t * 4.0) * 0.12
		_halo.scale = Vector3.ONE * (1.0 + sin(_t * 4.0) * 0.08)
		_icon.position.y = 0.95 + sin(_t * 2.5) * 0.12
		_icon.scale = Vector3.ONE * (1.5 + absf(sin(_t * 4.0)) * 0.35)
		_icon.rotation.y += delta * 1.5
	elif _glow_mat:
		_glow_mat.albedo_color.a = 0.0
	_icon.visible = marked
	_arrow.track(item_point(), marked)
	if state == State.SWARM:
		if _remaining() == 0:
			if _wave < waves.size():
				_spawn_wave()
			else:
				_clear()


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if state != State.HANGING:
		return
	_wobble(0.2)
	if not armed:
		get_tree().call_group("hud", "flash_message", "Tổ ong rung rinh… bên trong vo ve dữ dội.", 1.5)
		return
	_hits += 1
	if _hits >= hits_to_drop:
		_drop()


## Biểu tượng nụ hoa lơ lửng trên tổ (vẽ đè lên tán lá – không bị cây che)
func _build_icon() -> void:
	_icon = Node3D.new()
	_icon.name = "Icon"
	_icon.position = Vector3(0, 0.75, 0)
	_icon.visible = false
	add_child(_icon)
	var m := StandardMaterial3D.new()
	m.albedo_color = item_color.lerp(Color.WHITE, 0.15)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.render_priority = 10
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.4, 0.75, 0.3)
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.no_depth_test = true
	g.render_priority = 9
	var bud := Vis.node(_icon, "Bud", Vis.sphere(0.2, 0.5), m, Vector3(0, 0.1, 0))
	bud.scale = Vector3(0.9, 1.0, 0.9)
	bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var a := TAU * i / 3.0
		var sp := Vis.node(_icon, "Sepal%d" % i, Vis.sphere(0.1, 0.3), g, Vector3(cos(a) * 0.1, -0.08, sin(a) * 0.1), Vector3(cos(a) * 0.6, 0, sin(a) * 0.6))
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _wobble(a: float) -> void:
	var t := create_tween()
	t.tween_property(_hive, "rotation:z", a, 0.07)
	t.tween_property(_hive, "rotation:z", -a * 0.7, 0.12)
	t.tween_property(_hive, "rotation:z", 0.0, 0.15)


func _drop() -> void:
	state = State.FALLING
	_area.monitorable = false
	var t := create_tween()
	t.tween_property(_hive, "position:y", -ground_drop + 0.9, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(_hive, "scale", Vector3(1.4, 0.3, 1.4), 0.12)
	t.tween_property(_hive, "scale", Vector3.ZERO, 0.25)
	t.tween_callback(func() -> void:
		_hive.visible = false
		dropped.emit()
		get_tree().call_group("hud", "flash_message", "Tổ ong vỡ – bầy ong nổi giận! Hạ hết để lấy lại %s." % item_name, 2.5)
		running = true
		state = State.SWARM
		_spawn_wave())


func _ground() -> Vector3:
	return global_position + Vector3(0, -ground_drop, 0)


func _remaining() -> int:
	var n := 0
	for b in _bees:
		if is_instance_valid(b) and not b.call("is_dead"):
			n += 1
	return n


func _spawn_wave() -> void:
	var n := waves[_wave]
	_wave += 1
	var base := _ground()
	for i in n:
		var a := TAU * i / n + _wave * 0.7
		var b: Node3D = BEE.new()
		b.name = "HiveBee%d_%d" % [_wave, i]
		b.set("start_active", false)
		b.set("detect_radius", 22.0)
		b.set("leash_radius", 30.0)
		b.set("heal_drop_chance", 0.0)
		b.position = base + Vector3(cos(a) * spawn_radius, 0.05, sin(a) * spawn_radius + 2.0)
		get_parent().add_child(b)
		b.call("spawn_in")
		_bees.append(b)
	if _wave > 1:
		get_tree().call_group("hud", "flash_message", "Thêm ong kéo tới!", 1.2)


func _clear() -> void:
	running = false
	state = State.CLEARED
	_bees.clear()
	cleared.emit()
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
	var at := _ground() + Vector3(0, 0, 1.6)
	if reward_amber > 0:
		AmberPickup.spawn(scene_root, at + Vector3(0, 0.3, 0.6), reward_amber)
	var pick := ItemPickup.new()
	pick.name = "ItemPickup"
	pick.trap = self
	pick.color = item_color
	pick.top_level = true
	pick.position = at
	scene_root.add_child.call_deferred(pick)
	get_tree().call_group("hud", "flash_message", "Hạ hết bầy ong! %s rơi ra – nhặt lấy." % item_name.capitalize(), 2.5)


func _on_picked() -> void:
	state = State.DONE
	var b := get_node_or_null(target)
	if b and b.has_method("restore_item"):
		b.call("restore_item")
	get_tree().call_group("hud", "flash_message", picked_text, 3.0)
	item_picked.emit()


## Món đồ rơi trên đất (nụ hoa): Foxy chạm vào là nhặt
class ItemPickup:
	extends Area3D

	var trap: Node
	var color := Color(0.4, 0.55, 1.0)
	var _vis: Node3D
	var _t := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 0xFFFF
		monitoring = true
		var cs := CollisionShape3D.new()
		cs.shape = Vis.sphere_shape(0.9)
		cs.position.y = 0.5
		add_child(cs)
		_vis = Node3D.new()
		add_child(_vis)
		# Nụ hoa: búp thuôn màu hoa + đài lá xanh
		var m := Vis.mat(color, true).duplicate() as StandardMaterial3D
		m.emission_energy_multiplier = 1.2
		var bud := Vis.node(_vis, "Bud", Vis.sphere(0.2, 0.5), m, Vector3(0, 0.1, 0))
		bud.scale = Vector3(0.9, 1.0, 0.9)
		var g := Vis.mat(Color(0.35, 0.6, 0.25))
		for i in 3:
			var a := TAU * i / 3.0
			Vis.node(_vis, "Sepal%d" % i, Vis.sphere(0.1, 0.3), g, Vector3(cos(a) * 0.1, -0.08, sin(a) * 0.1), Vector3(cos(a) * 0.6, 0, sin(a) * 0.6))
		Vis.node(_vis, "Stem", Vis.cyl(0.03, 0.03, 0.3), g, Vector3(0, -0.3, 0))
		body_entered.connect(_on_body)

	func _process(delta: float) -> void:
		_t += delta
		_vis.position.y = 0.6 + sin(_t * 3.0) * 0.12
		_vis.rotation.y += delta * 2.0
		for b in get_overlapping_bodies():
			_on_body(b)

	func _on_body(b: Node3D) -> void:
		if b.is_in_group("player") and is_instance_valid(trap):
			trap.call("_on_picked")
			trap = null
			queue_free()
