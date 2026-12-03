extends Node

## Đội hình Echo của Foxy (TICKET-05): con của EndlessCombatModifier, đồng bộ số / loại / Trang bị Echo theo
## EndlessRunManager.echo_slots (tối đa 4). Mỗi scene (Đấu trường, Boss gốc) có Foxy mới → modifier mới →
## đội hình dựng lại → Echo "đi theo" sang Scene Boss.

const ECHO_SCRIPT := preload("res://entities/endless/endless_echo.gd")

var mod = null
var foxy = null
var echoes: Array[Node] = []
var _signature: String = ""


func setup(p_mod: Node, p_foxy: Node) -> void:
	mod = p_mod
	foxy = p_foxy
	if foxy.has_signal("attack_landed") and not foxy.is_connected("attack_landed", _on_attack_landed):
		foxy.connect("attack_landed", _on_attack_landed)
	sync()


## Dựng lại Echo khi danh sách / Trang bị trong run đổi.
func sync() -> void:
	var slots: Array = mod._run_get("echo_slots", []) if mod != null else []
	var sig := var_to_str(slots)
	if sig == _signature and echoes.size() == slots.size():
		for i in echoes.size():
			echoes[i].set("equipped_item", slots[i].get("item"))
		return
	_signature = sig
	for e in echoes:
		if is_instance_valid(e):
			e.queue_free()
	echoes.clear()
	for i in mini(slots.size(), 4):
		var slot: Dictionary = slots[i]
		var echo: Node3D = ECHO_SCRIPT.new()
		echo.name = "Echo_%d_%s" % [i, String(slot.get("echo_id", ""))]
		echo.call("setup", StringName(String(slot.get("echo_id", "companion"))), i, foxy, mod, slot.get("item"))
		add_child(echo)
		echoes.append(echo)


func _on_attack_landed(target: Node) -> void:
	for e in echoes:
		if is_instance_valid(e):
			e.call("on_foxy_attack_landed", target)


func on_cast_started() -> void:
	for e in echoes:
		if is_instance_valid(e):
			e.call("on_foxy_cast")


func on_ultimate() -> void:
	for e in echoes:
		if is_instance_valid(e):
			e.call("on_foxy_ultimate")
