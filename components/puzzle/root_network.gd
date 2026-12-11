class_name RootNetwork
extends Node3D

## Bộ rễ lớn nuôi một bụi gai chắn lối (màn Rừng): các củ rễ (`knots`, RootKnot) nối bằng gân rễ (`branches`)
## chụm về một điểm rồi chạy thành thân rễ (`trunk`) tới bụi gai. Người chơi lần theo gân rễ để tìm củ rễ.
## Chém đứt một củ → gân rễ của nó khô sẫm dần về điểm chụm rồi rút xuống đất, biến mất (cùng củ rễ). Đứt hết → thân rễ khô dần về phía bụi gai,
## tới nơi thì `is_on = true` (nguồn cho RootGate – bụi gai chìm xuống), phát `opened`.
## Đường rễ khai báo bằng tọa độ XZ thế giới; độ cao dò bằng tia xuống địa hình (GridMap) lúc chạy,
## đoạn qua kênh / hồ thì rễ nằm chìm nửa dưới mặt nước (`water_y`).

signal opened
## Thân rễ héo dần từ điểm chụm về phía bụi gai: phát khi đoạn rễ tại `pos` bắt đầu héo (Mạch gió Sylph nghe để mở
## đúng lúc rễ héo tới nó – trước khi cổng ở cuối thân rễ mở)
signal trunk_withered(pos: Vector3)

const STEP := 0.5
const CHUNK := 6

@export var knots: Array[NodePath] = []
## Gân rễ của từng củ (cùng thứ tự `knots`): điểm XZ từ củ rễ → điểm chụm
@export var branches: Array[PackedVector2Array] = []
## Thân rễ: điểm XZ từ điểm chụm → bụi gai
@export var trunk: PackedVector2Array = PackedVector2Array()
@export var trunk_radius := 0.42
@export var branch_radius := 0.3
## Hạ cả bó rễ xuống dưới mặt đất (m) – rễ thấp hơn, đỡ vướng lối đi. Hai đầu mỗi gân (sát củ rễ / bụi gai)
## trồi dần lên trong `sink_ease` m để rễ cắm liền vào củ rễ và cổng.
@export var sink := 0.0
@export var sink_ease := 2.0
## Mặt nước kênh / hồ: chỗ địa hình thấp hơn mức này thì rễ nằm ở đây
@export var water_y := -3.55
@export_multiline var knot_text := "Củ rễ đứt! Còn %d củ rễ nuôi bụi gai."
@export_multiline var all_text := "Đứt hết củ rễ – bộ rễ đang héo dần về phía trại…"
@export_multiline var done_text := "Bụi gai ở cổng bắc trại đã héo rũ – lối đi mở!"

var is_on := false
var _knots: Array[RootKnot] = []
## Mỗi gân: mảng MeshInstance3D theo thứ tự từ đầu đường (củ rễ / điểm chụm) đi ra
var _branch_chunks: Array = []
var _trunk_chunks: Array = []
var _built := false
var _left := 0
var _wait := 4


func _ready() -> void:
	for p in knots:
		var k := get_node_or_null(p) as RootKnot
		if k:
			_knots.append(k)
			k.cut.connect(_on_knot_cut)
	_left = _knots.size()


func _physics_process(_delta: float) -> void:
	if _built:
		return
	# Chờ vài khung vật lý: va chạm GridMap mới có trong không gian vật lý
	_wait -= 1
	if _wait > 0:
		return
	_built = true
	set_physics_process(false)
	for i in branches.size():
		# Củ đã đứt (khôi phục từ save) → không dựng gân của nó
		if i < _knots.size() and _knots[i].is_cut:
			_branch_chunks.append([])
			continue
		_branch_chunks.append(_build_path(branches[i], branch_radius, trunk_radius * 0.9, 11 + i))
	_trunk_chunks = _build_path(trunk, trunk_radius, trunk_radius * 0.8, 7)
	if _left <= 0 and not _knots.is_empty():
		for mi: MeshInstance3D in _trunk_chunks:
			(mi.material_override as ShaderMaterial).set_shader_parameter("wither", 1.0)


func _on_knot_cut(k: RootKnot) -> void:
	var i := _knots.find(k)
	_left -= 1
	var delay := 0.0
	if i >= 0 and i < _branch_chunks.size():
		delay = _wither(_branch_chunks[i], 0.0, 0.07)
		_retract(_branch_chunks[i], 0.45, 0.07)
	if _left > 0:
		get_tree().call_group("hud", "flash_message", knot_text % _left, 2.5)
		return
	get_tree().call_group("hud", "flash_message", all_text, 3.0)
	var end := _wither(_trunk_chunks, delay, 0.045, true)
	var t := create_tween()
	t.tween_interval(end + 0.2)
	t.tween_callback(func() -> void:
		is_on = true
		get_tree().call_group("hud", "flash_message", done_text, 3.0)
		opened.emit())


