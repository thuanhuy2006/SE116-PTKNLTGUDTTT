class_name SwampWaterPillarBuilder
extends RefCounted

## TRỤ ĐIỀU THỦY – gộp 2 cần nâng / hạ mực nước của một trạm thành một công trình đá có 2 chỗ tương tác:
## - Thân trụ đá tảng xám ấm xếp đều trên bệ 2 bậc, đầu trụ + bồn đỉnh; mặt nam (camera) có KHE THƯỚC NƯỚC khắc 3 vạch (Thấp / Vừa / Cao) + PHAO trượt chỉ mực nước;
##   phao ĐỔI MÀU theo mực (`LEVEL_COLORS`: Thấp nâu bùn · Vừa xanh lá · Cao xanh nước).
## - Bên ĐÔNG – DÂNG ▲ (`LeverUp`), bên TÂY – HẠ ▼ (`LeverDown`): cần gỗ cùng kiểu, mặt trước bệ đá của cần khắc nổi
##   mũi tên tô màu đá trầm (▲ xanh rêu lam, ▼ đất son). Cần ▼ nối thanh sắt vào nút gỗ bịt vòi xả đá ở chân trụ
##   (`Plug`), dưới vòi là máng xả đá chạy ra hồ.
## Cần gạt đổ VỀ PHÍA TRƯỚC (xoay quanh x) khi gạt – component `WaterPillar` + `WaterLever` (look "pillar") chạy hoạt
## cảnh. Chạy `tools/build_swamp_water_pillar.gd` (File → Run, headless được) → `assets/models/swamp/props/water_pillar.tscn`.
## Gốc = mặt đất giữa bệ; +z = nam (camera). 2 cần cách nhau ~4,3 m (không chém nhầm bên).

const OUT := "res://assets/models/swamp/props/water_pillar.tscn"
const TW := 0.8              ## nửa bề ngang thân trụ (x)
const TD := 0.6              ## nửa bề sâu thân trụ (z)
const TOP := 3.0             ## đỉnh thân (dưới đầu trụ)
const SLOT_W := 0.24         ## nửa bề rộng khe thước nước
const SLOT_Y0 := 0.95
const SLOT_Y1 := 2.6
const MARKS := [1.22, 1.78, 2.34]   ## vạch Thấp / Vừa / Cao
const LEVER_X := 2.0
const LEVER_SCALE := 1.25
const ARM_ROOT := Vector3(0, -0.25, 0.04)
const ARM_TIP := Vector3(0, 1.0, -0.16)
## góc gạt (rad, quanh x – đổ về trước)
const PULL := 0.95
## màu phao theo mực nước (như mắt van `WaterLever` color_level): Thấp nâu bùn · Vừa xanh lá · Cao xanh nước
const LEVEL_COLORS := [Color(0.62, 0.42, 0.24), Color(0.42, 0.66, 0.3), Color(0.3, 0.62, 0.95)]

static var _rng := RandomNumberGenerator.new()
## màu đá hiện hành (nhân với độ sáng từng viên)
static var _tint := Color(1.02, 1.0, 0.9)
const STONE := Color(1.02, 1.0, 0.9)   ## màu đá gốc (xám ấm, như bản 1)


