class_name GlowPath
extends Node3D

## Nấm phát quang ven ĐƯỜNG CHÍNH (map Rừng đêm). Ngoài sương: sáng sẵn, thưa, dẫn đường. TRONG SƯƠNG: nấm NGỦ, từ xa không
## thấy gì – CHỈ đàn đom đóm của Foxy tới gần mới đánh thức, thức rồi thì GIỮ SÁNG (quầng thấy xuyên sương = vệt đường đã đi).
## Vừa thắp đèn: nấm đoạn kế tiếp loé `flash_time` giây rồi ngủ lại – nhìn cho kịp hướng đi. Nhánh cụt không có nấm.
## Builder (tools/forest_night_gameplay.gd) dựng các MultiMeshInstance3D con, mỗi cây nấm gắn chỉ số cụm qua meta
## "clump_idx" (PackedInt32Array, cùng thứ tự instance); `clumps` = tâm các cụm. MultiMesh bật custom data:
## INSTANCE_CUSTOM.r = mức sáng, .g = 1 nếu cụm nằm trong sương (shader glow_shroom / glow_cast / glow_halo / glow_pool đọc).
## Các lớp: Glow_<nấm> (thân), Glow_Cast (hắt sáng – đọc bộ đệm độ sâu, chỉ máy tính), Glow_GroundPools (quầng trên đất,
## thay Glow_Cast trên điện thoại), Glow_Halo (quầng xuyên sương).
## Group "glow_path": FireflyLamp gọi `flash_at(điểm, bán kính)` khi làn sáng chạy qua.

@export var clumps: PackedVector3Array = PackedVector3Array()
@export var wake_speed := 1.6
@export var flash_time := 2.0

var _level := PackedFloat32Array()      # mức sáng hiện tại mỗi cụm
var _target := PackedFloat32Array()     # 0 ngủ / 1 đã thức
var _flash_t := PackedFloat32Array()    # giây còn loé (chưa thức)
var _active: Array[int] = []            # cụm đang đổi độ sáng
var _mmis: Array[MultiMeshInstance3D] = []
var _by_clump: Array = []               # cụm → [[mmi, instance], ...]
var _foggy := PackedFloat32Array()      # 1 = cụm nằm trong vùng sương
var _check := 0.0
var _player: Node3D


func _ready() -> void:
	add_to_group("glow_path")
	if Engine.is_editor_hint():
		return
	_level.resize(clumps.size())
	_target.resize(clumps.size())
	_flash_t.resize(clumps.size())
	_foggy.resize(clumps.size())
	_by_clump.resize(clumps.size())
	for i in clumps.size():
		_by_clump[i] = []
	for c in get_children():
		var mmi := c as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not mmi.has_meta("clump_idx"):
			continue
		_rebuild(mmi)
		_mmis.append(mmi)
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
	# nấm ngoài sương (bãi trăng, lối mòn sáng trăng) sáng sẵn; chỉ nấm trong sương mới "ngủ" chờ ánh sáng
	_wake_outside_fog.call_deferred()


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


func _wake_outside_fog() -> void:
	var fogs := get_tree().get_nodes_in_group("night_fog")
	for i in clumps.size():
		var p := clumps[i]
		var foggy := false
		for f in fogs:
			var rc: Vector4 = f.get("rect")
			if p.x >= rc.x - 1.0 and p.x <= rc.z + 1.0 and p.z >= rc.y - 1.0 and p.z <= rc.w + 1.0:
				foggy = true
				break
		_foggy[i] = 1.0 if foggy else 0.0
		if not foggy:
			_target[i] = 1.0
			_level[i] = 1.0
			_active.erase(i)
		_show(i, _level[i])


func _show(i: int, v: float) -> void:
	for e in _by_clump[i]:
		(e[0] as MultiMeshInstance3D).multimesh.set_instance_custom_data(e[1], Color(v, _foggy[i], 0, 0))


## Đánh thức mọi cụm trong bán kính r quanh p (mặt phẳng XZ)
func wake_at(p: Vector3, r: float) -> void:
	var r2 := r * r
	for i in clumps.size():
		if _target[i] >= 1.0:
			continue
		var d := Vector2(clumps[i].x - p.x, clumps[i].z - p.z)
		if d.length_squared() <= r2:
			_target[i] = 1.0
			if not _active.has(i):
				_active.append(i)


## Làn sáng chạy qua: cụm loé lên rồi ngủ lại (không tính là đã thức)
func flash_at(p: Vector3, r: float) -> void:
	for i in clumps.size():
		if _target[i] < 1.0 and Vector2(clumps[i].x - p.x, clumps[i].z - p.z).length_squared() <= r * r:
			_flash_t[i] = flash_time
			if not _active.has(i):
				_active.append(i)


## Mức sáng đang hiện của cụm i (test)
func level_of(i: int) -> float:
	return _level[i]


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.15
		_scan()
	if _active.is_empty():
		return
	for i in _active.duplicate():
		_flash_t[i] = maxf(0.0, _flash_t[i] - delta)
		var up := _target[i] >= 1.0 or _flash_t[i] > 0.0
		_level[i] = move_toward(_level[i], 1.0 if up else 0.0, delta * wake_speed)
		# bừng sáng hơi quá rồi lắng xuống – thấy rõ khoảnh khắc nấm thức dậy
		var v := _level[i]
		var shown := v * (1.0 + 0.6 * sin(v * PI)) if up else v
		_show(i, shown)
		if (v >= 1.0 and _target[i] >= 1.0) or (v <= 0.0 and not up):
			_active.erase(i)


## Chỉ đàn đom đóm của Foxy đánh thức nấm (đèn / lồng ở xa sáng lên không làm lộ đường)
func _scan() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	if _player and swarm and swarm.is_lit():
		wake_at(_player.global_position, swarm.radius() + 0.5)
