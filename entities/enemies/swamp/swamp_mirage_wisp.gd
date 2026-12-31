@tool
class_name SwampMirageWisp
extends ForestEnemy

## Ảo Ảnh Sương (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · PHÂN THÂN. Thấy Foxy thì tách ra `clone_count`
## phân thân giống hệt. Cứ `shuffle_every` giây cả nhóm tan thành sương rồi hiện lại ở các đỉnh tam giác quanh Foxy
## (đổi chỗ ngẫu nhiên). Mọi con đều bắn mũi sương thẳng (vệt đỏ báo hướng), nhưng chỉ CON THẬT có máu thật:
## phân thân 1 nhát là tan (hiện lại ở lần đổi chỗ sau). Nhận ra con thật: nó có BÓNG đổ dưới đất, phân thân
## không có bóng và thỉnh thoảng chớp nhòe. Hạ con thật → mọi phân thân tan theo.

@export var clone_count := 2
@export var shuffle_every := 7.0
@export var ring_radius := 6.0
@export var bolt_speed := 10.0
@export var bolt_range := 13.0
@export var is_clone := false

const MIST := Color(0.72, 0.95, 1.0)

var master: SwampMirageWisp
var clones: Array[SwampMirageWisp] = []
var _shuffle_t := 0.0
var _summoned := false
var _flicker := 0.0
var _fired := false


func _init() -> void:
	display_name = "Ảo Ảnh Sương"
	model_path = "res://assets/models/enemies/swamp/mirage_wisp/mirage_wisp.glb"
	size_class = SizeClass.SMALL
	max_hp = 50.0
	damage = 10
	move_speed = 2.6
	turn_speed = 8.0
	attack_range = 10.0
	windup_time = 0.9
	recover_time = 1.6
	detect_radius = 11.0
	leash_radius = 18.0
	patrol_radius = 2.0
	interruptible = true


func body_radius() -> float:
	return 0.35

func body_height() -> float:
	return 1.3


func attack_anim_time() -> float:
	return 0.4


func uses_gravity() -> bool:
	return true


func _build_visual() -> void:
	add_part(cone(0.4, 1.0, 8), Color(0.62, 0.72, 0.78), Vector3(0, 0.5, 0))
	add_part(sphere(0.5), Color(0.9, 0.88, 0.83), Vector3(0, 1.1, 0.1), Vector3(0.3, 0.35, 0.15))


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	if is_clone:
		set_meta("no_reward", true)
		for mi in visual.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_detect() -> void:
	super()
	if not is_clone and not _summoned:
		_summoned = true
		_summon_missing()
		_shuffle_t = shuffle_every * 0.6


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and not is_dead():
		if is_clone:
			if master == null or not is_instance_valid(master) or master.is_dead():
				_pop()
				return
			_flicker -= delta
			if _flicker <= 0.0:
				_flicker = randf_range(0.9, 1.6)
				_blink_visual()
		elif _summoned and state in [State.CHASE, State.RECOVER]:
			_shuffle_t -= delta
			if _shuffle_t <= 0.0:
				_shuffle_t = shuffle_every
				_shuffle()
	super(delta)


func _blink_visual() -> void:
	visual.visible = false
	get_tree().create_timer(0.07).timeout.connect(func() -> void:
		if is_instance_valid(visual):
			visual.visible = true)


