class_name IslandRise
extends Node3D

## Đảo tự dâng (đảo ④ – Đảo Tổ): dọn xong đợt `waves[i]` → hồ `ctrl` dâng lên mực `levels[i]` trong `rise_time` s
## (sàn gỗ nổi đưa Foxy lên tầng kế). Bệ ấn `seal_gate` mở (đủ 3 Ấn) → cây Tổ hút cạn hồ: mực `drain_level` trong
## `drain_time` s → mở `boss_gate`, lia camera. `is_on` = đã hút cạn.

@export var ctrl: NodePath
@export var waves: Array[NodePath] = []
@export var levels: Array[int] = []
@export var rise_time := 7.0
@export var seal_gate: NodePath
@export var drain_level := 0
@export var drain_time := 3.5
@export var boss_gate: NodePath

var stage := 0
var drained := false
var is_on: bool:
	get:
		return drained


func _physics_process(_delta: float) -> void:
	var c := get_node_or_null(ctrl)
	if c == null or bool(c.get("moving")):
		return
	if stage < waves.size():
		var w := get_node_or_null(waves[stage])
		if w and bool(w.get("is_on")):
			if c.call("set_level", levels[stage], rise_time):
				get_tree().call_group("hud", "flash_message", "Cây Tổ thở ra – nước dâng! Đứng lên sàn gỗ nổi.", 2.5)
				stage += 1
		return
	if drained:
		return
	var g := get_node_or_null(seal_gate)
	if g and bool(g.get("is_open")):
		if c.call("set_level", drain_level, drain_time):
			drained = true
			get_tree().call_group("hud", "flash_message", "Cây Tổ hút cạn cả hồ – dưới chân đảo lộ ra một cánh cổng cổ!", 3.0)
			var bg := get_node_or_null(boss_gate)
			if bg:
				var tw := create_tween()
				tw.tween_interval(drain_time)
				tw.tween_callback(func() -> void:
					if bg.has_method("open"):
						bg.call("open"))
