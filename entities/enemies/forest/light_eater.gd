@tool
class_name LightEater
extends InfectedBee

## Ong hút sáng (map Rừng đêm) – KẺ TRỘM ÁNH SÁNG: không gây mất máu, mối nguy duy nhất là bị bỏ lại trong bóng tối.
##   1. Thấy Foxy đang sáng (`lit_detect`, không bị vách che) → bay tới giữ khoảng `drain_range` (ngoài tầm kiếm). Foxy hết sáng thì
##      ong không để ý.
##   2. HÚT: rung cánh `windup_time` 0,5 s, nối sợi sáng, `drain_time` 0,45 s sau giật HẾT ánh sáng (24/12/2026 – trước đây 2 con, người chơi
##      không nhận ra mất bao nhiêu): quanh Foxy tối sầm. Bị đánh KHÔNG đứt sợi (25/12/2026); chỉ đứt khi hạ hẳn nó, chạy xa `tether_max`, có vách, hoặc
##      Foxy vào ánh đèn trước lúc giật.
##   3. TRỐN: ong rực sáng, cả đàn đom đóm bay quanh nó – thấy xuyên sương, ra khỏi khung hình thì có mũi tên. Nó CHỈ phát sáng để người
##      chơi thấy mà đuổi, KHÔNG soi đường và không tính là chỗ sáng: đuổi ong là chạy trong tối (đồng hồ mất tỉnh táo vẫn chạy).
##   4. Hạ nó trong `swallow_time` 6 s (đúng lúc sương bắt đầu làm mất máu) → ánh sáng đầy lại. Quá hạn: nuốt, mất hẳn – phải tìm đèn / lồng;
##      `full_cooldown` giây sau ong quay lại.
## Ong không vào vùng sáng của đèn: đèn là chỗ an toàn. Khác Ong rừng: có va chạm với vách (không bay xuyên mê cung).

@export var lit_detect := 13.0
@export var drain_range := 5.0
@export var tether_max := 8.5
@export var drain_time := 0.45
## Số đốm sáng bay quanh ong lúc ôm ánh sáng (hình)
const LOOT := 8
## Bay bám theo lúc đang nối sợi (Foxy chạy ~7,4 m/s – chạy thẳng vẫn đứt được)
@export var follow_speed := 5.5
@export var swallow_time := 6.0
@export var flee_speed := 5.0
## Chạy tới cách Foxy chừng này thì dừng (Foxy còn đuổi kịp trước hạn nuốt)
@export var flee_far := 10.0
## Lao tới từ xa thật nhanh rồi phanh lại ở `drain_range` – thấy rõ nó nhắm vào mình
@export var dash_speed := 8.5
## Giật xong khựng một nhịp rất ngắn rồi vọt đi
@export var gloat_time := 0.12
## Vừa nuốt xong / vừa bị đánh lúc chưa hút: bao lâu mới hút lại
@export var full_cooldown := 8.0
@export var hit_cooldown := 1.2

const GOLD := Color(1.0, 0.8, 0.35)
## Vẽ sau 3 lớp sương (10–12) và các lớp quầng → thấy được xuyên sương
const OVER_FOG := 23

var stolen := 0
var fleeing := false
var _aura: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _dot_mat: StandardMaterial3D
var _loot: Array[MeshInstance3D] = []
var _thread: MeshInstance3D
var _flyers: Array = []
var _drain_t := 0.0
var _loot_t := 0.0
var _steal_cd := 0.0
var _lost_t := 0.0
var _los := false
var _los_t := 0.0
var _flee_dir := Vector3.ZERO
var _flee_t := 0.0
var _clock := 0.0
var _arrow: GuideArrow


