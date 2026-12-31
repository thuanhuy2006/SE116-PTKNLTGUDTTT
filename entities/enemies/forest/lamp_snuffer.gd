@tool
class_name LampSnuffer
extends ForestThornSeer

## Mắt Dập Đèn (map Rừng đêm – Mê lộ sương cổ): biến thể Mắt Gai sống trong bóng tối, ghét ánh sáng.
##   - Có đèn lồng đã thắp trong `snuff_radius` → bỏ mặc Foxy, trôi tới đèn và VƯƠN TUA BÓNG TỐI hút ánh đèn trong
##     `snuff_time` giây (đèn chập chờn, tối dần) → đèn TẮT, phải tốn đom đóm thắp lại.
##   - Chém trúng lúc đang hút → đứt tua, phải bắt đầu lại từ đầu. Không có đèn nào sáng gần đó thì đánh như Mắt Gai.
## Câu đố cuối map: thắp đủ đèn mở cổng trong khi giữ chúng khỏi bị dập.

@export var snuff_radius := 16.0
@export var snuff_time := 3.0
@export var snuff_reach := 2.4

var _target: FireflyLamp
var _channel := 0.0
var _check := 0.0
var _tendril: MeshInstance3D
var _tendril_mat: StandardMaterial3D


func _init() -> void:
	lock_time = 0.3
	super()
	display_name = "Mắt Dập Đèn"
	max_hp = 26.0
	move_speed = 3.4


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_tendril_mat = StandardMaterial3D.new()
	_tendril_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tendril_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tendril_mat.albedo_color = Color(0.22, 0.05, 0.3, 0.85)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.14
	cm.height = 1.0
	cm.radial_segments = 6
	_tendril = MeshInstance3D.new()
	_tendril.mesh = cm
	_tendril.material_override = _tendril_mat
	_tendril.top_level = true
	_tendril.visible = false
	_tendril.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tendril)


func _find_target() -> FireflyLamp:
	var best: FireflyLamp = null
	var bd := snuff_radius
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n is FireflyLamp and (n as FireflyLamp).is_on:
			var d := (n as Node3D).global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = n
	return best


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_check -= delta
		if _check <= 0.0:
			_check = 0.3
			if _target == null or not _target.is_on:
				_set_target(_find_target())
	super(delta)
	if not Engine.is_editor_hint():
		_update_tendril()


func _set_target(l: FireflyLamp) -> void:
	if _target and _target != l:
		_target.threat = 0.0
	_target = l
	_channel = 0.0


## Đi tới đèn rồi hút; trả về vận tốc mong muốn (null = không có đèn để dập)
func _snuff_move(delta: float) -> Variant:
	if _target == null or not _target.is_on:
		return null
	var to := _target.global_position - global_position
	to.y = 0.0
	face(to)
	if to.length() > snuff_reach:
		_channel = 0.0
		_target.threat = 0.0
		return to.normalized() * move_speed
	_channel += delta
	_target.threat = clampf(_channel / snuff_time, 0.0, 1.0)
	if _channel >= snuff_time:
		_target.threat = 0.0
		_target.snuff()
		_set_target(null)
	return Vector3.ZERO


func _do_patrol(delta: float) -> Vector3:
	var v: Variant = _snuff_move(delta)
	if v != null:
		return v
	return super(delta)


func _do_chase(delta: float) -> Vector3:
	var v: Variant = _snuff_move(delta)
	if v != null:
		return v
	return super(delta)


func _do_return(delta: float) -> Vector3:
	var v: Variant = _snuff_move(delta)
	if v != null:
		return v
	return super(delta)


## Bị chém lúc đang hút → đứt tua, bắt đầu lại
func take_hit(amount: float, hit_dir: Vector3) -> void:
	if _channel > 0.0:
		_channel = 0.0
		if _target:
			_target.threat = 0.0
	super(amount, hit_dir)


func _update_tendril() -> void:
	if _tendril == null:
		return
	var on := _target != null and _channel > 0.0 and state != State.DEAD
	_tendril.visible = on
	if not on:
		return
	var a := global_position + Vector3.UP * (0.75 * total_scale())
	var b := _target.global_position + Vector3.UP * (_target.model_height * 0.62)
	var d := b - a
	_tendril.global_position = (a + b) * 0.5
	_tendril.look_at(b, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	_tendril.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_tendril.scale = Vector3(1.0 + 0.3 * sin(Time.get_ticks_msec() * 0.02), d.length(), 1.0)
