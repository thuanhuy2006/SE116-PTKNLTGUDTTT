@tool
class_name DesertSkullBeast
extends ForestEnemy

## Thú đội sọ (12/2026 – chưa có trong GDD) – tinh anh cuối hầm dài map Sa mạc. Con thú đội sọ sừng cuộn, lưng phủ giáp xương xếp lớp.
## LUẬT: giáp chặn MỌI đòn, và không gì xô đẩy được nó (Quạt, Búa, vật văng trúng). Chỉ khối cát của chính nó bị QUẠT PHẢN đập trúng
## thì giáp bung, lộ lõi hổ phách trên lưng, choáng tối đa `exposed_time` giây – nó đứng nguyên chỗ, lúc đó đánh mới mất máu.
## Phải vung MỘT nhát đúng lúc cát tới (`fresh_swing`): bấm quạt liên tục thì cát chỉ vỡ ra, không mất máu mà cũng không làm nó choáng.
## BA Ô MÁU: lúc choáng, MỘT nhát bất kỳ vào lõi là mất trọn một ô, nó khép giáp ngay. Mất ô thứ ba thì hạ.
## NHỊP: bắn → né hoặc quạt phản → chạy tới đánh lõi → mất một ô → về giữa phòng bắn tiếp.
## Hai kiểu trúng đòn khác hẳn nhau: còn giáp = leng keng, tia lửa xám, số 0; trúng lõi = nứt pha lê, lóe trắng, mảnh hổ phách, số vàng to.
## Đòn (Gầm cát): há miệng hút cát trên nền vào, ngả người ra sau rồi quăng đầu bắn một khối cát nén bay thẳng (`skull_beast_shot.gd`).
## Trúng thì Foxy bị cuốn đi, đập vào vật là choáng. Quạt trúng khối cát thì cát bay ngược về nó.
## Model dựng bằng Blender: `assets/models/enemies/desert/skull_beast/source/`. Hiệu ứng: `skull_beast_fx.gd`.

const Fx := preload("res://entities/enemies/desert/skull_beast_fx.gd")
const Shot := preload("res://entities/enemies/desert/skull_beast_shot.gd")
const Daze := preload("res://entities/enemies/desert/skull_beast_daze.gd")

@export var exposed_time := 4.5          # = độ dài clip Stun
@export var exposed_mult := 1.6

# mốc trong clip (giây)
const STEPS := [[0.0, &"Sau3T"], [0.2, &"Truoc3T"], [0.45, &"Sau3P"], [0.65, &"Truoc3P"]]
const SUCK_FROM := 0.18      # Telegraph: bắt đầu hút
const SUCK_TO := 0.90        # ngậm miệng, ngả ra sau
const FIRE_AT := 0.10        # Attack: khối cát rời miệng
const ATTACK_LEN := 1.6
const BARS := 3
const REST_BEFORE := 0.22    # nghỉ tay ít nhất chừng này giây trước nhát phản, không thì là bấm liên tục
const CLOSE_AT := 3.62       # Stun: giáp rung lên rồi khép (clip 4,5 s)
const REGROUP_SPEED := 5.0
const KEEP := 5.5            # giữ khoảng cách này với Foxy
const ROAM := 2.5            # rời giữa phòng xa nhất
const OPEN_AT := 0.1         # Stun: giáp bật ra xong, lõi bắt đầu ăn đòn
const SNOUT := Vector3(0.0, 0.75, 2.85)   # đầu mõm lúc nghỉ

var fx: Fx
var shot: Shot
var _stars: Daze            # có sao riêng → ForestEnemy không gắn StunStars chung
var three_bars := true        # false (Nhân Sư): thanh máu liền như mọi quái, lúc choáng đánh bao nhiêu mất bấy nhiêu
var _exposed := false
var _core := -1               # xương lõi điểm yếu
var _spent := false           # lần choáng này đã đánh vỡ một vạch
var _segs: Array[MeshInstance3D] = []
var _regroup_t := 0.0         # mất một ô: chạy về giữa phòng rồi bắn ngay một phát
var _walking := false
var _fired := false
var _clink_t := -1.0
var _last_clip: StringName = &""
var _last_pos := 0.0
var _sk: Skeleton3D
var _rest_t := 1.0            # Foxy đã thôi vung bao lâu
var _fresh := false           # nhát Quạt đang vung là nhát mở đầu sau một lúc nghỉ tay
var _head := -1
var _head_shape: CollisionShape3D
var _eyes: Array[Node3D] = []
var _eye_size: Array[Vector3] = []


