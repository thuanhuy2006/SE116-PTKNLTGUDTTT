@tool
class_name SwampBroodEgg
extends ForestEnemy

## Trứng của Mẹ Trứng (`SwampBroodMother`) – vật cản sống: không đi, không tự đánh. Foxy DẪM vào (cách < `pop_radius`)
## thì trứng vỡ: mất `damage` + chậm. Nằm yên `hatch_time` giây (rung + đỏ dần ở `warn_time` giây cuối) thì NỞ ra
## một Đỉa con. Chém 1 nhát là vỡ (không rơi nguyên liệu). Mẹ chết thì trứng vẫn nở – dọn trước khi nở.

@export var hatch_time := 5.5
@export var warn_time := 1.6
@export var pop_radius := 0.9
@export var slow_mult := 0.55
@export var slow_time := 1.4

var mother: Node
var _age := 0.0
var _gone := false


func _init() -> void:
	display_name = "Trứng đầm"
	size_class = SizeClass.SMALL
	max_hp = 10.0
	damage = 5
	move_speed = 0.0
	detect_radius = 0.0
	patrol_radius = 0.0
	knockback_immune = true
	use_type_stats = false
	drops_material = false
	material_drop = 0
	heal_drop_chance = 0.0
	eye_glare = 0.0
	sleep_distance = 0.0
	separation_strength = 0.0


func body_radius() -> float:
	return 0.3

func body_height() -> float:
	return 0.55


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group("brood_egg")
		set_meta("no_reward", true)


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.95, 0.9, 0.62), Vector3(0, 0.3, 0), Vector3(0.5, 0.62, 0.5), Vector3.ZERO, null, 0.25)
	for i in 4:
		var a := TAU * i / 4.0
		add_part(box(Vector3(0.05, 0.4, 0.03)), Color(0.5, 0.62, 0.25), Vector3(cos(a) * 0.24, 0.32, sin(a) * 0.24),
			Vector3.ONE, Vector3(0, -a, 0))
	add_part(sphere(0.5), Color(0.82, 0.95, 0.4), Vector3(0, 0.3, 0), Vector3.ONE * 0.22, Vector3.ZERO, null, 1.2)


func _physics_process(delta: float) -> void:
	if state == State.DEAD or not active or _gone or Engine.is_editor_hint():
		return
	if _freeze > 0.0:
		_freeze -= delta
		return
	_age += delta
	_player = _find_player()
	_flash_update(delta)
	var left := hatch_time - _age
	if left < warn_time:
		var k := 1.0 - left / warn_time
		set_tint(Color(1, 0.2, 0.1), 0.25 + 0.4 * k)
		body_pivot.position.x = sin(_age * (30.0 + 30.0 * k)) * 0.03 * (1.0 + k)
		body_pivot.scale = Vector3.ONE * (1.0 + 0.15 * k)
	else:
		body_pivot.scale = Vector3.ONE * (1.0 + 0.03 * sin(_age * 4.0))
	if _player:
		var d := _player.global_position - global_position
		if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < pop_radius + maxf(total_scale() - 1.0, 0.0) * body_radius():
			_stomped()
			return
	if _age >= hatch_time:
		_hatch()


## Bị dẫm: vỡ, văng nhớt làm chậm
func _stomped() -> void:
	hurt_player(damage)
	if _player and _player.has_method("apply_player_slow"):
		_player.call("apply_player_slow", slow_mult, slow_time)
	_burst(Color(0.82, 0.95, 0.4), 12)
	ENEMY_SFX.act(self, ENEMY_SFX.SQUELCH, 1.25, -3.0)
	_vanish()


func _hatch() -> void:
	var l := SwampLeech.new()
	l.name = "DiaCon"
	l.use_type_stats = false
	l.display_name = "Đỉa con"
	l.max_hp = 10.0
	l.damage = 5
	l.visual_scale = 0.75
	l.material_drop = 0
	l.heal_drop_chance = 0.0
	l.detect_radius = 14.0
	get_parent().add_child(l)
	l.global_position = global_position
	l.home = global_position
	l.spawn_in()
	l._attack_cd = 0.6
	_burst(Color(0.95, 0.9, 0.62), 14)
	ENEMY_SFX.act(self, ENEMY_SFX.SQUELCH, 1.25, -3.0)   # vỏ trứng vỡ
	_vanish()


## Biến mất không tính là "bị hạ" theo kiểu thường: vẫn phát `died` để đợt quái / Vô tận đếm đúng
func _vanish() -> void:
	_gone = true
	_release_token()
	_set_state(State.DEAD)
	_ring.visible = false
	_bar.visible = false
	collision_layer = 0
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")
	died.emit(self)
	queue_free()


func _grant_ultimate_charge() -> void:
	pass