func _summon_missing() -> void:
	var alive: Array[SwampMirageWisp] = []
	for c in clones:
		if is_instance_valid(c) and not c.is_dead():
			alive.append(c)
	clones = alive
	while clones.size() < clone_count and is_inside_tree():
		var c: SwampMirageWisp = (get_script() as Script).new()
		c.name = "%s_Bong" % name
		c.is_clone = true
		c.master = self
		c.use_type_stats = false
		c.max_hp = 1.0
		# Vô Tận nhân sát thương theo Giai đoạn cho mọi quái gọi thêm → đưa số GỐC, không thì phân thân bị nhân 2 lần
		c.damage = int((get_meta("endless_base", {}) as Dictionary).get("damage", damage))
		c.move_speed = move_speed
		c.windup_time = windup_time
		c.recover_time = recover_time * 1.3
		c.visual_scale = base_scale()
		c.drops_material = false
		c.material_drop = 0
		c.heal_drop_chance = 0.0
		c.detect_radius = detect_radius * 2.0
		get_parent().add_child(c)
		c.global_position = global_position
		c.home = home
		c.spawn_in()
		c._set_state(State.CHASE)
		c._attack_cd = randf_range(0.6, 1.6)
		clones.append(c)


## Cả nhóm tan sương rồi hiện lại ở các đỉnh tam giác quanh Foxy (thứ tự ngẫu nhiên)
func _shuffle() -> void:
	_summon_missing()
	if _player == null:
		return
	ENEMY_SFX.act(self, ENEMY_SFX.GHOST, 1.3, -4.0)
	var group: Array[SwampMirageWisp] = [self]
	group.append_array(clones)
	group.shuffle()
	var base := randf() * TAU
	for i in group.size():
		var w := group[i]
		if not is_instance_valid(w) or w.is_dead():
			continue
		if w.state in [State.WINDUP, State.ATTACK]:
			continue
		var a := base + TAU * float(i) / float(group.size())
		var p := _player.global_position + Vector3(cos(a), 0, sin(a)) * ring_radius
		if not _ground_at(p):
			continue
		w._poof()
		w.global_position = p + Vector3.UP * 0.3
		w.velocity = Vector3.ZERO
		w._poof()
		w.face(_player.global_position - p)


func _ground_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 3.0, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _poof() -> void:
	EnemyFx.burst(get_parent(), global_position + Vector3.UP * 0.8, MIST, 10, 2.0)


## Phân thân không chiếm lượt tấn công (không chặn quái khác)
func _take_token() -> bool:
	if is_clone:
		return true
	return super()


func _windup_start() -> void:
	super()
	_ring.visible = false
	_fired = false


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	show_lane(bolt_range * 0.7, 0.45, 0.3 + 0.7 * clampf(_state_time / windup_time, 0.0, 1.0), windup_locked(), 0.5)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _fired:
		_fired = true
		var b := MistBolt.new()
		b.owner_enemy = self
		b.damage = damage
		b.velocity = forward() * bolt_speed
		b.max_dist = bolt_range
		EnemyFx.scene_parent(self).add_child(b)
		b.global_position = global_position + Vector3.UP * 0.9 * total_scale() + forward() * 0.5
		Sfx.play_3d(&"enemy_spit", global_position, -5.0, 0.1)
	if _state_time >= 0.4:
		end_attack()
	return Vector3.ZERO


func damage_multiplier(_hit_dir: Vector3) -> float:
	if is_clone:
		return 100.0        # phân thân: một nhát là tan
	return 1.0


func _die(hit_dir: Vector3) -> void:
	if is_clone:
		_pop()
		return
	for c in clones:
		if is_instance_valid(c) and not c.is_dead():
			c._pop()
	clones.clear()
	super(hit_dir)


## Phân thân tan thành sương (không rơi gì, không tính Nộ)
func _pop() -> void:
	if state == State.DEAD:
		return
	_poof()
	ENEMY_SFX.act(self, ENEMY_SFX.MIST, 1.25, -4.0)
	_release_token()
	_set_state(State.DEAD)
	_ring.visible = false
	_bar.visible = false
	collision_layer = 0
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")
	died.emit(self)
	queue_free()


## Mũi sương: gai bay thẳng, màu xanh sương
class MistBolt:
	extends ForestThornSeer.ThornBolt

	func _ready() -> void:
		super()
		for c in find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).material_override = EnemyFx.unshaded(SwampMirageWisp.MIST)