func _init() -> void:
	display_name = "Thú đội sọ"
	model_path = "res://assets/models/enemies/desert/skull_beast/skull_beast.glb"
	size_class = SizeClass.LARGE
	steady_time = 0.0   # có luật choáng riêng (chỉ choáng khi ăn khối cát phản)
	max_hp = 3.0                 # ba ô, mỗi nhát trúng lõi mất đúng một ô
	damage = 14
	move_speed = 2.6
	turn_speed = 4.5
	attack_range = 12.8          # khối cát bay 14 m: đứng giữa phòng bắn tới mọi góc
	windup_time = 1.2
	recover_time = 1.4
	detect_radius = 8.5
	leash_radius = 14.0
	patrol_radius = 0.0
	knockback_strength = 0.0
	knockback_immune = true      # chiêu của Foxy (Rồng Gió, lốc…) hỏi cờ này trước khi xô / cuốn quái
	windup_pose = 0.0            # clip đã có đủ động tác lấy đà
	infection = 0.0


func body_radius() -> float:
	return 1.12

func body_height() -> float:
	return 2.5


## Không gì xô đẩy được: gió và Búa chỉ làm nó ghì chân, tung bụi
func weapon_react(kind: StringName, vel: Vector3, _stun_hint := 0.0) -> bool:
	if state != State.DEAD and active and kind != &"gun" and _react_first(kind):
		_brace_fx(Vector3(vel.x, 0.0, vel.z).normalized())
	return true


func _push_factor() -> float:
	return 0.0


func attack_anim_time() -> float:
	return ATTACK_LEN


func _armored() -> bool:
	return not _exposed


func has_directional_armor() -> bool:
	return not _exposed


func is_exposed() -> bool:
	return _exposed


func _bar_color() -> Color:
	return Color(1.0, 0.6, 0.15)


func _build_visual() -> void:
	add_part(sphere(0.9), Color(0.45, 0.2, 0.17), Vector3(0, 1.1, 0), Vector3(1.0, 0.9, 1.4))
	add_part(sphere(0.45), Color(0.9, 0.85, 0.7), Vector3(0, 1.2, 1.7), Vector3(0.8, 0.8, 1.6))


func _build_fx() -> void:
	fx = Fx.new()
	fx.name = "Fx"
	fx.size_k = total_scale() / 1.05
	visual.add_child(fx)
	_build_attack()
	_stars = Daze.new()
	_stars.name = "SaoChoang"
	visual.add_child(_stars)
	if model == null:
		return
	_bind_model()


## Đồ của đòn đánh, dựng sẵn một lần (Nhân Sư dùng sóng cát thay khối cát)
func _build_attack() -> void:
	shot = Shot.new()
	shot.name = "KhoiCat"
	shot.beast = self
	shot.fx = fx
	visual.add_child(shot)


## Lấy các xương, clip mà luật và hiệu ứng cần (con khác dùng model khác thì ghi đè)
func _bind_model() -> void:
	if anim:
		for c in [&"Idle", &"Move"]:
			anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	_sk = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_head = _sk.find_bone("Head")
	_core = _sk.find_bone("Loi1")
	for e in _sk.find_children("Glare*", "", true, false):
		_eyes.append(e)
		_eye_size.append((e as Node3D).scale)
	_add_head_shape()


## Đầu nằm ngoài thân: thêm vùng nhận đòn theo đầu
func _add_head_shape() -> void:
	_head_shape = CollisionShape3D.new()
	_head_shape.name = "Head"
	var s := SphereShape3D.new()
	s.radius = 0.75 * total_scale()
	_head_shape.shape = s
	_hurt_area.add_child(_head_shape)


## Vị trí thế giới của một điểm trên đầu (toạ độ lúc nghỉ của model)
func _on_head(p: Vector3) -> Vector3:
	return _sk.global_transform * (_sk.get_bone_global_pose(_head) * (_sk.get_bone_global_rest(_head).affine_inverse() * p))


## Tâm lõi điểm yếu trên lưng
func _core_pos() -> Vector3:
	return _sk.global_transform * (_sk.get_bone_global_pose(_core) * Vector3(0.0, 0.16, 0.0))


func _bone_at(n: StringName) -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone(n)).origin


