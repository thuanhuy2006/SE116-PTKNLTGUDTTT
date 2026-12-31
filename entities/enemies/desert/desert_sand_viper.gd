@tool
class_name DesertSandViper
extends ForestEnemy

## Rắn cát (bổ sung 11/2026, chưa có trong GDD) – Nhỏ · Lao mổ. Nằm cuộn, màu cát lẫn vào nền.
## Thấy Foxy thì trườn tới; trong tầm `strike_reach` thì cuộn mình gồng (vệt đỏ trên đất đúng hướng + độ dài
## cú mổ, `aim_lock_time` giây cuối khóa hướng) rồi phóng mổ thẳng một đoạn dài. Mổ xong nằm sõng
## `exposed_time` giây (nhận x1,5 sát thương) → né ngang rồi phản đòn.
## Dùng chung model với Rắn tro (`ash_adder.glb`), chỉ khác bảng màu.
## Phục kích – NGỤY TRANG (12/2026, `camo`): nằm vùi lẫn vào cát, chỉ thấy vệt cát gợn + đôi mắt lóe sáng mỗi vài giây
## (không đánh trúng, Súng / Kiếm không nhắm tới). Foxy bước vào `ambush_radius` → MỔ PHỦ ĐẦU: báo đòn rất ngắn, trúng
## thì mất ×`ambush_damage_mult` máu + bị chậm. Cách lôi ra:
## - Quạt thổi trúng → bay lớp cát, LỘ MÀU THẬT `reveal_time` s: vẫn nằm im (chưa thấy Foxy) → lại gần đánh lén trước.
## - Súng bắn trúng vệt cát → lộ diện, tỉnh dậy đuổi đánh bình thường (mất cú phủ đầu).
## - Búa đập đất trúng → bật lên choáng (×1,5, Kiếm ×2) + bị hất như quái nhỏ.
## Bị đánh / mất dấu đủ lâu thì về chỗ cũ, ngụy trang lại.

@export var strike_reach := 4.5
@export var strike_time := 0.28
@export var aim_lock_time := 0.18
@export var exposed_time := 0.8
@export var exposed_mult := 1.5

@export_group("Ngụy trang")
@export var camo := true
@export var ambush_radius := 3.0
@export var ambush_windup := 0.32
@export var ambush_damage_mult := 1.5
@export var ambush_slow := 0.6
@export var ambush_slow_time := 2.0
@export var reveal_time := 5.0

enum Camo { OFF, HIDDEN, REVEALED }

var _hit := false
var _camo := Camo.OFF
var _camo_t := 0.0
var _ambush_strike := false
var _base_windup_v := 0.0
var _base_damage_v := 0
var _sand: Node3D
var _eyes: Array[MeshInstance3D] = []
var _lane: MeshInstance3D
var _lane_mat: StandardMaterial3D


func _init() -> void:
	role = Role.SKIRMISH
	display_name = "Rắn cát"
	model_path = "res://assets/models/enemies/desert/sand_snake/sand_viper.glb"
	model_scale = 1.1
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 10
	move_speed = 3.8
	turn_speed = 7.0
	attack_range = 4.2
	windup_time = 0.6
	recover_time = 0.4
	detect_radius = 7.5
	patrol_radius = 2.0
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 0.8


func attack_anim_time() -> float:
	return strike_time + 0.15


func _build_visual() -> void:
	var skin := Color(0.6, 0.51, 0.41)
	add_part(sphere(0.5), skin, Vector3(0, 0.15, 0.1), Vector3(0.8, 0.3, 0.8))
	add_part(sphere(0.5), skin, Vector3(0, 0.45, -0.1), Vector3(0.22, 0.6, 0.22))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 0.75, -0.25), Vector3(0.4, 0.25, 0.5))


