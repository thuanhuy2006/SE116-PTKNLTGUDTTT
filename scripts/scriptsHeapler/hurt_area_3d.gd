extends Area3D
class_name HurtArea3D

## The area that RECEIVES damage. It doesn't handle anything itself — it just reports up to the
## character that owns it, since how much health is lost and which state to switch to is the
## character's own business.

signal hurt(direction: Vector3, damage: float)

func take_damage(direction: Vector3, damage: float) -> void:
	damage *= _boss_weapon_mult()
	_grant_ultimate(damage)
	# Endless: đòn của Foxy đi qua EndlessCombatModifier (ATK, Chí mạng, Thiên Phú, hiệu ứng Trang bị).
	# Cốt truyện / không có run: _endless_modifier() = null → giữ nguyên như cũ.
	var mod := _endless_modifier()
	if mod == null:
		hurt.emit(direction, damage)
		return
	var dmg := float(mod.call("process_player_hit", self, damage))
	hurt.emit(direction, dmg)
	mod.call("after_player_hit", self, dmg)


## Vùng nhận đòn của boss (cha / ông trong group "boss"): nhân theo vũ khí Foxy đang cầm (Foxy3D.boss_weapon_mult) –
## cân bằng 12/2026 hạ sát thương Quạt / Súng / Búa cho quái thường nhưng giữ nhịp trận boss.
func _boss_weapon_mult() -> float:
	if not is_inside_tree():
		return 1.0
	var n: Node = get_parent()
	var is_boss := false
	for i in 3:
		if n == null:
			break
		if n.is_in_group("boss"):
			is_boss = true
			break
		n = n.get_parent()
	if not is_boss:
		return 1.0
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not ("boss_weapon_mult" in p) or not ("current_weapon" in p):
		return 1.0
	if "boss_weapon_mult_enabled" in p and not bool(p.get("boss_weapon_mult_enabled")):
		return 1.0
	var m: Dictionary = p.get("boss_weapon_mult")
	return float(m.get(StringName(p.get("current_weapon")), 1.0))


## Đòn trúng quái / boss (cha / ông trong group "enemy" / "boss", không phải người chơi) → Foxy tích Nộ theo sát thương
## (Foxy3D.gain_ultimate_from_hit; Endless tự chặn). Quái đã chết không tính.
func _grant_ultimate(damage: float) -> void:
	if damage <= 0.0 or not is_inside_tree():
		return
	var n: Node = get_parent()
	var owner_enemy: Node = null
	var boss := false
	for i in 3:
		if n == null:
			break
		if n.is_in_group("player"):
			return
		if n.is_in_group("boss"):
			boss = true
			owner_enemy = n
			break
		if owner_enemy == null and n.is_in_group("enemy"):
			owner_enemy = n
		n = n.get_parent()
	if owner_enemy == null:
		return
	if owner_enemy.has_method("is_dead") and bool(owner_enemy.call("is_dead")):
		return
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("gain_ultimate_from_hit"):
		p.call("gain_ultimate_from_hit", damage, boss)


func _endless_modifier() -> Node:
	if not is_inside_tree():
		return null
	var erm := get_tree().root.get_node_or_null("EndlessRunManager")
	if erm == null or not bool(erm.get("is_active")):
		return null
	var m = erm.get("combat_modifier")
	return m if m != null and is_instance_valid(m) else null
