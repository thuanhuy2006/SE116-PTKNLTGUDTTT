@tool
class_name MountainPrismTortoise
extends ForestEnemy

## Rùa Lăng Kính (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Lớn · Pháo đài. Con rùa khổng lồ cõng cả cụm lăng kính
## pha lê trên mai, bò chậm. Foxy ở xa: lăng kính hội tụ ánh sáng – vệt đỏ dài rồi bắn TIA SÁNG theo vệt. Foxy sát
## bên: nhấc chân dậm (vòng đỏ `stomp_radius`).
## KHẮC KIẾM + QUẠT + SÚNG (map Núi → cần Búa): mai pha lê chỉ nhận `shell_mult` sát thương với mọi vũ khí trừ Búa;
## cận chiến vào mai còn bị mảnh pha lê dội lại. Một đòn BÚA đập là LẬT NGỬA nó (`flip_time` giây, nhận `flipped_mult`)
## – hồi `flip_cooldown` giây mới lật được lần nữa.

@export var beam_length := 12.0
@export var beam_width := 1.4
@export var stomp_radius := 2.6
@export var near_range := 3.2
@export_group("Khắc chế")
@export var shell_mult := 0.15
@export var shard_damage := 5
@export var flip_time := 2.6
@export var flip_cooldown := 6.0
@export var flipped_mult := 1.5

const PRISM := Color(0.7, 0.95, 1.0)

var _beam := false
var _done := false
var _flipped := false
var _flip_cd := 0.0
var _beam_mesh: MeshInstance3D
var _beam_mat: StandardMaterial3D


func _init() -> void:
	display_name = "Rùa Lăng Kính"
	model_path = "res://assets/models/enemies/mountain/prism_tortoise/prism_tortoise.glb"
	size_class = SizeClass.LARGE
	max_hp = 120.0
	damage = 15
	move_speed = 1.8
	turn_speed = 3.0
	attack_range = 11.0
	windup_time = 1.0
	recover_time = 1.6
	detect_radius = 12.0
	leash_radius = 16.0
	patrol_radius = 2.0
	interruptible = false
	knockback_immune = true


func body_radius() -> float:
	return 0.9

func body_height() -> float:
	return 1.2


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.4, 0.36, 0.42), Vector3(0, 0.55, 0), Vector3(1.8, 0.9, 2.0))
	add_part(cone(0.35, 1.2, 4), PRISM, Vector3(0, 1.3, 0), Vector3.ONE, Vector3.ZERO, null, 1.0)
	add_part(sphere(0.5), Color(0.5, 0.45, 0.4), Vector3(0, 0.5, 1.1), Vector3.ONE * 0.6)


func _build_fx() -> void:
	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "PrismBeam"
	_beam_mesh.mesh = box(Vector3(1, 1, 1))
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.albedo_color = Color(0.85, 1.0, 1.0, 0.0)
	_beam_mesh.material_override = _beam_mat
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.visible = false
	if visual:
		visual.add_child(_beam_mesh)


func _physics_process(delta: float) -> void:
	_flip_cd = maxf(_flip_cd - delta, 0.0)
	super(delta)


func _windup_start() -> void:
	super()
	_beam = _to_player().length() > near_range + maxf(total_scale() - 1.0, 0.0) * body_radius()
	_ring.visible = not _beam
	if _beam:
		ENEMY_SFX.act(self, ENEMY_SFX.POWER, 0.85, -2.0)


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if _beam:
		_ring.visible = false
		show_lane(beam_length, beam_width, 0.3 + 0.7 * k, windup_locked())
	else:
		var r := scaled_stomp() * (0.3 + 0.7 * k)
		_ring.scale = Vector3(r, 0.05, r)


func scaled_stomp() -> float:
	return stomp_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()


func _attack_start() -> void:
	super()
	hide_lane()
	_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _done and _state_time >= 0.08:
		_done = true
		if _beam:
			_fire_beam()
		else:
			_burst(Color(0.6, 0.55, 0.5), 14)
			shake_camera(0.22)
			ENEMY_SFX.act(self, ENEMY_SFX.PUNCH, 0.9, -2.0)
			try_hit_player(stomp_radius)
	if _state_time >= 0.5:
		if _beam_mesh:
			_beam_mesh.visible = false
		end_attack()
	return Vector3.ZERO


func _fire_beam() -> void:
	Sfx.play_3d(&"gun_kameha_charge", global_position, -6.0, 0.05)
	if _beam_mesh:
		var s := maxf(total_scale(), 0.01)
		_beam_mesh.visible = true
		_beam_mesh.scale = Vector3(beam_width * 0.6, 0.5, beam_length) / s
		_beam_mesh.position = Vector3(0, 0.8, beam_length * 0.5) / s
		_beam_mat.albedo_color.a = 0.85
		create_tween().tween_property(_beam_mat, "albedo_color:a", 0.0, 0.4)
	if _player == null:
		return
	var to := _player.global_position - global_position
	if absf(to.y) > 2.0:
		return
	to.y = 0.0
	var f := forward()
	var along := to.dot(f)
	var side := (to - f * along).length()
	if along > -0.5 and along <= beam_length and side <= beam_width * 0.5 + 0.35:
		hurt_player(damage)


func _set_state(s: State) -> void:
	super(s)
	if s != State.WINDUP:
		hide_lane()
	if _flipped and s != State.STUN:
		_flipped = false


# ---------- Khắc chế: mai pha lê / Búa lật ngửa ----------

func is_flipped() -> bool:
	return _flipped


func damage_multiplier(_hit_dir: Vector3) -> float:
	if _flipped:
		return flipped_mult
	if player_weapon() == W_HAMMER:
		return 1.0
	_burst(PRISM, 6)
	if melee_weapon():
		thorns(shard_damage, 2.4, PRISM)
	return shell_mult


func take_hit(amount: float, hit_dir: Vector3) -> void:
	var hammer := player_weapon() == W_HAMMER
	super(amount, hit_dir)
	if hammer and not _flipped and _flip_cd <= 0.0 and state != State.DEAD and active:
		flip()


## Búa đập lật ngửa: clip Stun của model là cảnh lật mai
func flip() -> void:
	_flip_cd = flip_cooldown
	_release_token()
	velocity = Vector3.ZERO
	_set_state(State.STUN)
	_flipped = true
	_burst(PRISM, 16)
	ENEMY_SFX.act(self, ENEMY_SFX.CRYSTAL, 0.8, 0.0)
	shake_camera(0.2)


func stun_duration() -> float:
	return flip_time if _flipped else super()
