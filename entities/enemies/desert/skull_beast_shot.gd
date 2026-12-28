extends Node3D

## Khối cát nén của Thú đội sọ (`DesertSkullBeast`) – dựng một lần lúc vào màn, dùng lại mỗi phát bắn.
## Bay thẳng. Trúng Foxy thì CUỐN Foxy đi theo; đập vào tường / cột / hòm đá giữa đường thì nổ: mất `slam_damage`, choáng `daze_time`.
## Không gặp gì thì thả ra sau `carry` mét, mất ít máu. Nhát Quạt (`ProjectileDeflect` gọi `fan_deflect`) → bay ngược lại, làm chính nó choáng.

enum Mode { OFF, FLY, CARRY, DAZE }

const BALL := preload("res://assets/shaders/desert_sand_ball.gdshader")
const STREAM := preload("res://assets/shaders/desert_sand_stream.gdshader")
const SAND := Color(0.93, 0.74, 0.46)
const WIND := Color(0.72, 0.95, 1.0)
const HEIGHT := 1.0          # bay cách nền
const ARM := 0.22            # vừa rời miệng chưa trúng ai: đứng sát vẫn kịp quạt / lướt

var beast: ForestEnemy
var fx: Node3D
var speed := 10.0
var back_speed := 18.0
var max_dist := 14.0
var hit_radius := 1.0
var carry := 7.5
var slam_damage := 16
var graze_damage := 6
var daze_time := 0.9

var deflected := false        # ProjectileDeflect đọc
var mode := Mode.OFF
var slams := 0                # số lần đã hất Foxy vào vật (bài kiểm tra đọc)
var _dir := Vector3.FORWARD
var _dist := 0.0
var _floor := 0.0
var _left := 0.0
var _want := 0.0
var _chest := Vector3.INF     # INF = đã qua lúc chờ, bắt đầu trúng được
var _stall := 0.0
var _t := 0.0
var _puff_t := 0.0
var _foxy: Foxy3D
var _last := Vector3.ZERO
var _stars: Node3D
var _ball: MeshInstance3D


func _ready() -> void:
	top_level = true
	var tint := SandFx._tint(self)
	_ball = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 26
	s.rings = 14
	_ball.mesh = s
	_ball.scale = Vector3.ONE * 0.74
	_ball.material_override = SandFx._mat(BALL, {"tint": tint}, 4)
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	SandFx._mark(_ball)
	_ball.add_to_group("no_hit_flash")
	add_child(_ball)
	stream(self, 64, {"radius": 0.95, "reach": 3.4, "width": 0.038, "len": 0.07, "tint": tint}, 5)
	SandFx.dust(self, 12, {"period": 0.5, "radius": Vector2(0.15, 0.55), "puff": Vector2(0.7, 1.2), "rise": Vector2(-0.2, 0.1), "drift": Vector3(0, 0, -5.0),
			"alpha": 0.34, "ground": Vector2(-1.0, -0.4), "tint": tint}, 3)
	hide()
	set_physics_process(false)


## Dòng hạt dùng chung cho đuôi khối cát và lúc hít cát
static func stream(parent: Node, count: int, params: Dictionary, priority: int) -> MultiMeshInstance3D:
	if SettingsManager.is_mobile():
		count = int(count * 0.55)
	var g := SandFx._multi(parent, SandFx._quad_mesh(), count, SandFx._mat(STREAM, params, priority), 9.0)
	g.add_to_group("no_hit_flash")
	return g


static func warm_instanced_materials() -> Array[Material]:
	return [SandFx._mat(STREAM, {}, 4)]


## Bắn từ `mouth`; `chest` = tâm thân con thú (Foxy đứng sát mõm vẫn trúng)
func fire(mouth: Vector3, chest: Vector3, dir: Vector3) -> void:
	_release()
	_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	_floor = chest.y
	mode = Mode.FLY
	deflected = false
	_dist = 0.0
	_puff_t = 0.0
	_place(mouth)
	_look(1.0, SandFx._tint(self))
	scale = Vector3.ONE
	show()
	add_to_group("enemy_projectile")
	set_physics_process(true)
	reset_physics_interpolation()
	_t = 0.0
	_chest = Vector3(chest.x, mouth.y, chest.z)


func _place(p: Vector3) -> void:
	global_transform = Transform3D(Basis.looking_at(-_dir), p)


func _look(gate: float, tint: Color) -> void:
	for c in get_children():
		var m := (c as GeometryInstance3D).material_override as ShaderMaterial
		m.set_shader_parameter("gate", gate)
		m.set_shader_parameter("tint", tint)


