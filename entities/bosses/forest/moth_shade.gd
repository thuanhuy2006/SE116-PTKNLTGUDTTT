@tool
class_name MothShade
extends ForestEnemy

## CÁI BÓNG của Bướm đêm (trận Hồ Trăng) – một phần của nó chứ không phải con quái thứ hai: tuột ra từ cánh bướm lúc nó dập đèn, tan thì chảy
## ngược về làm bướm khựng (`MothInk`). Việc của nó: KHÔNG CHO FOXY TRỐN TRONG ÁNH SÁNG.
##   - Foxy ở ngoài tối (việc của bướm): bóng ÔM GIỮ ngọn đèn vừa bị dập – còn ôm thì đèn không thắp được. Đứng yên, không đánh.
##   - Foxy đứng trong vùng đèn: bóng rời đèn, bay tới RÌA SÁNG (không bước vào được) đứng yên đó, khép cánh gom một quả cầu đen ~1 giây rồi
##     bắn thẳng vào (`MothOrb`). Đèn nó giữ lúc đó bỏ trống – dụ nó ra rồi chạy về thắp được. Foxy ra khỏi đèn thì nó quay về giữ đèn.
##   - Trúng một nhát (vũ khí nào cũng được) → tan. Đèn của nó sáng → cháy.
## KHÔNG lượn quanh, KHÔNG lao vào người (góp ý 12/2026: đòn vật lý kiểu bổ nhào khó nhận ra, bóng bay lượn thì rối màn hình).
## Lúc nào chỉ một bóng ra bắn (`MothArena.sieger`), và không bắn cùng lúc bướm quạt.
## Pha 1: một bóng, tan là hết cho tới lần dập đèn sau. Pha sương: mỗi đèn tắt một bóng, tan thì `reform_time` giây sau tụ lại.

enum Mode { PEEL, CLING, GO, SIEGE, CHARGE, HOME, GONE, BURN }

const MODEL := "res://assets/models/enemies/forest/night_moth/night_moth_shadow.glb"

const HURT_RADIUS := 1.3
## Hình lùi ra sau đèn (phía bắc, xa camera) bấy nhiêu mét
const BACK := 1.2
## Chỗ quả cầu hiện ra: trước ngực, cao / xa thân bấy nhiêu mét
const HAND := Vector3(0, 1.25, 1.15)

@export var reform_time := 8.0
## Foxy còn ở gần đèn chừng này (m) thì không tụ lại – chém xong là thắp được cho xong
@export var reform_range := 6.0
## Tuột khỏi bướm tới lúc quấn xong lấy đèn
@export var peel_time := 0.8
@export var fly_speed := 6.0
@export var charge_time := 1.0
## Giây cuối khóa hướng bắn
@export var aim_lock := 0.2
@export var shot_gap := 2.2
@export var orb_speed := 9.0
@export var orb_damage := 8
@export var orb_dim := 0.2

var mode := Mode.PEEL
## Tan rồi thì sau `reform_time` tụ lại (pha sương)
var reforms := true
var arena: Node
var lamp: FireflyLamp
var _mt := 0.0
var _alt := 0.3
var _clock := 0.0
var _back := BACK         # hình lùi sau gốc: ôm đèn = BACK, bay / đứng bắn = 0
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
	if mode == Mode.CLING:
		_squeeze = 1.0
		SUPPORT_FX.burst(self, lamp.global_position + Vector3.UP * 1.1, NightMoth.EYE_COLOR, 10, 3.0, 0.25)
		arena.call("shade_refused")


## Bướm gọi bóng về (nó sắp bỏ bóng ở đèn khác): tan êm, chảy ngược về, không tính là bị phá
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
	var solid := m in [Mode.CLING, Mode.GO, Mode.SIEGE, Mode.CHARGE, Mode.HOME]
	collision_layer = 0
	_hurt_area.collision_layer = 16 if solid else 0
	if solid and not is_in_group("enemy"):
		add_to_group("enemy")
	elif not solid and is_in_group("enemy"):
		remove_from_group("enemy")
	# khóa đèn từ lúc bắt đầu quấn, nhả ra ngay khi rời đi / tan
	if m in [Mode.PEEL, Mode.CLING]:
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
		Mode.GO, Mode.HOME:
			_alt = 0.45
			_clip(&"Move", 1.2, 0.2)
			if m == Mode.GO:
				Sfx.play_3d(&"fan_swing", global_position, -7.0, 0.05, 0.6)
		Mode.SIEGE:
			_clip(&"Move", 0.8, 0.25)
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
				if _tail:
					_tail.emitting = false
					get_tree().create_timer(0.8, false).timeout.connect(_tail.queue_free)
					_tail = null
				if _on_land.is_valid():
					_on_land.call()
					_on_land = Callable()
		Mode.CLING:
			_back = move_toward(_back, BACK, delta * 4.0)
			visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.12 * _squeeze * sin(_squeeze * 26.0))
			if _mt > 0.5 and arena.call("may_siege", self):
				_go(Mode.GO)
		Mode.GO:
			_back = move_toward(_back, 0.0, delta * 4.0)
			if not arena.call("may_siege", self):
				_go(Mode.HOME)
			elif _step_to(arena.call("siege_spot", self), delta):
				_cool = maxf(_cool, 0.35)
				_go(Mode.SIEGE)
		Mode.SIEGE:
			if _player:
				face(_to_player())
			if not arena.call("may_siege", self):
				_go(Mode.HOME)
			elif global_position.distance_to(arena.call("siege_spot", self)) > 1.6:
				_go(Mode.GO)      # Foxy sang đèn khác
			elif _cool <= 0.0 and arena.call("may_shoot"):
				_go(Mode.CHARGE)
		Mode.CHARGE:
			_charge()
		Mode.HOME:
			_back = move_toward(_back, 0.0, delta * 4.0)
			if arena.call("may_siege", self):
				_go(Mode.GO)
			elif _step_to(_hug_spot(), delta) and not lamp.is_lighting() and lamp.progress <= 0.0:   # Foxy đang thắp thì nó chậm chân rồi
				_go(Mode.CLING)
		Mode.GONE:
			if not reforms:
				return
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
	var hand := global_position + Vector3(d.x * HAND.z, _alt + HAND.y - 0.45, d.z * HAND.z)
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
	_cool = shot_gap
	Sfx.play_3d(&"fan_wind_wave", global_position, -2.0, 0.04, 1.35)
	_go(Mode.SIEGE)
	_clip(&"Attack", 1.0, 0.04)
	if anim and anim.has_animation(&"Move"):
		anim.queue(&"Move")


## Bay tới điểm, vòng quanh mọi vùng sáng; true = tới nơi
func _step_to(goal: Vector3, delta: float) -> bool:
	var to := goal - global_position
	to.y = 0.0
	var l := to.length()
	if l < 0.15:
		return true
	face(to)
	var p := global_position + to / l * minf(fly_speed * delta, l)
	var c: FireflyLamp = arena.call("lamp_covering", p)
	if c:
		var o := p - c.global_position
		o.y = 0.0
		if o.length() < 0.1:
			o = Vector3.RIGHT
		# trượt dọc mép sáng về phía đích
		var side := Vector3(-o.z, 0, o.x).normalized()
		if side.dot(to) < 0.0:
			side = -side
		p = c.global_position + (o.normalized() * (c.shelter_radius() + 0.1) + side * fly_speed * delta)
	global_position = _flat(p)
	return false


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
