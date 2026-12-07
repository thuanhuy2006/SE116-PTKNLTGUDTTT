@tool
class_name SwampLanternKeeper
extends ForestEnemy

## Đèn Hồn (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · Hỗ trợ. Kẻ trùm mũ gầy gò mang cây đèn mọc từ đầu.
## Không lao vào đánh: đứng sau bầy (giữ khoảng cách `keep_distance`), cứ mỗi lượt giơ đèn lên (vòng XANH rộng
## `heal_radius` + vòng đỏ nhỏ `zap_radius`) rồi đèn lóe: mọi quái khác trong vòng xanh hồi `heal_amount` máu,
## Foxy đứng trong vòng đỏ thì bị giật. Khi không còn quái nào quanh nó thì nó tự mò tới giật Foxy.
## → Mục tiêu ưu tiên: hạ nó trước, không thì bầy quái cứ đầy máu lại. Chém lúc nó đang giơ đèn thì ngắt được
## (cỡ SMALL – đòn nặng ngắt báo đòn).

@export var keep_distance := 6.0
@export var heal_radius := 6.5
@export var heal_amount := 20.0
@export var zap_radius := 2.4
## Tầm bắt đầu giơ đèn khi còn bầy (m) / khi chỉ còn một mình
@export var support_range := 9.0
@export var alone_range := 2.0

const HEAL_COLOR := Color(0.45, 1.0, 0.65)

var _pulsed := false
var _allies := 0
var _ally_t := 0.0
var _heal_ring: MeshInstance3D
var _heal_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Đèn Hồn"
	model_path = "res://assets/models/enemies/swamp/lantern_keeper/lantern_keeper.glb"
	size_class = SizeClass.SMALL
	max_hp = 40.0
	damage = 5
	move_speed = 2.8
	attack_range = 9.0
	windup_time = 1.0
	recover_time = 1.6
	detect_radius = 11.0
	leash_radius = 14.0
	patrol_radius = 2.0
	knockback_strength = 5.5


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 1.3


func attack_anim_time() -> float:
	return 0.55


func _build_visual() -> void:
	add_part(cone(0.4, 0.9, 8), Color(0.23, 0.29, 0.42), Vector3(0, 0.45, 0))
	add_part(sphere(0.5), Color(0.14, 0.16, 0.24), Vector3(0, 1.0, 0), Vector3.ONE * 0.42)
	add_part(sphere(0.5), HEAL_COLOR, Vector3(0, 1.35, 0.4), Vector3.ONE * 0.22, Vector3.ZERO, null, 1.5)


func _build_fx() -> void:
	_heal_ring = MeshInstance3D.new()
	_heal_ring.name = "HealRing"
	var t := TorusMesh.new()
	t.inner_radius = 0.93
	t.outer_radius = 1.0
	t.rings = 32
	t.ring_segments = 4
	_heal_ring.mesh = t
	_heal_mat = StandardMaterial3D.new()
	_heal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_heal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_heal_mat.albedo_color = Color(HEAL_COLOR.r, HEAL_COLOR.g, HEAL_COLOR.b, 0.8)
	_heal_ring.material_override = _heal_mat
	_heal_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heal_ring.position.y = 0.06
	_heal_ring.visible = false
	add_child(_heal_ring)


## Hỗ trợ không chiếm lượt tấn công của bầy (giới hạn 2 quái đánh cùng lúc là cho quái đánh trực tiếp)
func _take_token() -> bool:
	_has_token = true
	return true


func _release_token() -> void:
	_has_token = false


## Các quái khác còn sống trong vòng hồi máu
func allies_in_range() -> Array:
	var out: Array = []
	if not is_inside_tree():
		return out
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as ForestEnemy
		if en == null or en == self or not en.active or en.is_dead():
			continue
		var d := en.global_position - global_position
		if absf(d.y) < 3.0 and Vector2(d.x, d.z).length() <= heal_radius:
			out.append(en)
	return out


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_ally_t -= delta
		if _ally_t <= 0.0:
			_ally_t = 0.4
			_allies = allies_in_range().size()
		# còn bầy: đứng xa giơ đèn; một mình: mò tới giật
		if state != State.WINDUP and state != State.ATTACK:
			attack_range = support_range if _allies > 0 else alone_range + maxf(total_scale() - 1.0, 0.0) * body_radius()
	super(delta)


func _set_state(s: State) -> void:
	super(s)
	if _heal_ring and s != State.WINDUP:
		_heal_ring.visible = false


func _do_chase(delta: float) -> Vector3:
	var v := super(delta)
	if state != State.CHASE or _allies <= 0:
		return v
	var to := _to_player()
	var dist := to.length()
	if dist < keep_distance - 1.0:
		return -to.normalized() * move_speed * 0.85 + _separation() * move_speed * 0.4
	if dist < keep_distance + 1.0:
		return to.normalized().cross(Vector3.UP) * move_speed * 0.35 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	return v


func zap_reach() -> float:
	return zap_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()


func _windup_start() -> void:
	super()
	_heal_ring.visible = _allies > 0


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := zap_reach() * (0.4 + 0.6 * k)
	_ring.scale = Vector3(r, 0.05, r)
	var hr := heal_radius * (0.5 + 0.5 * k)
	_heal_ring.scale = Vector3(hr, 0.05, hr)
	_heal_mat.albedo_color.a = 0.45 + 0.35 * absf(sin(_state_time * 9.0))


func _attack_start() -> void:
	super()
	_pulsed = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _pulsed and _state_time >= 0.12:
		_pulsed = true
		_pulse()
	if _state_time >= 0.55:
		end_attack()
	return Vector3.ZERO


func _pulse() -> void:
	_burst(HEAL_COLOR, 12)
	flash(HEAL_COLOR, 0.25)
	Sfx.play_3d(&"enemy_purify", global_position, -5.0, 0.1)
	for e in allies_in_range():
		var en := e as ForestEnemy
		if en.hp < en.max_hp:
			en.hp = minf(en.hp + heal_amount, en.max_hp)
			en._update_bar()
		en.flash(HEAL_COLOR, 0.35)
		en._burst(HEAL_COLOR, 5)
	try_hit_player(zap_radius)
