@tool
class_name SandVortex
extends Node3D

## Đường LÊN mặt đất ở phố ngầm (12/2026): sàn đá khắc rãnh xoáy, giữa có miệng gió. Xong thử thách của phòng (mọi `sources` bật
## `is_on`: đấu trường, công tắc, cơ quan…) là lốc TỰ cuộn lên, người chơi không phải làm thêm bước nào – chỉ việc bước vào.
## `sources` trống (phố ngầm đầu, không có thử thách): lốc cuộn lên ngay sau khi Foxy rơi xuống.
## `target` trống = lốc trên mặt đất (chân vách khu 3): đưa thẳng lên `target_land`, không chớp tối.
## Gốc node = tâm sàn xoáy, ngang mặt đất.

signal opened

const VORTEX := preload("res://assets/shaders/desert_vortex.gdshader")
const RIBBON := preload("res://assets/shaders/desert_vortex_ribbon.gdshader")
const DEBRIS := preload("res://assets/shaders/desert_vortex_debris.gdshader")
const STONE := preload("res://assets/models/desert/remake_kit/well_stone_material.tres")
const FLOOR := preload("res://assets/models/desert/remake_kit/vortex_floor_mesh.res")
const GROW_TIME := 1.5
const LOOT_WAIT := 2.5               # chờ nhặt đồ trong rương lâu nhất bấy nhiêu giây
const SINK_TIME := 0.9

## Xong hết các nguồn này (`is_on`) thì lốc tự mọc; trống = mọc ngay khi Foxy xuống tới phòng
@export var sources: Array[NodePath] = []
## Chờ bao lâu sau khi đủ điều kiện (giây)
@export var delay := 0.8
## Rương nằm trên miệng gió như cái nắp: mở rương, nhặt đồ xong thì rương lún xuống và cát phun lên ngay chỗ đó, đẩy Foxy lên
@export var lid: NodePath
@export var target: NodePath
@export var target_land: NodePath
## Có sẵn từ đầu, khỏi chờ điều kiện (chân vách khu 3)
@export var always := false
@export var height := 6.8
## Nhuộm cát của lốc: phố ngầm tối hơn mặt đất
@export var tint := Color(0.90, 0.86, 0.82)
## Bước vào trong bán kính này thì bị cuốn lên
@export var catch_radius := 1.25
## Hút nhẹ về tâm khi lốc đã thành (m/s)
@export var pull := 1.4
var power := 0.0
var is_open := false              # đang / đã mọc lên
var is_on := false                # lốc đã thành
var _hint: Node3D
var _vortex: Node3D
var _skirt: MultiMeshInstance3D
var _grab := false
var _hum := 0.0
var _wait := 0.0
var _lid: TreasureChest = null       # nắp còn nằm trên miệng gió
var _draw := false                # vừa mở nắp: hút luôn Foxy đứng cạnh
var _calm := 0.0                  # lốc vừa thành: chờ người chơi tự bước vào, chưa cuốn


static func warm_instanced_materials() -> Array[Material]:
	var out: Array[Material] = []
	for sh: Shader in [RIBBON, DEBRIS]:
		var m := ShaderMaterial.new()
		m.shader = sh
		out.append(m)
	return out


static func warm_materials() -> Array[Material]:
	var m := ShaderMaterial.new()
	m.shader = VORTEX
	return [m]


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	var fl := MeshInstance3D.new()
	fl.mesh = FLOOR
	fl.material_override = STONE
	fl.position.y = 0.05
	fl.set_meta(&"gen", true)
	add_child(fl)
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process(false)
		return
	_build_vortex()
	if always:
		is_open = true
		is_on = true
		power = 1.0
	else:
		_build_hint()
		_watch_lid.call_deferred()           # chờ rương đọc xong file lưu: nó có thể đã mở từ lượt trước
	_apply()


