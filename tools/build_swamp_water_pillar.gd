@tool
extends EditorScript

## Dựng trụ điều thủy (cần nâng / hạ mực nước các trạm map Đầm lầy) → assets/models/swamp/props/water_pillar.tscn
## (SwampWaterPillarBuilder). Dựng xong chạy lại tools/build_swamp.gd nếu đổi vị trí cần (LEVER_X).


func _run() -> void:
	SwampWaterPillarBuilder.build()
