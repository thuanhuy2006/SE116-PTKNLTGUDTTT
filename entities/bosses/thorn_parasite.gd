class_name ThornParasite
extends Node3D

## Boss khu Rừng: Ký sinh Gai, bám quanh Lõi Sự sống.
## Pha 1 (ban ngày): quất dây leo vào mục tiêu GẦN NHẤT (Foxy hoặc Echo) trong đấu trường.
##   Sau mỗi đòn quất, lớp vỏ mở ra `expose_time` giây: Foxy quật trúng lõi thì lõi mất 1 máu.
##   Ban đêm ở pha 1 boss cuộn mình, lõi đóng kín.
## Pha 2: ban ngày vẫn quất (chỉ nhắm Foxy, bỏ qua Echo) nhưng lõi luôn đóng. Ban đêm boss ngủ, lõi mở hẳn nhưng
##   vành gai (HazardZone) mọc quanh lõi – phải nhờ Echo (đứng trên Echo) để vào tới lõi.
## Đòn của Echo không gây sát thương cho lõi.

signal phase_changed(phase: int)
signal defeated

@export var hits_per_phase := 3
@export var arena_radius := 16.0
@export var whip_interval := 2.6
@export var telegraph_time := 0.9
@export var expose_time := 3.0
@export var whip_radius := 1.4
@export var core: StaticBody3D
@export var shell: Node3D
@export var marker: MeshInstance3D
@export var whip: Node3D
@export var thorn_ring: HazardZone

var phase := 1
var hp := 3
var _cooldown := 1.5
var _telegraph := -1.0
var _strike_pos := Vector3.ZERO
var _exposed := 0.0
var _dead := false


func _ready() -> void:
	hp = hits_per_phase
	# TailAttack đi ngược lên node cha của collider tới node thuộc group "tail_hittable",
	# nên quật trúng Lõi (StaticBody con) sẽ gọi on_tail_hit của boss.
	add_to_group("tail_hittable")
	if marker:
		marker.visible = false
	if thorn_ring:
		thorn_ring.process_mode = Node.PROCESS_MODE_DISABLED
		thorn_ring.visible = false
	_update_shell()


func on_tail_hit(_from: Vector3, from_echo: bool) -> void:
	if _dead or from_echo or not _core_open():
		return
	hp -= 1
	var t := create_tween()
	t.tween_property(core, "scale", Vector3(1.3, 0.8, 1.3), 0.08)
	t.tween_property(core, "scale", Vector3.ONE, 0.15)
	if hp <= 0:
		if phase == 1:
			phase = 2
			hp = hits_per_phase
			_exposed = 0.0
			if thorn_ring:
				thorn_ring.process_mode = Node.PROCESS_MODE_INHERIT
				thorn_ring.visible = true
			phase_changed.emit(2)
			get_tree().call_group("hud", "flash_message", "Ký sinh Gai rút vào lõi... Chờ trời tối!")
		else:
			_die()
	_update_shell()


func _core_open() -> bool:
	if phase == 1:
		return _exposed > 0.0
	return DayNight.is_night


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_exposed = maxf(_exposed - delta, 0.0)
	var awake: bool = not DayNight.is_night
	if _telegraph >= 0.0:
		_telegraph -= delta
		if _telegraph < 0.0:
			_strike()
	elif awake:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_begin_whip()
	_update_shell()


func _begin_whip() -> void:
	var t := _nearest_target()
	if t == null:
		_cooldown = 0.5
		return
	_strike_pos = t.global_position
	_telegraph = telegraph_time
	if marker:
		marker.visible = true
		marker.global_position = Vector3(_strike_pos.x, _strike_pos.y + 0.05, _strike_pos.z)


func _strike() -> void:
	if marker:
		marker.visible = false
	if whip:
		whip.look_at(Vector3(_strike_pos.x, whip.global_position.y, _strike_pos.z), Vector3.UP)
		var tw := create_tween()
		tw.tween_property(whip, "scale", Vector3(1, 1, global_position.distance_to(_strike_pos)), 0.08)
		tw.tween_interval(0.15)
		tw.tween_property(whip, "scale", Vector3(1, 1, 0.01), 0.2)
	for e in get_tree().get_nodes_in_group("echo"):
		if _flat_dist(e.global_position, _strike_pos) < whip_radius:
			e.hit()
	for p in get_tree().get_nodes_in_group("player"):
		if _flat_dist(p.global_position, _strike_pos) < whip_radius and absf(p.global_position.y - _strike_pos.y) < 2.5:
			p.get_node("Health").damage(1, _strike_pos)
	if phase == 1:
		_exposed = expose_time
	_cooldown = whip_interval


func _nearest_target() -> Node3D:
	var best: Node3D = null
	var best_d := arena_radius
	# Pha 2 boss chỉ nhắm vào Foxy (Echo đặt sẵn trong vành gai không bị phá)
	var cands: Array = get_tree().get_nodes_in_group("player")
	if phase == 1:
		cands += get_tree().get_nodes_in_group("echo")
	for n in cands:
		var d := _flat_dist(n.global_position, global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _update_shell() -> void:
	if shell:
		var open := _core_open()
		shell.scale = shell.scale.lerp(Vector3(0.2, 0.2, 0.2) if open else Vector3.ONE, 0.25)


func _die() -> void:
	_dead = true
	if thorn_ring:
		thorn_ring.queue_free()
	var t := create_tween()
	t.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 1.0)
	t.tween_callback(func():
		defeated.emit()
		visible = false)
