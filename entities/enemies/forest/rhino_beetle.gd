@tool
class_name ForestRhinoBeetle
extends ForestEnemy

## Bọ sừng huyết tinh (bổ sung 11/2026, chưa có trong GDD) – Tinh anh map Rừng: bọ tê giác bay là là
## (cánh màng vỗ, thân cách đất ~0,3 m), sừng dài có lưỡi tinh thể phát sáng.
## GIỮ KHOẢNG CÁCH (12/2026 bản 3): không đuổi theo Foxy – bay lượn ngang ở `keep_dist` m, đánh từ xa bằng gọi ấu
## trùng (đòn chính) và bổ nhào; chỉ HÚC khi Foxy áp sát (< `charge_trigger` m) để hất ra.
## - HÚC SỪNG: lùi lại ngóc sừng (dấu "!" + vệt đỏ đúng hướng & độ dài cú húc, khóa hướng cuối)
##   rồi lao thẳng `charge_reach` m. Húc trúng vách / cây giữa đường → choáng `wall_stun_time` giây (nhận x1,5).
##   Húc hụt → bay quá đà, đứng sõng `exposed_time` giây – lúc phản đòn.
## - Kỹ năng riêng – GỌI ẤU TRÙNG: bung cánh cứng (vòng đỏ quanh thân), thả `larva_count` ấu trùng bay lao về
##   phía Foxy (chạm Foxy thì cắn rồi tan; sống quá 5 s thì TỰ NỔ – xem beetle_larva.gd). Hồi `summon_cooldown` giây,
##   dưới 50% máu hồi nhanh hơn; tối đa `max_larvae` con cùng lúc (12/2026: kỹ năng chính – gọi nhiều, thường xuyên).
## - BAY BỔ NHÀO: Foxy cách `dive_min`–`dive_max` m, hồi `dive_cooldown` s → vọt lên cao, vòng đỏ khóa chỗ Foxy
##   (khóa `windup_aim_lock` cuối) rồi lao bổ xuống tạo sóng `dive_radius` m; đáp đất nghỉ `dive_land_rest` s rồi bay
##   lại ra xa (12/2026: bỏ kẹt / rách cánh).
## Không bị đẩy lùi, không bị ngắt đòn.

const LARVA_SCRIPT := "res://entities/enemies/forest/beetle_larva.gd"

enum Move { CHARGE, SUMMON, DIVE }

@export var charge_speed := 13.0
@export var charge_reach := 7.0
@export var exposed_time := 0.7
@export var wall_stun_time := 2.0
@export var stunned_mult := 1.5
@export var larva_count := 4
@export var summon_cooldown := 6.5
@export var summon_first_delay := 2.5
@export var max_larvae := 7
## Khoảng cách bay lượn giữ với Foxy và tầm Foxy áp sát thì húc hất ra
@export var keep_dist := 7.5
@export var charge_trigger := 4.0
@export_group("Bổ nhào")
@export var dive_height := 3.6
@export var dive_min := 3.0
@export var dive_max := 10.0
@export var dive_cooldown := 6.0
@export var dive_windup := 1.0
@export var dive_time := 0.45
@export var dive_radius := 2.4
@export var dive_damage := 15
@export var dive_land_rest := 0.5
@export_group("")

var _move_kind: Move = Move.CHARGE
var _hit := false
var _crashed := false
var _summon_cd := 0.0
var _summoned := false
var _dive_cd := 3.0
var _dive_target := Vector3.ZERO
var _dive_from := Vector3.ZERO
var _dive_ring: MeshInstance3D
var _landed := false
var _base_windup := 0.85
var _hover_dir := 1.0
var _hover_flip_t := 2.0


func _init() -> void:
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.2
	infection = 1.0
	display_name = "Bọ sừng huyết tinh"
	model_path = "res://assets/models/enemies/forest/rhino_beetle/rhino_beetle.glb"
	model_scale = 1.2
	size_class = SizeClass.ELITE
	max_hp = 240.0
	damage = 15
	move_speed = 3.4
	turn_speed = 5.0
	attack_range = 6.5
	windup_time = 0.85
	recover_time = 1.0
	interruptible = false
	knockback_immune = true
	detect_radius = 11.0
	leash_radius = 18.0
	patrol_radius = 2.5
	heal_drop_chance = 1.0


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 1.5


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		_summon_cd = summon_first_delay


func _build_visual() -> void:
	var shell := Color(0.18, 0.15, 0.25)
	add_part(sphere(0.5), shell, Vector3(0, 1.0, 0), Vector3(0.75, 0.6, 0.95))
	add_part(cone(0.1, 0.8, 6), shell, Vector3(0, 1.25, 0.7), Vector3.ONE, Vector3(1.0, 0, 0))
	add_part(cone(0.05, 0.75, 5), Color(1.0, 0.25, 0.5), Vector3(0, 1.32, 0.72), Vector3.ONE, Vector3(0.95, 0, 0), null, 1.5)