## Khô dần từng đoạn, trả về thời điểm đoạn cuối khô xong
func _wither(chunks: Array, start: float, step: float, announce := false) -> float:
	var t := start
	for mi: MeshInstance3D in chunks:
		var m := mi.material_override as ShaderMaterial
		var tw := create_tween()
		tw.tween_interval(t)
		if announce:
			var c := mi.global_transform * mi.get_aabb().get_center()
			tw.tween_callback(func() -> void: trunk_withered.emit(c))
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("wither", v), 0.0, 1.0, 0.35)
		t += step
	return t + 0.35


## Gân rễ của củ đã đứt: héo xong thì lần lượt (từ củ về điểm chụm) rút xuống đất rồi ẩn
func _retract(chunks: Array, start: float, step: float) -> void:
	var t := start
	for mi: MeshInstance3D in chunks:
		var tw := create_tween()
		tw.tween_interval(t)
		tw.tween_property(mi, "position:y", -0.9, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: mi.visible = false)
		t += step


# ---------------------------------------------------------------------
# Dựng gân rễ
# ---------------------------------------------------------------------

func _build_path(xz: PackedVector2Array, r0: float, r1: float, sd: int) -> Array:
	var out: Array = []
	if xz.size() < 2:
		return out
	# Lấy mẫu đều mỗi STEP mét
	var pts: Array[Vector3] = []
	for i in xz.size() - 1:
		var a := xz[i]
		var b := xz[i + 1]
		var n := maxi(int(ceil(a.distance_to(b) / STEP)), 1)
		for k in n:
			var p := a.lerp(b, float(k) / n)
			pts.append(Vector3(p.x, 0, p.y))
	pts.append(Vector3(xz[-1].x, 0, xz[-1].y))
	for i in pts.size():
		pts[i].y = _ground(pts[i])
	# Làm mượt độ cao (bậc thang, mép vách)
	var sm: Array[Vector3] = pts.duplicate()
	for i in range(1, pts.size() - 1):
		sm[i].y = (pts[i - 1].y + pts[i].y * 2.0 + pts[i + 1].y) / 4.0
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	# Độ lún theo quãng đường: 0 ở hai đầu, đủ `sink` sau `sink_ease` m
	var along: Array[float] = [0.0]
	for i in range(1, sm.size()):
		along.append(along[-1] + sm[i].distance_to(sm[i - 1]))
	var sinks: Array[float] = []
	for i in sm.size():
		var e := minf(along[i], along[-1] - along[i])
		sinks.append(sink * clampf(e / maxf(sink_ease, 0.01), 0.0, 1.0))
	var total := sm.size()
	var s0 := 0.0
	var i0 := 0
	while i0 < total - 1:
		var i1 := mini(i0 + CHUNK, total - 1)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg: Array[Vector3] = []
		var ra := lerpf(r0, r1, float(i0) / (total - 1))
		var rb := lerpf(r0, r1, float(i1) / (total - 1))
		for i in range(i0, i1 + 1):
			var r := lerpf(r0, r1, float(i) / (total - 1))
			seg.append(sm[i] + Vector3(0, r * 0.45 - sinks[i], 0))
		# Bó 3–4 sợi rễ bện xoắn (cùng kiểu rễ vòm)
		RootMesh.braid(st, seg, 4 if ra > 0.36 else 3, Vector3(ra, (ra + rb) * 0.5, rb) * 0.62,
			Vector3(ra, (ra + rb) * 0.5, rb) * 0.42, 1.1, s0, 0.55, sd * 101 + out.size())
		# Ngón rễ tỏa sang hai bên, cắm xuống đất
		var mid := sm[(i0 + i1) / 2]
		var dir := (sm[i1] - sm[i0])
		dir.y = 0.0
		if dir.length() > 0.01 and rng.randf() < 0.8:
			var side := dir.normalized().cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
			var d := (side + dir.normalized() * rng.randf_range(-0.4, 0.6)).normalized()
			RootMesh.finger(st, mid + Vector3(0, ra * 0.4 - sinks[(i0 + i1) / 2], 0) + side * ra * 0.5, d, rng.randf_range(0.6, 1.2), ra * 0.32, mid.y, rng.randf(), 0.4)
		for i in range(i0 + 1, i1 + 1):
			s0 += sm[i].distance_to(sm[i - 1])
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Root%d" % out.size()
		mi.mesh = st.commit()
		mi.material_override = RootMesh.material()
		mi.top_level = true
		add_child(mi)
		mi.global_transform = Transform3D.IDENTITY
		out.append(mi)
		i0 = i1
	return out


## Độ cao mặt địa hình (chỉ tính GridMap / ForestTerrain – bỏ qua cây, cổng, vật thể) tại điểm XZ
func _ground(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 40.0, p.z), Vector3(p.x, -30.0, p.z))
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return water_y
		# GridMap (forest_main) hoặc thân va chạm của ForestTerrain (forest_v2)
		if hit.collider is GridMap or hit.collider.has_meta("terrain_generated"):
			var y: float = hit.position.y
			return water_y if y < water_y - 0.5 else y
		exclude.append(hit.rid)
	return water_y