static func build() -> Error:
	_rng.seed = 4410
	var root := Node3D.new()
	root.name = "WaterPillar"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# bệ 2 bậc (đá xám sẫm)
	_tint = STONE
	_slab_course(st, Vector2(4.8, 2.8), -0.5, 0.3, 0.42)
	_slab_course(st, Vector2(3.4, 2.0), 0.3, 0.6, 0.46)
	# thân trụ: đá ong
	_tint = STONE
	# thân trụ: hàng đá tảng đều, đá góc to hơn; mặt nam chừa khe thước nước
	var y := 0.6
	var row := 0
	while y < TOP - 0.05:
		var h := minf(0.42, TOP - y)
		_ring_course(st, y, h, row)
		y += h
		row += 1
	_tint = STONE
	# đầu trụ: hàng gờ nhô ra + bồn đá trên đỉnh (thành bồn 4 phía)
	_block(st, Vector3(0, TOP + 0.14, 0), Vector3(TW * 2 + 0.36, 0.28, TD * 2 + 0.36), 0.7, 0.36)
	for sz: float in [-1.0, 1.0]:
		_block(st, Vector3(0, TOP + 0.48, sz * (TD + 0.08)), Vector3(TW * 2 + 0.3, 0.4, 0.22), 0.9, 0.4)
	for sx: float in [-1.0, 1.0]:
		_block(st, Vector3(sx * (TW + 0.04), TOP + 0.48, 0), Vector3(0.22, 0.4, TD * 2 - 0.1), 0.9, 0.4)
	# 4 đá chóp ở 4 góc bồn
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_block(st, Vector3(sx * (TW + 0.04), TOP + 0.8, sz * (TD + 0.08)), Vector3(0.3, 0.26, 0.3), 1.0, 0.42)
	# khung khe thước nước: 2 trụ viền + mái đá trên khe + bậu dưới
	for sx: float in [-1.0, 1.0]:
		_block(st, Vector3(sx * (SLOT_W + 0.08), (SLOT_Y0 + SLOT_Y1) * 0.5, TD + 0.06), Vector3(0.14, SLOT_Y1 - SLOT_Y0, 0.12), 0.2, 0.5)
	_block(st, Vector3(0, SLOT_Y1 + 0.1, TD + 0.08), Vector3(SLOT_W * 2 + 0.5, 0.2, 0.18), 0.6, 0.5)
	_block(st, Vector3(0, SLOT_Y0 - 0.08, TD + 0.1), Vector3(SLOT_W * 2 + 0.5, 0.16, 0.22), 0.6, 0.5)
	# vạch khắc: gờ đá sáng 2 bên khe (vạch giữa dài hơn)
	_tint = STONE
	for i in MARKS.size():
		for sx: float in [-1.0, 1.0]:
			_block(st, Vector3(sx * (SLOT_W + 0.28), MARKS[i], TD + 0.04), Vector3(0.3 if i == 1 else 0.2, 0.06, 0.08), 0.0, 0.62)
	# mặt đá tròn trên khe (ổ bánh răng): đĩa 8 cạnh + vành
	_tint = STONE
	# vòi xả đá chân trụ phía tây (miệng vuông nhô ra) + máng xả đá chạy về hồ (bắc)
	_block(st, Vector3(-TW - 0.22, 1.0, 0.0), Vector3(0.5, 0.18, 0.56), 0.5, 0.42)
	_block(st, Vector3(-TW - 0.22, 1.42, 0.0), Vector3(0.5, 0.18, 0.56), 0.8, 0.42)
	for sz: float in [-1.0, 1.0]:
		_block(st, Vector3(-TW - 0.22, 1.21, sz * 0.22), Vector3(0.5, 0.26, 0.12), 0.4, 0.42)
	# máng xả: 2 thành đá thấp + đáy, từ chân vòi (x −1,3) chạy tới mép bệ rồi ra phía bắc
	for k in 4:
		var z0 := 0.0 - k * 0.55
		for sx: float in [-0.32, 0.32]:
			_block(st, Vector3(-1.45 + sx, 0.78, z0), Vector3(0.14, 0.3, 0.52), 0.6, 0.4)
	st.generate_normals()
	_add(root, "Stones", st.commit(), load("res://assets/models/jungle/rock/rock_moss_material.tres"))
	# lòng khe thước nước + lòng vòi xả: tối
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.08, 0.06)
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ds := SurfaceTool.new()
	ds.begin(Mesh.PRIMITIVE_TRIANGLES)
	SwampCulvertBuilder._quad(ds, Vector3(-SLOT_W, SLOT_Y0, TD - 0.02), Vector3(SLOT_W, SLOT_Y0, TD - 0.02), Vector3(SLOT_W, SLOT_Y1, TD - 0.02), Vector3(-SLOT_W, SLOT_Y1, TD - 0.02))
	SwampCulvertBuilder._quad(ds, Vector3(-TW - 0.46, 1.08, -0.17), Vector3(-TW - 0.46, 1.08, 0.17), Vector3(-TW - 0.46, 1.34, 0.17), Vector3(-TW - 0.46, 1.34, -0.17))
	ds.generate_normals()
	_add(root, "Dark", ds.commit(), dark)
	var wood := SwampCulvertBuilder._wood()
	# 2 cần gạt cùng kiểu, đầu cần gắn bảng gỗ hình mũi tên sơn màu (▲ dâng xanh nước – bên đông, ▼ hạ nâu bùn – bên tây;
	# cùng bảng màu với phao thước nước)
	_lever(root, "LeverUp", Vector3(LEVER_X, 0.6, 0.3), 1, wood)
	_lever(root, "LeverDown", Vector3(-LEVER_X, 0.6, 0.3), -1, wood)
	# nút bịt vòi xả (gỗ) + thanh sắt nối cần ▼
	var plug := MeshInstance3D.new()
	plug.name = "Plug"
	var pc := CylinderMesh.new()
	pc.top_radius = 0.16
	pc.bottom_radius = 0.19
	pc.height = 0.26
	pc.radial_segments = 8
	plug.mesh = pc
	plug.material_override = wood
	plug.rotation.z = PI * 0.5
	plug.position = Vector3(-TW - 0.5, 1.21, 0.0)
	root.add_child(plug)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.19, 0.18)
	iron.metallic = 0.5
	iron.roughness = 0.6
	var is_ := SurfaceTool.new()
	is_.begin(Mesh.PRIMITIVE_TRIANGLES)
	SwampCulvertBuilder._beam(is_, Vector3(-TW - 0.62, 1.21, 0.0), Vector3(-LEVER_X, 0.6 + 0.72 * LEVER_SCALE, 0.3), 0.035, 5)
	is_.generate_normals()
	_add(root, "Rod", is_.commit(), iron)
	# phao thước nước (gỗ son đỏ, đai sắt) – script đặt y theo mực nước
	var fl := Node3D.new()
	fl.name = "Float"
	fl.position = Vector3(0, MARKS[1], TD + 0.04)
	root.add_child(fl)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = LEVEL_COLORS[1]
	fm.roughness = 0.8
	fm.emission_enabled = true
	fm.emission = LEVEL_COLORS[1]
	fm.emission_energy_multiplier = 0.35
	var fmi := MeshInstance3D.new()
	var fcm := CylinderMesh.new()
	fcm.top_radius = 0.17
	fcm.bottom_radius = 0.17
	fcm.height = 0.16
	fcm.radial_segments = 12
	fmi.mesh = fcm
	fmi.material_override = fm
	fmi.name = "Body"
	fmi.rotation.x = PI * 0.5
	fl.add_child(fmi)
	var band := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.inner_radius = 0.15
	bt.outer_radius = 0.19
	band.mesh = bt
	band.material_override = iron
	band.rotation.x = PI * 0.5
	fl.add_child(band)
	# mặt nước: bồn đỉnh trụ, lòng máng dẫn, máng xả
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.24, 0.32, 0.24, 0.88)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.1
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	SwampCulvertBuilder._quad(ws, Vector3(-TW + 0.1, TOP + 0.55, TD - 0.05), Vector3(TW - 0.1, TOP + 0.55, TD - 0.05), Vector3(TW - 0.1, TOP + 0.55, -TD + 0.05), Vector3(-TW + 0.1, TOP + 0.55, -TD + 0.05))
	SwampCulvertBuilder._quad(ws, Vector3(-1.72, 0.7, 0.25), Vector3(-1.18, 0.7, 0.25), Vector3(-1.18, 0.7, -1.95), Vector3(-1.72, 0.7, -1.95))
	ws.generate_normals()
	_add(root, "Water", ws.commit(), wm)
	_own(root, root)
	var pk := PackedScene.new()
	pk.pack(root)
	var err := ResourceSaver.save(pk, OUT)
	root.free()
	print("Trụ điều thủy: ", OUT, " ", err)
	return err


