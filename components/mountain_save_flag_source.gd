class_name MountainSaveFlagSource
extends Node

## Nguồn kích hoạt trung gian đồng bộ trạng thái giải đố giữa các scene qua `SaveManager`
## (ví dụ: Bệ Thu Pha Lê ở `mountain_caves.tscn` mở Khóa #1 cho `GrandCalderaGate` ở `mountain_region.tscn`).

@export var cleared_node_suffix: String = "/CrystalReceiverPedestal"
@export var flag_section: String = "mountain_region"
@export var flag_key: String = "crystal_lock_solved"

var is_on: bool = false


func _ready() -> void:
	refresh_from_save()


func _physics_process(_delta: float) -> void:
	refresh_from_save()


func refresh_from_save() -> void:
	if is_on:
		return
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	if sm.has_method("get_value"):
		if bool(sm.call("get_value", flag_section, flag_key, false)):
			is_on = true
			return
		var cleared: Variant = sm.call("get_value", "progress_world", "cleared_nodes", [])
		if cleared is Array:
			for k in cleared:
				if String(k).ends_with(cleared_node_suffix):
					is_on = true
					return
