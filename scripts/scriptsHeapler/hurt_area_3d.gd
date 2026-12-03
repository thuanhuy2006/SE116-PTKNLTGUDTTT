extends Area3D
class_name HurtArea3D

## The area that RECEIVES damage. It doesn't handle anything itself — it just reports up to the
## character that owns it, since how much health is lost and which state to switch to is the
## character's own business.

signal hurt(direction: Vector3, damage: float)

func take_damage(direction: Vector3, damage: float) -> void:
	# Endless: đòn của Foxy đi qua EndlessCombatModifier (ATK, Chí mạng, Thiên Phú, hiệu ứng Trang bị).
	# Cốt truyện / không có run: _endless_modifier() = null → giữ nguyên như cũ.
	var mod := _endless_modifier()
	if mod == null:
		hurt.emit(direction, damage)
		return
	var dmg := float(mod.call("process_player_hit", self, damage))
	hurt.emit(direction, dmg)
	mod.call("after_player_hit", self, dmg)


func _endless_modifier() -> Node:
	if not is_inside_tree():
		return null
	var erm := get_tree().root.get_node_or_null("EndlessRunManager")
	if erm == null or not bool(erm.get("is_active")):
		return null
	var m = erm.get("combat_modifier")
	return m if m != null and is_instance_valid(m) else null