# ------------------------------------------------------------------ dựng
## Lúc chưa mở: chút bụi luồn lên từ miệng gió
func _build_hint() -> void:
	_hint = Node3D.new()
	_hint.set_meta(&"gen", true)
	add_child(_hint)
	SandFx.dust(_hint, 7, {"period": 2.4, "radius": Vector2(0.2, 1.3), "rise": Vector2(0.05, 0.8), "puff": Vector2(0.5, 1.1), "alpha": 0.4,
			"swirl": 0.5, "ground": Vector2(0.0, 0.4), "tint": tint}, 1)


func _build_vortex() -> void:
	_vortex = Node3D.new()
	_vortex.name = "Loc"
	_vortex.set_meta(&"gen", true)
	add_child(_vortex)
	# thân: lòng phễu (tối) rồi mặt ngoài, cùng một lưới
	for inside in [true, false]:
		var mi := MeshInstance3D.new()
		mi.mesh = SandFx.sheet()
		mi.material_override = _vfx(VORTEX, {"smoke_tex": SandFx.SMOKE, "inside": inside, "tint": tint}, 2 if inside else 3)
		mi.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, height + 2, 8))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		SandFx._mark(mi)
		_vortex.add_child(mi)
	var strip := PlaneMesh.new()
	strip.subdivide_width = 15
	SandFx._multi(_vortex, strip, 7, _vfx(RIBBON, {"tint": tint}, 4), 11.0)
	SandFx._multi(_vortex, SandFx.clod(), 16, _vfx(DEBRIS, {"tint": tint}, 0), 11.0)
	# bụi bốc theo thân lốc cho mép hòa vào không khí
	SandFx.dust(_vortex, 14, {"period": 2.2, "radius": Vector2(0.8, 2.1), "rise": Vector2(0.4, height * 0.8), "puff": Vector2(1.1, 2.3), "alpha": 0.32,
			"swirl": 1.3, "tint": tint * Color(0.92, 0.88, 0.82)}, 4)
	_skirt = SandFx.dust(_vortex, 22, {"period": 1.3, "radius": Vector2(0.75, 1.75), "rise": Vector2(0.12, 0.55), "puff": Vector2(0.8, 1.7), "alpha": 0.6,
			"swirl": 0.7, "ground": Vector2(0.05, 0.75), "tint": tint * Color(0.90, 0.86, 0.80)}, 1)


func _vfx(shader: Shader, params: Dictionary, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	m.set_shader_parameter("height", height)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _apply() -> void:
	_vortex.visible = power > 0.01
	SandFx.push(_vortex, "grow", power)
	(_skirt.material_override as ShaderMaterial).set_shader_parameter("alpha", 0.3 + 0.4 * power)


func _watch_lid() -> void:
	var chest := get_node_or_null(lid) as TreasureChest
	if chest == null:
		return
	if chest.is_open:                    # đã mở từ lần trước: không còn nắp, cát phun như thường
		chest.queue_free()
		return
	_lid = chest
	chest.opened.connect(func() -> void: _lid_opened(chest))


func _lid_opened(chest: TreasureChest) -> void:
	await get_tree().create_timer(0.35).timeout
	var loot: Array[Node] = []
	for n in get_tree().get_nodes_in_group("amber_pickup"):
		if (n as Node3D).global_position.distance_to(global_position) < 5.0:
			n.set("magnet", true)            # tự bay vào Foxy, khỏi phải đi nhặt
			loot.append(n)
	var t := 0.0
	while is_inside_tree() and t < LOOT_WAIT and loot.any(func(n: Variant) -> bool: return is_instance_valid(n) and not n.get("_taken")):
		await get_tree().process_frame
		t += get_process_delta_time()
	if not is_inside_tree():
		return
	# sàn rung, cát trào quanh rương, rương lún xuống
	var f := SandTravel.foxy_of(get_tree())
	if f:
		f.trigger_screen_shake(0.10, SINK_TIME)
	Sfx.play_3d(&"hammer_shockwave", global_position, -5.0, 0.05, 0.8)
	SandFx.puff(self, global_position + Vector3.UP * 0.1, 1.9, 22)
	for c in chest.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", true)
	var base := chest.position
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		chest.position = base + Vector3(0.05 * sin(k * 47.0), -1.9 * k * k, 0.04 * sin(k * 61.0)) , 0.0, 1.0, SINK_TIME)
	await tw.finished
	chest.visible = false
	_lid = null
	_draw = true
	_wait = delay


