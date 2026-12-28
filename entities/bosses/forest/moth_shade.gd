@tool
class_name MothShade
extends ForestEnemy

## CÁI BÓNG của Bướm đêm (trận Hồ Trăng). MỘT LUẬT DUY NHẤT, giống nhau ở cả hai pha: ĐÈN NÀO TẮT, ĐÈN ĐÓ CÓ MỘT CÁI BÓNG
## (người dùng chốt 26/12/2026). Bướm dập xong đèn nào thì bỏ bóng lại đó – dập bao nhiêu đèn là bấy nhiêu bóng, không bóng nào biến mất hay chạy
## sang đèn khác.
##   - Giữ đèn: còn bóng thì đèn không thắp được.
##   - Bắn: quấn xong đèn là `first_shot` giây sau vươn lên gom cầu (`charge_time`) rồi bắn thẳng vào Foxy (`MothOrb`), sau đó cứ `shot_gap` giây một phát, Foxy ở
##     ngoài tối hay trong sáng đều bắn. Nhịp RIÊNG của từng bóng – không chờ bướm, bướm cũng không chờ nó.
##   - Trúng một nhát (vũ khí nào cũng được) → tan: hết bị bắn, đèn thắp lại được, vệt đen chảy về làm bướm khựng (`MothInk`). Đang gom cầu mà bị chém thì
##     mất luôn quả cầu. Bỏ đi không thắp thì `reform_time` giây sau bóng tụ lại. Đèn của nó sáng → cháy hẳn.
## KHÔNG rời đèn, KHÔNG lượn quanh, KHÔNG lao vào người (đã thử, đều bỏ: rối màn hình / bóng chạy ra chạy vào không ai hiểu để làm gì).
## Chỉ hai chỗ hạn chế (`MothArena.may_shoot`): đã tắt sạch 4 đèn thì cả bướm lẫn bóng ngừng đánh; trong pha sương mỗi lúc chỉ bóng gần Foxy nhất bắn
## và nhường sóng phấn lớn – sương che gần hết màn hình, bắn dồn thì không né nổi.

enum Mode { PEEL, CLING, CHARGE, GONE, BURN }

const MODEL := "res://assets/models/enemies/forest/night_moth/night_moth_shadow.glb"

const HURT_RADIUS := 1.3
## Hình lùi ra sau đèn (phía bắc, xa camera) bấy nhiêu mét
const BACK := 1.2
## Chỗ quả cầu hiện ra: cao / xa ngọn đèn bấy nhiêu mét (về phía Foxy)
const HAND := Vector3(0, 1.25, 1.15)
## Lúc gom cầu thì vươn lên khỏi ngọn đèn bấy nhiêu mét, xích lại gần đèn – nhìn là biết nó sắp ra đòn
const RISE := 0.95
const RISE_BACK := 0.7

@export var reform_time := 8.0
## Foxy còn ở gần đèn chừng này (m) thì không tụ lại – chém xong là thắp được cho xong
@export var reform_range := 6.0
## Tuột khỏi bướm tới lúc quấn xong lấy đèn
@export var peel_time := 0.8
## Quấn xong đèn bấy lâu thì gom phát đầu
@export var first_shot := 0.35
@export var charge_time := 1.0
## Bắn xong bấy lâu mới gom phát kế (± một chút để các bóng không bắn cùng nhịp)
@export var shot_gap := 3.4
## Cứ thêm một bóng khác còn sống thì mỗi bóng bắn thưa đi bấy nhiêu giây: ba đèn tắt vẫn rát hơn một đèn tắt, nhưng không thành mưa đạn
@export var crowd_gap := 1.5
## Xa hơn thì thôi – quả cầu cũng không bay tới
@export var shoot_range := 16.0
## Giây cuối khóa hướng bắn
@export var aim_lock := 0.2
@export var orb_speed := 9.0
@export var orb_damage := 8
@export var orb_dim := 0.2

