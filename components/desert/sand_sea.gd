@tool
class_name SandSea
extends Node3D

## Biển cát lún quanh các mái nhà (khu hầm cuối, 30/12/2026). Cùng luật với hố cát: rơi xuống là chìm → về trụ hồi sinh, không mất máu; quái rơi
## xuống là bị nuốt (tính là hạ, vẫn rơi nguyên liệu – viên Ngọc tự bay về Foxy). `zones` là các ô chữ nhật XZ của THẾ GIỚI, gốc node ngang mặt cát.

signal swallowed_player
signal swallowed_enemy(enemy: ForestEnemy)

const SHADER := preload("res://assets/shaders/desert_sand_sea.gdshader")

@export var zones: Array[Rect2] = []
@export var tint := Color(0.80, 0.74, 0.70)
## Chân thấp hơn mức này (so với mặt cát) là đã rơi xuống biển cát
@export var catch_height := 0.95

var falls := 0
var eaten := 0
var _grab := false


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	var mat := SandPit.sand_material({"sand_tint": tint}, SHADER)
	for z in zones:
		var mi := MeshInstance3D.new()
		mi.set_meta(&"gen", true)
		mi.mesh = _sheet(z)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for g in ["xray_ignore", "no_highlight", "no_hit_flash"]:
			mi.add_to_group(g)
		add_child(mi)
	set_physics_process(not Engine.is_editor_hint())


## Lưới ô 1,5 m; COLOR.r: sát mép 0, cách mép 5 m là 1
static func _sheet(z: Rect2) -> ArrayMesh:
	var nx := int(ceil(z.size.x / 1.5))
	var nz := int(ceil(z.size.y / 1.5))
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var p := Vector2(z.position.x + z.size.x * i / nx, z.position.y + z.size.y * j / nz)
			var d := minf(minf(p.x - z.position.x, z.end.x - p.x), minf(p.y - z.position.y, z.end.y - p.y))
			v.append(Vector3(p.x, 0.12, p.y))
			n.append(Vector3.UP)
			c.append(Color(clampf(d / 5.0, 0.0, 1.0), 0, 0))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func over(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return zones.any(func(z: Rect2) -> bool: return z.has_point(q))


func _physics_process(_delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	if not _grab and not SandTravel.busy and not f.is_dead() and f.global_position.y < global_position.y + catch_height and over(f.global_position) \
			and (f.is_on_floor() or f.global_position.y < global_position.y + 0.4):
		take(f, Vector3.ZERO)
	for n in get_tree().get_nodes_in_group("forest_enemy"):
		var e := n as ForestEnemy
		if e != null and e.active and not e.is_dead() and not e.has_meta(&"sand_eaten") and e.uses_gravity() \
				and e.global_position.y < global_position.y + 0.7 and e.global_position.y > global_position.y - 6.0 and over(e.global_position):
			_eat(e)


## Foxy chìm xuống cát. `push` khác 0: bị sóng cát hất đi rồi mới chìm
func take(f: Foxy3D, push: Vector3) -> void:
	if _grab:
		return
	_grab = true
	falls += 1
	swallowed_player.emit()
	SandTravel.hold(f, true, 4.0)
	f.lock_camera_to((f.get_node("CameraPivot") as Node3D).global_position)
	f.animator.play(&"fall", 0.1)
	var vis := f.get_node("VisualRoot") as Node3D
	var to := f.global_position + push
	to.y = global_position.y - 0.2
	var fly := 0.55 if push != Vector3.ZERO else 0.12
	var tw := f.create_tween()
	SandTravel.motion = tw
	tw.tween_property(f, "global_position", to, fly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		SandFx.puff(get_parent(), to + Vector3.UP * 0.4, 1.7, 22)
		Sfx.play(&"fan_wind_wave", 0.0, 0.03, 0.55)
		f.trigger_screen_shake(0.12, 0.6))
	tw.tween_property(vis, "position:y", -2.6, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(vis, "rotation:y", vis.rotation.y - TAU, 0.7)
	await get_tree().create_timer(fly + 0.45).timeout
	var lv := SandTravel.level_of(self)
	if lv != null and lv.fall_to(f, "sand"):
		while is_inside_tree() and lv.is_respawning:
			await get_tree().process_frame
	elif lv != null:                 # màn không phải current_scene (autotest)
		SandTravel.stop_motion()
		SandTravel.reset_look(f)
		f.unlock_camera()
		f.global_position = lv.respawn_position
		SandTravel.hold(f, false)
	SandTravel.reset_look(f)
	get_tree().call_group("rooftop", "on_player_respawned")
	_grab = false


func _eat(e: ForestEnemy) -> void:
	e.set_meta(&"sand_eaten", true)
	e.set_physics_process(false)
	e.collision_layer = 0
	eaten += 1
	swallowed_enemy.emit(e)
	SandFx.puff(get_parent(), e.global_position + Vector3.UP * 0.3, 1.3, 16)
	Sfx.play_3d(&"fan_wind_wave", e.global_position, 0.0, 0.06, 0.7)
	var at := e.global_position
	var tw := e.create_tween().set_parallel(true)
	tw.tween_property(e, "global_position", at + Vector3.DOWN * 3.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(e.visual, "rotation:y", e.visual.rotation.y + TAU * 1.5, 0.7)
	await tw.finished
	if is_instance_valid(e) and not e.is_dead():
		e.visible = false
		e.global_position = at + Vector3.UP * 0.6
		e.call("_die", Vector3.ZERO)