func _build_fx() -> void:
	_lane = MeshInstance3D.new()
	_lane.name = "StrikeLane"
	var q := BoxMesh.new()
	q.size = Vector3(0.9, 0.02, 1.0)
	_lane.mesh = q
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.albedo_color = Color(1, 0.15, 0.1, 0.4)
	_lane.material_override = _lane_mat
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.visible = false
	visual.add_child(_lane)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_base_windup_v = windup_time
	_base_damage_v = damage
	_build_camo_fx()
	add_to_group("ambush")
	if camo:
		_set_camo(Camo.HIDDEN)


func _build_camo_fx() -> void:
	_sand = Node3D.new()
	_sand.name = "CamoSand"
	add_child(_sand)
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 0.22
	sm.radial_segments = 10
	sm.rings = 4
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.72, 0.5)
	mat.roughness = 1.0
	m.material_override = mat
	m.scale = Vector3(1.3, 0.35, 0.9)
	_sand.add_child(m)
	for sx in [-1, 1]:
		var e := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.045
		es.height = 0.09
		e.mesh = es
		var em := StandardMaterial3D.new()
		em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		em.albedo_color = Color(1.0, 0.85, 0.25)
		e.material_override = em
		e.position = Vector3(0.09 * sx, 0.1, 0.35)
		e.visible = false
		_sand.add_child(e)
		_eyes.append(e)
	_sand.visible = false


## HIDDEN: ẩn hình, tắt vùng nhận đòn, rời group "enemy" (không bị nhắm). REVEALED: hiện hình, đánh được, vẫn nằm im.
func _set_camo(c: Camo) -> void:
	_camo = c
	_camo_t = 0.0
	var hidden := c == Camo.HIDDEN
	if visual:
		visual.visible = not hidden
	if _sand:
		_sand.visible = hidden
	if _hurt_area:
		_hurt_area.collision_layer = 0 if hidden or not active else 16
	if hidden:
		remove_from_group("enemy")
		_release_token()
		if _bar:
			_bar.visible = false
	elif not is_in_group("enemy") and state != State.DEAD:
		add_to_group("enemy")
	if c == Camo.REVEALED:
		set_tint(Color(0.55, 0.85, 1.0), 0.35)
		float_text("LỘ DIỆN!", Color(0.6, 0.9, 1.0), global_position + Vector3.UP * 1.3)


func set_active(on: bool) -> void:
	super(on)
	if _lane:
		_lane.visible = false
	if on and _camo == Camo.HIDDEN and _hurt_area:
		_hurt_area.collision_layer = 0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not active or state == State.DEAD:
		super(delta)
		return
	_camo_t += delta
	match _camo:
		Camo.HIDDEN:
			# mắt lóe sáng 0,35 s mỗi 2,6 s – dấu hiệu đọc được
			var on := fmod(_camo_t, 2.6) < 0.35
			for e in _eyes:
				e.visible = on
			_player = _find_player()
			if _player and _player_in_range(ambush_radius) and _player_reachable():
				_ambush()
		Camo.REVEALED:
			if _camo_t >= reveal_time and state in [State.IDLE, State.PATROL]:
				_set_camo(Camo.HIDDEN)
		Camo.OFF:
			# mất dấu, về chỗ cũ đứng yên đủ lâu → ngụy trang lại
			if camo and state == State.IDLE and _camo_t > 4.0 and global_position.distance_to(home) < 1.5:
				_set_camo(Camo.HIDDEN)
			elif state != State.IDLE:
				_camo_t = 0.0
	super(delta)


func _do_patrol(delta: float) -> Vector3:
	if _camo != Camo.OFF:
		return Vector3.ZERO   # nằm im (ẩn hoặc vừa lộ màu – chưa thấy Foxy)
	return super(delta)


## Mổ phủ đầu: lộ diện + báo đòn rất ngắn
func _ambush() -> void:
	_set_camo(Camo.OFF)
	ENEMY_SFX.act(self, ENEMY_SFX.SAND, 1.3, -3.0)
	_burst(Color(0.9, 0.78, 0.5), 10)
	if not _ambush_strike:
		_base_damage_v = damage   # lấy lúc mổ, không lấy lúc sinh ra – Vô Tận tăng sát thương theo Giai đoạn sau _ready
	_ambush_strike = true
	windup_time = ambush_windup
	damage = int(round(_base_damage_v * ambush_damage_mult))
	face(_to_player())
	_facing = _target_facing
	visual.rotation.y = _facing
	_take_token()   # mổ phủ đầu không chờ lượt đánh
	_set_state(State.WINDUP)
	_windup_start()


