class_name Checkpoint
extends Area3D

## Tượng cáo Hộ Vệ – checkpoint dùng chung 4 map (assets/models/checkpoint/checkpoint.tscn, 28/12/2026: dựng lại model + hiệu ứng;
## mesh sinh bằng tools/build_checkpoint_statue.py). Ba trạng thái nhìn khác hẳn nhau:
##   - Chưa kích hoạt: tượng đá XÁM, hai đuôi CỤP quanh chân, nét khắc "thở" rất nhẹ, KHÔNG có lửa.
##   - Đang là điểm hồi sinh: tượng đủ màu, hai đuôi XÒE ôm ngọn linh hỏa lớn, nét khắc sáng, quầng sáng mềm trên đất, cột sáng.
##   - Đã kích hoạt trước đó (không phải điểm hiện tại): đủ màu, đuôi xòe, lửa nhỏ, không quầng, không cột sáng.
## Foxy tới trong 4,5 m (không bị vách che): hiệu ứng kích hoạt (`_play_activate`), hồi đầy máu, HUD báo "Đã lưu điểm hồi sinh". Lại gần
## tượng cũ thì nó thành điểm hồi sinh hiện tại.
## Hiệu ứng nằm sẵn trong scene (node `Fx`), chuyển động trong shader – script không chạy mỗi khung.

signal reached(checkpoint: Checkpoint)

const GLOW := Color(0.32, 0.74, 1.0)
const FLAME := 1.5
const OLD_FLAME := 0.6
const BEAM_POWER := 0.55
const LIGHT := 1.4
## Mốc thời gian hiệu ứng lần đầu (giây): màu loang lên thân · đuôi xòe · linh hồn cáo vọt ra · lửa bùng (cáo lao tới nơi)
const PAINT_TIME := 0.5
const TAIL_AT := 0.18
const TAIL_TIME := 0.5
const SPIRIT_AT := 0.5
## (cáo bay = BURST_AT − SPIRIT_AT = 1,7 s; bản đầu 0,75 s người chơi không kịp nhìn)
const BURST_AT := 1.5
## Đường bay của linh hồn cáo (tọa độ tượng): từ ngực tượng vọt ra trước, lượn nửa vòng lên cao rồi lao xuống chỗ lửa
const PATH := [Vector3(0, 1.3, 0.2), Vector3(1.35, 1.75, 1.0), Vector3(1.75, 2.9, 0.1), Vector3(0.9, 4.0, -0.9), Vector3(-0.5, 4.35, -0.9), Vector3(-0.35, 3.7, -0.6), Vector3(0, 2.9, -0.55)]

## Điểm hồi sinh (Marker3D con, đặt cạnh trụ). Không gán thì hồi sinh tại gốc node + 0,5 m
@export var respawn_marker: Node3D
@export var saved_text := "Đã lưu điểm hồi sinh"

static var _current: Checkpoint
static var _curve: Curve3D
static var _trail_mesh: ArrayMesh

var activated := false
var _statue_mat: ShaderMaterial
var _light: OmniLight3D
@onready var _statue: MeshInstance3D = $Model/Checkpoint
@onready var _pool: MeshInstance3D = $Fx/Pool
@onready var _trail: MeshInstance3D = $Fx/Trail
@onready var _beam: MeshInstance3D = $Fx/Beam
@onready var _halo: MeshInstance3D = $Fx/Halo
@onready var _flame: MeshInstance3D = $Fx/Flame
@onready var _spirit: Node3D = $Fx/Spirit
@onready var _spirit_mesh: MeshInstance3D = $Fx/Spirit/Spirit
@onready var _motes: CPUParticles3D = $Fx/Motes
@onready var _sparks: CPUParticles3D = $Fx/Sparks
var _tw: Tween
## Foxy đang đứng trong vùng, chờ kích hoạt
var _waiting: Node3D
var _gm: Node


func _ready() -> void:
	_gm = get_tree().root.get_node_or_null("GameManager")
	add_to_group("checkpoint")
	add_to_group("highlightable")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_setup_fx()
	_apply_look()


func is_current() -> bool:
	return _current == self


## InteractHighlight (12/2026): tượng đã có nét khắc + lửa sáng riêng – không gắn thêm biểu tượng nổi
func can_highlight() -> bool:
	return false


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and not is_current():
		_waiting = body


func _on_body_exited(body: Node3D) -> void:
	if body == _waiting:
		_waiting = null


