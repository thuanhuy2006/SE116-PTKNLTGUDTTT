@tool
class_name Watchtower
extends StaticBody3D

## Tháp canh đá (khu ẩn H2): thân rỗng `size` × `size`, cao `height`, tường dày `wall`. Gốc node = giữa chân tháp.
## Cửa vòm giữa vách nam (rộng `door_width`, cao `door_height` – builder đặt Portcullis ở đây). Bên trong là 3 dốc
## men theo tường (đông → bắc → tây), mỗi dốc lên `height` / 3, dốc cuối chui qua lỗ sàn thượng lên sân thượng
## (có tường thấp vô hình quanh mép). Foxy ở trong tháp → vách nam + sàn thượng mờ đi để thấy đường.
## Hình + va chạm dựng lúc `_ready` (không lưu vào scene).

@export var size := 8.0
@export var height := 7.2
@export var wall := 0.6
@export var door_width := 2.2
@export var door_height := 3.1

var _fade_mat: StandardMaterial3D
var _fade_tw: Tween
var _inside := false
var _stone: StandardMaterial3D
var _dark: StandardMaterial3D

const STRIP := 1.6


func _ready() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_stone = StandardMaterial3D.new()
	_stone.albedo_color = Color(0.6, 0.58, 0.54)
	_stone.roughness = 0.95
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.45, 0.42, 0.38)
	_fade_mat = _stone.duplicate()
	_fade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var fade_dark: StandardMaterial3D = _dark.duplicate()
	fade_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var hs := size * 0.5
	var h := height
	var inn := hs - wall
	# --- tường: bắc, đông, tây liền; nam chừa cửa vòm (vách nam + sàn thượng mờ được)
	_solid(Vector3(size, h, wall), Vector3(0, h * 0.5, -hs + wall * 0.5), _stone)
	_solid(Vector3(wall, h, size - wall * 2), Vector3(hs - wall * 0.5, h * 0.5, 0), _stone)
	_solid(Vector3(wall, h, size - wall * 2), Vector3(-hs + wall * 0.5, h * 0.5, 0), _stone)
	var side := (size - door_width) * 0.5
	for s in [-1, 1]:
		_solid(Vector3(side, h, wall), Vector3(s * (door_width * 0.5 + side * 0.5), h * 0.5, hs - wall * 0.5), _fade_mat)
	_solid(Vector3(door_width, h - door_height, wall), Vector3(0, door_height + (h - door_height) * 0.5, hs - wall * 0.5), _fade_mat)
	# viền vòm cửa (đá sẫm) + đá khóa
	for s in [-1, 1]:
		_vis(Vector3(0.35, door_height, 0.2), Vector3(s * (door_width * 0.5 + 0.17), door_height * 0.5, hs + 0.08), fade_dark)
	_vis(Vector3(door_width + 0.7, 0.4, 0.22), Vector3(0, door_height + 0.2, hs + 0.08), fade_dark)
	_vis(Vector3(0.45, 0.55, 0.26), Vector3(0, door_height + 0.3, hs + 0.1), fade_dark)
	# đế tháp + gờ đá giữa thân
	for s in [[Vector3(size + 0.5, 0.5, size + 0.5), 0.25]]:
		_vis(s[0], Vector3(0, s[1], 0), _dark)
	_band(h * 0.5, hs, fade_dark)
	# khe cửa sổ tối ở vách đông / tây / bắc
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.08, 0.07, 0.07)
	for y in [2.6, 5.0]:
		_vis(Vector3(0.1, 1.0, 0.3), Vector3(hs + 0.01, y, -1.0), black)
		_vis(Vector3(0.1, 1.0, 0.3), Vector3(-hs - 0.01, y, 1.0), black)
		_vis(Vector3(0.3, 1.0, 0.1), Vector3(1.5, y, -hs - 0.01), black)
	# --- sàn thượng (dày 0.3) chừa lỗ trên dốc cuối (dải tây, z −STRIP/2·… )
	var a := inn - STRIP     # mép trong của dải men tường
	_solid(Vector3(inn + a, 0.3, inn * 2), Vector3(STRIP * 0.5, h - 0.15, 0), _fade_mat)
	_solid(Vector3(STRIP, 0.3, STRIP), Vector3(-inn + STRIP * 0.5, h - 0.15, -inn + STRIP * 0.5), _fade_mat)
	# --- 3 dốc + 3 chiếu nghỉ
	# dốc 1 thấp hơn (chân dốc phải chừa chỗ đứng trước mặt – vào từ phía nam), 2 dốc sau chia đều
	var r1 := h * 0.28
	var r2 := (h - r1) * 0.5
	var cx := inn - STRIP * 0.5
	_flight(Vector3(cx, 0.0, 1.0), Vector3(cx, r1, -a))
	_landing(Vector3(cx, r1, -cx))
	_flight(Vector3(a, r1, -cx), Vector3(-a, r1 + r2, -cx))
	_landing(Vector3(-cx, r1 + r2, -cx))
	_flight(Vector3(-cx, r1 + r2, -a), Vector3(-cx, h, a))
	_landing(Vector3(-cx, h, cx))
	# --- lỗ châu mai + 2 chòi góc bắc + tường thấp vô hình quanh sân thượng
	for i in int(size):
		if i % 2 == 0:
			var p := -hs + 0.5 + i
			_vis(Vector3(0.8, 0.9, 0.5), Vector3(p, h + 0.45, -hs + 0.25), _dark)
			_vis(Vector3(0.8, 0.9, 0.5), Vector3(p, h + 0.45, hs - 0.25), fade_dark)
			_vis(Vector3(0.5, 0.9, 0.8), Vector3(hs - 0.25, h + 0.45, p), _dark)
			_vis(Vector3(0.5, 0.9, 0.8), Vector3(-hs + 0.25, h + 0.45, p), _dark)
	for sdef in [[Vector3(size, 1.2, 0.3), Vector3(0, h + 0.6, -hs + 0.15)], [Vector3(size, 1.2, 0.3), Vector3(0, h + 0.6, hs - 0.15)],
			[Vector3(0.3, 1.2, size), Vector3(hs - 0.15, h + 0.6, 0)], [Vector3(0.3, 1.2, size), Vector3(-hs + 0.15, h + 0.6, 0)]]:
		_shape(sdef[0], sdef[1])
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.55, 0.3, 0.2)
	for c in [Vector2(-hs + 1.0, -hs + 1.0), Vector2(hs - 1.0, -hs + 1.0)]:
		var tur := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.95
		cm.bottom_radius = 1.05
		cm.height = 1.6
		cm.radial_segments = 8
		tur.mesh = cm
		tur.material_override = _dark
		tur.position = Vector3(c.x, h + 0.8, c.y)
		add_child(tur)
		var roof := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.0
		rm.bottom_radius = 1.3
		rm.height = 1.2
		rm.radial_segments = 8
		roof.mesh = rm
		roof.material_override = roof_mat
		roof.position = Vector3(c.x, h + 2.2, c.y)
		add_child(roof)
		_shape(Vector3(1.9, 1.6, 1.9), Vector3(c.x, h + 0.8, c.y))
	# --- vùng trong tháp: Foxy vào → vách nam + sàn thượng mờ
	if Engine.is_editor_hint():
		return
	var area := Area3D.new()
	area.name = "Inside"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitorable = false
	var acs := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(inn * 2.0, h - 0.6, inn * 2.0 + wall)
	acs.shape = abox
	acs.position = Vector3(0, (h - 0.6) * 0.5, wall * 0.5)
	area.add_child(acs)
	add_child(area)
	area.body_entered.connect(func(b: Node3D) -> void: if b.is_in_group("player"): _set_inside(true))
	area.body_exited.connect(func(b: Node3D) -> void: if b.is_in_group("player"): _set_inside(false))
	_fade_dark = fade_dark


