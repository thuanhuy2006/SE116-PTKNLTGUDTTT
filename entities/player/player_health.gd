class_name PlayerHealth
extends Node

## Máu của Foxy. Trúng đòn: mất máu, bị đẩy lùi, bất tử một lúc (nhấp nháy).
## Hết máu: phát `died`, Level đưa Foxy về checkpoint và hồi đầy máu.

signal changed(current: int, max_hp: int)
signal died

@export var max_hp := 3
@export var invulnerable_time := 1.0
@export var knockback_speed := 7.0

var hp := 3
var _invuln := 0.0
## Khiên gió của Sylph (giai đoạn cuối boss Rừng): bật thì mọi sát thương qua `damage()` đều bị chặn
var immune := false
@onready var _body: CharacterBody3D = get_parent()


func _ready() -> void:
	hp = max_hp
	# Phát trễ 1 khung, đọc giá trị lúc phát (cha có thể đổi max_hp / hp trong _ready của nó)
	_emit_changed.call_deferred()


func _emit_changed() -> void:
	changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	if _invuln > 0.0:
		_invuln -= delta
		# Foxy sprite nhấp nháy Sprite3D; Foxy3D (model 3D) nhấp nháy VisualRoot
		var spr := _body.get_node_or_null("Sprite3D") as Node3D
		if spr == null:
			spr = _body.get_node_or_null("VisualRoot") as Node3D
		if spr:
			spr.visible = _invuln <= 0.0 or int(_invuln * 12.0) % 2 == 0


func damage(amount: int, from_pos: Vector3) -> void:
	if _invuln > 0.0 or hp <= 0 or immune:
		return
	hp = maxi(hp - amount, 0)
	_invuln = invulnerable_time
	changed.emit(hp, max_hp)
	var skip_knockback := hp > 0 and _body != null and _body.has_method("is_interrupt_immune") and bool(_body.call("is_interrupt_immune"))
	if not skip_knockback:
		var away := _body.global_position - from_pos
		away.y = 0
		if away.length() < 0.01:
			away = Vector3.LEFT
		away = away.normalized() * knockback_speed
		_body.velocity = Vector3(away.x, 5.0, away.z)
		_body.set("knockback_timer", 0.3)
	if hp == 0:
		died.emit()


func heal_full() -> void:
	hp = max_hp
	_invuln = 0.0
	changed.emit(hp, max_hp)
