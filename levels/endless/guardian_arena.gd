@tool
class_name GuardianArena
extends Node3D

## Phần HÌNH của Đấu trường Hộ Vệ (sân chung Chế độ Vô Tận): sàn lát vòng + Ấn 4 vùng, bờ đá, rào giáo, cổng, khán đài,
## tượng vũ khí, đất ngoài + hào phía Nam. Không có va chạm (sàn phẳng + tường vô hình ở endless_arena.tscn).
## Dựng bằng tools/build_guardian_arena.gd – GHI ĐÈ guardian_arena.tscn; sửa hình thì sửa script Blender trong
## assets/models/endless/guardian_arena/source/ rồi chạy lại công cụ.

const FADE := 1.2

@onready var _seal: MeshInstance3D = $Seal
@onready var _ground: MeshInstance3D = $Ground

var _seal_mat: ShaderMaterial
var _ground_mat: ShaderMaterial
var _glow := Vector4.ZERO
var _corruption := 0.0
var _region_tw: Tween
var _corr_tw: Tween


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# bản riêng để không ghi vào file vật liệu dùng chung
	_seal_mat = _seal.get_active_material(0).duplicate() as ShaderMaterial
	_seal.material_override = _seal_mat
	_ground_mat = _ground.get_active_material(0).duplicate() as ShaderMaterial
	_ground.material_override = _ground_mat
	_apply_glow(_glow)
	_apply_corruption(_corruption)


## Phần Ấn sáng lên: 0 Rừng · 1 Sa mạc · 2 Đầm lầy · 3 Núi · -1 tắt hết.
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