func _physics_process(delta: float) -> void:
	if active and not Engine.is_editor_hint():
		_summon_cd = maxf(_summon_cd - delta, 0.0)
		_dive_cd = maxf(_dive_cd - delta, 0.0)
	super(delta)


# ---------- Bay lượn giữ khoảng cách + chọn đòn ----------

func _do_chase(delta: float) -> Vector3:
	if _player == null:
		_set_state(State.RETURN)
		return Vector3.ZERO
	var from_home := _player.global_position - home
	from_home.y = 0.0
	if from_home.length() > leash_radius:
		_away_time += delta
		if _away_time > leash_time:
			_away_time = 0.0
			_set_state(State.RETURN)
			return Vector3.ZERO
	else:
		_away_time = 0.0
	var to := _to_player()
	var dist := to.length()
	face(to)
	if not attack_on_cooldown():
		var pick := -1
		if dist < charge_trigger:
			pick = Move.CHARGE
		elif _summon_cd <= 0.0 and _alive_larvae() < max_larvae and dist <= detect_radius + 4.0:
			pick = Move.SUMMON
		elif _dive_cd <= 0.0 and dist >= dive_min and dist <= dive_max:
			pick = Move.DIVE
		if pick >= 0:
			_move_kind = pick as Move
			_take_token()
			_set_state(State.WINDUP)
			_windup_start()
			return Vector3.ZERO
	_hover_flip_t -= delta
	if _hover_flip_t <= 0.0:
		_hover_flip_t = randf_range(1.8, 3.2)
		_hover_dir = -_hover_dir
	var dir := to.normalized()
	var radial := clampf((dist - keep_dist) * 0.7, -1.0, 1.0)
	var v := (dir.cross(Vector3.UP) * _hover_dir * 0.6 + dir * radial) * move_speed
	if v.length() > 0.05 and not _ground_ahead(v.normalized()):
		_hover_dir = -_hover_dir
		return Vector3.ZERO
	return v


func _windup_start() -> void:
	if _move_kind == Move.DIVE:
		_dive_cd = dive_cooldown
		_base_windup = windup_time
		windup_time = dive_windup
		_dive_from = global_position
		_dive_target = _player.global_position if _player else global_position
	super()
	if _move_kind == Move.SUMMON:
		_summon_cd = summon_cooldown * (0.6 if hp <= max_hp * 0.5 else 1.0)
	else:
		_ring.visible = false


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if _move_kind == Move.DIVE:
		hide_lane()
		_ring.visible = false
		body_pivot.position.y = dive_height * ease(k, 0.5)
		if _player and not windup_locked():
			_dive_target = _player.global_position
			face(_to_player())
		if _dive_ring == null:
			_dive_ring = make_ground_ring(dive_radius)
		_dive_ring.visible = true
		_dive_ring.global_position = _dive_target + Vector3.UP * 0.06
		var r := dive_radius * (0.4 + 0.6 * k)
		_dive_ring.scale = Vector3(r, 0.05, r)
		return
	if _move_kind == Move.CHARGE:
		_ring.visible = false
		show_lane(charge_reach + 0.8, body_radius() * 2.0 + 0.4, 0.3 + 0.7 * k, windup_locked())
	else:
		hide_lane()
		_ring.visible = true
		var r := 2.2 * (0.4 + 0.6 * k)
		_ring.scale = Vector3(r, 0.05, r)


func anim_for_state(speed: float) -> StringName:
	if state == State.ATTACK:
		if _move_kind == Move.SUMMON:
			return &"Summon"
		if _move_kind == Move.DIVE:
			return &"Idle" if _landed else &"Attack"
		return &"Attack" if _state_time < charge_time() + 0.15 else &"Idle"
	return super(speed)


func charge_time() -> float:
	return charge_reach / charge_speed


func attack_anim_time() -> float:
	return 0.7 if _move_kind == Move.CHARGE else 1.2


func _attack_start() -> void:
	super()
	hide_lane()
	_hit = false
	_crashed = false
	_summoned = false
	_landed = false
	_target_facing = _facing
	if _move_kind == Move.DIVE:
		windup_time = _base_windup
		_dive_from = global_position
		ENEMY_SFX.act(self, ENEMY_SFX.BUZZ, 0.65, 0.0)