func _ready_to_open(f: Foxy3D) -> bool:
	if _lid != null:
		return false
	for p in sources:
		var n := get_node_or_null(p)
		if n == null or n.get("is_on") != true:
			return false
	return not SandTravel.busy and not f.cinematic_lock and f.global_position.distance_to(global_position) < 24.0


func open() -> void:
	if is_open:
		return
	is_open = true
	_calm = 0.0 if _draw else GROW_TIME + 0.4
	if _hint:
		SandFx.stop_column(_hint)
		_hint = null
	Sfx.play_3d(&"fan_tornado", global_position, 4.0, 0.02, 0.7)
	var f := SandTravel.foxy_of(get_tree())
	if f:
		f.trigger_screen_shake(0.14, 1.0)
		f.set_camera_zoom(1.22, 0.7)              # lùi ra cho thấy trọn cơn lốc vừa thành
		var tw := create_tween()                  # theo node: rời màn giữa chừng thì tự hủy
		tw.tween_interval(2.6)
		tw.tween_callback(func() -> void:
			if is_instance_valid(f) and not SandTravel.busy:
				f.set_camera_zoom(1.0, 0.9))
	opened.emit()


# ------------------------------------------------------------------ chạy
func _process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null or f.global_position.distance_to(global_position) > 40.0:
		return
	if is_open and power < 1.0:
		power = minf(power + delta / (GROW_TIME * (0.45 if _draw else 1.0)), 1.0)
		_apply()
	elif not is_open:
		_wait = _wait + delta if _ready_to_open(f) else 0.0
		if _wait >= delay:
			open()
	is_on = power > 0.93
	var eye := f.global_position + Vector3.UP * 0.9
	SandFx.push(_vortex, "foxy", eye)
	_hum -= delta
	if _hum <= 0.0 and power > 0.1:
		_hum = 1.6
		Sfx.play_3d(&"fan_wind_wave", global_position, -14.0 + 10.0 * power, 0.08, 0.55 + 0.1 * power)


func _physics_process(delta: float) -> void:
	if not is_on or _grab or SandTravel.busy:
		return
	_calm = maxf(_calm - delta, 0.0)
	var f := SandTravel.foxy_of(get_tree())
	if f == null or f.cinematic_lock:
		return
	var d := f.global_position - global_position
	if absf(d.y) > 4.0:
		return
	d.y = 0.0
	var r := d.length()
	if r < catch_radius and (_calm <= 0.0 or f.velocity.length() > 2.0):
		_carry(f)
	elif _draw and r < 3.6:              # vừa mở nắp, Foxy đứng ngay cạnh: cát cuốn luôn vào rồi đẩy lên
		f.move_and_collide(-d / r * minf(7.0, r / delta) * delta)
	elif r < 1.9 and r > 0.1 and _calm <= 0.0:
		var way := -d / r
		f.move_and_collide((way * pull + Vector3(-d.z, 0, d.x) / r * 0.8) * delta)


func _carry(f: Foxy3D) -> void:
	_grab = true
	_draw = false
	var rim := get_node_or_null(target) as Node3D
	var land := get_node_or_null(target_land) as Node3D
	if rim:
		await SandTravel.lift_to(f, global_position, rim.global_position, land.global_position)
	else:
		await SandTravel.hop_to(f, global_position, land.global_position)
	var lv := SandTravel.level_of(self)
	if lv:
		lv.respawn_position = land.global_position + Vector3.UP * 0.4
	_grab = false
