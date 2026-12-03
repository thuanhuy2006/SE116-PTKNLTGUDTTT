extends Node3D

## Bia thử cho tests/endless_combat_modifier_autotest.gd: nhận đòn qua HurtArea3D (giống quái thật),
## ghi lại từng lần nhận sát thương và lần bị làm chậm. Không AI, không tấn công.

const HURT_AREA_SCRIPT := preload("res://scripts/scriptsHeapler/hurt_area_3d.gd")

var hp: float = 1000.0
var max_hp: float = 1000.0
var received: Array[float] = []
var slow_duration: float = 0.0
var slow_mult: float = 1.0
var hurt_area: Area3D


func _init() -> void:
	add_to_group("enemy")
	hurt_area = HURT_AREA_SCRIPT.new()
	hurt_area.name = "HurtArea3D"
	hurt_area.collision_layer = 0
	hurt_area.collision_mask = 0
	hurt_area.monitoring = false
	add_child(hurt_area)
	hurt_area.hurt.connect(_on_hurt)


func _on_hurt(_dir: Vector3, amount: float) -> void:
	received.append(amount)
	hp -= amount


func is_dead() -> bool:
	return hp <= 0.0


func apply_slow(duration: float, mult: float) -> void:
	slow_duration = duration
	slow_mult = mult


func total_received() -> float:
	var t := 0.0
	for x in received:
		t += x
	return t


func reset_log() -> void:
	received.clear()
	hp = max_hp
	slow_duration = 0.0
	slow_mult = 1.0
