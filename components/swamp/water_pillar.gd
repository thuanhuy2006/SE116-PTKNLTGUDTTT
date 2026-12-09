class_name WaterPillar
extends Node3D

## Trụ điều thủy của một trạm (map Đầm lầy): hình `assets/models/swamp/props/water_pillar.tscn`
## (`tools/swamp_water_pillar_builder.gd`) – thân trụ đá + khe thước nước có PHAO trượt theo mực nước hồ `ctrl`
## (`SwampWaterLevel`) và ĐỔI MÀU theo mực (Thấp nâu bùn · Vừa xanh lá · Cao xanh nước – nội suy khi nước đang dâng /
## rút); 2 cần gạt đá-gỗ (▲ dâng bên đông, ▼ hạ bên tây, hoa văn chữ V khảm đá trên phiến nghiêng). Phần nhận đòn và
## logic gạt nằm ở 2 `WaterLever` (look "pillar", `pillar` trỏ về đây) đặt đúng chỗ 2 cần; `arm(dir)` trả về pivot cần
## để chúng chạy hoạt cảnh gạt (đổ về phía trước). `has_up` = false: trạm chỉ có cần hạ – ẩn cần ▲.

const SCENE := "res://assets/models/swamp/props/water_pillar.tscn"
## vị trí cần (cục bộ) – khớp SwampWaterPillarBuilder.LEVER_X / bệ cần
const LEVER_OFFSET := Vector3(2.0, 0.6, 0.3)

@export var ctrl: NodePath
@export var has_up := true

var _vis: Node3D
var _float: Node3D
var _float_mat: StandardMaterial3D
var _ctrl: Node


func _ready() -> void:
	var ps := load(SCENE) as PackedScene
	if ps == null:
		return
	_vis = ps.instantiate()
	add_child(_vis)
	_float = _vis.get_node_or_null("Float")
	if _float:
		var body := _float.get_node_or_null("Body") as MeshInstance3D
		if body and body.material_override:
			_float_mat = body.material_override.duplicate() as StandardMaterial3D
			body.material_override = _float_mat
	if not has_up:
		var up := _vis.get_node_or_null("LeverUpRig") as Node3D
		if up:
			up.visible = false
	_ctrl = get_node_or_null(ctrl)
	_update_float(1.0)


## pivot cần gạt (dir > 0: ▲ dâng, < 0: ▼ hạ) – xoay quanh x (+) là đổ về trước
func arm(dir: int) -> Node3D:
	if _vis == null:
		return null
	return _vis.find_child("LeverUp" if dir > 0 else "LeverDown", true, false) as Node3D


func _process(delta: float) -> void:
	_update_float(minf(delta * 4.0, 1.0))


## phao bám mực nước thật (nội suy giữa 3 vạch theo các mức `levels` của hồ), màu theo vị trí
func _update_float(k: float) -> void:
	if _float == null or _ctrl == null:
		return
	var levels: Array = _ctrl.get("levels")
	if levels.is_empty():
		return
	var wy: float = float(_ctrl.call("water_y")) if _ctrl.has_method("water_y") else float(levels[int(_ctrl.get("index"))])
	# vị trí liên tục trên thang 0..n−1
	var f := 0.0
	for i in range(1, levels.size()):
		var a := float(levels[i - 1])
		var b := float(levels[i])
		if wy >= b:
			f = float(i)
		elif wy > a:
			f = float(i - 1) + (wy - a) / maxf(b - a, 0.001)
			break
	var marks: Array = SwampWaterPillarBuilder.MARKS
	var cols: Array = SwampWaterPillarBuilder.LEVEL_COLORS
	# hồ 3 mức ↔ 3 vạch; hồ ít / nhiều mức hơn thì kéo giãn tỉ lệ
	var t := f / maxf(float(levels.size() - 1), 1.0) * float(marks.size() - 1)
	var i0 := clampi(int(floor(t)), 0, marks.size() - 1)
	var i1 := clampi(i0 + 1, 0, marks.size() - 1)
	var u := t - float(i0)
	var y := lerpf(float(marks[i0]), float(marks[i1]), u)
	_float.position.y = lerpf(_float.position.y, y, k)
	if _float_mat:
		var c: Color = (cols[i0] as Color).lerp(cols[i1] as Color, u)
		_float_mat.albedo_color = c
		_float_mat.emission = c
