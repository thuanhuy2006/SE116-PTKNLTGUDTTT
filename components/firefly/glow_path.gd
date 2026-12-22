class_name GlowPath
extends Node3D

## Nấm phát quang viền lối mòn (map Rừng đêm) – "thức dậy và giữ sáng": mọi cụm nấm ngủ (chỉ le lói), ánh sáng nào chạm
## tới (đàn đom đóm của Foxy, đèn lồng đã thắp, lồng đom đóm, làn sáng chạy dọc đường khi vừa thắp đèn) thì cụm đó sáng
## bừng lên và GIỮ SÁNG – đường đã đi / đã thắp luôn thấy rõ phía sau.
## Builder (tools/forest_night_gameplay.gd) dựng các MultiMeshInstance3D con, mỗi cây nấm gắn chỉ số cụm qua meta
## "clump_idx" (PackedInt32Array, cùng thứ tự instance); `clumps` = tâm các cụm. MultiMesh bật custom data:
## INSTANCE_CUSTOM.r = mức sáng (shader glow_shroom / glow_pool đọc).
## Group "glow_path": FireflyLamp gọi `wake_at(điểm, bán kính)` khi làn sáng chạy qua.

@export var clumps: PackedVector3Array = PackedVector3Array()
@export var wake_speed := 1.6

var _level := PackedFloat32Array()      # mức sáng hiện tại mỗi cụm
var _target := PackedFloat32Array()     # 0 ngủ / 1 đã thức
var _active: Array[int] = []            # cụm đang sáng dần
var _mmis: Array[MultiMeshInstance3D] = []
var _by_clump: Array = []               # cụm → [[mmi, instance], ...]
var _check := 0.0
var _player: Node3D


func _ready() -> void:
	add_to_group("glow_path")
	if Engine.is_editor_hint():
		return
	_level.resize(clumps.size())
	_target.resize(clumps.size())
	_by_clump.resize(clumps.size())
	for i in clumps.size():
		_by_clump[i] = []
	for c in get_children():
		var mmi := c as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not mmi.has_meta("clump_idx"):
			continue
		_mmis.append(mmi)
		var idx: PackedInt32Array = mmi.get_meta("clump_idx")
		for k in idx.size():
			if idx[k] >= 0 and idx[k] < clumps.size():
				(_by_clump[idx[k]] as Array).append([mmi, k])
				mmi.multimesh.set_instance_custom_data(k, Color(0, 0, 0, 0))
	# nấm ngoài sương (bãi trăng, lối mòn sáng trăng) sáng sẵn; chỉ nấm trong sương mới "ngủ" chờ ánh sáng
	_wake_outside_fog.call_deferred()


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
		if not foggy:
			_target[i] = 1.0
			_level[i] = 1.0
			for e in _by_clump[i]:
				(e[0] as MultiMeshInstance3D).multimesh.set_instance_custom_data(e[1], Color(1, 0, 0, 0))


## Đánh thức mọi cụm trong bán kính r quanh p (mặt phẳng XZ)
func wake_at(p: Vector3, r: float) -> void:
	var r2 := r * r
	for i in clumps.size():
		if _target[i] >= 1.0:
			continue
		var d := Vector2(clumps[i].x - p.x, clumps[i].z - p.z)
		if d.length_squared() <= r2:
			_target[i] = 1.0
			_active.append(i)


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
		_level[i] = minf(1.0, _level[i] + delta * wake_speed)
		# bừng sáng hơi quá rồi lắng xuống – thấy rõ khoảnh khắc nấm thức dậy
		var v := _level[i]
		var shown := v * (1.0 + 0.6 * sin(v * PI))
		for e in _by_clump[i]:
			(e[0] as MultiMeshInstance3D).multimesh.set_instance_custom_data(e[1], Color(shown, 0, 0, 0))
		if v >= 1.0:
			_active.erase(i)


## Ánh sáng hiện có: đàn đom đóm của Foxy + đèn / lồng
func _scan() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	if _player and swarm and swarm.is_lit():
		wake_at(_player.global_position, swarm.radius() + 0.5)
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n is FireflyLamp:
			if (n as FireflyLamp).is_on:
				wake_at((n as Node3D).global_position, (n as FireflyLamp).clear_radius)
		elif n is FireflyCage:
			wake_at((n as Node3D).global_position, (n as FireflyCage).clear_radius + 1.0)
