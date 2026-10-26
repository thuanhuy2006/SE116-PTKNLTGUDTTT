class_name EchoStone
extends PressureSwitch

## Đá cộng hưởng: chỉ Echo bật được, Foxy đứng lên không có tác dụng (mặc định chế độ HOLD).
## Dùng ở hẻm vực Câu 3: mỗi viên đá điều khiển một bệ rễ (RootStep) qua `source` của bệ.

## Số hiện trên đá (khớp với số trên bệ rễ)
@export var number := 1


func _ready() -> void:
	super._ready()
	var lbl := get_node_or_null("Number") as Label3D
	if lbl:
		lbl.text = str(number)


func _counts(b: Node) -> bool:
	return b.is_in_group("echo")


func _update_visual() -> void:
	if _mat:
		_mat.albedo_color = Color(0.55, 0.85, 1.0) if is_on else Color(0.32, 0.42, 0.55)
		_mat.emission_enabled = true
		_mat.emission = Color(0.35, 0.75, 1.0) if is_on else Color(0.08, 0.14, 0.22)
		_mat.emission_energy_multiplier = 1.6 if is_on else 0.6
