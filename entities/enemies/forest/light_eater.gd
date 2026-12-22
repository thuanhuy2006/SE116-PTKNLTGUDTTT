@tool
class_name LightEater
extends InfectedBee

## Ong hút sáng (map Rừng đêm – Rừng nấm phát quang, Rừng già, Mê lộ): côn trùng bị ÁNH SÁNG hút tới.
##   - Đàn đom đóm của Foxy đang sáng → phát hiện từ xa (`lit_detect`); Foxy không có ánh sáng → chỉ thấy khi rất gần
##     (`dark_detect`). Đi trong tối là cách lẻn qua.
##   - Mỗi cú chích trúng CƯỚP một con đom đóm của Foxy (bay sang ong) – ong sáng dần theo số con đã cướp.
##     Hạ ong thì mọi con đã cướp bay về đàn.
##   - Có đèn lồng đã thắp gần đó (`lure_radius`) mà Foxy không ở sát: ong bỏ Foxy, bay lượn quanh đèn (bị đèn hút) –
##     dụ cả bầy vào một chỗ quanh đèn rồi chém một lượt.
## Ánh sáng không làm ong yếu đi.

@export var lit_detect := 13.0
@export var dark_detect := 3.5
@export var lure_radius := 11.0

var stolen := 0
var _aura: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _lure: FireflyLamp
var _lure_check := 0.0


func _init() -> void:
	super()
	display_name = "Ong hút sáng"
	max_hp = 24.0
	move_speed = 4.4


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_aura_mat = StandardMaterial3D.new()
	_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_aura_mat.albedo_texture = FireflySwarm._dot_tex()
	_aura_mat.albedo_color = Color(1.0, 0.85, 0.45, 0.25)
	_aura = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	_aura.mesh = q
	_aura.material_override = _aura_mat
	_aura.position = Vector3(0, 0.3, 0)
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura)
	died.connect(func(_e: ForestEnemy) -> void: _release())


func _swarm() -> FireflySwarm:
	return get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm


func _player_lit() -> bool:
	var s := _swarm()
	return s != null and s.is_lit()


## Đèn đã thắp gần nhất trong `lure_radius`
func _find_lure() -> FireflyLamp:
	var best: FireflyLamp = null
	var bd := lure_radius
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n is FireflyLamp and (n as FireflyLamp).is_on:
			var d := (n as Node3D).global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = n
	return best


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint():
		detect_radius = lit_detect if _player_lit() else dark_detect
		_lure_check -= delta
		if _lure_check <= 0.0:
			_lure_check = 0.4
			_lure = _find_lure()
		if _aura_mat:
			var k := float(stolen) / 4.0
			_aura_mat.albedo_color.a = 0.2 + 0.5 * clampf(k, 0.0, 1.0) + 0.08 * sin(Time.get_ticks_msec() * 0.008)
			_aura.scale = Vector3.ONE * (1.0 + 0.5 * clampf(k, 0.0, 1.0))
	super(delta)


func _do_patrol(delta: float) -> Vector3:
	if _lure:
		# bị đèn hút: lượn quanh đèn; chỉ để ý Foxy khi Foxy tới sát
		if _player_in_range(dark_detect) and _player_reachable():
			_set_state(State.CHASE)
			return Vector3.ZERO
		_orbit += delta * 1.6
		var p := _lure.global_position + Vector3(cos(_orbit), 0, sin(_orbit)) * 2.2
		var to := p - global_position
		to.y = 0.0
		return to.limit_length(1.0) * move_speed
	return super(delta)


func _do_chase(delta: float) -> Vector3:
	# Foxy hết sáng (hoặc tránh xa) mà có đèn gần → bỏ đuổi, bay về phía đèn
	if _lure and _player and (not _player_lit() or _to_player().length() > 6.0):
		_set_state(State.PATROL)
		return Vector3.ZERO
	return super(delta)


## Chích trúng: cướp một con đom đóm
func hurt_player(amount: int) -> void:
	super(amount)
	var s := _swarm()
	if s and s.is_lit():
		stolen += s.take(1, global_position + Vector3.UP * 0.3)


## Bị hạ: trả lại đom đóm đã cướp
func _release() -> void:
	var s := _swarm()
	if s and stolen > 0:
		s.give(stolen)
		var tw := create_tween()
		tw.tween_property(_aura_mat, "albedo_color:a", 0.0, 0.4)
	stolen = 0