## đá tảng: hộp vát góc nhẹ, mặt trước phồng ít (đá đẽo – đều hơn đá hộc), màu xám đá sẫm hơn đá cống
static func _block(st: SurfaceTool, c: Vector3, size: Vector3, moss: float, shade := 0.42) -> void:
	var h := size * 0.5
	var g := shade * _rng.randf_range(0.9, 1.1)
	st.set_color(Color(g * _tint.r, g * _tint.g, g * _tint.b, moss * _rng.randf_range(0.7, 1.0)))
	var p: Array[Vector3] = []
	for i in 8:
		var s := Vector3(-1 if i & 1 == 0 else 1, -1 if i & 2 == 0 else 1, -1 if i & 4 == 0 else 1)
		var cut := minf(0.04, minf(h.x, h.y) * 0.3)
		p.append(c + Vector3(s.x * (h.x - _rng.randf_range(0.0, cut)), s.y * (h.y - _rng.randf_range(0.0, cut)), s.z * h.z))
	SwampCulvertBuilder._quad(st, p[0], p[1], p[3], p[2])
	SwampCulvertBuilder._quad(st, p[5], p[4], p[6], p[7])
	SwampCulvertBuilder._quad(st, p[1], p[5], p[7], p[3])
	SwampCulvertBuilder._quad(st, p[4], p[0], p[2], p[6])
	SwampCulvertBuilder._quad(st, p[2], p[3], p[7], p[6])
	SwampCulvertBuilder._quad(st, p[4], p[5], p[1], p[0])