func _init() -> void:
	lock_time = 0.15
	super()
	display_name = "Ong hút sáng"
	max_hp = 39.0      # 3 nhát kiếm
	damage = 0
	move_speed = 5.0
	detect_radius = 13.0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	windup_time = 0.5
	recover_time = 1.0
	attack_cooldown = 0.0
	detect_radius = lit_detect
	$CollisionShape3D.disabled = false   # Ong rừng tắt va chạm; ong này phải đi theo lối mê cung
	_aura_mat = _glow_mat(Color(GOLD, 0.0))
	_aura = _quad(1.1, _aura_mat)
	_aura.position = Vector3(0, 0.3, 0)
	_dot_mat = _glow_mat(Color(1.0, 0.9, 0.5))
	for i in LOOT:
		var d := _quad(0.42, _dot_mat)
		d.visible = false
		_loot.append(d)
	_thread = make_tether(Color(1.0, 0.62, 0.12), 0.1)
	for m: MeshInstance3D in [_thread, _thread.get_meta(&"core")]:
		(m.material_override as ShaderMaterial).render_priority = OVER_FOG
		(m.material_override as ShaderMaterial).set_shader_parameter("flow_speed", 3.0)
	_thread.visible = false
	add_to_group("fog_clearer")
	died.connect(func(_e: ForestEnemy) -> void: _release())


func _glow_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = FireflySwarm._dot_tex()
	m.albedo_color = c
	m.render_priority = OVER_FOG
	return m