func _foot(n: StringName) -> Vector3:
	var p := _bone_at(n)
	p.y = global_position.y + 0.05
	return p


# ------------------------------------------------------------------ mỗi khung

func _physics_process(delta: float) -> void:
	super(delta)
	_watch_fan(delta)
	if Engine.is_editor_hint() or state == State.DEAD or _asleep or not active or _sk == null:
		return
	fx.core = _core_pos()
	_head_shape.global_position = _on_head(Vector3(0, 1.25, 1.7))
	# mỗi nhát trúng làm đứng hình một chút: thời gian choáng dừng thì hình cũng phải dừng theo, không thì giáp khép sớm hơn luật
	if _exposed and anim and anim.current_animation == &"Stun":
		anim.seek(minf(_state_time, anim.current_animation_length - 0.01), true)
	_clip_events()
	if _stars.visible:
		_stars.follow(_on_head(Vector3(0, 1.9, 1.55)) + Vector3.UP * 0.55)
	if _bar:                       # đang choáng: nhấc thanh máu khỏi đầu cho thấy sao và sọ
		_bar.position.y = scaled_height() + 0.55 + (1.5 if _exposed else 0.0)
	var eye := 0.0 if _exposed else (1.0 + 0.7 * clampf(_state_time / 0.3, 0.0, 1.0) if state == State.WINDUP else 1.0)
	for i in _eyes.size():
		_eyes[i].scale = _eyes[i].scale.lerp(_eye_size[i] * maxf(eye, 0.001), minf(delta * 14.0, 1.0))


func _watch_fan(delta: float) -> void:
	var f := _player as Foxy3D
	if f == null or f.fsm == null:
		return
	var atk = f.fsm.states.attack
	if f.fsm.current_state != atk:
		_rest_t += delta
		return
	if _rest_t > 0.0:
		_fresh = _rest_t >= REST_BEFORE
		_rest_t = 0.0
	elif atk.combo_index > 0:
		_fresh = false


## Nhát Quạt vừa chạm khối cát có phải nhát canh đúng lúc không. Lốc / gió tụ lực (Foxy không ở động tác chém) thì luôn tính
func fresh_swing() -> bool:
	var f := _player as Foxy3D
	return f == null or f.fsm.current_state != f.fsm.states.attack or (_fresh and f.fsm.states.attack.combo_index == 0)


## Việc xảy ra đúng lúc trong clip: bàn chân chạm đất, cào nền, giáp khép
func _clip_events() -> void:
	if anim == null:
		return
	var clip := anim.current_animation
	var pos := anim.current_animation_position if clip != "" else 0.0
	var prev := _last_pos if clip == _last_clip else -0.001
	_last_clip = clip
	_last_pos = pos
	if clip == "":
		return
	var wrapped := pos < prev
	var passed := func(t: float) -> bool: return (prev < t and t <= pos) or (wrapped and (t > prev or t <= pos))
	match StringName(clip):
		&"Move":
			for s in STEPS:
				if passed.call(s[0]):
					fx.puff(_foot(s[1]), 0.75, Vector3.ZERO, 0.6, 0.42)
					Sfx.play_3d(&"footstep_stone", global_position, -8.0, 0.08, 0.6)
		&"Telegraph":
			if passed.call(SUCK_TO):
				fx.suck(false)
				Sfx.play_3d(&"hammer_charge_tier", global_position, -5.0, 0.04, 0.7)
			for t: float in [0.20, 0.32]:
				if passed.call(t):
					fx.puff(_foot(&"Truoc3P" if t < 0.3 else &"Truoc3T"), 1.0)
		&"Stun":
			for i in 4:                         # lõi đập như tim, khớp nhịp phồng trong clip
				if passed.call(0.086 + 0.86 * i):
					fx.beat()
					Sfx.play_3d(&"heartbeat", global_position, 1.0, 0.0, 0.9)
			if passed.call(CLOSE_AT) and not _spent:              # giáp rung lên: sắp khép lại
				_stars.stop()
				Sfx.play_3d(&"stone_break", global_position, -9.0, 0.05, 0.8)
				fx.chips(global_position + Vector3.UP * scaled_height() * 0.7, Fx.BONE, 6, 0.1)
			if passed.call(3.92):
				fx.puff(_foot(&"Truoc3P"), 1.2)
			if passed.call(4.04):
				fx.set_glow(0.0, 5.0)
				Sfx.play_3d(&"weapon_block", global_position, -5.0, 0.05, 0.6)
			if passed.call(4.22):
				var c := global_position + Vector3.UP * scaled_height() * 0.7
				fx.ring(c, Vector3.UP, 1.5, Color(Fx.BONE, 0.7))
				fx.chips(c, Fx.BONE, 6)
				fx.puff(_foot(&"Truoc3T"), 1.3)
				Sfx.play_3d(&"weapon_block", global_position, -2.0, 0.05, 0.75)