## Vùng nhận rộng (bán kính 4,5 m – đi ngang qua là dính) nên phải nhìn thấy nhau mới tính: không kích hoạt xuyên vách. Đang mở màn tải thì
## chờ, để người chơi thấy được hiệu ứng. Mỗi lần bước vào chỉ kích hoạt một lần.
func _physics_process(_delta: float) -> void:
	if _waiting == null:
		return
	if not is_instance_valid(_waiting) or is_current():
		_waiting = null
	elif not (_gm != null and _gm.call("is_loading_open")) and _sees(_waiting):
		activate(_waiting)


func _sees(body: Node3D) -> bool:
	var from := global_position + Vector3.UP * 2.2
	var to := body.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var skip: Array[RID] = [get_rid()]
	for n in find_children("*", "StaticBody3D", true, false):
		skip.append((n as StaticBody3D).get_rid())
	if body is CollisionObject3D:
		skip.append((body as CollisionObject3D).get_rid())
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Thành điểm hồi sinh hiện tại + hiệu ứng, hồi đầy máu, lưu (Level gọi thẳng cho checkpoint đầu tiên lúc vào màn)
func activate(body: Node3D) -> void:
	_waiting = null
	if is_current():
		return
	var first := not activated
	activated = true
	var prev := _current
	_current = self
	if prev and is_instance_valid(prev):
		prev._apply_look()
	_apply_look()
	_play_activate(first)
	Sfx.play_3d(&"checkpoint", global_position, -0.5, 0.03)
	var hp := body.get_node_or_null("Health")
	if hp and hp.has_method("heal_full"):
		hp.call("heal_full")
	get_tree().call_group("hud", "flash_message", saved_text, 2.0)
	reached.emit(self)


func get_respawn_position() -> Vector3:
	if respawn_marker:
		return respawn_marker.global_position
	return global_position + Vector3(0, 0.5, 0)


func _setup_fx() -> void:
	_statue_mat = _statue.material_override as ShaderMaterial
	if _curve == null:
		_build_path()
	_trail.mesh = _trail_mesh
	_light = OmniLight3D.new()
	_light.name = "Glow"
	_light.light_color = GLOW
	_light.omni_range = 7.0
	_light.light_energy = 0.0
	_light.position = _flame.position + Vector3(0, 0.6, 0.6)
	add_child(_light)


## Đường bay + dải vệt sáng dọc theo nó (dùng chung cho mọi tượng, dựng một lần). Dải quay mặt về camera trên cao phía nam.
static func _build_path() -> void:
	_curve = Curve3D.new()
	_curve.bake_interval = 0.1
	for i in PATH.size():
		var tg: Vector3 = (PATH[mini(i + 1, PATH.size() - 1)] - PATH[maxi(i - 1, 0)]) / 6.0
		_curve.add_point(PATH[i], -tg, tg)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	const N := 40
	for i in N + 1:
		var k := float(i) / N
		var p := _path_at(k)
		var side := (_path_at(k + 0.02) - _path_at(k - 0.02)).cross(Vector3(0, 0.78, 0.62)).normalized() * 0.24
		verts.append_array([p + side, p - side])
		uvs.append_array([Vector2(k, 0), Vector2(k, 1)])
		if i < N:
			var b := i * 2
			idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	_trail_mesh = ArrayMesh.new()
	_trail_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


static func _path_at(k: float) -> Vector3:
	return _curve.sample_baked(clampf(k, 0.0, 1.0) * _curve.get_baked_length(), true)


