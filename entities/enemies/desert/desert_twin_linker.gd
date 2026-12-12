@tool
class_name DesertTwinLinker
extends ForestEnemy

## Bọ Song Sinh (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · DÂY NỐI ĐÔI. Luôn đi theo cặp, hai con nối nhau
## bằng một DÂY ĐIỆN sát đất (chạm vào mất `tether_damage`, nhảy qua thì không sao). Cặp bọ chạy vòng quanh Foxy ở hai
## điểm lệch nhau `orbit_gap_deg` độ → dây cắt ngang gần Foxy. Báo đòn: dây chuyển đỏ nhấp nháy + vòng đỏ quanh Foxy;
## rồi cả hai SIẾT VÀO tâm (`squeeze_radius`) – dây quét qua chỗ Foxy đứng. Né: nhảy qua dây hoặc lướt ra khỏi vòng.
## Hạ một con → dây đứt, con còn lại hóa điên: nhanh hơn, phóng điện vòng quanh mình (`solo_zap_radius`).
## Đặt sẵn 2 con cạnh nhau trong map thì tự ghép cặp; chỉ có 1 con (chế độ Vô tận) thì tự gọi thêm 1 con lúc thấy Foxy.

@export var orbit_radius := 4.6
@export var orbit_gap_deg := 140.0
@export var orbit_speed := 0.8
@export var squeeze_radius := 0.9
@export var squeeze_time := 0.55
@export var tether_damage := 10
@export var solo_zap_radius := 2.6
@export var spawn_twin := true

const ARC := Color(0.55, 0.95, 1.0)

var partner: DesertTwinLinker
var _paired_once := false
var _angle := 0.0
var _radius := 4.6
var _center := Vector3.ZERO
var _tether: MeshInstance3D
var _tether_mat: StandardMaterial3D
var _tether_cd := 0.0
var _solo := false
var _zapped := false


func _init() -> void:
	display_name = "Bọ Song Sinh"
	model_path = "res://assets/models/enemies/desert/twin_linker/twin_linker.glb"
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 10
	move_speed = 4.2
	turn_speed = 10.0
	attack_range = 6.0
	windup_time = 0.8
	recover_time = 1.0
	detect_radius = 10.0
	leash_radius = 16.0
	patrol_radius = 2.0
	interruptible = false


func body_radius() -> float:
	return 0.35

func body_height() -> float:
	return 0.7


func attack_anim_time() -> float:
	return squeeze_time


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.25, 0.43, 0.55), Vector3(0, 0.25, 0), Vector3(0.6, 0.35, 0.7))
	add_part(sphere(0.12), ARC, Vector3(0, 0.75, 0.05), Vector3.ONE, Vector3.ZERO, null, 1.2)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("twin_linker")
	_radius = orbit_radius
	_tether = MeshInstance3D.new()
	_tether.name = "Tether"
	_tether.mesh = box(Vector3(1, 1, 1))
	_tether_mat = EnemyFx.unshaded(ARC, 0.85, true)
	_tether.material_override = _tether_mat
	_tether.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether.top_level = true
	_tether.visible = false
	add_child(_tether)


func is_leader() -> bool:
	return linked() and get_instance_id() < partner.get_instance_id()


func linked() -> bool:
	return partner != null and is_instance_valid(partner) and not partner.is_dead() and partner.active


func _on_detect() -> void:
	super()
	_ensure_partner()


func _ensure_partner() -> void:
	if linked() or _paired_once:
		return
	var best: DesertTwinLinker = null
	var bd := 16.0
	for n in get_tree().get_nodes_in_group("twin_linker"):
		var o := n as DesertTwinLinker
		if o == null or o == self or o.is_dead() or not o.active or o._paired_once:
			continue
		var d := o.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = o
	if best == null and spawn_twin and is_inside_tree():
		best = _spawn_partner()
	if best != null:
		_link(best)


func _link(o: DesertTwinLinker) -> void:
	partner = o
	o.partner = self
	_paired_once = true
	o._paired_once = true
	var lead := self if get_instance_id() < o.get_instance_id() else o
	if _player:
		lead._center = _player.global_position
		var rel := global_position - _player.global_position
		lead._angle = atan2(rel.z, rel.x) if lead == self else atan2(rel.z, rel.x) - deg_to_rad(orbit_gap_deg)
	if o.state in [State.IDLE, State.PATROL, State.RETURN]:
		o._set_state(State.CHASE)


func _spawn_partner() -> DesertTwinLinker:
	var t: DesertTwinLinker = (get_script() as Script).new()
	t.name = "%s_Song" % name
	t.spawn_twin = false
	t.use_type_stats = use_type_stats
	t.stats = stats
	get_parent().add_child(t)
	var side := forward().cross(Vector3.UP)
	t.global_position = global_position + side * 1.6 + Vector3.UP * 0.2
	t.home = home
	t.spawn_in()
	return t


func _physics_process(delta: float) -> void:
	if _tether_cd > 0.0:
		_tether_cd -= delta
	if not _solo and _paired_once and not linked() and not is_dead():
		_go_solo()
	super(delta)
	if not Engine.is_editor_hint():
		_update_tether(delta)


