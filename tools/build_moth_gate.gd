@tool
extends EditorScript
## File → Run: dựng lại mesh cổng sân Bướm đêm (MothGateBuilder).


func _run() -> void:
	(load("res://tools/moth_gate_builder.gd") as GDScript).new().build()