func _quad(s: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(s, s)
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _swarm() -> FireflySwarm:
	return get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm


func _player_lit() -> bool:
	var s := _swarm()
	return s != null and s.is_lit()


func _player_sheltered() -> bool:
	return _player != null and _in_lamp(_player.global_position)


func _in_lamp(p: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n is FireflyLamp and (n as FireflyLamp).covers(p):
			return true
	return false


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()] + ([(_player as CollisionObject3D).get_rid()] if _player is CollisionObject3D else [])
	return get_world_3d().direct_space_state.intersect_ray(q)


## Có vách chen giữa ong và Foxy không (dò 6 lần / giây)
func _sees() -> bool:
	if _los_t <= 0.0 and _player:
		_los_t = 0.16
		# 2 tia lệch nhau 0,6 m: một tia có thể lọt đúng khe nối giữa hai cây sát nhau
		var a := _mid()
		var c := _player.global_position + Vector3.UP * 1.2
		var side := (c - a).cross(Vector3.UP).normalized() * 0.3
		_los = _ray(a + side, c + side).is_empty() and _ray(a - side, c - side).is_empty()
	return _los


func _mid() -> Vector3:
	return global_position + Vector3.UP * 0.3


func _player_reachable() -> bool:
	return super() and _player_lit() and not _player_sheltered() and _sees()


func _flat_dist() -> float:
	return _to_player().length() if _player else INF


# ---------- Vòng trạng thái ----------

func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and state != State.DEAD:
		_clock += delta
		_los_t -= delta
		_steal_cd = maxf(0.0, _steal_cd - delta)
		if state != State.WINDUP and state != State.ATTACK:
			_drop_thread()
		if stolen > 0 and state != State.ATTACK:
			_loot_t += delta
			if _loot_t >= swallow_time:
				_swallow()
		_update_glow(delta)
		_update_arrow()
	super(delta)


func _do_patrol(delta: float) -> Vector3:
	if stolen > 0:
		_set_state(State.CHASE)
		return Vector3.ZERO
	if _steal_cd > 1.5:   # vừa no xong: lờ Foxy đi
		_orbit += delta * 0.9
		var to := home + Vector3(cos(_orbit), 0, sin(_orbit)) * patrol_radius - global_position
		to.y = 0.0
		return _keep_out_of_light(to.limit_length(1.0) * move_speed * 0.6)
	return _keep_out_of_light(super(delta))


## Mất dấu ở đâu thì ở lại đó (không bay xuyên vách về tổ)
func _settle() -> void:
	home = Vector3(global_position.x, home.y, global_position.z)
	_lost_t = 0.0
	fleeing = false
	if is_in_group("light_thief"):
		remove_from_group("light_thief")
	_set_state(State.PATROL)


func _do_return(_delta: float) -> Vector3:
	_settle()
	return Vector3.ZERO


func _do_chase(delta: float) -> Vector3:
	if _player == null:
		_settle()
		return Vector3.ZERO
	if fleeing:
		return _flee_move(delta)
	if not _player_lit() or _steal_cd > 1.5:
		if stolen > 0:
			_start_flee()
		else:
			_settle()
		return Vector3.ZERO
	var to := _to_player()
	var dist := to.length()
	if not _sees() or dist > lit_detect * 1.2:
		_lost_t += delta
		if _lost_t > 1.5:
			if stolen > 0:
				_start_flee()
			else:
				_settle()
			return Vector3.ZERO
	else:
		_lost_t = 0.0
	face(to)
	var dir := to.normalized()
	var swarm := _swarm()
	if dist <= drain_range + 0.6 and _steal_cd <= 0.0 and _los and not _player_sheltered() and swarm.can_drain(self):
		swarm.drainer = self
		_set_state(State.WINDUP)
		_windup_start()
		return Vector3.ZERO
	var v := dir.cross(Vector3.UP) * move_speed * 0.4 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	if dist > drain_range:
		v = dir * lerpf(move_speed * 0.6, dash_speed, clampf((dist - drain_range) / 3.0, 0.0, 1.0))
	elif dist < drain_range - 1.2:
		v = -dir * move_speed * 0.8
	return _keep_out_of_light(v + _separation() * move_speed * 0.6)


## Vùng sáng của đèn là tường đối với ong: bỏ phần vận tốc đi vào, đang ở trong thì bay ra
func _keep_out_of_light(v: Vector3) -> Vector3:
	for n in get_tree().get_nodes_in_group("firefly_light"):
		var l := n as FireflyLamp
		if l == null or not l.is_on:
			continue
		var d := global_position - l.global_position
		d.y = 0.0
		var gap := d.length() - l.shelter_radius()
		if gap > 1.0 or d.length_squared() < 0.01:
			continue
		var out := d.normalized()
		v -= out * minf(v.dot(out), 0.0)
		if gap < 0.3:
			v += out * move_speed * 0.8
	return v


# ---------- Hút ----------

func _windup_start() -> void:
	_ring.visible = false
	Sfx.play_3d(&"gun_kameha_charge", global_position, -8.0, 0.05, 1.7)


func _windup_update(_delta: float) -> void:
	_ring.visible = false
	set_tint(GOLD, 0.35 + 0.35 * sin(_state_time * 40.0))
	body_pivot.position.x = sin(_state_time * 60.0) * 0.05
	if _player:
		face(_to_player())
	if not _can_hold():
		_set_state(State.CHASE)
		return
	update_tether(_thread, _player.global_position + Vector3.UP * 1.3, _mid(), 0.25 + 0.6 * _state_time / windup_time, 1.0)


func _attack_start() -> void:
	set_tint(Color.WHITE, 0.0)
	_phase = 1          # khung ATTACK của Ong rừng: giữ độ cao, không bổ nhào
	_drain_t = 0.0


func _can_hold() -> bool:
	return _player != null and _player_lit() and not _player_sheltered() and _flat_dist() <= tether_max and _sees()


func _attack_update(delta: float) -> Vector3:
	if not _can_hold():
		_steal_cd = maxf(_steal_cd, 0.6)
		_set_state(State.CHASE)
		return Vector3.ZERO
	var to := _to_player()
	var dist := to.length()
	face(to)
	var v := Vector3.ZERO
	if dist > drain_range + 0.5:
		v = to.normalized() * follow_speed
	elif dist < drain_range - 1.5:
		v = -to.normalized() * move_speed * 0.5
	v = _keep_out_of_light(v)
	velocity = Vector3(velocity.x, 0, velocity.z).move_toward(v, 18.0 * delta)
	move_and_slide()
	_alt = move_toward(_alt, hover_height, 2.5 * delta)
	body_pivot.position.x = sin(_clock * 50.0) * 0.03
	var from := _player.global_position + Vector3.UP * 1.3
	update_tether(_thread, from, _mid(), 1.7, 0.15)
	_drain_t += delta
	if _drain_t >= drain_time:
		_steal(from)
	return Vector3.ZERO


## Giật một phát rồi trốn ngay
func _steal(from: Vector3) -> void:
	var s := _swarm()
	if not s.steal_all():
		_set_state(State.CHASE)
		return
	stolen = LOOT
	_loot_t = 0.0
	for i in LOOT:
		var mi := _quad(0.5, _dot_mat)
		mi.top_level = true
		mi.global_position = from
		_flyers.append({"n": mi, "t": -0.05 * i, "from": from})
	Sfx.play(&"stamina_empty", -1.0, 0.03, 1.2)
	float_text("Mất ánh sáng!", GOLD, _player.global_position + Vector3.UP * 2.6)
	shake_camera(0.1)
	_start_flee()


func _drop_thread() -> void:
	if _thread:
		_thread.visible = false
	var s := _swarm()
	if s and s.drainer == self:
		s.drainer = null
	body_pivot.position.x = 0.0


func is_draining() -> bool:
	return state == State.WINDUP or state == State.ATTACK


## Đang hút thì KHÔNG đòn nào ngắt được (chỉ mất máu) – muốn thoát phải hạ hẳn nó, chạy xa, nấp sau vách hoặc vào ánh đèn
func take_hit(amount: float, hit_dir: Vector3) -> void:
	var draining := is_draining()
	interruptible = not draining
	super(amount, hit_dir)
	interruptible = true
	if state == State.DEAD:
		return
	if draining:
		_knock = Vector3.ZERO
	else:
		_steal_cd = maxf(_steal_cd, hit_cooldown)


func weapon_react(kind: StringName, vel: Vector3, stun_hint := 0.0) -> bool:
	if is_draining():
		return true
	return super(kind, vel, stun_hint)


func _react_stun(t: float, stars := true) -> void:
	if not is_draining():
		super(t, stars)


# ---------- Ôm đom đóm bỏ chạy ----------

func _start_flee() -> void:
	fleeing = true
	_flee_t = 0.0
	_flee_dir = -_to_player().normalized() if _player else forward()
	var s := _swarm()
	if s:
		s.drain_rest = 4.0   # ong khác chờ một nhịp mới được hút tiếp
	_set_state(State.CHASE)
	_drop_thread()
	add_to_group("light_thief")
	# chờ đom đóm bay hẳn sang nó, nó vừa quay lưng bỏ chạy – lúc đó người chơi mới thấy trọn chuyện gì vừa xảy ra
	get_tree().create_timer(0.45, false).timeout.connect(func() -> void:
		if is_inside_tree() and fleeing and stolen > 0 and state != State.DEAD:
			get_tree().call_group("hud", "show_hint", "Ong cướp hết ánh sáng – đuổi theo, hạ nó để lấy lại!"))


## Dò 16 hướng: thoáng + xa Foxy + giữ hướng đang bay, tránh ánh đèn → chạy theo lối đi chứ không húc vách
func _flee_move(delta: float) -> Vector3:
	if stolen <= 0:
		_settle()
		return Vector3.ZERO
	if _state_time < gloat_time:
		return Vector3.ZERO
	if _flat_dist() > flee_far:   # đủ xa: đứng chờ tiêu – Foxy còn tìm thấy quầng sáng
		return Vector3.ZERO
	_flee_t -= delta
	if _flee_t <= 0.0:
		_flee_t = 0.2
		var away := -_to_player().normalized()
		var o := Vector3(global_position.x, _ground_y() + 0.9, global_position.z)
		var best := -INF
		var pick := _flee_dir
		for i in 16:
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			var hit := _ray(o, o + d * 7.0)
			var free: float = 7.0 if hit.is_empty() else o.distance_to(hit.position)
			var sc := free / 7.0 * 1.5 + d.dot(away) * 1.2 + d.dot(_flee_dir) * 0.6
			if free < 1.3:
				sc -= 3.0
			if _in_lamp(global_position + d * 2.5):
				sc -= 2.0
			if sc > best:
				best = sc
				pick = d
		_flee_dir = pick
	return _keep_out_of_light(_flee_dir * flee_speed)


## Hết hạn: nuốt ánh sáng đang giữ – mất hẳn
func _swallow() -> void:
	stolen = 0
	_loot_t = 0.0
	_steal_cd = full_cooldown
	flash(GOLD, 0.25)
	Sfx.play_3d(&"stamina_empty", global_position, 0.0, 0.03, 0.8)
	if state == State.CHASE:
		_settle()
	fleeing = false
	if is_in_group("light_thief"):
		remove_from_group("light_thief")


## Bị hạ: từng con đom đóm bay về đàn
func _release() -> void:
	_drop_thread()
	if _arrow:
		_arrow.dismiss()
		_arrow = null
	remove_from_group("fog_clearer")
	for f in _flyers:
		(f.n as Node).queue_free()
	_flyers.clear()
	for d in _loot:
		d.visible = false
	_aura.visible = false
	var s := _swarm()
	if s and stolen > 0:
		s.give_back(LOOT, _mid())
	stolen = 0


# ---------- Hình ----------

## Quầng sáng + đom đóm cướp được bay quanh; 2 giây cuối trước khi nuốt thì chớp gấp
func _update_glow(delta: float) -> void:
	if _aura == null:
		return
	var k := 1.0 if stolen > 0 else 0.0
	var left := swallow_time - _loot_t
	var urgent := stolen > 0 and left < 2.0
	var beat := absf(sin(_clock * 14.0)) if urgent else 0.5 + 0.5 * sin(_clock * 5.0)
	_aura_mat.albedo_color.a = 0.22 + 0.62 * k + (0.35 if urgent else 0.08) * (beat - 0.5)
	if stolen <= 0 and state in [State.IDLE, State.PATROL]:
		_aura_mat.albedo_color.a = 0.0   # đang rình: không lộ quầng xuyên sương
	_aura.scale = Vector3.ONE * (1.0 + 2.4 * k)
	var landed := stolen - _flyers.size()
	var shrink := clampf(left / 0.5, 0.0, 1.0)   # nửa giây cuối: chui hết vào bụng ong
	for i in _loot.size():
		_loot[i].visible = i < landed
		var a := _clock * 3.2 + TAU * i / LOOT
		_loot[i].position = Vector3(cos(a), 0.0, sin(a)) * 0.95 * shrink + Vector3(0, 0.35 + 0.22 * sin(_clock * 4.0 + i * 2.0), 0)
		_loot[i].scale = Vector3.ONE * (0.9 + 0.3 * sin(_clock * 9.0 + i)) * maxf(shrink, 0.2)
	for f in _flyers.duplicate():
		f.t += delta / 0.3
		var e: float = clampf(f.t, 0.0, 1.0)
		var mi: MeshInstance3D = f.n
		mi.global_position = (f.from as Vector3).lerp(_mid(), e * e * (3.0 - 2.0 * e))
		if e >= 1.0:
			mi.queue_free()
			_flyers.erase(f)


## Ong ôm đom đóm ra khỏi khung hình: mũi tên ở mép màn hình chỉ về nó
func _update_arrow() -> void:
	if fleeing and stolen > 0:
		if _arrow == null:
			_arrow = GuideArrow.new()
			add_child(_arrow)
		_arrow.target = _mid()
	elif _arrow:
		_arrow.dismiss()
		_arrow = null


## Đang hút / đang ôm ánh sáng: sương chỉ hé vừa đủ lộ THÂN ong (quầng sáng đã thấy xuyên sương) – không soi được đường
func fog_clear_points() -> Array[Vector4]:
	if stolen <= 0 and state != State.WINDUP and state != State.ATTACK:
		return []
	return [Vector4(global_position.x, global_position.z, 0.9, 0.55)]
