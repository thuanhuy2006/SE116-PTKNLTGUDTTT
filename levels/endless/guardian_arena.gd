@tool
class_name GuardianArena
extends Node3D

## Phần HÌNH của Đấu trường Hộ Vệ (sân chung Chế độ Vô Tận): sàn lát vòng + Dấu Hộ Vệ (mặt nạ cáo, chín đuôi) giữa sân, bờ đá, rào giáo, cổng, khán đài,
## tượng vũ khí, đất ngoài + con sông phía Nam. Không có va chạm (sàn phẳng + tường vô hình ở endless_arena.tscn).
## Dựng bằng tools/build_guardian_arena.gd – GHI ĐÈ guardian_arena.tscn; sửa hình thì sửa script Blender trong
## assets/models/endless/guardian_arena/source/ rồi chạy lại công cụ.

const FADE := 1.2
## Song sắt cổng Bắc chìm xuống chừng này mét khi mở.
const GATE_SINK := 2.9
## Sắc sàn thường ngày (uniform tint của guardian_arena_floor.gdshader)
const FLOOR_TINT := Color(0.52, 0.495, 0.462)

## Màu con sông phía Nam lúc thường (uniform của arena_moat.gdshader); Boss đổi bằng mục "river" trong look() của cảnh nó
const RIVER := {"deep": Color(0.045, 0.13, 0.15), "shallow": Color(0.15, 0.28, 0.27), "foam": Color(0.46, 0.58, 0.57), "glow": 0.0, "flow": 0.8}

@onready var _seal: MeshInstance3D = $Seal
@onready var _ground: MeshInstance3D = $Ground
@onready var _floor: MeshInstance3D = $Floor

var _river_mat: ShaderMaterial
var _river := RIVER.duplicate()
var _river_tw: Tween
var _seal_mat: ShaderMaterial
var _ground_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _floor_tint := FLOOR_TINT
var _floor_tw: Tween
var _glow := Vector4.ZERO
var _corruption := 0.0
var _region_tw: Tween
var _corr_tw: Tween
var _gate_tw: Tween


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# bản riêng để không ghi vào file vật liệu dùng chung
	_seal_mat = _seal.get_active_material(0).duplicate() as ShaderMaterial
	_seal.material_override = _seal_mat
	_ground_mat = _ground.get_active_material(0).duplicate() as ShaderMaterial
	_ground.material_override = _ground_mat
	_floor_mat = _floor.get_active_material(0).duplicate() as ShaderMaterial
	_floor.material_override = _floor_mat
	_river_mat = ($River as MeshInstance3D).get_active_material(0).duplicate() as ShaderMaterial
	($River as MeshInstance3D).material_override = _river_mat
	_apply_river(1.0, RIVER, RIVER)
	_apply_glow(_glow)
	_apply_corruption(_corruption)


## Con sông phía Nam theo trận Boss (nước đầm, dung nham…); không truyền gì = nước thường.
func set_river(to: Dictionary = RIVER, animate: bool = true) -> void:
	if _river_tw != null:
		_river_tw.kill()
	to = RIVER.merged(to, true)
	_river_mat.set_shader_parameter("flow", to["flow"])
	if animate and is_inside_tree():
		_river_tw = create_tween()
		_river_tw.tween_method(_apply_river.bind(_river.duplicate(), to), 0.0, 1.0, FADE)
	else:
		_apply_river(1.0, to, to)


func _apply_river(k: float, from: Dictionary, to: Dictionary) -> void:
	for key: String in ["deep", "shallow", "foam", "glow"]:
		_river[key] = lerp(from[key], to[key], k)
		_river_mat.set_shader_parameter(key, _river[key])


## Chín đuôi cáo giữa sân nhuộm màu vùng quái: 0 Rừng · 1 Sa mạc · 2 Đầm lầy · 3 Núi · -1 tắt hết.
func set_region(index: int, animate: bool = true) -> void:
	var to := Vector4.ZERO
	if index >= 0 and index < 4:
		to[index] = 1.0
	if _region_tw != null:
		_region_tw.kill()
	if animate and is_inside_tree():
		_region_tw = create_tween()
		_region_tw.tween_method(_apply_glow, _glow, to, FADE)
	else:
		_apply_glow(to)


## Mức tha hóa của Vorath 0..1: vết nứt tím lan trên đất ngoài sân.
func set_corruption(amount: float, animate: bool = true) -> void:
	var to := clampf(amount, 0.0, 1.0)
	if _corr_tw != null:
		_corr_tw.kill()
	if animate and is_inside_tree():
		_corr_tw = create_tween()
		_corr_tw.tween_method(_apply_corruption, _corruption, to, FADE)
	else:
		_apply_corruption(to)


## Nhuộm sàn theo trận Boss (cát, rêu…); không truyền màu = về sắc thường.
func set_floor_tint(to: Color = FLOOR_TINT, animate: bool = true) -> void:
	if _floor_tw != null:
		_floor_tw.kill()
	if animate and is_inside_tree():
		_floor_tw = create_tween()
		_floor_tw.tween_method(_apply_floor_tint, _floor_tint, to, FADE)
	else:
		_apply_floor_tint(to)


func _apply_floor_tint(c: Color) -> void:
	_floor_tint = c
	if _floor_mat != null:
		_floor_mat.set_shader_parameter(&"tint", c)


## Cổng Bắc (quầy Bác Thợ Rèn): mở = song sắt chìm xuống đất.
func set_north_gate(open: bool, animate: bool = true) -> void:
	var gate := get_node_or_null("GateNorth") as Node3D
	if gate == null:
		return
	var y := -GATE_SINK if open else 0.0
	if _gate_tw != null:
		_gate_tw.kill()
	if not animate or not is_inside_tree():
		gate.position.y = y
		gate.visible = not open
		return
	gate.visible = true
	Sfx.play(&"lever_gate", -4.0)
	_gate_tw = create_tween()
	_gate_tw.tween_property(gate, "position:y", y, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if open:
		_gate_tw.tween_callback(gate.hide)


func region_glow() -> Vector4:
	return _glow


func corruption() -> float:
	return _corruption


func _apply_glow(v: Vector4) -> void:
	_glow = v
	if _seal_mat != null:
		_seal_mat.set_shader_parameter(&"region_glow", v)


func _apply_corruption(v: float) -> void:
	_corruption = v
	if _ground_mat != null:
		_ground_mat.set_shader_parameter(&"corruption", v)