## Mất bạn → hóa điên
func _go_solo() -> void:
	_solo = true
	move_speed *= 1.35
	attack_range = solo_zap_radius
	flash(ARC, 0.3)
	_burst(ARC, 12)


func _orbit_target() -> Vector3:
	var lead := self if is_leader() else partner
	var a := lead._angle + (0.0 if lead == self else deg_to_rad(orbit_gap_deg))
	return lead._center + Vector3(cos(a), 0, sin(a)) * lead._radius


func _do_chase(delta: float) -> Vector3:
	if not linked():
		return super(delta)
	if is_leader():
		if _player:
			_center = _center.lerp(_player.global_position, minf(delta * 3.0, 1.0))
		_angle += orbit_speed * delta
		_radius = move_toward(_radius, orbit_radius, 4.0 * delta)
		# vẫn để lớp cha quyết định lúc báo đòn (cần lượt tấn công)
		var to := _to_player()
		if to.length() <= attack_range and not attack_on_cooldown() and _take_token():
			_set_state(State.WINDUP)
			_windup_start()
			return Vector3.ZERO
	var tgt := _orbit_target() - global_position
	tgt.y = 0.0
	if _player:
		face(_to_player())
	var spd := move_speed * (2.2 if partner.state == State.ATTACK else 1.0)
	return tgt.limit_length(1.0) * spd if tgt.length() > 0.25 else Vector3.ZERO


func _can_start_attack() -> bool:
	return not linked() or is_leader()


func _windup_start() -> void:
	super()
	_zapped = false
	if linked():
		_ring.visible = false
		if _player:
			_center = _player.global_position


func _windup_update(delta: float) -> void:
	if not linked():
		super(delta)
		var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
		var r := solo_zap_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()
		_ring.scale = Vector3(r, 0.05, r) * (0.3 + 0.7 * k)
		return
	set_tint(Color(1, 0.15, 0.1), 0.4 + 0.3 * sin(_state_time * 30.0))
	if _player and not windup_locked():
		_center = _center.lerp(_player.global_position, minf(delta * 6.0, 1.0))
	_ring.visible = true
	_ring.global_position = Vector3(_center.x, global_position.y + 0.05, _center.z)
	_ring.scale = Vector3(_radius, 0.05, _radius)


func _attack_start() -> void:
	super()
	_ring.position = Vector3(0, 0.05, 0)
	Sfx.play_3d(&"gun_kameha_charge", global_position, -6.0, 0.1)


func attack_controls_velocity() -> bool:
	return true


func _attack_update(delta: float) -> Vector3:
	if not linked():
		velocity.x = 0.0
		velocity.z = 0.0
		if not _zapped and _state_time >= 0.1:
			_zapped = true
			_burst(ARC, 16)
			Sfx.play_3d(&"hammer_shockwave", global_position, -6.0, 0.1)
			try_hit_player(solo_zap_radius)
		if _state_time >= 0.4:
			end_attack()
		return Vector3.ZERO
	var k := clampf(_state_time / maxf(squeeze_time, 0.01), 0.0, 1.0)
	_radius = lerpf(orbit_radius, squeeze_radius, k)
	var tgt := _orbit_target() - global_position
	tgt.y = 0.0
	var v := tgt / maxf(delta, 0.001)
	v = v.limit_length(11.0)
	velocity.x = v.x
	velocity.z = v.z
	if k >= 1.0:
		end_attack()
	return Vector3.ZERO


func _update_tether(_delta: float) -> void:
	if _tether == null:
		return
	if not linked() or not is_leader() or not active or is_dead():
		_tether.visible = false
		return
	var a := global_position + Vector3.UP * 0.55 * total_scale()
	var b := partner.global_position + Vector3.UP * 0.55 * partner.total_scale()
	var mid := (a + b) * 0.5
	var l := a.distance_to(b)
	if l < 0.05:
		_tether.visible = false
		return
	_tether.visible = true
	_tether.global_transform = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), mid)
	var hot := state == State.WINDUP or state == State.ATTACK
	# siết vào: dây điện tích điện – to ra, chớp trắng xanh (không dùng màu đỏ báo đòn)
	var flick := (0.13 if hot else 0.08) + 0.05 * sin(Time.get_ticks_msec() * 0.05)
	_tether.scale = Vector3(flick, flick, l)
	_tether_mat.albedo_color = (Color(1, 1, 1, 0.95) if fmod(_state_time, 0.12) < 0.06 else Color(ARC.r, ARC.g, ARC.b, 0.95)) if hot \
		else Color(ARC.r, ARC.g, ARC.b, 0.8)
	# chạm dây
	if _player == null or _tether_cd > 0.0:
		return
	var p := _player.global_position + Vector3.UP * 0.5
	var c := Geometry3D.get_closest_point_to_segment(p, a, b)
	var d := Vector2(p.x - c.x, p.z - c.z).length()
	if d < 0.55 and absf(p.y - c.y) < 1.2 and not EnemyFx.player_airborne(self, _player, 0.55):
		_tether_cd = 0.9
		hurt_player(tether_damage)
		_burst(ARC, 6)


func _die(hit_dir: Vector3) -> void:
	if _tether:
		_tether.visible = false
	super(hit_dir)