## một hàng đá quanh thân trụ (4 mặt), xen kẽ mạch; mặt nam bỏ chỗ khe thước nước
static func _ring_course(st: SurfaceTool, y: float, h: float, row: int) -> void:
	var off := 0.22 if row % 2 else 0.0
	for face in 4:
		var along := TW * 2 if face < 2 else TD * 2
		var u := -along * 0.5 - off
		while u < along * 0.5 - 0.05:
			var w := _rng.randf_range(0.48, 0.72)
			var u0 := maxf(u, -along * 0.5)
			var u1 := minf(u + w, along * 0.5)
			var c := (u0 + u1) * 0.5
			if u1 - u0 > 0.1:
				match face:
					0:
						# mặt nam: chừa khe
						if not (c > -SLOT_W - 0.15 and c < SLOT_W + 0.15 and y + h > SLOT_Y0 and y < SLOT_Y1):
							_block(st, Vector3(c, y + h * 0.5, TD - 0.1), Vector3(u1 - u0 - 0.03, h - 0.03, 0.2), 0.3)
						else:
							for sx: float in [-1.0, 1.0]:
								var e0 := maxf(u0, -along * 0.5) if sx < 0 else SLOT_W + 0.15
								var e1 := -SLOT_W - 0.15 if sx < 0 else u1
								if e1 - e0 > 0.08:
									_block(st, Vector3((e0 + e1) * 0.5, y + h * 0.5, TD - 0.1), Vector3(e1 - e0 - 0.03, h - 0.03, 0.2), 0.3)
					1:
						_block(st, Vector3(c, y + h * 0.5, -TD + 0.1), Vector3(u1 - u0 - 0.03, h - 0.03, 0.2), 0.3)
					2:
						_block(st, Vector3(TW - 0.1, y + h * 0.5, c), Vector3(0.2, h - 0.03, u1 - u0 - 0.03), 0.3)
					_:
						_block(st, Vector3(-TW + 0.1, y + h * 0.5, c), Vector3(0.2, h - 0.03, u1 - u0 - 0.03), 0.3)
			u += w


