class_name ShadowSpider
extends ForestSpider

## Nhện bóng tối (map Rừng đêm – Thung lũng sương): nhện rừng PHỤC KÍCH TỪ SƯƠNG.
##   - Đứng ngay ngoài vùng sáng của đàn đom đóm Foxy (`radius()` + `edge_gap`) rồi phun tơ vào. Đàn càng ít con, vùng
##     sáng càng nhỏ → nhện đứng càng gần, góc bắn càng nhiều.
##   - KHÔNG bước vào ánh sáng: Foxy áp sát thì lùi lại giữ ở mép tối; chỉ cắn khi bị dồn sát (gần hơn `bite_range`).
##   - Không vào vùng sáng của đèn lồng / dải đường làn sáng; đang đứng trong đó (đèn vừa thắp) thì bỏ chạy ra.
##     Tổ (home) nằm trong ánh đèn vừa thắp → dời tổ ra ngoài mép sáng (vẫn còn đánh được, không biến mất).
##   - Báo đòn bằng ĐÔI MẮT lóe sáng xuyên sương (không vẽ vệt đỏ dưới đất); cục tơ có quầng sáng thấy được trong sương.
## Ánh sáng KHÔNG làm nhện yếu đi – chỉ là nhện không chịu vào chỗ sáng.

@export var edge_gap := 1.4
@export var eye_color := Color(0.85, 0.75, 1.0)

var _eyes: Node3D
var _eye_mat: StandardMaterial3D
var _relocate_t := 0.0
var _flee := Vector3.ZERO


func _init() -> void:
	lock_time = 0.3
	super()
	display_name = "Nhện bóng tối"
	detect_radius = 11.0
	leash_radius = 16.0
	attack_range = 8.0
	web_range = 10.0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eye_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_eye_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_eye_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_eye_mat.no_depth_test = true
	_eye_mat.render_priority = 30
	_eye_mat.albedo_texture = FireflySwarm._dot_tex()
	_eye_mat.albedo_color = Color(eye_color.r, eye_color.g, eye_color.b, 0.0)
	_eyes = Node3D.new()
	_eyes.name = "ShadowEyes"
	_eyes.position = Vector3(0, 0.75, 0)
	add_child(_eyes)
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	for s in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _eye_mat
		mi.position = Vector3(0.14 * s, 0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eyes.add_child(mi)


func _swarm() -> FireflySwarm:
	return get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm


## Bán kính vùng sáng của Foxy (0 khi không có đom đóm)
func _player_light() -> float:
	var s := _swarm()
	return s.radius() if s else 0.0


## Đèn lồng / dải làn sáng nào đang soi điểm p
func _lamp_at(p: Vector3) -> FireflyLamp:
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n is FireflyLamp and (n as FireflyLamp).lights_point(p):
			return n
	return null


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() or not active or state == State.DEAD:
		return
	# mắt: lờ mờ khi đang để ý Foxy, lóe sáng lúc gồng phun tơ
	var a := 0.0
	if state == State.WINDUP:
		a = 0.5 + 0.5 * absf(sin(_state_time * 18.0))
	elif state == State.CHASE or state == State.RECOVER:
		a = 0.28
	_eye_mat.albedo_color.a = move_toward(_eye_mat.albedo_color.a, a, delta * 6.0)
	_eyes.rotation.y = _facing
	# tổ nằm trong ánh đèn → dời ra ngoài mép sáng
	_relocate_t -= delta
	if _relocate_t <= 0.0:
		_relocate_t = 0.5
		var lamp := _lamp_at(home)
		if lamp:
			var out := home - lamp.global_position
			out.y = 0.0
			if out.length() < 0.1:
				out = Vector3(1, 0, 0)
			home = lamp.global_position + out.normalized() * (lamp.clear_radius + 2.5)
			home.y = global_position.y


func _do_chase(delta: float) -> Vector3:
	if _player == null:
		return super(delta)
	# đang đứng trong ánh đèn → bỏ chạy ra khỏi vùng sáng (không đánh)
	var lamp := _lamp_at(global_position)
	if lamp:
		var out := global_position - lamp.global_position
		out.y = 0.0
		face(-out)
		return (out.normalized() if out.length() > 0.1 else Vector3.RIGHT) * move_speed * 1.2
	# giữ ở mép tối quanh vùng sáng của Foxy
	var light := _player_light()
	ranged_keep = maxf(4.0, light + edge_gap)
	ranged_flee = maxf(2.0, light - 0.2)
	var v: Vector3 = super(delta)
	# không bước vào ánh đèn: hướng đi mà đầu bước tới nằm trong ánh đèn thì trượt dọc mép sáng
	if v.length_squared() > 0.01:
		var ahead := global_position + v.normalized() * 1.2
		var l2 := _lamp_at(ahead)
		if l2:
			var n := ahead - l2.global_position
			n.y = 0.0
			n = n.normalized()
			v = (v - n * v.dot(n)).normalized() * v.length() * 0.8 + n * move_speed * 0.4
	return v


## Phun tơ chỉ khi đứng ngoài vùng sáng (của Foxy lẫn đèn); cắn thì được – khi Foxy áp sát / dồn vào
func _can_start_attack() -> bool:
	if _player == null:
		return false
	var d := _to_player().length()
	if d < bite_range:
		return true
	if _lamp_at(global_position):
		return false
	return d >= _player_light() - 0.1


func _do_return(delta: float) -> Vector3:
	var lamp := _lamp_at(global_position)
	if lamp:
		var out := global_position - lamp.global_position
		out.y = 0.0
		return (out.normalized() if out.length() > 0.1 else Vector3.RIGHT) * move_speed
	return super(delta)


## Cục tơ phát sáng nhẹ, thấy được xuyên sương
func _fire() -> void:
	super()
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	var shot: Node3D = null
	for i in range(parent.get_child_count() - 1, -1, -1):
		var c := parent.get_child(i)
		if String(c.name).begins_with("WebShot"):
			shot = c as Node3D
			break
	if shot == null:
		return
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	glow.mesh = q
	var m := _eye_mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(eye_color.r, eye_color.g, eye_color.b, 0.75)
	glow.material_override = m
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shot.add_child(glow)