var _fade_dark: StandardMaterial3D


func _set_inside(v: bool) -> void:
	if v == _inside:
		return
	_inside = v
	if _fade_tw:
		_fade_tw.kill()
	_fade_tw = create_tween().set_parallel(true)
	var al := 0.15 if v else 1.0
	for m in [_fade_mat, _fade_dark]:
		if m:
			_fade_tw.tween_property(m, "albedo_color:a", al, 0.35)


func is_player_inside() -> bool:
	return _inside


func _band(y: float, hs: float, south_mat: Material) -> void:
	_vis(Vector3(size + 0.24, 0.3, 0.12), Vector3(0, y, -hs - 0.06), _dark)
	_vis(Vector3(size + 0.24, 0.3, 0.12), Vector3(0, y, hs + 0.06), south_mat)
	_vis(Vector3(0.12, 0.3, size + 0.24), Vector3(hs + 0.06, y, 0), _dark)
	_vis(Vector3(0.12, 0.3, size + 0.24), Vector3(-hs - 0.06, y, 0), _dark)


## Dốc từ `a` (chân, giữa dải) tới `b` (đỉnh): bậc đá nhìn thấy (cột đặc từ đất) + va chạm là tấm nghiêng liền
func _flight(a: Vector3, b: Vector3) -> void:
	var hz := Vector3(b.x - a.x, 0, b.z - a.z)
	var run := hz.length()
	var rise := b.y - a.y
	var yaw := atan2(hz.x, hz.z)
	var n := maxi(4, int(ceil(run / 0.45)))
	for i in n:
		var sh := a.y + rise * float(i + 1) / n
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(STRIP, sh, run / n + 0.02)
		mi.mesh = bm
		mi.material_override = _stone
		var c := a + hz * (float(i) + 0.5) / n
		mi.position = Vector3(c.x, sh * 0.5, c.z)
		mi.rotation.y = yaw
		add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var slope := sqrt(run * run + rise * rise)
	bs.size = Vector3(STRIP, 0.3, slope)
	cs.shape = bs
	var ang := atan2(rise, run)
	cs.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -ang)
	var mid := (a + b) * 0.5
	cs.position = mid - cs.basis.y * 0.15
	add_child(cs)


func _landing(c: Vector3) -> void:
	_solid(Vector3(STRIP, c.y, STRIP), Vector3(c.x, c.y * 0.5, c.z), _stone)


func _solid(sz: Vector3, pos: Vector3, mat: Material) -> void:
	_vis(sz, pos, mat)
	_shape(sz, pos)


func _vis(sz: Vector3, pos: Vector3, mat: Material, skip := false) -> void:
	if skip:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _shape(sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	add_child(cs)