## một bậc bệ: viền đá tảng quanh chu vi + lõi
static func _slab_course(st: SurfaceTool, size: Vector2, y0: float, y1: float, shade: float) -> void:
	var x := -size.x * 0.5
	while x < size.x * 0.5 - 0.05:
		var w := minf(_rng.randf_range(0.6, 0.9), size.x * 0.5 - x)
		var z := -size.y * 0.5
		while z < size.y * 0.5 - 0.05:
			var d := minf(_rng.randf_range(0.6, 0.9), size.y * 0.5 - z)
			_block(st, Vector3(x + w * 0.5, (y0 + y1) * 0.5, z + d * 0.5), Vector3(w - 0.03, y1 - y0, d - 0.03), 0.8, shade)
			z += d
		x += w


## cần gạt: bệ đá (mặt trước khắc nổi mũi tên ▲ / ▼ tô màu đá trầm, viền rãnh sẫm) + trụ bản lề gỗ + tay đòn xiên lên
## ra ngoài. Cả cụm phóng LEVER_SCALE. Node `nm` = pivot bản lề (xoay quanh z khi gạt).
static func _lever(root: Node3D, nm: String, base: Vector3, dir: int, wood: Material) -> void:
	var rig := Node3D.new()
	rig.name = nm + "Rig"
	rig.position = base
	rig.scale = Vector3.ONE * LEVER_SCALE
	root.add_child(rig)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(st, Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7), 0.5)
	st.generate_normals()
	_add(rig, "Base", st.commit(), load("res://assets/models/jungle/rock/rock_moss_material.tres"), nm)
	var piv := Node3D.new()
	piv.name = nm
	piv.position = Vector3(0, 0.72, 0)
	rig.add_child(piv)
	# tay đòn ngắn (~1,3 m thật) dựng gần thẳng, ngả nhẹ về sau; đai sắt + núm cầm ở đầu. Bản lề nằm ngang theo x:
	# gạt = xoay pivot quanh x (+) → cần đổ VỀ PHÍA TRƯỚC (về phía camera / người chơi)
	var tip := ARM_TIP
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	SwampCulvertBuilder._beam(ws, Vector3(-0.26, 0, 0), Vector3(0.26, 0, 0), 0.13, 8)
	SwampCulvertBuilder._beam(ws, ARM_ROOT, tip, 0.09, 6)
	SwampCulvertBuilder._beam(ws, tip, tip + (tip - ARM_ROOT).normalized() * 0.16, 0.12, 8)
	ws.generate_normals()
	_add(piv, "Arm", ws.commit(), wood, nm)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.19, 0.18)
	iron.metallic = 0.5
	iron.roughness = 0.6
	var bs := SurfaceTool.new()
	bs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dn := (tip - ARM_ROOT).normalized()
	for t: float in [0.35, 0.85]:
		var c := ARM_ROOT.lerp(tip, t)
		SwampCulvertBuilder._beam(bs, c - dn * 0.04, c + dn * 0.04, 0.105, 8)
	bs.generate_normals()
	_add(piv, "Bands", bs.commit(), iron, nm)
	# phiến đá nghiêng (như mặt bàn đọc) gắn trước bệ, ngả 50° – camera trên cao nhìn thẳng vào mặt phiến
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-50.0))
	var pc := Vector3(0, 0.5, 0.5)
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(ps, Vector3(0, 0.22, 0.47), Vector3(0.72, 0.44, 0.3), 0.4)
	ps.generate_normals()
	_add(rig, "Lectern", ps.commit(), load("res://assets/models/jungle/rock/rock_moss_material.tres"), nm)
	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(sst, Vector3.ZERO, Vector3(0.74, 0.64, 0.1), 0.9, 0.5)
	sst.generate_normals()
	_add(rig, "Plate", sst.commit(), load("res://assets/models/jungle/rock/rock_moss_material.tres"), nm)
	(rig.get_node("Plate") as Node3D).transform = Transform3D(tilt, pc)
	# hoa văn chỉ hướng: 3 chữ V lồng nhau (▲ hướng lên / ▼ hướng xuống) KHẮC CHÌM – rãnh sẫm sát mặt phiến, lòng rãnh
	# KHẢM ĐÁ MÀU: ▲ ngọc rêu (màu nước), ▼ đá ong (màu đất) – vân đá thật, không phát sáng
	var rb := Basis(Vector3.BACK, 0.0 if dir > 0 else PI)
	var groove := StandardMaterial3D.new()
	groove.albedo_color = Color(0.09, 0.09, 0.07)
	groove.roughness = 1.0
	var gm := MeshInstance3D.new()
	gm.name = "ArrowGroove"
	gm.mesh = _chevrons(0.035, 0.004)
	gm.material_override = groove
	gm.transform = Transform3D(tilt * rb, pc + tilt * Vector3(0, 0, 0.051))
	rig.add_child(gm)
	var ar := MeshInstance3D.new()
	ar.name = "Arrow"
	ar.mesh = _chevrons(0.0, 0.004)
	ar.material_override = _inlay(dir)
	ar.transform = Transform3D(tilt * rb, pc + tilt * Vector3(0, 0, 0.054))
	rig.add_child(ar)