static func _set_p(mi: MeshInstance3D, param: StringName, v: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(param, v)


## Tween một tham số shader (gọi hàm thay vì tween thẳng thuộc tính "shader_parameter/…": chạy --headless thì thuộc tính đó không có)
func _tween_p(tw: Tween, mi: MeshInstance3D, param: StringName, from: float, to: float, secs: float) -> MethodTweener:
	return tw.tween_method(func(v: float) -> void: _set_p(mi, param, v), from, to, secs)


## Đuôi: 1 = cụp quanh chân, 0 = xòe ôm lửa (đi qua tư thế "mid" ở giữa; dưới 0 = xòe quá đà một chút)
func _set_fold(f: float) -> void:
	_statue.set_blend_shape_value(0, 1.0 - absf(2.0 * f - 1.0) if f > 0.0 else 2.0 * f * 0.5)
	_statue.set_blend_shape_value(1, maxf(2.0 * f - 1.0, 0.0))


## Linh hồn cáo ở vị trí k (0..1) trên đường bay: nở ra lúc rời tượng, thu nhỏ lúc chui vào lửa
func _fly(k: float) -> void:
	var p := _path_at(k)
	var dir := _path_at(k + 0.03) - _path_at(k - 0.03)
	var s := 1.15 * smoothstep(0.0, 0.18, k) * (1.0 - 0.75 * smoothstep(0.84, 1.0, k))
	var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.BACK
	_spirit.transform = Transform3D(Basis.looking_at(dir, up, true).scaled(Vector3.ONE * maxf(s, 0.05)), p)
	_set_p(_spirit_mesh, &"power", smoothstep(0.0, 0.10, k))


## Nhìn theo trạng thái: chưa kích hoạt / đang là điểm hồi sinh / đã kích hoạt trước đó
func _apply_look() -> void:
	if _statue_mat == null:
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var cur := is_current()
	_trail.visible = false
	_spirit.visible = false
	_set_fold(0.0 if activated else 1.0)
	_set_p(_statue, &"paint", 10.0 if activated else -1.0)
	_set_p(_statue, &"flash", 0.0)
	_set_p(_statue, &"power", 0.0 if not activated else (1.0 if cur else 0.45))
	_flame.visible = activated
	_flame.scale = Vector3.ONE * (FLAME if cur else OLD_FLAME)
	_set_p(_flame, &"flash", 0.0)
	_halo.visible = cur
	_halo.scale = Vector3.ONE
	_beam.visible = cur
	_beam.scale = Vector3.ONE
	_set_p(_beam, &"power", BEAM_POWER)
	_pool.visible = cur
	_pool.scale = Vector3.ONE
	_light.light_energy = 0.0 if not activated else (LIGHT if cur else 0.35)
	_motes.emitting = cur


## Hiệu ứng kích hoạt. Lần đầu (`big`): màu loang từ chân bệ lên thân tượng → hai đuôi đang cụp xòe ra → linh hồn cáo vọt khỏi tượng, lượn
## nửa vòng kéo theo vệt sáng rồi lao vào giữa hai đuôi → đúng lúc đó lửa bùng, cột sáng phụt, tia lửa. Chạm lại tượng cũ: chỉ lửa bùng.
func _play_activate(big: bool) -> void:
	var at := BURST_AT if big else 0.0
	_tw = create_tween().set_parallel()
	if big:
		for n: Node3D in [_flame, _halo, _beam, _pool]:
			n.visible = false
		_motes.emitting = false
		_light.light_energy = 0.0
		_set_fold(1.0)
		_set_p(_statue, &"power", 0.0)
		_tween_p(_tw, _statue, &"paint", -0.1, 4.2, PAINT_TIME + 0.15)
		_tween_p(_tw, _statue, &"power", 0.0, 0.6, PAINT_TIME)
		_tween_p(_tw, _statue, &"power", 0.6, 1.0, 0.2).set_delay(at)
		_tw.tween_method(_set_fold, 1.0, 0.0, TAIL_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(TAIL_AT)
		_tw.tween_callback(_release_spirit).set_delay(SPIRIT_AT)
		_tw.tween_method(_fly, 0.0, 1.0, at - SPIRIT_AT).set_delay(SPIRIT_AT)
		_tween_p(_tw, _trail, &"progress", 0.0, 1.0, at - SPIRIT_AT).set_delay(SPIRIT_AT)
		_tween_p(_tw, _trail, &"progress", 1.0, 1.6, 0.3).set_delay(at)
	_tw.tween_callback(_burst.bind(big)).set_delay(at)
	# Lửa: phồng quá cỡ rồi co lại
	_tw.tween_property(_flame, "scale", Vector3.ONE * FLAME, 0.55).from(Vector3.ONE * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
	_tween_p(_tw, _flame, &"flash", 1.0, 0.0, 0.6).set_delay(at)
	_tween_p(_tw, _statue, &"flash", 0.9 if big else 0.4, 0.0, 0.55).set_delay(at)
	_tw.tween_property(_halo, "scale", Vector3.ONE, 0.7).from(Vector3.ONE * (2.4 if big else 1.6)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(at)
	_tw.tween_property(_pool, "scale", Vector3.ONE, 0.4).from(Vector3.ONE * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
	_tw.tween_property(_light, "light_energy", LIGHT, 0.7).from(4.0).set_delay(at)
	if big:
		_tw.tween_property(_beam, "scale", Vector3.ONE, 0.8).from(Vector3(3.2, 1.25, 1.0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(at)
		_tween_p(_tw, _beam, &"power", 1.4, BEAM_POWER, 0.9).set_delay(at)
	_tw.chain().tween_callback(_apply_look)


func _release_spirit() -> void:
	_fly(0.0)
	_set_p(_trail, &"progress", 0.0)
	_spirit.visible = true
	_trail.visible = true


func _burst(big: bool) -> void:
	for n: Node3D in [_flame, _halo, _beam, _pool]:
		n.visible = true
	_spirit.visible = false
	_motes.emitting = true
	_sparks.initial_velocity_max = 6.5 if big else 4.0
	_sparks.restart()