# ------------------------------------------------------------------ gầm cát

func _on_detect() -> void:
	super()
	Sfx.play_3d(&"roar_pharaoh", global_position, -6.0, 0.04, 1.35)


## Mỗi lúc chỉ có MỘT chỗ muốn tới (`_spot`), đi tới nơi mới dừng, chỗ đó dời xa hẳn mới đi tiếp. Trước đây "đuổi theo Foxy" và
## "về giữa phòng" tranh nhau từng khung hình: Foxy đứng góc phòng là nó giật tới giật lui, không bắn được.
func _do_chase(delta: float) -> Vector3:
	var spot := _spot()
	var to := (spot - global_position) * Vector3(1, 0, 1)
	if _regroup_t > 0.0:
		_regroup_t -= delta
		_attack_cd = 0.0 if to.length() < 1.2 else 0.5
	super(delta)                         # xoay mặt, bỏ cuộc khi Foxy đi xa, bắt đầu đòn; phần đi lại dưới đây tự lo
	if state != State.CHASE or _player == null:
		_walking = false
		return Vector3.ZERO
	_walking = to.length() > (0.25 if _walking else 0.9)
	return to.normalized() * (REGROUP_SPEED if _regroup_t > 0.0 else move_speed) if _walking else Vector3.ZERO


## Foxy ở xa: bước về phía Foxy nhưng không rời giữa phòng quá `ROAM` m (khỏi ép vách). Foxy áp sát: đứng vững tại chỗ, không lùi
func _spot() -> Vector3:
	if _regroup_t > 0.0 or _player == null:
		return home
	if (_to_player() * Vector3(1, 0, 1)).length() < KEEP - 0.5:
		return global_position
	var d := (_player.global_position - home) * Vector3(1, 0, 1)
	return home + d.normalized() * clampf(d.length() - KEEP, 0.0, ROAM)


## Foxy còn quanh phòng thì đánh tiếp, không lững thững về chỗ rồi hồi đầy máu
func _do_return(delta: float) -> Vector3:
	if _player != null and _player_reachable() and ((_player.global_position - home) * Vector3(1, 0, 1)).length() < attack_range:
		_set_state(State.CHASE)
		return Vector3.ZERO
	return super(delta)


func _windup_start() -> void:
	super()
	_ring.visible = false
	Sfx.play_3d(&"fan_tornado", global_position, -9.0, 0.05, 0.8)


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	set_tint(Color.WHITE, 0.0)           # không nháy đỏ: miệng há + cát bị hút vào đã đủ báo
	var k := _state_time / maxf(windup_time, 0.01) * 1.2
	if k > SUCK_FROM and k < SUCK_TO:
		fx.suck(true, _mouth(), forward(), global_position.y)


func _mouth() -> Vector3:
	return _on_head(SNOUT)


func _attack_start() -> void:
	super()
	_fired = false
	fx.suck(false)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _fired and _state_time >= FIRE_AT:
		_fired = true
		_regroup_t = 0.0
		var m := _mouth()
		shot.slam_damage = damage
		shot.fire(m, global_position, forward())
		fx.ring(m, forward(), 1.9, Color(1.0, 0.88, 0.62, 0.9), 0.24)
		fx.puff(m - Vector3.UP * 0.4, 1.7, forward() * 4.0, 0.5, 0.6)
		fx.puff(_foot(&"Sau3P"), 1.7, -forward() * 2.0, 0.7, 0.6)      # bốn chân trượt lùi vì sức giật
		fx.puff(_foot(&"Sau3T"), 1.7, -forward() * 2.0, 0.7, 0.6)
		Sfx.play_3d(&"roar_pharaoh", global_position, -3.0, 0.05, 1.2)
		Sfx.play_3d(&"hammer_shockwave", global_position, -5.0, 0.05, 1.3)
		shake_camera(0.12)
	if _state_time >= ATTACK_LEN:
		end_attack()
	return Vector3.ZERO