## vật liệu đá khảm: ▲ ngọc rêu (đá vách đầm tô xanh ngọc, hơi bóng), ▼ đá ong (đá vách tô đỏ đất)
static func _inlay(dir: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if dir > 0:
		m.albedo_texture = load("res://assets/textures/swamp/swamp_rock.jpg")
		m.albedo_color = Color(0.62, 0.95, 0.95)
		m.roughness = 0.55
		m.uv1_scale = Vector3.ONE * 1.4
	else:
		m.albedo_texture = load("res://assets/textures/cliff_rock.png")
		m.albedo_color = Color(1.05, 0.72, 0.5)
		m.roughness = 0.95
		m.uv1_scale = Vector3.ONE * 1.2
	m.uv1_triplanar = true
	return m


## 3 chữ V lồng nhau (đỉnh hướng +y), nở thêm `grow` (viền rãnh), dày `th`, mặt +z
static func _chevrons(grow: float, th: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var y := -0.2 + k * 0.13
		var w := 0.24 + grow
		var h := 0.14 + grow * 0.6
		var t := 0.06 + grow * 1.6
		var yb := y - grow * 0.5
		var pts := PackedVector2Array([Vector2(0, yb + h), Vector2(w, yb), Vector2(w - t * 1.1, yb), Vector2(0, yb + h - t),
			Vector2(-w + t * 1.1, yb), Vector2(-w, yb)])
		var tri := Geometry2D.triangulate_polygon(pts)
		for i in range(0, tri.size(), 3):
			for kk in [tri[i], tri[i + 2], tri[i + 1]]:
				st.add_vertex(Vector3(pts[kk].x, pts[kk].y, th))
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			SwampCulvertBuilder._quad(st, Vector3(a.x, a.y, th), Vector3(b.x, b.y, th), Vector3(b.x, b.y, -th), Vector3(a.x, a.y, -th))
	st.generate_normals()
	return st.commit()


static func _add(parent: Node3D, nm: String, mesh: Mesh, mat: Material, prefix := "") -> void:
	# tên file mesh kèm tiền tố (2 cần cùng tên node con – không ghi đè mesh của nhau)
	var path := OUT.get_base_dir() + "/water_pillar_" + (prefix.to_lower() + "_" if prefix != "" else "") + nm.to_lower() + ".res"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	mesh.take_over_path(path)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