func _end_ambush_strike() -> void:
	if not _ambush_strike:
		return
	_ambush_strike = false
	windup_time = _base_windup_v
	damage = _base_damage_v


func is_ambush_hidden() -> bool:
	return _camo != Camo.OFF and active and state != State.DEAD


func ambush_marker_radius() -> float:
	return 0.9


func ambush_hit(kind: StringName, _from: Vector3) -> bool:
	match kind:
		&"fan":
			if _camo == Camo.HIDDEN:
				_set_camo(Camo.REVEALED)
				return true
		&"gun":
			_set_camo(Camo.OFF)
			_set_state(State.CHASE)
			_on_detect()
			return true
		&"hammer":
			_set_camo(Camo.OFF)
			reveal_stun(1.8)
			return true
	return false


func wake_ambush() -> void:
	if not is_ambush_hidden():
		return
	_set_camo(Camo.OFF)
	ENEMY_SFX.act(self, ENEMY_SFX.SAND, 1.3, -3.0)
	_burst(Color(0.9, 0.78, 0.5), 10)
	float_text("LỘ DIỆN!", Color(1.0, 0.85, 0.35), global_position + Vector3.UP * 1.3)
	_set_state(State.CHASE)
	_on_detect()


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if _camo != Camo.OFF and state != State.DEAD:
		_set_camo(Camo.OFF)
	super(amount, hit_dir)


func _strike_speed() -> float:
	return strike_reach / strike_time


func _windup_start() -> void:
	super()
	_ring.visible = false
	_lane.visible = shows_warn_lane()
	_lane.scale = Vector3(1, 1, strike_reach)
	_lane.position = Vector3(0, 0.06, strike_reach * 0.5)


func _windup_update(_delta: float) -> void:
	var locked := _state_time >= windup_time - aim_lock_time
	set_tint(Color(1, 0.15, 0.1), 0.4 + 0.35 * sin(_state_time * 30.0))
	if _player and not locked:
		face(_to_player())
	_lane_mat.albedo_color.a = 0.75 if locked else 0.35
	body_pivot.position.x = sin(_state_time * 55.0) * 0.02


func _attack_start() -> void:
	super()
	_lane.visible = false
	_hit = false
	_target_facing = _facing


func _attack_update(_delta: float) -> Vector3:
	if _state_time < strike_time:
		var f := forward()
		velocity.x = f.x * _strike_speed()
		velocity.z = f.z * _strike_speed()
		if not _hit and try_hit_player(1.0):
			_hit = true
			if _ambush_strike and _player and _player.has_method("apply_player_slow"):
				_player.call("apply_player_slow", ambush_slow, ambush_slow_time)
	else:
		# Nằm sõng sau cú mổ: thời điểm phản đòn
		velocity.x = 0.0
		velocity.z = 0.0
		if _state_time >= strike_time + exposed_time:
			end_attack()
	return Vector3.ZERO


func damage_multiplier(_hit_dir: Vector3) -> float:
	if state == State.ATTACK and _state_time >= strike_time:
		return exposed_mult
	return 1.0


## Sau cú mổ dùng Idle cho đỡ cứng (clip Attack chỉ dài bằng cú mổ)
func anim_for_state(speed: float) -> StringName:
	if state == State.ATTACK and _state_time >= strike_time + 0.15:
		return &"Idle"
	return super(speed)


func _set_state(s: State) -> void:
	if _lane and s != State.WINDUP:
		_lane.visible = false
	if s != State.WINDUP and s != State.ATTACK:
		_end_ambush_strike()
	super(s)