func _attack_update(_delta: float) -> Vector3:
	if _move_kind == Move.DIVE:
		return _dive_update(_delta)
	if _move_kind == Move.SUMMON:
		velocity.x = 0.0
		velocity.z = 0.0
		if not _summoned and _state_time >= 0.45:
			_summoned = true
			_spawn_larvae()
		if _state_time >= 1.2:
			end_attack()
		return Vector3.ZERO
	# Húc sừng: lao thẳng theo hướng đã khóa
	if _state_time < charge_time() and not _crashed:
		var f := forward()
		velocity.x = f.x * charge_speed
		velocity.z = f.z * charge_speed
		if not _hit and try_hit_player(1.4):
			_hit = true
		if _state_time > 0.08 and is_on_wall():
			_crash()
			return Vector3.ZERO
		if not _ground_ahead(f):
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * _delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * _delta)
		if _state_time >= charge_time() + exposed_time:
			end_attack()
	return Vector3.ZERO


# ---------- Bổ nhào ----------
func _dive_update(_delta: float) -> Vector3:
	if not _landed:
		var k := clampf(_state_time / dive_time, 0.0, 1.0)
		var want := _dive_from.lerp(_dive_target, k)
		var v := (want - global_position) / maxf(_delta, 0.001)
		velocity.x = v.x if _ground_ahead(Vector3(v.x, 0, v.z).normalized()) or v.length() < 0.1 else 0.0
		velocity.z = v.z if _ground_ahead(Vector3(v.x, 0, v.z).normalized()) or v.length() < 0.1 else 0.0
		body_pivot.position.y = dive_height * (1.0 - k * k)
		if k >= 1.0:
			_land()
		return Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0
	if _state_time >= dive_land_rest:
		end_attack()
	return Vector3.ZERO


func _land() -> void:
	_landed = true
	_state_time = 0.0
	velocity = Vector3.ZERO
	body_pivot.position.y = 0.0
	if _dive_ring:
		_dive_ring.visible = false
	shake_camera(0.25)
	ENEMY_SFX.act(self, ENEMY_SFX.PUNCH, 1.3, -3.0)
	_burst(Color(1.0, 0.35, 0.6), 16)
	EnemyFx.impact(get_parent(), global_position + Vector3.UP * 0.05, dive_radius, Color(1.0, 0.45, 0.7), Color(0.8, 0.72, 0.6))
	try_hit_player(dive_radius, dive_damage, global_position)


func status_enraged() -> bool:
	return false


func _set_state(s: State) -> void:
	if s != State.WINDUP and s != State.ATTACK:
		if _dive_ring:
			_dive_ring.visible = false
		if body_pivot:
			body_pivot.position.y = 0.0
		if _move_kind == Move.DIVE and state == State.WINDUP:
			windup_time = _base_windup
	super(s)


## Húc vào vách / cây → choáng
func _crash() -> void:
	_crashed = true
	velocity.x = 0.0
	velocity.z = 0.0
	Sfx.play_3d(&"armor_break", global_position, 0.5, 0.06, 0.90)
	shake_camera(0.25)
	_burst(Color(1.0, 0.35, 0.6), 12)
	get_tree().call_group("hud", "flash_message", "Bọ sừng húc vào vách – choáng!", 1.4)
	_release_token()
	_set_state(State.STUN)


func stun_duration() -> float:
	return wall_stun_time


func damage_multiplier(_hit_dir: Vector3) -> float:
	return stunned_mult if state == State.STUN else 1.0


func _alive_larvae() -> int:
	var n := 0
	for l in get_tree().get_nodes_in_group("forest_enemy"):
		if l is ForestBeetleLarva and (l as ForestEnemy).state != State.DEAD:
			n += 1
	return n


func _spawn_larvae() -> void:
	get_tree().call_group("hud", "flash_message", "Bọ sừng thả bầy ấu trùng!", 1.4)
	_burst(Color(1.0, 0.35, 0.6), 14)
	var script: Script = load(LARVA_SCRIPT)
	for i in larva_count:
		var l: ForestEnemy = script.new()
		l.name = "Larva%d" % i
		get_parent().add_child(l)
		var a := _facing + (i - (larva_count - 1) * 0.5) * 0.7
		var p := global_position + Vector3(sin(a), 0.1, cos(a)) * 1.4
		l.global_position = p if _ground_at(p) else global_position + Vector3.UP * 0.1
		l.home = l.global_position
		l.spawn_in()


func _ground_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.5, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Tinh anh (vai trùm nhỏ): không phải chờ lượt tấn công – không bị bầy ấu trùng / quái thường giữ hết 2 lượt.
## Không chiếm lượt của quái khác (không thêm vào danh sách _attackers).
func _take_token() -> bool:
	_has_token = true
	return true


func _release_token() -> void:
	_has_token = false