var mode := Mode.PEEL
var arena: Node
var lamp: FireflyLamp
var _mt := 0.0
var _alt := 0.3
var _clock := 0.0
var _back := BACK         # hình lùi sau gốc
var _from := Vector3.ZERO
var _cool := 0.0
var _peel := 0.8
var _on_land := Callable()
var _tail: CPUParticles3D
var _ball: Node3D
var _squeeze := 0.0      # 1 → 0: vừa siết cánh vì Foxy cố thắp
var _eyes: Node3D
var _eyes_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Bóng bướm"
	size_class = SizeClass.MEDIUM
	use_type_stats = false
	model_path = MODEL
	visual_scale = 0.9
	max_hp = 1.0
	damage = 0
	move_speed = 0.0
	weapon_reactions = false
	knockback_immune = true
	interruptible = false
	infection = 0.0
	eye_glare = 0.0
	heal_drop_chance = 0.0
	drops_material = false
	sleep_distance = 0.0
	separation_strength = 0.0
	windup_pose = 0.0
	start_active = false


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_clock = randf() * 5.0
	# gốc + vùng nhận đòn nằm ngay ngọn đèn (Súng, Búa đo khoảng cách tới gốc), chỉ hình lùi ra sau đèn:
	# đứng phía nào đánh vào đèn cũng trúng nó
	var hs := _hurt_area.get_child(0) as CollisionShape3D
	(hs.shape as SphereShape3D).radius = HURT_RADIUS
	for n in NightMoth.LOOPS:
		if anim and anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var src := m.surface_get_material(i) as StandardMaterial3D
			if src and src.resource_name == "ShadowEye":
				_eye_mat = src.duplicate() as StandardMaterial3D
				(mi as MeshInstance3D).set_surface_override_material(i, _eye_mat)
	_build_eyes()


## Hai mắt cánh phát sáng vẽ đè lên sương (render_priority > các lớp sương 10–12): báo hướng và lúc lao
func _build_eyes() -> void:
	_eyes = Node3D.new()
	_eyes.name = "EyeGlow"
	add_child(_eyes)
	_eyes_mat = eye_material()
	var q := QuadMesh.new()
	q.size = Vector2(0.95, 0.6)
	for k in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _eyes_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.52 * k, 0, 0)
		mi.scale = Vector3(k, 1, 1)   # mắt đối xứng
		mi.rotation.z = -0.28 * k
		mi.add_to_group("no_highlight")
		mi.add_to_group("no_hit_flash")
		mi.add_to_group("xray_ignore")
		_eyes.add_child(mi)
	_eyes.visible = false


static var _eye_tex: Texture2D

## Mắt cánh: hình hạt hạnh nhân tím, viền sáng, con ngươi trắng
static func eye_material() -> StandardMaterial3D:
	if _eye_tex == null:
		var img := Image.create(64, 40, false, Image.FORMAT_RGBA8)
		for y in 40:
			for x in 64:
				var u := (x - 31.5) / 31.5
				var v := (y - 19.5) / 19.5
				var lid := 0.62 * (1.0 - u * u)
				var d := absf(v) - lid
				var glow := clampf(1.0 - maxf(d, 0.0) * 3.2, 0.0, 1.0) * clampf((1.0 - absf(u)) * 5.0, 0.0, 1.0)
				var inside := clampf(-d * 9.0, 0.0, 1.0)
				var pupil := clampf((0.3 - Vector2(u * 1.6, v).length()) * 7.0, 0.0, 1.0)
				var c := Color(0.6, 0.2, 1.0).lerp(Color(0.86, 0.5, 1.0), inside).lerp(Color.WHITE, pupil)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, maxf(glow * glow * 0.55, inside)))
		_eye_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = 20
	m.albedo_texture = _eye_tex
	return m


static func warm_materials() -> Array[Material]:
	return [eye_material()]


func body_radius() -> float:
	return 0.95

func body_height() -> float:
	return 1.7

func hurt_offset_y() -> float:
	return _alt

func uses_gravity() -> bool:
	return false

func play_once(_clip_name: StringName, _lock: float, _speed := 1.0) -> void:
	pass

func weapon_react(_kind: StringName, _vel: Vector3, _stun_hint := 0.0) -> bool:
	return true

func apply_stun(_duration: float, _knockdown := false) -> void:
	pass

func _update_bar() -> void:
	if _bar:
		_bar.visible = false


## Tuột ra từ `from` (chỗ bướm) và quấn lấy đèn đã tắt
## `sec` = bay bấy lâu, `alt` = cao độ lúc rời thân bướm, `on_land` gọi khi quấn xong
func rise(l: FireflyLamp, from: Vector3, sec := 0.0, alt := 0.3, on_land := Callable()) -> void:
	lamp = l
	_peel = sec if sec > 0.0 else peel_time
	_alt = alt
	visual.position.y = alt
	_on_land = on_land
	if sec > 0.0:      # xé bóng lúc chuyển pha: kéo theo vệt khói đen
		_tail = MothInk.make_smoke(40, 0.55)
		add_child(_tail)
		_tail.emitting = true
	lamp.refused.connect(_on_refused)
	set_active(true)
	state = State.CHASE
	_from = from
	_clip(&"CoverLoop")
	_go(Mode.PEEL)
	_facing = _target_facing


