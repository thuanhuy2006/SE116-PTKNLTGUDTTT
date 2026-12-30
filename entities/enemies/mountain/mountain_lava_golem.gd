@tool
class_name MountainLavaGolem
extends DesertSandstoneGolem

## Golem dung nham (map Núi, 12/2026 – chưa có trong GDD) – TINH ANH. Kế thừa Golem sa thạch (giáp mài mòn chia ô, Búa
## mài ×3, đấm đất tạo sóng – ở đây là SÓNG LỬA).
## - GIÁP ĐÁ NGUỘI TỰ HỒI (clip ArmorRegen): `regen_delay` s không bị đánh vào giáp → đứng lại, giáp đầy lại trong
##   `regen_time` s (chữ "GIÁP HỒI!", thanh giáp đầy dần). Đánh trúng lúc đang hồi → dừng hồi. Muốn phá giáp phải dồn đòn.
## - NÉM DUNG NHAM: Foxy ở xa hơn `throw_min` m → ném cục dung nham bay vòng cung (vòng đỏ chỗ rơi; Quạt phản lại được),
##   rơi xuống thành VŨNG LỬA đốt máu `fire_life` s.
## - Dưới 50% máu: lớp đá nứt, LÕI NÓNG lộ ra trước ngực (điểm yếu ×2), báo đòn nhanh hơn ×`core_windup`.

@export var regen_delay := 4.0
@export var regen_time := 1.6
@export var throw_min := 5.0
@export var fire_life := 4.0
@export var core_windup := 0.75

const LAVA := Color(1.0, 0.45, 0.1)

var _since_armor_hit := 0.0
var _armor_regen_t := -1.0
var _throw := false
var _thrown := false
var _throw_target := Vector3.ZERO
var _throw_ring: MeshInstance3D
var _core_open := false


func _init() -> void:
	super()
	display_name = "Golem dung nham"
	model_path = "res://assets/models/enemies/mountain/lava_golem/lava_golem.glb"
	model_scale = 1.1
	size_class = SizeClass.ELITE
	max_hp = 600.0
	damage = 22
	armor_max = 120.0
	throw_range = 11.0
	attack_range = throw_range
	wave_radius = 4.6
	heal_drop_chance = 1.0
	weak_point_radius = 0.5
	weak_point_offset = Vector3(0.0, 1.3, 0.55)
	boulder_throw = false
	weak_point_color = LAVA


## Ngực chỉ là điểm yếu khi lõi đã lộ (dưới 50% máu)
func weak_point_active() -> bool:
	return _core_open and super()


func _build_fx() -> void:
	super()
	_wave_mat.albedo_color = Color(LAVA.r, LAVA.g, LAVA.b, 0.9)


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_since_armor_hit += delta
		if _armor_regen_t >= 0.0:
			_armor_regen_t += delta
			armor = minf(armor + armor_max * delta / regen_time, armor_max)
			_update_bar()
			if armor >= armor_max:
				_armor_regen_t = -1.0
		elif armor < armor_max and _since_armor_hit >= regen_delay and state in [State.CHASE, State.IDLE, State.PATROL]:
			_start_regen()
		if not _core_open and hp <= max_hp * 0.5:
			_core_open = true
			windup_time *= core_windup
			float_text("LÕI NÓNG LỘ RA!", LAVA, global_position + Vector3.UP * 2.6)
			flash(LAVA, 0.4)
	super(delta)


func _start_regen() -> void:
	_armor_regen_t = 0.0
	float_text("GIÁP HỒI!", Color(0.75, 0.7, 0.65), global_position + Vector3.UP * 2.6)
	if anim and anim.has_animation(&"ArmorRegen"):
		play_once(&"ArmorRegen", regen_time)
	Sfx.play_3d(&"hammer_charge_tier", global_position, -4.0, 0.05, 0.7)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if armor > 0.0 or _armor_regen_t >= 0.0:
		_since_armor_hit = 0.0
		if _armor_regen_t >= 0.0:
			_armor_regen_t = -1.0
			float_text("NGẮT HỒI GIÁP", Color(1.0, 0.85, 0.5), global_position + Vector3.UP * 2.6)
	super(amount, hit_dir)


func _do_chase(delta: float) -> Vector3:
	if _armor_regen_t >= 0.0:
		return Vector3.ZERO   # đứng hồi giáp
	return super(delta)


## Gần: đấm đất sóng lửa; xa: ném dung nham
func _can_start_attack() -> bool:
	return _armor_regen_t < 0.0


