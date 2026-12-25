class_name GlowPath
extends Node3D

## Nấm phát quang (map Rừng đêm). Luật 24/12/2026: LUÔN SÁNG, kể cả trong sương (trước đây nấm trong sương ngủ, chờ đàn đom đóm đánh thức) –
## người chơi mới phải biết đi đâu. Nấm chỉ có MỘT nghĩa: "đi lối này", luôn xanh lơ.
##   - NẤM DỌC ĐƯỜNG CHÍNH: cụm nhỏ, thưa, quầng nhạt. Ngã rẽ cụt không có nấm – muốn tìm rương thì phải rời nấm.
##   - CẠNH MỖI ĐÈN: đúng một cây nấm lớn, quầng rõ hơn – thấy từ xa trong sương để định hướng tới đèn (đã bỏ vòng nấm quanh đèn: trông như
##     một phép gì đó của đèn, người chơi không hiểu để làm gì).
## Builder (tools/forest_night_gameplay.gd) dựng các MultiMeshInstance3D con, mỗi cây nấm gắn chỉ số cụm qua meta
## "clump_idx" (PackedInt32Array, cùng thứ tự instance); `clumps` = tâm các cụm, từ `first_lamp` trở đi là cây nấm cạnh đèn.
## INSTANCE_CUSTOM: r = mức sáng, g = 1 nếu cụm nằm trong sương, a = 1 nếu là nấm cạnh đèn.
## Các lớp: Glow_<nấm> (thân), Glow_Cast (hắt sáng – đọc bộ đệm độ sâu, chỉ máy tính), Glow_GroundPools (quầng trên đất,
## thay Glow_Cast trên điện thoại), Glow_Halo (quầng xuyên sương).

@export var clumps: PackedVector3Array = PackedVector3Array()
@export var first_lamp := 1 << 30

var _by_clump: Array = []               # cụm → [[mmi, instance], ...]
var _foggy := PackedFloat32Array()      # 1 = cụm nằm trong vùng sương


func _ready() -> void:
	add_to_group("glow_path")
	if Engine.is_editor_hint():
		return
	_foggy.resize(clumps.size())
	_by_clump.resize(clumps.size())
	for i in clumps.size():
		_by_clump[i] = []
	for c in get_children():
		var mmi := c as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not mmi.has_meta("clump_idx"):
			continue
		_rebuild(mmi)
		var idx: PackedInt32Array = mmi.get_meta("clump_idx")
		for k in idx.size():
			if idx[k] >= 0 and idx[k] < clumps.size():
				(_by_clump[idx[k]] as Array).append([mmi, k])
				mmi.multimesh.set_instance_custom_data(k, Color(0, 0, 0, 0))
	# hắt sáng: máy tính đọc bộ đệm độ sâu (sáng lên cả cây, Foxy), điện thoại dùng quầng phẳng trên đất
	var lite := StylizedFire.lite_glow()
	var cast := get_node_or_null("Glow_Cast") as Node3D
	var pools := get_node_or_null("Glow_GroundPools") as Node3D
	if cast and pools:
		cast.visible = not lite
		pools.visible = lite
	_setup.call_deferred()


## Dựng lại MultiMesh từ meta "xf" (12 số / cây: 3 cột basis + gốc). KHÔNG tin bộ đệm lưu trong scene: editor đang mở map mà
## file bị ghi đè từ ngoài → nạp lại rồi lưu làm hỏng bộ đệm MultiMesh có custom data (tọa độ ~1e37) – nấm khổng lồ phủ kín
## camera, cả màn hình đen (12/2026).
func _rebuild(mmi: MultiMeshInstance3D) -> void:
	if not mmi.has_meta("xf"):
		return
	var xf: PackedFloat32Array = mmi.get_meta("xf")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mmi.multimesh.mesh
	mm.instance_count = xf.size() / 12
	for k in mm.instance_count:
		var o := k * 12
		mm.set_instance_transform(k, Transform3D(Vector3(xf[o], xf[o + 1], xf[o + 2]), Vector3(xf[o + 3], xf[o + 4], xf[o + 5]),
			Vector3(xf[o + 6], xf[o + 7], xf[o + 8]), Vector3(xf[o + 9], xf[o + 10], xf[o + 11])))
	mmi.multimesh = mm


## Lưu vị trí từng cây vào meta "xf" (builder gọi sau khi dựng xong các lớp)
static func store_transforms(root: Node) -> void:
	for c in root.get_children():
		var mmi := c as MultiMeshInstance3D
		if mmi == null or not mmi.has_meta("clump_idx"):
			continue
		var xf := PackedFloat32Array()
		for k in mmi.multimesh.instance_count:
			var t := mmi.multimesh.get_instance_transform(k)
			for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
				xf.append_array([v.x, v.y, v.z])
		mmi.set_meta("xf", xf)


func _setup() -> void:
	var fogs := get_tree().get_nodes_in_group("night_fog")
	for i in clumps.size():
		var p := clumps[i]
		for f in fogs:
			if f.get("dynamic") == true:
				continue   # sương chỉ có lúc đánh Bướm đêm
			var rc: Vector4 = f.get("rect")
			if p.x >= rc.x - 1.0 and p.x <= rc.z + 1.0 and p.z >= rc.y - 1.0 and p.z <= rc.w + 1.0:
				_foggy[i] = 1.0
				break
		_show(i)


func _show(i: int) -> void:
	for e in _by_clump[i]:
		(e[0] as MultiMeshInstance3D).multimesh.set_instance_custom_data(e[1], Color(1.0, _foggy[i], 0.0, 1.0 if i >= first_lamp else 0.0))