func _hug_spot() -> Vector3:
	return _flat(lamp.global_position + Vector3(0, 0, -0.25))


func _on_refused() -> void:
	if mode in [Mode.CLING, Mode.CHARGE]:
		_squeeze = 1.0
		SUPPORT_FX.burst(self, lamp.global_position + Vector3.UP * 1.1, NightMoth.EYE_COLOR, 10, 3.0, 0.25)
		arena.call("shade_refused")


## Bướm gọi mọi bóng về (đầu cảnh chuyển pha, trước khi xé ra lại): tan êm, chảy ngược về, không tính là bị phá
func recall() -> void:
	if mode != Mode.BURN:
		if mode != Mode.GONE:
			arena.call("ink_home", _chest(), false)
		queue_free()


## Đèn của nó đã sáng → cháy hẳn
func burn() -> void:
	if mode == Mode.BURN:
		return
	set_active(true)
	_go(Mode.BURN)


func is_solid() -> bool:
	return mode not in [Mode.PEEL, Mode.GONE, Mode.BURN]


func _chest() -> Vector3:
	return global_position + Vector3(0, _alt + 0.8, 0) + Vector3(0, 0, -_back)


func _go(m: Mode) -> void:
	mode = m
	_mt = 0.0
	hide_alert()
	if m != Mode.CHARGE:
		_drop_ball()
	var solid := m in [Mode.CLING, Mode.CHARGE]
	collision_layer = 0
	_hurt_area.collision_layer = 16 if solid else 0
	if solid and not is_in_group("enemy"):
		add_to_group("enemy")
	elif not solid and is_in_group("enemy"):
		remove_from_group("enemy")
	# khóa đèn từ lúc bắt đầu quấn, nhả ra ngay khi tan
	if m in [Mode.PEEL, Mode.CLING, Mode.CHARGE]:
		lamp.held_by = self
	elif lamp.held_by == self:
		lamp.held_by = null
	match m:
		Mode.PEEL:
			visible = true
			global_position = _flat(_from)
			face(Vector3(0, 0, 1))
			_clip(&"CoverLoop")
			Sfx.play_3d(&"day_night_switch", _from, -5.0, 0.03, 0.55)
		Mode.CLING:
			face(Vector3(0, 0, 1))
			_clip(&"CoverLoop", 1.0, 0.25)
		Mode.CHARGE:
			_clip(&"Cover", 0.9, 0.12)      # khép cánh ôm lấy quả cầu
			_ball = MothOrb.make_ball()
			_ball.scale = Vector3.ONE * 0.05
			add_child(_ball)
			Sfx.play_3d(&"gun_kameha_charge", global_position, -3.0, 0.03, 0.8)
		Mode.GONE:
			visible = false
			SUPPORT_FX.burst(self, _chest(), Color(0.45, 0.2, 0.7), 22, 4.5, 0.35)
		Mode.BURN:
			visible = true
			set_tint(Color(1.0, 0.7, 0.25), 1.2)
			Sfx.play_3d(&"thunder_crackle", global_position, -4.0, 0.05, 1.3)


func _drop_ball() -> void:
	if _ball:
		_ball.queue_free()
		_ball = null