## Khối cát bị quạt ngược đập vào nó: bung giáp, choáng tại chỗ (không văng đi). Cách duy nhất phá giáp
func sand_back(dir: Vector3) -> void:
	if _exposed or state == State.DEAD or not active:
		return
	var at := global_position - dir * scaled_radius() + Vector3.UP * 1.0
	flash(Color(0.72, 0.95, 1.0), 0.12)
	fx.chips(at, Fx.STONE, 14, 0.2)
	fx.ring(at, dir, 2.2, Color(0.85, 0.97, 1.0, 0.9), 0.28)
	fx.puff(global_position + Vector3.UP * 0.05, 2.2, dir * 1.2, 0.8, 0.5)
	shake_camera(0.24)
	Sfx.play_3d(&"hammer_slam", global_position, -1.0, 0.05, 1.05)
	Sfx.play_3d(&"bell_chime", global_position, -7.0, 0.04, 1.75)
	_open_up()
	if show_damage_numbers:
		get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * (scaled_height() + 1.25), "CHOÁNG!", Color(1.0, 0.82, 0.18), 27, true)


## Thân to: nháy trắng cả con thì chói và che mất cảnh giáp bung → chỉ nháy nhẹ, còn giáp thì gần như không
func set_hit_flash(amount: float) -> bool:
	return super(amount * (0.10 if _exposed else 0.05))     # trúng lõi thì chính lõi lóe (fx.core_hit)


func flash(color: Color, seconds: float) -> void:
	super(color, seconds)
	set_tint(Fx.AMBER if _exposed else color, 0.3 if _exposed else 0.12)


# ------------------------------------------------------------------ giáp

func damage_multiplier(_hit_dir: Vector3) -> float:
	if _exposed and not _spent:
		return exposed_mult
	var now := Time.get_ticks_msec() / 1000.0
	if now - _clink_t > 0.15:
		_clink_t = now
		_block_fx()
	return 0.0


## CombatFeelVfx hỏi: đòn vừa rồi trúng giáp hay trúng lõi (đổi tia lửa, độ khựng)
func hit_feel() -> StringName:
	return &"weak" if _exposed and not _spent else &"block"


## Trúng giáp: tiếng leng keng đục, tia lửa xám văng ngược, vòng chớp nhỏ, số 0 xám kèm hình khiên
func _block_fx() -> void:
	var p := _find_player()
	var to := (p.global_position - global_position) if p else forward()
	to.y = 0.0
	to = to.normalized()
	var at := global_position + to * scaled_radius() * 0.55 + Vector3.UP * (scaled_height() * 0.85)
	fx.chips(at, Color(0.88, 0.92, 1.0), 9, 0.085)
	fx.chips(at, Color(0.50, 0.52, 0.56), 5, 0.11)
	fx.ring(at, Vector3.UP + to, 0.75, Color(0.80, 0.88, 1.0, 0.9), 0.15)
	Sfx.play_3d(&"weapon_block", global_position, -1.0, 0.06, 0.72)
	if show_damage_numbers and is_inside_tree():
		get_tree().call_group("hud", "pop_damage", global_position + Vector3.UP * (scaled_height() + 0.35), 0.0, "", Color(0.70, 0.74, 0.80), 18, get_instance_id() * 8 + 5, "", _icon_texture(&"armor"))


## Bị quạt lúc choáng: bốn chân ghì xuống, bụi tạt theo gió
func _brace_fx(wind: Vector3) -> void:
	super(wind)
	for b: StringName in [&"Truoc3P", &"Truoc3T", &"Sau3P"]:
		fx.puff(_foot(b), 0.9, wind * 3.0, 0.5, 0.45)


## Trúng lõi: số "-1" vàng cam to cạnh lõi, lõi lóe trắng, tiếng nứt pha lê + cú thịch nặng tay
func _damage_number(dmg: float, absorbed: float, blocked: bool, weak: bool, bonus: bool) -> void:
	if not three_bars and _exposed and dmg > 0.0:
		fx.core_hit(0.45)
		Sfx.play_3d(&"stone_break", global_position, -4.0, 0.06, 1.6)
	if not three_bars or not _exposed or _spent or dmg <= 0.0:
		super(dmg, absorbed, blocked, weak, bonus)
		return
	fx.core_hit(1.2)
	Sfx.play_3d(&"stone_break", global_position, 1.0, 0.06, 1.75)
	Sfx.play_3d(&"hammer_slam", global_position, -4.0, 0.06, 1.4)
	if show_damage_numbers and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		get_tree().call_group("hud", "pop_damage", _core_pos() + (cam.global_basis.x if cam else Vector3.RIGHT) * 1.5 + Vector3.UP * 0.6, 1.0, "-", Color(1.0, 0.66, 0.12), 36, 0, "!")