func _windup_start() -> void:
	super()
	var d := _to_player().length() if _player else 0.0
	_throw = d > throw_min
	if _throw:
		_ring.visible = false
		if _throw_ring == null:
			_throw_ring = make_ground_ring(1.6)
		_throw_target = _player.global_position
		_throw_ring.visible = true


func _windup_update(delta: float) -> void:
	if not _throw:
		# đấm đất: chỉ đánh khi Foxy đủ gần, không thì bỏ (ForestEnemy sẽ đuổi tiếp)
		super(delta)
		return
	if _player and not windup_locked():
		_throw_target = _player.global_position
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_throw_ring.global_position = _throw_target + Vector3.UP * 0.06
	_throw_ring.scale = Vector3(1.6, 0.05, 1.6) * (0.4 + 0.6 * k)
	set_tint(LAVA, 0.3 + 0.3 * sin(_state_time * 22.0))
	face(_to_player())


func _attack_start() -> void:
	super()
	_thrown = false


func slam_pitch() -> float:
	return 0.8


func _attack_update(delta: float) -> Vector3:
	if not _throw:
		# đấm đất chỉ khi Foxy trong tầm sóng – xa thì sóng vẫn nổ (vòng đỏ đã báo)
		return super(delta)
	velocity.x = 0.0
	velocity.z = 0.0
	if not _thrown and _state_time >= 0.2:
		_thrown = true
		if _throw_ring:
			_throw_ring.visible = false
		LavaBlob.launch(self, global_position + Vector3.UP * 2.2, _throw_target, 0.9, damage, fire_life)
		ENEMY_SFX.act(self, ENEMY_SFX.FIRE, 1.5, -5.0)
	if _state_time >= 0.6:
		end_attack()
	return Vector3.ZERO


func _set_state(s: State) -> void:
	if _throw_ring and s != State.WINDUP:
		_throw_ring.visible = false
	super(s)


## Cục dung nham bay vòng cung → vũng lửa. Quạt phản: bay ngược về golem, nổ trúng quái.
class LavaBlob:
	extends Node3D

	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var secs := 0.9
	var damage := 20
	var fire_life := 4.0
	var shooter: Node
	var deflected := false
	var _t := 0.0

	static func launch(owner_node: Node3D, a: Vector3, b: Vector3, flight: float, dmg: int, fl: float) -> LavaBlob:
		var g := LavaBlob.new()
		g.name = "LavaBlob"
		g.shooter = owner_node
		g.from = a
		g.to = b
		g.secs = flight
		g.damage = dmg
		g.fire_life = fl
		var parent: Node = owner_node.get_tree().current_scene if owner_node.get_tree().current_scene else owner_node.get_parent()
		parent.add_child(g)
		g.global_position = a
		return g

	func _enter_tree() -> void:
		add_to_group("enemy_projectile")

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.64
		sm.radial_segments = 10
		sm.rings = 6
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.35, 0.12, 0.05)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.4, 0.05)
		m.emission_energy_multiplier = 2.0
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func fan_deflect(src: Vector3) -> void:
		if deflected:
			return
		deflected = true
		var PD = load("res://entities/enemies/projectile_deflect.gd")
		var t: Vector3 = PD.target_for(get_tree(), shooter, global_position)
		if t == Vector3.INF:
			var away := global_position - src
			away.y = 0.0
			t = global_position + away.normalized() * 6.0
		from = global_position
		to = Vector3(t.x, t.y - 0.7, t.z)
		secs = 0.55
		_t = 0.0
		PD.mark(self)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / secs, 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * (1.4 if deflected else 3.0)
		global_position = p
		if k < 1.0:
			return
		var host := get_parent()
		if deflected:
			load("res://entities/enemies/projectile_deflect.gd").hit_enemies(get_tree(), to + Vector3.UP * 0.5, 1.8, maxf(damage * 2.0, 15.0))
		else:
			for pl in get_tree().get_nodes_in_group("player"):
				var pn := pl as Node3D
				var d := pn.global_position - to
				if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() <= 1.4:
					var h := pn.get_node_or_null("Health")
					if h:
						h.damage(damage, to)
			var pd := DesertAshAdder.PoisonPuddle.spawn(host, to, maxi(damage / 4, 1))
			pd.life = fire_life
			pd.slow_mult = 0.85
			pd.as_poison = false
			pd.set_colors(Color(0.35, 0.05, 0.0, 0.85), Color(0.95, 0.3, 0.05, 0.85), Color(1.0, 0.85, 0.3, 1.0))
		ForestEnemy.SUPPORT_FX.burst(host, to + Vector3.UP * 0.3, Color(1.0, 0.5, 0.1), 16, 4.0, 0.22)
		queue_free()