func _exit_tree() -> void:
	if lamp and is_instance_valid(lamp) and lamp.held_by == self:
		lamp.held_by = null


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not active or arena == null:
		return
	_mt += delta
	_clock += delta
	_squeeze = maxf(0.0, _squeeze - delta * 1.6)
	_player = _find_player()
	_flash_update(delta)
	_cool = maxf(0.0, _cool - delta)
	match mode:
		Mode.PEEL:
			# trượt từ thân bướm sang quấn lấy đèn
			var k := clampf(_mt / _peel, 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			global_position = _flat(_from).lerp(_hug_spot(), e)
			_back = BACK * e
			_alt = lerpf(_alt, 0.3, e)
			if _tail:
				_tail.position = Vector3(0, _alt + 0.9, 0)
			visual.scale = Vector3.ONE * total_scale() * lerpf(1.05, 1.0, e) * (1.0 + 0.1 * sin(k * PI))
			if k >= 1.0:
				_peel = peel_time
				_go(Mode.CLING)
				_cool = first_shot
				if _tail:
					_tail.emitting = false
					get_tree().create_timer(0.8, false).timeout.connect(_tail.queue_free)
					_tail = null
				if _on_land.is_valid():
					_on_land.call()
					_on_land = Callable()
		Mode.CLING:
			_back = move_toward(_back, BACK, delta * 2.5)
			_alt = move_toward(_alt, 0.3, delta * 2.5)
			visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.12 * _squeeze * sin(_squeeze * 26.0))
			if _cool <= 0.0 and _player and _to_player().length() < shoot_range and arena.call("may_shoot", self):
				_go(Mode.CHARGE)
		Mode.CHARGE:
			_back = move_toward(_back, RISE_BACK, delta * 2.5)
			_alt = move_toward(_alt, RISE, delta * 3.0)
			_charge()
		Mode.GONE:
			if _player and _flat(_player.global_position).distance_to(lamp.global_position) < reform_range:
				_mt = minf(_mt, reform_time - 1.5)
			if _mt >= reform_time and not lamp.is_on and not lamp.is_lighting():
				_from = _hug_spot() + Vector3(0, 0, -1.2)
				_go(Mode.PEEL)
		Mode.BURN:
			visual.scale = Vector3.ONE * total_scale() * maxf(0.02, 1.0 - _mt / 0.55)
			visual.position.y += delta * 2.0
			if _mt >= 0.55:
				SUPPORT_FX.burst(self, global_position + Vector3.UP * 1.4, Color(1.0, 0.75, 0.3), 20, 4.0, 0.3)
				queue_free()
			return
	visual.position.y = lerpf(visual.position.y, _alt + 0.06 * sin(_clock * 2.0), minf(delta * 8.0, 1.0))
	visual.position.z = -_back
	_update_facing(delta)
	if _eye_mat:
		var hot := clampf(_mt / charge_time, 0.0, 1.0) if mode == Mode.CHARGE else 0.0
		_eye_mat.emission_energy_multiplier = 1.4 + 5.6 * maxf(_squeeze, hot)
	_update_eyes()


## Gom quả cầu trước ngực rồi phóng
func _charge() -> void:
	var left := charge_time - _mt
	if _player and left > aim_lock:
		face(_to_player())
	else:
		_target_facing = _facing
	var k := clampf(_mt / (charge_time * 0.85), 0.0, 1.0)
	var d := forward()
	var hand := global_position + Vector3(d.x * HAND.z, HAND.y, d.z * HAND.z)
	_ball.global_position = hand
	_ball.scale = Vector3.ONE * (0.1 + 0.95 * k) * (1.0 + 0.06 * sin(_mt * 40.0) * k)
	visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.1 * k)
	show_alert(_mt, left)
	if left > 0.0:
		return
	var o := MothOrb.new()
	o.name = "MothOrb"
	o.arena = arena
	o.shooter = self
	o.damage = orb_damage
	o.dim_part = orb_dim
	o.velocity = d * orb_speed
	arena.add_child(o)
	o.global_position = hand
	visual.scale = Vector3.ONE * total_scale()
	_cool = shot_gap + crowd_gap * maxi(0, int(arena.call("guard_count")) - 1) + randf_range(-0.3, 0.3)
	Sfx.play_3d(&"fan_wind_wave", global_position, -2.0, 0.04, 1.35)
	_go(Mode.CLING)
	face(d)
	_clip(&"Attack", 1.0, 0.04)
	if anim and anim.has_animation(&"CoverLoop"):
		anim.queue(&"CoverLoop")


func _update_eyes() -> void:
	_eyes.visible = mode not in [Mode.GONE, Mode.BURN]
	if not _eyes.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		_eyes.global_basis = cam.global_basis.orthonormalized()
	_eyes.global_position = global_position + Vector3(0, _alt + 1.15, -_back)
	var hot := maxf(_squeeze, clampf(_mt / charge_time, 0.0, 1.0) if mode == Mode.CHARGE else 0.0)
	_eyes_mat.albedo_color = Color(1, 1, 1, minf(1.0, 0.75 + 0.12 * sin(_clock * 2.3) + hot))
	_eyes.scale = Vector3.ONE * (1.05 + 0.8 * hot)


## Trúng một nhát là tan: nhả đèn, vệt đen chảy về bướm và bướm khựng lại
func take_hit(_amount: float, _hit_dir: Vector3) -> void:
	if not active or not is_solid():
		return
	shake_camera(0.06)
	Sfx.play_3d(&"sword_slash_2", global_position, -6.0, 0.05, 0.7)
	arena.call("ink_home", _chest(), true)
	_go(Mode.GONE)


func _clip(n: StringName, speed := 1.0, blend := 0.15) -> void:
	if anim == null or not anim.has_animation(n):
		return
	anim.speed_scale = speed
	if anim.current_animation != n:
		anim.play(n, blend)


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, lamp.global_position.y if lamp else p.y, p.z)
