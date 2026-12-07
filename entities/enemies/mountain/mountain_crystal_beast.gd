@tool
class_name MountainCrystalBeast
extends ForestEnemy

## Thú pha lê (map Núi) – Vừa · Tầm xa, mọc tại chỗ (không đi được, không bị đẩy). Hai đòn:
## - BẮN MẢNH (Foxy ở xa): 3 vệt đỏ tỏa quạt rồi bắn 3 mảnh pha lê bay thẳng – đứng giữa hai vệt hoặc lướt ngang là né.
## - BUNG GAI (Foxy áp sát): vòng đỏ quanh thân rồi gai pha lê đâm lên trong `burst_radius` m – chém xong lùi ra.

enum Move { SHARDS, BURST }

@export var shard_speed := 11.0
@export var shard_range := 12.0
@export var shard_spread_deg := 20.0
@export var burst_trigger := 2.8
@export var burst_radius := 2.5

var _cur_move: Move = Move.SHARDS
var _done := false
var _lanes: Array[MeshInstance3D] = []


func _init() -> void:
	display_name = "Thú pha lê"
	model_path = "res://assets/models/enemies/mountain/crystal_beast/crystal_beast.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 50.0
	damage = 10
	move_speed = 0.0
	turn_speed = 7.0
	attack_range = 10.0
	windup_time = 0.75
	recover_time = 1.2
	detect_radius = 11.0
	leash_radius = 14.0
	patrol_radius = 0.0
	interruptible = false
	knockback_immune = true
	separation_strength = 0.0


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 1.7


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(cone(0.5, 1.6, 6), Color(0.25, 0.6, 0.7), Vector3(0, 0.8, 0))


func shard_yaws() -> Array[float]:
	var a := deg_to_rad(shard_spread_deg)
	return [-a, 0.0, a]


func _windup_start() -> void:
	super()
	_cur_move = Move.BURST if _to_player().length() < burst_trigger else Move.SHARDS


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if _cur_move == Move.BURST:
		var r := burst_radius * (0.35 + 0.65 * k)
		_ring.scale = Vector3(r, 0.05, r)
	else:
		_ring.visible = false
		MountainFx.show_lanes(self, _lanes, shard_yaws(), shard_range, 0.45, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _done and _state_time >= 0.15:
		_done = true
		if _cur_move == Move.SHARDS:
			_fire()
		else:
			_spike_burst()
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func _fire() -> void:
	Sfx.play_3d(&"enemy_spit", global_position, -1.5, 0.08)
	var parent := MountainFx.fx_parent(self)
	# Bay ngang tầm ngực Foxy dù thân phóng to
	var dy := _player.global_position.y - global_position.y if _player else 0.0
	for a in shard_yaws():
		var d := forward().rotated(Vector3.UP, a)
		var s := CrystalShard.new()
		s.name = "CrystalShard"
		s.owner_enemy = self
		s.damage = damage
		s.velocity = d * shard_speed
		s.max_dist = shard_range
		parent.add_child(s)
		s.global_position = global_position + d * (scaled_radius() + 0.2) + Vector3.UP * (clampf(dy, 0.0, 1.0) + 0.7)


func _spike_burst() -> void:
	shake_camera(0.12)
	Sfx.play_3d(&"armor_break", global_position, -4.0, 0.1)
	for i in 8:
		var a := TAU * i / 8.0
		var g := MountainFx.ground_at(self, global_position + Vector3(cos(a), 0, sin(a)) * burst_radius * 0.72)
		if g != Vector3.INF:
			MountainFx.crystal_spike(self, g, 0.7, 1.1, 0.35)
	try_hit_player(burst_radius, -1, global_position)


func _set_state(s: State) -> void:
	if s != State.WINDUP:
		MountainFx.hide_all(_lanes)
	super(s)


func set_active(on: bool) -> void:
	MountainFx.hide_all(_lanes)
	super(on)


func _purify_model(_hit_dir: Vector3) -> void:
	DesertSandstoneGolem.dissolve(self, 1.0)


## Mảnh pha lê: bay thẳng như cầu cát (Quạt phản lại được), hình mũi pha lê xanh
class CrystalShard:
	extends DesertSandLizard.SandOrb

	func _ready() -> void:
		_spin = Node3D.new()      # lớp cha quay `_spin` mỗi khung – mảnh bay thẳng nên cho quay node rỗng
		add_child(_spin)
		var mi := MeshInstance3D.new()
		mi.mesh = ForestEnemy.cone(0.15, 0.8, 5)
		mi.material_override = MountainFx.crystal_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var d := velocity.normalized() if velocity.length_squared() > 0.001 else Vector3.BACK
		mi.basis = Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, PI / 2.0)   # mũi nhọn (+Y) chĩa theo hướng bay
		add_child(mi)

	func _pop() -> void:
		for i in 5:
			var mi := MeshInstance3D.new()
			mi.mesh = ForestEnemy.box(Vector3(0.07, 0.07, 0.2))
			mi.material_override = MountainFx.crystal_material()
			get_parent().add_child(mi)
			mi.global_position = global_position
			var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
			var t := mi.create_tween().set_parallel()
			t.tween_property(mi, "global_position", global_position + dir * 0.7, 0.22)
			t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.22)
			t.chain().tween_callback(mi.queue_free)
		queue_free()