## Nhát Quạt trúng khối cát: đổi màu gió, bay ngược về con thú
func fan_deflect(from: Vector3) -> void:
	if mode != Mode.FLY or deflected:
		return
	if is_instance_valid(beast) and not beast.call("fresh_swing"):
		# quạt bừa: cát vỡ trước mặt Foxy
		fx.ring(global_position, _dir, 1.3, Color(WIND, 0.6), 0.2)
		_burst(-_dir, 0.9)
		return
	deflected = true
	_dist = 0.0
	var to := (beast.global_position if is_instance_valid(beast) and not beast.is_dead() else global_position * 2.0 - from) - global_position
	to.y = 0.0
	_dir = to.normalized() if to.length_squared() > 0.01 else -_dir
	_place(global_position)
	_look(1.0, WIND.lerp(Color.WHITE, 0.25))
	fx.ring(global_position, _dir, 2.2, Color(WIND, 0.9), 0.3)
	fx.chips(global_position, WIND, 12, 0.14)
	fx.puff(_ground(), 2.2, _dir * 2.5, 0.7, 0.5)
	Sfx.play_3d(&"fan_wind_wave", global_position, 1.0, 0.05, 1.25)
	var dn := preload("res://ui/hud/damage_numbers.gd").of(get_tree())
	if dn:
		dn.call("text", global_position + Vector3.UP * 0.6, "PHẢN!", WIND, 22)


func _ground() -> Vector3:
	return Vector3(global_position.x, _floor + 0.06, global_position.z)


func _physics_process(delta: float) -> void:
	_t += delta
	match mode:
		Mode.FLY:
			_fly(delta)
		Mode.CARRY:
			_drag(delta)
		Mode.DAZE:
			_daze(delta)


func _fly(delta: float) -> void:
	var from := global_position
	var to := from + _dir * (back_speed if deflected else speed * lerpf(0.4, 1.0, smoothstep(0.0, 2.4, _dist))) * delta
	to.y = move_toward(from.y, _floor + HEIGHT, 4.0 * delta)
	if _t >= ARM and _chest != Vector3.INF:
		from = _chest                  # Foxy đứng sát mõm cũng tính
		_chest = Vector3.INF
	if _chest == Vector3.INF and _sweep(from, to):
		return
	from = global_position
	_dist += (to - from).length()
	_place(to)
	_puff_t -= delta
	if _puff_t <= 0.0:                 # cày bụi trên nền dọc đường bay
		_puff_t = 0.07
		fx.puff(_ground(), 0.95, _dir * 3.0, 0.5, 0.26)
	if _dist > max_dist:
		_burst(-_dir, 0.7)


## Xét quãng vừa bay qua; true = đã trúng cái gì đó
func _sweep(from: Vector3, to: Vector3) -> bool:
	if deflected:
		if is_instance_valid(beast) and not beast.is_dead():
			var c := beast.global_position + Vector3.UP * 0.8
			if _near(c, from, to) < beast.scaled_radius() + 0.5:
				beast.call("sand_back", _dir)
				_burst(-_dir, 1.3)
				return true
	else:
		var f := SandTravel.foxy_of(get_tree())
		if f and _near(f.global_position, from, to) < hit_radius and absf(f.global_position.y - _floor) < 2.2:
			if _parried(f):
				fan_deflect(f.global_position)
				return mode != Mode.FLY
			_catch(f)
			return true
	var q := PhysicsRayQueryParameters3D.create(from, to + _dir * 0.4, 1, _skip())
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.6:
		_place(from)
		_burst(hit["normal"], 1.0)
		return true
	return false


## Đang vung Quạt về phía khối cát lúc nó tới: tính là đỡ được (đứng gần thì không kịp canh từng khung)
func _parried(f: Foxy3D) -> bool:
	return f.current_weapon == Foxy3D.WEAPON_FAN and f.fsm.current_state == f.fsm.states.attack and f.forward().dot(-_dir) > 0.3


func _near(p: Vector3, a: Vector3, b: Vector3) -> float:
	return Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(Vector2(p.x, p.z))


func _skip() -> Array[RID]:
	var out: Array[RID] = []
	var f := SandTravel.foxy_of(get_tree())
	if f:
		out.append(f.get_rid())
	if is_instance_valid(beast):
		out.append(beast.get_rid())
	return out


# ------------------------------------------------------------------ cuốn Foxy

func _catch(f: Foxy3D) -> void:
	remove_from_group("enemy_projectile")
	var h := f.get_node_or_null("Health")
	if f.is_damage_immune() or f.is_interrupt_immune():      # đang ra chiêu: chỉ ăn sát thương, không bị cuốn
		if h:
			h.call("damage", graze_damage, global_position)
		_burst(-_dir, 1.0)
		return
	mode = Mode.CARRY
	_foxy = f
	_left = carry
	_want = 0.0
	_stall = 0.0
	_last = f.global_position
	f.fsm.change_state(f.fsm.states.hurt)
	f.knockback_timer = 0.6
	fx.ring(f.global_position + Vector3.UP, _dir, 1.7, Color(1.0, 0.9, 0.7, 0.9))
	fx.chips(f.global_position + Vector3.UP, SAND, 12, 0.15)
	Sfx.play_3d(&"hammer_swing", global_position, 0.0, 0.05, 0.75)
	if is_instance_valid(beast):
		beast.shake_camera(0.14)


