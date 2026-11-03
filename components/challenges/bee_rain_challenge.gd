class_name BeeRainChallenge
extends Node3D

## Thử thách phụ "Mưa ong" (bãi hoa ong): chém chuông lớn `bell` → 3 đợt ong bay tới trong `time_limit` giây.
## Hạ hết các đợt trước khi hết giờ: thưởng `reward_amber` Hổ phách; không trúng đòn lần nào: thêm `no_hit_bonus`.
## Hết giờ hoặc Foxy ngã: ong còn lại bay đi, chém chuông để thử lại. Thắng rồi thì chuông thôi phát sáng.
## Ong sinh ra quanh node này trong bán kính `spawn_radius`, ở độ cao mặt đất của node.

signal finished(success: bool, no_hit: bool)

const BEE := preload("res://entities/enemies/forest/bee.gd")

@export var bell: NodePath
## Số ong mỗi đợt
@export var waves: PackedInt32Array = PackedInt32Array([3, 4, 5])
## Đợt sau ra muộn nhất sau bấy nhiêu giây (hạ hết đợt trước thì ra sớm)
@export var wave_interval := 18.0
@export var time_limit := 60.0
@export var spawn_radius := 7.0
@export var reward_amber := 10
@export var no_hit_bonus := 10

var running := false
var completed := false
var time_left := 0.0
var hits_taken := 0
var _wave := 0
var _next_wave_in := 0.0
var _bees: Array[Node3D] = []
var _health: Node
var _last_hp := 0
var _bell: Node


func _ready() -> void:
	add_to_group("challenge")
	_bell = get_node_or_null(bell)
	if _bell and _bell.has_signal("rung"):
		_bell.rung.connect(func(_b: Node) -> void: start())


func status_text() -> String:
	return "Mưa ong – %d s · đợt %d/%d · còn %d ong%s" % [ceili(time_left), _wave, waves.size(), remaining(),
		"" if hits_taken == 0 else " · đã trúng đòn"]


func remaining() -> int:
	var n := 0
	for b in _bees:
		if is_instance_valid(b) and not b.call("is_dead"):
			n += 1
	return n


func start() -> void:
	if running:
		return
	if completed:
		get_tree().call_group("hud", "flash_message", "Bạn đã vượt qua Mưa ong rồi!", 1.5)
		return
	running = true
	time_left = time_limit
	hits_taken = 0
	_wave = 0
	_bees.clear()
	var ps := get_tree().get_nodes_in_group("player")
	_health = ps[0].get_node_or_null("Health") if ps.size() > 0 else null
	if _health:
		_last_hp = _health.hp
		if not _health.changed.is_connected(_on_hp):
			_health.changed.connect(_on_hp)
		if not _health.died.is_connected(_on_died):
			_health.died.connect(_on_died)
	get_tree().call_group("hud", "flash_message", "Mưa ong! Hạ hết 3 đợt trong %d giây – đừng để bị chích!" % int(time_limit), 2.5)
	_spawn_wave()


func _on_hp(hp: int, _max_hp: int) -> void:
	if running and hp < _last_hp:
		hits_taken += 1
	_last_hp = hp


func _on_died() -> void:
	if running:
		_end(false)


func _process(delta: float) -> void:
	if not running:
		return
	time_left -= delta
	if time_left <= 0.0:
		_end(false)
		return
	if _wave < waves.size():
		_next_wave_in -= delta
		if _next_wave_in <= 0.0 or remaining() == 0:
			_spawn_wave()
	elif remaining() == 0:
		_end(true)


func _spawn_wave() -> void:
	var n := waves[_wave]
	_wave += 1
	_next_wave_in = wave_interval
	for i in n:
		var a := TAU * i / n + _wave * 0.7
		var b: Node3D = BEE.new()
		b.name = "RainBee%d_%d" % [_wave, i]
		b.set("start_active", false)
		b.set("detect_radius", 22.0)
		b.set("leash_radius", 30.0)
		b.set("heal_drop_chance", 0.0)
		b.position = global_position + Vector3(cos(a) * spawn_radius, 0.05, sin(a) * spawn_radius)
		get_parent().add_child(b)
		b.call("spawn_in")
		_bees.append(b)
	if _wave > 1:
		get_tree().call_group("hud", "flash_message", "Đợt %d!" % _wave, 1.0)


func _end(success: bool) -> void:
	running = false
	for b in _bees:
		if is_instance_valid(b) and not b.call("is_dead"):
			# Ong còn lại bay đi
			b.call("set_active", false)
			b.queue_free()
	_bees.clear()
	var no_hit := success and hits_taken == 0
	if success:
		completed = true
		var amount := reward_amber + (no_hit_bonus if no_hit else 0)
		var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
		var at := (_bell as Node3D).global_position + Vector3(0, 0.5, 1.5) if _bell else global_position
		AmberPickup.spawn(scene_root, at, amount)
		get_tree().call_group("hud", "flash_message",
			"Vượt qua Mưa ong! +%d Hổ phách%s" % [amount, " (không trúng đòn: thưởng thêm!)" if no_hit else ""], 3.0)
	else:
		get_tree().call_group("hud", "flash_message", "Thất bại – chém chuông lớn để thử lại.", 2.5)
	finished.emit(success, no_hit)