## Lúc lộ lõi: một nhát bất kỳ (vũ khí nào cũng vậy) mất trọn một ô
func take_hit(amount: float, hit_dir: Vector3) -> void:
	if not three_bars or not _exposed or _spent or state == State.DEAD:
		super(amount, hit_dir)
		return
	var one := max_hp / BARS
	var bottom := maxf(ceilf((hp - 0.01) / one) - 1.0, 0.0) * one
	if _state_time < OPEN_AT:
		return                              # giáp còn đang bật ra: nhát đang vung dở không ăn luôn ô máu
	super((hp - bottom) / maxf(exposed_mult, _mechanic_bonus()) + 0.001, hit_dir)
	hp = bottom
	_update_bar()
	_bar_broken(int(roundf(bottom / one)), state == State.DEAD)


## Vỡ một vạch: lõi nổ mảnh hổ phách, mảnh vạch rơi khỏi thanh máu, nó rống lên khép giáp ngay
func _bar_broken(left: int, dead: bool) -> void:
	_spent = true
	var c := _core_pos()
	fx.core_hit(1.2)
	fx.chips(c, Fx.AMBER, 22, 0.2)
	fx.ring(c, Vector3.UP, 3.8, Color(1.0, 0.80, 0.40, 0.95), 0.32)
	shake_camera(0.26)
	_freeze = 0.12
	Sfx.play_3d(&"armor_break", global_position, 1.0, 0.04, 1.35)
	if left < _segs.size():
		var lost := _segs[left]
		lost.visible = true
		lost.scale = Vector3(SEG_W * 1.25, 0.2, 1.0)
		lost.material_override = _seg_white()
		var tw := create_tween()
		tw.tween_interval(0.10)
		tw.tween_property(lost, "scale", Vector3(SEG_W * 1.25, 0.001, 1.0), 0.16)
		tw.tween_callback(func() -> void: lost.visible = false)
	if dead:
		return
	_regroup_t = 5.0
	_stars.stop()
	fx.set_glow(0.0, 3.0)
	_state_time = maxf(_state_time, CLOSE_AT)
	Sfx.play_3d(&"roar_pharaoh", global_position, -5.0, 0.04, 1.3)


# ba vạch rời nhau thay cho một thanh liền
const SEG_W := 0.38
static var _white: StandardMaterial3D

static func _seg_white() -> StandardMaterial3D:
	if _white == null:
		_white = StandardMaterial3D.new()
		_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_white.no_depth_test = true
		_white.render_priority = 33
	return _white


func _build_bar() -> void:
	super()
	if not three_bars:
		return
	_bar.scale = Vector3.ONE * 1.6
	_bar_fill.visible = false
	(_bar.get_node("Bg") as Node3D).visible = false
	for i in BARS:
		var x := (i - (BARS - 1) * 0.5) * (SEG_W + 0.07)
		_bar_quad(Color(0.07, 0.05, 0.05, 0.92), Vector2(SEG_W + 0.045, 0.165), 30).position = Vector3(x, 0.0, 0.0)
		var q := _bar_quad(_bar_color(), Vector2(SEG_W, 0.12), 31)
		q.position = Vector3(x, 0.0, 0.002)
		_segs.append(q)


func _update_bar() -> void:
	super()
	var one := max_hp / BARS
	for i in _segs.size():
		var k := clampf((hp - one * i) / one, 0.0, 1.0)
		if k <= 0.0:
			if not _spent:
				_segs[i].visible = false
			continue
		_segs[i].visible = true
		_segs[i].scale = Vector3(SEG_W * k, 0.12, 1.0)
		_segs[i].position.x = (i - (BARS - 1) * 0.5) * (SEG_W + 0.07) - SEG_W * 0.5 * (1.0 - k)


## Vật khác văng trúng, bẫy, chiêu của Foxy… đều không làm nó choáng
func _react_stun(_t: float, _with_stars := true) -> void:
	pass