func _drag(delta: float) -> void:
	var f := _foxy
	if f == null or not is_instance_valid(f) or f.health <= 0 or f.global_position.distance_to(_last) > 2.0:
		_burst(-_dir, 0.8)
		_release()
		return
	# va phải vật giữa đường
	for i in f.get_slide_collision_count():
		var c := f.get_slide_collision(i)
		var n := c.get_normal()
		var o := c.get_collider() as Node
		if n.y < 0.7 and n.dot(_dir) < -0.4 and not (o and o.is_in_group("enemy")):
			_slam(f, n)
			return
	# vách đá gồ ghề: pháp tuyến lung tung nhưng Foxy không nhích tới được nữa
	_stall = _stall + delta if _want > 1.0 and (f.global_position - _last).dot(_dir) < _want * delta * 0.3 else 0.0
	if _stall > 0.045:
		_slam(f, -_dir)
		return
	var v := speed * clampf(sqrt(_left / carry), 0.5, 1.0)
	_want = v
	_left -= v * delta
	_last = f.global_position
	if _left <= 0.0:
		f.get_node("Health").call("damage_light", graze_damage, f.global_position - _dir)
		_burst(-_dir, 0.8)
		_release()
		return
	f.velocity.x = _dir.x * v
	f.velocity.z = _dir.z * v
	f.knockback_timer = maxf(f.knockback_timer, 0.12)
	f.fsm.states.hurt.timer = maxf(f.fsm.states.hurt.timer, 0.12)
	_place(f.global_position + Vector3.UP * HEIGHT - _dir * 0.25)
	_puff_t -= delta
	if _puff_t <= 0.0:
		_puff_t = 0.08
		fx.puff(_ground(), 1.0, _dir * 2.0, 0.5, 0.32)


## Đập vào vật: nổ cát, mất máu, choáng tại chỗ
func _slam(f: Foxy3D, n: Vector3) -> void:
	slams += 1
	var at := f.global_position + Vector3.UP * 0.9 - n * 0.5
	f.get_node("Health").call("damage", slam_damage, f.global_position + _dir)
	_burst(n, 1.5)
	fx.ring(at, n, 2.4, Color(1.0, 0.9, 0.7, 0.95), 0.3)
	fx.chips(at, fx.STONE, 12, 0.18)
	Sfx.play_3d(&"hammer_slam", at, -1.0, 0.05, 0.95)
	if is_instance_valid(beast):
		beast.shake_camera(0.3)
	if f.health <= 0:
		_release()
		return
	mode = Mode.DAZE
	_t = 0.0
	set_physics_process(true)
	f.velocity = Vector3(n.x, 0.0, n.z) * 3.0
	f.knockback_timer = daze_time
	f.fsm.states.hurt.timer = daze_time
	_stars = StunStars.attach(f, 2.5)


func _daze(delta: float) -> void:
	var f := _foxy
	if f == null or not is_instance_valid(f) or f.health <= 0 or _t >= daze_time:
		_release()
		return
	f.velocity.x = move_toward(f.velocity.x, 0.0, 12.0 * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, 12.0 * delta)


func _release() -> void:
	if _stars and is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	_foxy = null
	if mode in [Mode.CARRY, Mode.DAZE]:
		mode = Mode.OFF
		set_physics_process(false)


## Khối cát tan ra thành bụi + cục cát văng
func _burst(n: Vector3, k: float) -> void:
	if is_in_group("enemy_projectile"):
		remove_from_group("enemy_projectile")
	var c := WIND.lerp(SAND, 0.5) if deflected else SAND
	for i in 3:                        # vài cụm nhỏ tỏa ra các phía thay cho một đám to
		var a := i * TAU / 3.0 + randf()
		var side := Vector3(cos(a), 0.0, sin(a))
		fx.puff(_ground() + side * 0.5 * k, 1.35 * k, side * 1.8 + n * 1.4, 0.75, 0.42)
	fx.chips(global_position, c, int(18 * k), 0.17)
	fx.chips(global_position, c.darkened(0.3), int(8 * k), 0.24)
	Sfx.play_3d(&"stone_break", global_position, -4.0, 0.08, 0.6)
	if mode == Mode.FLY:
		mode = Mode.OFF
		set_physics_process(false)
	hide()


func _exit_tree() -> void:
	_release()
