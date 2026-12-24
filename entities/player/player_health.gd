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
## Bất tử KHÔNG nhấp nháy (12/2026): lia camera, cắt cảnh, hội thoại – khác `_invuln` (sau khi trúng đòn, nhấp nháy).
## Trước đây lia camera mượn `_invuln` nên Foxy nhấp nháy dù không bị đánh. Gọi `grant_quiet_immunity(giây)`.
var _quiet_immune := 0.0
@onready var _body: CharacterBody3D = get_parent()


func _ready() -> void:
	hp = max_hp
	# Phát trễ 1 khung, đọc giá trị lúc phát (cha có thể đổi max_hp / hp trong _ready của nó)
	_emit_changed.call_deferred()


func _emit_changed() -> void:
	changed.emit(hp, max_hp)


## Bất tử `sec` giây mà không nhấp nháy (cộng dồn lấy mức lớn hơn)
func grant_quiet_immunity(sec: float) -> void:
	_quiet_immune = maxf(_quiet_immune, sec)


func is_quiet_immune() -> bool:
	return _quiet_immune > 0.0


func _physics_process(delta: float) -> void:
	if _quiet_immune > 0.0:
		_quiet_immune -= delta
	if _invuln > 0.0:
		_invuln -= delta
		# Foxy sprite nhấp nháy Sprite3D; Foxy3D (model 3D) nhấp nháy VisualRoot
		var spr := _body.get_node_or_null("Sprite3D") as Node3D
		if spr == null:
			spr = _body.get_node_or_null("VisualRoot") as Node3D
		if spr:
			spr.visible = _invuln <= 0.0 or int(_invuln * 12.0) % 2 == 0


func is_immune() -> bool:
	# Thần Lôi (Ultimate Búa) của Foxy3D: bất tử hoàn toàn
	return _invuln > 0.0 or _quiet_immune > 0.0 or immune \
			or (_body != null and _body.has_method("is_damage_immune") and bool(_body.call("is_damage_immune")))


func damage(amount: int, from_pos: Vector3) -> void:
	if hp <= 0 or is_immune():
		return
	# Endless: giảm sát thương + Giáp Ảo, rồi Tim Phượng Hoàng chặn đòn chí tử. Cốt truyện: không có modifier.
	var mod := _combat_modifier()
	if mod != null:
		amount = int(mod.call("modify_incoming_damage", amount))
		if amount <= 0:
			_invuln = invulnerable_time
			return
		if hp - amount <= 0 and bool(mod.call("on_fatal_damage_check")):
			_invuln = invulnerable_time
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
		# gục ngã: không nhấp nháy (hoạt ảnh gục + hiệu ứng FallDeathFx phải thấy rõ Foxy)
		_invuln = 0.0
		var vis := _body.get_node_or_null("VisualRoot") as Node3D if _body != null else null
		if vis:
			vis.visible = true
		died.emit()


## Hút máu từ từ (Đỉa bám người): trừ thẳng, không bất tử / không đẩy lùi, không bao giờ hút chết (còn 1 máu thì thôi).
func drain(amount: int) -> void:
	if hp <= 1 or immune or amount <= 0:
		return
	hp = maxi(hp - amount, 1)
	changed.emit(hp, max_hp)


## EndlessCombatModifier của Foxy3D (null với Foxy sprite / Cốt truyện).
func _combat_modifier() -> Node:
	if _body == null or not ("combat_modifier" in _body):
		return null
	var m = _body.get("combat_modifier")
	return m if m != null and is_instance_valid(m) else null


## Hồi `amount` máu (không quá max_hp, không hồi khi đã chết).
func heal(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	hp = mini(hp + amount, max_hp)
	changed.emit(hp, max_hp)


## Đổi máu tối đa. add_diff = true: máu hiện tại tăng / giảm theo phần chênh; false: giữ tỉ lệ.
func set_max_hp(new_max: int, add_diff: bool = true) -> void:
	new_max = maxi(new_max, 1)
	if add_diff:
		hp = clampi(hp + (new_max - max_hp), mini(hp, 1), new_max)
	else:
		hp = clampi(roundi(float(hp) * float(new_max) / float(maxi(max_hp, 1))), mini(hp, 1), new_max)
	max_hp = new_max
	changed.emit(hp, max_hp)


func heal_full() -> void:
	hp = max_hp
	_invuln = 0.0
	changed.emit(hp, max_hp)
