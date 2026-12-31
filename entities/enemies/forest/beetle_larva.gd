@tool
class_name ForestBeetleLarva
extends ForestEnemy

## Ấu trùng bọ sừng – do Bọ sừng huyết tinh thả ra. Bay là là (~0,5 m), lao thẳng về phía Foxy;
## tới gần thì gồng ngắn (dấu "!" + vệt đỏ) rồi lao cắn, cắn xong tự tan. 1 nhát là chết.
## TỰ NỔ (12/2026): sống `life_time` giây mà chưa cắn được / chưa bị hạ → `fuse_time` giây cuối phồng lên, nháy đỏ,
## vòng đỏ lớn dần dưới chân (báo nổ) rồi NỔ trong `blast_radius` m, `blast_damage` sát thương. Hạ trước khi nổ thì
## không nổ – Kiếm chém / Quạt thổi bay ra xa là cách xử lý.

@export var dash_speed := 9.0
@export var dash_time := 0.25
@export var life_time := 5.0
@export var fuse_time := 1.3
@export var blast_radius := 1.9
@export var blast_damage := 10
@export var hover := 0.45

var _hit := false
var _life := 0.0


func _init() -> void:
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.3
	infection = 1.0
	display_name = "Ấu trùng bọ sừng"
	model_path = "res://assets/models/enemies/forest/rhino_beetle/beetle_larva.glb"
	model_scale = 1.1
	model_offset = Vector3(0, 0.45, 0)
	size_class = SizeClass.SMALL
	max_hp = 10.0
	damage = 5
	move_speed = 5.2
	turn_speed = 9.0
	attack_range = 2.2
	windup_time = 0.4
	recover_time = 0.5
	detect_radius = 20.0
	leash_radius = 24.0
	patrol_radius = 0.0
	knockback_strength = 7.0
	heal_drop_chance = 0.0
	sleep_distance = 0.0


func body_radius() -> float:
	return 0.25

func body_height() -> float:
	return 0.9


func dash_reach() -> float:
	return dash_speed * dash_time + 0.8


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.9, 0.86, 0.76), Vector3(0, 0.75, 0), Vector3(0.3, 0.25, 0.45))
	add_part(sphere(0.5), Color(0.18, 0.15, 0.25), Vector3(0, 0.75, 0.22), Vector3.ONE * 0.2)


func _physics_process(delta: float) -> void:
	if active and not Engine.is_editor_hint() and state != State.DEAD:
		_life += delta
		if _life >= life_time - fuse_time:
			_fuse_update()
		if _life >= life_time:
			_explode()
			return
		if state in [State.IDLE, State.PATROL]:
			_set_state(State.CHASE)   # vừa được thả ra là lao vào Foxy
	super(delta)


var _fuse_ring: MeshInstance3D


func is_fusing() -> bool:
	return _life >= life_time - fuse_time and state != State.DEAD


## Báo nổ: nháy đỏ nhanh dần, phồng lên, vòng đỏ = tầm nổ
func _fuse_update() -> void:
	var k := clampf((_life - (life_time - fuse_time)) / maxf(fuse_time, 0.01), 0.0, 1.0)
	if _fuse_ring == null:
		_fuse_ring = make_ground_ring(blast_radius)
	_fuse_ring.visible = true
	_fuse_ring.global_position = global_position + Vector3.UP * 0.05
	var r := blast_radius * (0.4 + 0.6 * k)
	_fuse_ring.scale = Vector3(r, 0.05, r)
	if state != State.WINDUP:
		show_alert(_life - (life_time - fuse_time), life_time - _life)   # vòng quanh "!" khép kín = nổ
	if visual:
		visual.scale = Vector3.ONE * total_scale() * (1.0 + 0.35 * k)


func _explode() -> void:
	if _fuse_ring:
		_fuse_ring.visible = false
	var p := _player if _player else _find_player()
	if p:
		var d := p.global_position - global_position
		if absf(d.y) < 1.8 and Vector2(d.x, d.z).length() <= blast_radius:
			_player = p
			hurt_player(blast_damage)
	ForestEnemy.SUPPORT_FX.burst(get_parent(), global_position + Vector3.UP * 0.4, Color(1.0, 0.35, 0.6), 18, 4.5, 0.22)
	shake_camera(0.15)
	Sfx.play_3d(&"hammer_slam", global_position, -6.0, 0.08, 1.4)
	_die(Vector3.ZERO)


func _set_state(s: State) -> void:
	if s == State.DEAD and _fuse_ring:
		_fuse_ring.visible = false
	super(s)


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := windup_progress()
	show_lane(dash_reach(), 0.7, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	hide_lane()
	_hit = false


func _attack_update(_delta: float) -> Vector3:
	var f := forward()
	velocity.x = f.x * dash_speed
	velocity.z = f.z * dash_speed
	if not _hit and try_hit_player(0.9):
		_hit = true
		_die(-f)          # cắn xong thì tan
		return Vector3.ZERO
	if _state_time >= dash_time:
		velocity.x *= 0.2
		velocity.z *= 0.2
		end_attack()
	return Vector3.ZERO


## Không có clip Faint / Flee: tan biến
func _purify_model(_hit_dir: Vector3) -> void:
	DesertSandstoneGolem.dissolve(self, 0.45)