## Bung giáp. Đang bung thì không cộng dồn – không khóa choáng mãi được.
func _open_up() -> void:
	if _exposed or state == State.DEAD:
		return
	super._react_stun(exposed_time)
	if state != State.STUN:
		return
	_exposed = true
	_spent = false
	_stun_len = exposed_time
	_freeze = 0.09
	_stars.start()
	var c := global_position + Vector3.UP * scaled_height() * 0.8
	fx.set_glow(1.0, 14.0)
	fx.chips(c, Fx.AMBER, 14, 0.16)
	fx.chips(c, Fx.BONE, 10, 0.18)
	fx.ring(c, Vector3.UP, 3.4, Color(Fx.AMBER, 0.55), 0.35)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.06, 0.85)


## Xương với tinh thể thì không có máu tím: còn giáp không văng gì, lộ điểm yếu thì văng mảnh hổ phách
func hit_spray_color() -> Color:
	return Color(1.0, 0.60, 0.16, 0.95) if _exposed else Color(0, 0, 0, 0)


func stun_duration() -> float:
	return exposed_time


func _set_state(s: State) -> void:
	super(s)
	if s != State.WINDUP and fx:
		fx.suck(false)
	if s != State.STUN and _exposed:
		_exposed = false
		_spent = false
		_stars.stop()
		if s != State.DEAD:
			fx.set_glow(0.0, 6.0)
	elif s in [State.RETURN, State.IDLE, State.CHASE] and fx:
		fx.set_glow(0.0, 3.0)


# ------------------------------------------------------------------ chết

## Gầm, sập xuống, giáp rã, tinh thể vỡ rồi tắt; xác chìm vào cát
func _purify_model(_hit_dir: Vector3) -> void:
	set_tint(Color.WHITE, 0.0)
	velocity = Vector3.ZERO
	if anim and anim.has_animation(&"Faint"):
		anim.speed_scale = 1.0
		anim.play(&"Faint", 0.12)
	fx.set_glow(0.6, 6.0)
	var g := global_position + Vector3.UP * 0.05
	var up := Vector3.UP * scaled_height()
	var tw := create_tween()
	var at := func(t: float, f: Callable) -> void: tw.parallel().tween_callback(f).set_delay(t)
	tw.tween_interval(0.01)
	at.call(0.20, func() -> void:
		Sfx.play_3d(&"roar_pharaoh", global_position, -3.0, 0.03, 1.05))
	at.call(0.82, func() -> void:
		fx.puff(_foot(&"Truoc3T"), 2.4, forward() * 1.2, 0.9, 0.65)
		fx.chips(g + up * 0.5, Fx.BONE, 10, 0.18)
		Sfx.play_3d(&"hammer_slam", global_position, -4.0, 0.05, 0.85)
		shake_camera(0.16)
		fx.set_glow(1.0, 10.0))
	at.call(1.05, func() -> void:
		fx.puff(g - forward() * 0.9, 3.0, Vector3.ZERO, 1.0, 0.65)
		Sfx.play_3d(&"hammer_slam", global_position, -7.0, 0.05, 0.7)
		shake_camera(0.1))
	at.call(1.20, func() -> void:
		fx.chips(g + up * 0.75, Fx.AMBER, 18, 0.2)
		fx.ring(g + up * 0.7, Vector3.UP, 3.6, Color(Fx.AMBER, 0.45), 0.4)
		Sfx.play_3d(&"stone_break", global_position, -3.0, 0.05, 1.5)
		for e in _eyes:
			e.visible = false
		fx.set_glow(0.0, 1.3))
	at.call(1.30, func() -> void: fx.puff(g + forward() * 1.9, 1.6, Vector3.ZERO, 0.8, 0.55))
	for i in 6:
		at.call(2.65 + i * 0.16, func() -> void:
			var a := randf() * TAU
			fx.puff(g + Vector3(cos(a), 0, sin(a)) * randf_range(0.4, 1.7), 2.2, Vector3.ZERO, 1.0, 0.6))
	at.call(2.65, func() -> void: Sfx.play_3d(&"stone_break", global_position, -10.0, 0.05, 0.5))
	tw.parallel().tween_property(body_pivot, "position:y", -2.6, 1.0).set_delay(2.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_interval(0.9)
	tw.chain().tween_callback(func() -> void:
		purified.emit(self)
		queue_free())
