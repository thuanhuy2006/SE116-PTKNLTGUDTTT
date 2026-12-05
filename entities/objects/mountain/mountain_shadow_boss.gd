class_name MountainShadowBoss
extends Node3D

## Bóng tối boss tạm bị xích trên Đài Phong Ấn: thở nhẹ, cánh khép hờ; khi được
## thả (`set_flying(true)`) cánh vỗ mạnh. Hình tạm cho tới khi có màn boss Núi.

const BREATH_PERIOD := 2.4
const BREATH_AMOUNT := 0.02
const FOLD_ANGLE := deg_to_rad(6.0)
const FLAP_ANGLE := deg_to_rad(28.0)
const FLAP_PERIOD := 0.35

var _flying: bool = false
var _t: float = 0.0
var _model: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _base_scale_y: float = 1.0
var _base_rot_l: float = 0.0
var _base_rot_r: float = 0.0


func _ready() -> void:
	_model = get_node_or_null("Model") as Node3D
	_wing_l = get_node_or_null("Model/WingL") as Node3D
	_wing_r = get_node_or_null("Model/WingR") as Node3D
	if _model != null:
		_base_scale_y = _model.scale.y
	if _wing_l != null:
		_base_rot_l = _wing_l.rotation.z
	if _wing_r != null:
		_base_rot_r = _wing_r.rotation.z


## Bật / tắt chế độ bay (vỗ cánh).
func set_flying(on: bool) -> void:
	_flying = on


func _process(delta: float) -> void:
	_t += delta
	if _model != null:
		_model.scale.y = _base_scale_y * (1.0 + BREATH_AMOUNT * sin(_t * TAU / BREATH_PERIOD))
	var angle := 0.0
	if _flying:
		angle = FLAP_ANGLE * sin(_t * TAU / FLAP_PERIOD)
	else:
		angle = FOLD_ANGLE * sin(_t * TAU / BREATH_PERIOD)
	# Hai cánh đối xứng gương nhau quanh trục Z
	if _wing_l != null:
		_wing_l.rotation.z = _base_rot_l + angle
	if _wing_r != null:
		_wing_r.rotation.z = _base_rot_r - angle
