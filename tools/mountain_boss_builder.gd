class_name MountainBossBuilder
extends RefCounted

## Dựng màn boss Núi – Rồng Đỏ ra `OUTPUT`: đỉnh tháp trên núi đen giữa hồ dung nham.
## - Sàn tròn lát đá bán kính `FLOOR_R` (tâm gốc tọa độ, mặt sàn y = 0), vài dòng dung nham NỔI trên mặt đá (LavaFlow).
## - Cầu thang phía nam đi lên sàn; Foxy xuất hiện ở bậc đầu (dưới cùng) cạnh checkpoint (`Checkpoint_Stairs`).
## - Tường vô hình quanh mép sàn + 2 bên cầu thang (chỉ bị gió của rồng thổi văng mới rời sàn – controller xử lý).
## - Núi đen bao quanh (phía bắc cao, phía nam thấp để không che Foxy), hồ dung nham sâu bên dưới.
## - Rồng Đỏ (`RedDragonBoss`) + `MountainBossController` (cắt cảnh, camera, đá chắn, thua / thắng).
## Chạy tools/build_mountain_boss.gd (File → Run) – GHI ĐÈ scene.

const OUTPUT := "res://levels/mountain/mountain_boss.tscn"
const PLAYER_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const S_HUD_HOST := "res://ui/hud/hud_host.gd"
const S_LEVEL := "res://scripts/level.gd"
const S_CONTROLLER := "res://levels/mountain/mountain_boss_controller.gd"
const CHECKPOINT_SCENE := "res://assets/models/checkpoint/checkpoint.tscn"
const BASALT_SCENE := "res://entities/objects/mountain/basalt_column_cluster.tscn"
const BOULDER_SCENE := "res://entities/objects/mountain/mountain_slate_boulder.tscn"
const TEX := "res://assets/textures/mountain/"

const FLOOR_R := 45.0
const STEP_COUNT := 8
const STEP_RISE := 0.5
const STEP_DEPTH := 1.6
const STAIR_W := 6.0
const LAND_POINT := Vector3(0, 0, -12)
const EMERGE_POINT := Vector3(0, 0, -54)
## Dòng dung nham: [điểm…], rộng (toạ độ theo sân cũ bán kính 30 – nhân LAVA_SCALE theo sân hiện tại)
const LAVA_SCALE := 1.5
const LAVA := [
	[[Vector3(-25, 0, -6), Vector3(-20, 0, -1), Vector3(-18, 0, 5), Vector3(-21, 0, 11)], 2.2],
	[[Vector3(23, 0, -12), Vector3(19, 0, -6), Vector3(20, 0, 1), Vector3(16, 0, 7)], 2.2],
	[[Vector3(7, 0, -26), Vector3(11, 0, -21), Vector3(9, 0, -16)], 1.8],
	[[Vector3(-12, 0, 20), Vector3(-8, 0, 23), Vector3(-9, 0, 26)], 1.6],
	[[Vector3(-4, 0, -27), Vector3(-8, 0, -22), Vector3(-6, 0, -17)], 1.6],
	[[Vector3(16, 0, 18), Vector3(12, 0, 21), Vector3(14, 0, 25)], 1.6],
]
## Thác dung nham chảy từ mép sàn xuống thân tháp: góc (độ, 90 = nam – tránh cầu thang), rộng
const LAVA_FALLS := [[20.0, 3.0], [55.0, 2.2], [130.0, 2.6], [160.0, 2.0], [200.0, 3.2], [235.0, 2.4],
	[262.0, 3.6], [290.0, 2.6], [320.0, 3.0], [345.0, 2.2]]

var _root: Node3D
var _rng := RandomNumberGenerator.new()
var _floor_mat: StandardMaterial3D
var _rock_mat: StandardMaterial3D


func build(output := OUTPUT) -> Error:
	_rng.seed = 2611
	_root = Node3D.new()
	_root.name = "MountainBoss"
	_root.set_script(load(S_LEVEL))
	_make_materials()
	_build_environment()
	_build_floor()
	_build_stairs()
	_build_walls()
	_build_backdrop()
	var gp := _group(_root, "Gameplay")
	# dung nham nổi trên sàn
	var lava_g := _group(gp, "Lava")
	var i := 0
	for L in LAVA:
		var lf := LavaFlow.new()
		lf.name = "LavaFlow%d" % i
		var pts := PackedVector3Array()
		for v: Vector3 in L[0]:
			pts.append(v * LAVA_SCALE)
		lf.points = pts
		lf.width = float(L[1]) * 1.2
		_add(lava_g, lf)
		i += 1
	var rocks := _group(gp, "Rocks")
	# Rồng
	var boss := RedDragonBoss.new()
	boss.name = "RedDragon"
	boss.position = LAND_POINT
	boss.rotation.y = PI   # đầu (−Z) quay về phía nam – nhìn Foxy
	boss.arena_center = Vector3.ZERO
	boss.arena_radius = FLOOR_R - 10.0
	_add(gp, boss)
	# HUD
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var game_hud: Control = load(HUD_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)
	var host := Node.new()
	host.name = "HudHost"
	host.set_script(load(S_HUD_HOST))
	host.set("hud", game_hud)
	_add(_root, host)
	# vùng vào trận: lõi sàn (đi lên hết cầu thang vài bước)
	var trig := Area3D.new()
	trig.name = "ArenaTrigger"
	trig.collision_layer = 0
	trig.collision_mask = 1 | 2
	trig.monitorable = false
	var tcs := CollisionShape3D.new()
	tcs.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = FLOOR_R - 3.0
	cyl.height = 6.0
	tcs.shape = cyl
	trig.add_child(tcs)
	trig.position = Vector3(0, 3, 0)
	_add(gp, trig)
	# Người chơi: bậc đầu (dưới cùng) cầu thang phía nam
	var bottom_z := FLOOR_R + STEP_COUNT * STEP_DEPTH
	var bottom_y := -STEP_COUNT * STEP_RISE
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = Vector3(0, bottom_y + 0.3, bottom_z + 1.5)
	_add(gp, spawn)
	var cp_ps := load(CHECKPOINT_SCENE) as PackedScene
	if cp_ps:
		var cp: Node3D = cp_ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		cp.name = "Checkpoint_Stairs"
		cp.position = Vector3(2.4, bottom_y, bottom_z + 2.2)
		_add(gp, cp)
	var player: Node3D = load(PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.rotation.y = 0.0
	player.set("max_health", 100)
	player.set("show_passive_hud", false)
	_add(_root, player)
	_root.set("player", player)
	_root.set("spawn_point", spawn)
	host.set("player", player)
	# thua do controller xử lý (về checkpoint cầu thang, đánh lại), không về Menu
	_root.set("death_handled_externally", true)
	# màn boss thuộc map Núi: thoát giữa trận thì vào lại ở checkpoint gần nhất của map
	_root.set("restart_on_death", true)
	_root.set("restart_scene", "res://levels/mountain/mountain_region.tscn")
	# đèn chỉ chiếu đồ đạc / Foxy / rồng; sàn bỏ qua các đèn dung nham nằm dưới nó (Level, FlashLight – 12/2026)
	_root.set("flash_lights_marked", true)
	_root.set("room_lit", true)
	_root.set("flash_only", [NodePath("Arena/ArenaFloor")] as Array[NodePath])
	_root.set("complete_message", "Hoàn thành khu Núi! Bốn vùng đất đã bình yên trở lại.")
	_root.set("bounds_min_y", -60.0)
	# Controller
	var ctl := Node3D.new()
	ctl.name = "BossController"
	ctl.set_script(load(S_CONTROLLER))
	_add(_root, ctl)
	ctl.set("boss_path", ctl.get_path_to(boss))
	ctl.set("hud_path", ctl.get_path_to(game_hud))
	ctl.set("arena_trigger_path", ctl.get_path_to(trig))
	ctl.set("rocks_parent_path", ctl.get_path_to(rocks))
	ctl.set("emerge_point", EMERGE_POINT)
	ctl.set("land_point", LAND_POINT)
	ctl.set("floor_radius", FLOOR_R)
	ctl.set("stair_width", STAIR_W)
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng ", output)
	return OK


# ------------------------------------------------------------------ vật liệu

func _make_materials() -> void:
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.resource_name = "BossFloorStone"
	_floor_mat.albedo_texture = load(TEX + "stone_floor_albedo.png")
	_floor_mat.albedo_color = Color(0.55, 0.52, 0.52)
	_floor_mat.normal_enabled = true
	_floor_mat.normal_texture = load(TEX + "stone_floor_normal.png")
	_floor_mat.roughness_texture = load(TEX + "stone_floor_roughness.png")
	_floor_mat.uv1_triplanar = true
	_floor_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.resource_name = "BossBlackRock"
	_rock_mat.albedo_texture = load(TEX + "cliff_rock_albedo.png")
	_rock_mat.albedo_color = Color(0.22, 0.2, 0.21)
	_rock_mat.normal_enabled = true
	_rock_mat.normal_texture = load(TEX + "cliff_rock_normal.png")
	_rock_mat.roughness = 0.95
	_rock_mat.uv1_triplanar = true
	_rock_mat.uv1_scale = Vector3(0.06, 0.06, 0.06)


# ------------------------------------------------------------------ sàn, tháp, cầu thang

func _build_floor() -> void:
	var g := _group(_root, "Arena")
	var body := StaticBody3D.new()
	body.name = "ArenaFloor"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(g, body)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = FLOOR_R + 0.5
	cyl.height = 4.0
	cs.shape = cyl
	cs.position.y = -2.0
	body.add_child(cs)
	cs.owner = _root
	var top := MeshInstance3D.new()
	top.name = "FloorMesh"
	var cm := CylinderMesh.new()
	cm.top_radius = FLOOR_R + 0.5
	cm.bottom_radius = FLOOR_R + 0.5
	cm.height = 4.0
	cm.radial_segments = 96
	top.mesh = cm
	top.material_override = _floor_mat
	top.position.y = -2.0
	_add(body, top)
	# thân tháp đá đen bên dưới sàn
	var tower := MeshInstance3D.new()
	tower.name = "TowerBody"
	var tm := CylinderMesh.new()
	tm.top_radius = FLOOR_R + 1.2
	tm.bottom_radius = FLOOR_R + 9.0
	tm.height = 70.0
	tm.radial_segments = 48
	tower.mesh = tm
	tower.material_override = _rock_mat
	tower.position.y = -4.0 - 35.0
	_add(g, tower)
	# gờ viền sàn: cột bazan THẤP quanh nửa bắc (nửa nam: đá mọc lên khi vào trận – MountainBossController)
	var basalt := load(BASALT_SCENE) as PackedScene
	if basalt:
		for k in 30:
			var a := PI + PI * float(k) / 29.0   # nửa bắc: từ tây (π) qua bắc (3π/2) tới đông (2π)
			var r := FLOOR_R + 1.6 + _rng.randf_range(0.0, 1.5)
			var b: Node3D = basalt.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			b.name = "RimBasalt%02d" % k
			b.position = Vector3(cos(a) * r, -0.3, sin(a) * r)
			b.rotation.y = _rng.randf() * TAU
			var s := _rng.randf_range(1.2, 1.8)
			b.scale = Vector3(s, s * _rng.randf_range(0.5, 0.9), s)
			_add(g, b)
	_build_lava_falls(g)


## Thác dung nham: dải phát sáng chạy xuống thân tháp (shader cuộn UV theo thời gian), chân thác có đèn đỏ
func _build_lava_falls(g: Node3D) -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform float speed = 0.35;
uniform float energy = 2.6;
void fragment() {
	vec2 uv = UV * vec2(1.0, 6.0) + vec2(0.0, -TIME * speed);
	vec3 c = texture(tex, uv).rgb * tint.rgb;
	float edge = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	ALBEDO = c * energy * (0.55 + 0.45 * edge);
	EMISSION = c * energy;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tex", load(TEX + "lava_rocks_albedo.png"))
	# thân tháp: côn từ bán kính FLOOR_R+1.2 (y −4) xuống FLOOR_R+9 (y −74)
	var top_r := FLOOR_R + 1.2
	var bot_r := FLOOR_R + 9.0
	var length := 60.0
	var slope := atan2(bot_r - top_r, 70.0)
	var i := 0
	for F in LAVA_FALLS:
		var a := deg_to_rad(float(F[0]))
		var w := float(F[1])
		var dir := Vector3(cos(a), 0, sin(a))
		var mi := MeshInstance3D.new()
		mi.name = "LavaFall%02d" % i
		var qm := QuadMesh.new()
		qm.size = Vector2(w, length)
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# mặt quad hướng ra ngoài, nghiêng theo thân tháp; tâm ở nửa chiều dài phía dưới mép sàn
		var down := (Vector3.DOWN * cos(slope) + dir * sin(slope)).normalized()
		var center := dir * (top_r + 0.15) + Vector3.UP * -0.2 + down * length * 0.5
		var x_axis := Vector3.UP.cross(dir).normalized()
		var y_axis := -down
		var z_axis := x_axis.cross(y_axis).normalized()
		mi.transform = Transform3D(Basis(x_axis, y_axis, z_axis), center)
		_add(g, mi)
		# vũng sáng ở mép sàn (nguồn thác) – dải LavaFlow ngắn chạy ra mép
		var src := LavaFlow.new()
		src.name = "LavaFallSource%02d" % i
		src.points = PackedVector3Array([dir * (FLOOR_R - 5.0), dir * (FLOOR_R - 2.5) + x_axis * 0.6, dir * (FLOOR_R + 0.4)])
		src.width = w * 0.8
		_add(g, src)
		var l := OmniLight3D.new()
		l.name = "LavaFallGlow%02d" % i
		l.light_color = Color(1.0, 0.4, 0.1)
		l.light_energy = 1.6
		l.omni_range = 14.0
		l.position = dir * (top_r + 3.0) + Vector3.DOWN * 8.0
		_add(g, l)
		i += 1


func _build_stairs() -> void:
	var g := _group(_root, "Stairs")
	var body := StaticBody3D.new()
	body.name = "StairsBody"
	body.collision_layer = 1
	_add(g, body)
	# va chạm: 1 dốc trơn phủ các bậc (Foxy không bước được bậc 0,5 m) + chiếu nghỉ phẳng
	var z_top := FLOOR_R - 0.5
	var z_bot := FLOOR_R - 0.5 + STEP_DEPTH * STEP_COUNT
	var y_bot := -STEP_RISE * STEP_COUNT
	var ramp_vec := Vector3(0, y_bot - 0.0, z_bot - z_top)
	var ramp := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(STAIR_W, 0.6, ramp_vec.length())
	ramp.shape = rb
	var pitch := atan2(-ramp_vec.y, ramp_vec.z)   # nghiêng xuống về phía nam
	ramp.transform = Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(0, y_bot * 0.5 - 0.3, (z_top + z_bot) * 0.5))
	body.add_child(ramp)
	ramp.owner = _root
	var landing := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(STAIR_W + 4.0, 2.0, 6.0)
	landing.shape = lb
	landing.position = Vector3(0, y_bot - 1.0, z_bot + 3.0)
	body.add_child(landing)
	landing.owner = _root
	for i in STEP_COUNT + 1:
		# bậc i: i = 0 sát sàn (cao nhất); bậc cuối = chiếu nghỉ rộng nơi Foxy xuất hiện
		var top_y := -STEP_RISE * float(mini(i + 1, STEP_COUNT))
		var depth := STEP_DEPTH if i < STEP_COUNT else 6.0
		var z0 := FLOOR_R - 0.5 + STEP_DEPTH * float(i)
		var size := Vector3(STAIR_W + (0.0 if i < STEP_COUNT else 4.0), 6.0, depth)
		var center := Vector3(0, top_y - 3.0, z0 + depth * 0.5)
		var mi := MeshInstance3D.new()
		mi.name = "Step%02d" % i
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = _floor_mat
		mi.position = center
		_add(body, mi)
	_build_stair_rocks(g)


## Vách đá hai bên cầu thang + sau chiếu nghỉ (có sẵn từ đầu – lối lên như đường mòn trên núi)
func _build_stair_rocks(g: Node3D) -> void:
	var basalt := load(BASALT_SCENE) as PackedScene
	var boulder := load(BOULDER_SCENE) as PackedScene
	if basalt == null:
		return
	var z0 := FLOOR_R + 0.5
	var z_land := FLOOR_R - 0.5 + STEP_DEPTH * STEP_COUNT
	var z_end := z_land + 6.0
	var k := 0
	for sx in [-1.0, 1.0]:
		var z := z0
		while z <= z_end + 0.5:
			# mặt bậc tại z (dốc xuống về phía nam)
			var step_i := clampi(int((z - (FLOOR_R - 0.5)) / STEP_DEPTH), 0, STEP_COUNT)
			var top_y := -STEP_RISE * float(mini(step_i + 1, STEP_COUNT))
			var hw := (STAIR_W + (4.0 if z > z_land else 0.0)) * 0.5
			var b: Node3D = basalt.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			b.name = "StairRock%02d" % k
			var s := _rng.randf_range(1.0, 1.45)
			b.scale = Vector3(s, s * _rng.randf_range(0.8, 1.4), s)
			b.position = Vector3(sx * (hw + 1.4 + _rng.randf_range(0.0, 0.8)), top_y - 2.5, z)
			b.rotation.y = _rng.randf() * TAU
			_add(g, b)
			k += 1
			# tảng đá lớn thấp hơn, chìa ra ngoài – cảm giác vách núi
			if boulder and _rng.randf() < 0.6:
				var bo: Node3D = boulder.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
				bo.name = "StairBoulder%02d" % k
				var bs := _rng.randf_range(1.6, 2.6)
				bo.scale = Vector3.ONE * bs
				bo.position = Vector3(sx * (hw + 4.0 + _rng.randf_range(0.0, 1.5)), top_y - 3.5, z + _rng.randf_range(-1.0, 1.0))
				bo.rotation.y = _rng.randf() * TAU
				_add(g, bo)
			z += _rng.randf_range(2.2, 3.0)
	# sau chiếu nghỉ
	var x := -(STAIR_W * 0.5 + 3.0)
	while x <= STAIR_W * 0.5 + 3.0:
		var b2: Node3D = basalt.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		b2.name = "StairRock%02d" % k
		var s2 := _rng.randf_range(1.0, 1.4)
		b2.scale = Vector3(s2, s2 * _rng.randf_range(0.7, 1.2), s2)
		b2.position = Vector3(x, -STEP_RISE * STEP_COUNT - 2.5, z_end + 1.2 + _rng.randf_range(0.0, 0.8))
		b2.rotation.y = _rng.randf() * TAU
		_add(g, b2)
		k += 1
		x += _rng.randf_range(2.4, 3.0)


## Mép sàn + 2 bên cầu thang + cuối chiếu nghỉ: hộp va chạm cao 8 m, không hình
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "InvisibleWalls"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(_root, body)
	var n := 72
	for k in n:
		var a0 := TAU * float(k) / n
		var a1 := TAU * float(k + 1) / n
		var p0 := Vector3(cos(a0), 0, sin(a0)) * (FLOOR_R + 0.3)
		var p1 := Vector3(cos(a1), 0, sin(a1)) * (FLOOR_R + 0.3)
		var mid := (p0 + p1) * 0.5
		if absf(mid.x) < STAIR_W * 0.5 + 0.3 and mid.z > 0.0:
			continue   # chừa lối cầu thang
		_wall_box(body, p0, p1, 0.0)
	var hw := STAIR_W * 0.5 + 0.3
	var end_z := FLOOR_R + STEP_COUNT * STEP_DEPTH + 6.0
	var low := -STEP_COUNT * STEP_RISE
	for sx in [-1.0, 1.0]:
		_wall_box(body, Vector3(hw * sx, 0, FLOOR_R - 1.0), Vector3(hw * sx, 0, FLOOR_R + STEP_COUNT * STEP_DEPTH), low)
		_wall_box(body, Vector3((hw + 2.0) * sx, 0, FLOOR_R + STEP_COUNT * STEP_DEPTH), Vector3((hw + 2.0) * sx, 0, end_z), low)
	_wall_box(body, Vector3(-hw - 2.0, 0, end_z), Vector3(hw + 2.0, 0, end_z), low)


func _wall_box(body: StaticBody3D, p0: Vector3, p1: Vector3, base_y: float) -> void:
	var d := p1 - p0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(d.length() + 0.4, 10.0, 0.6)
	cs.shape = bs
	var mid := (p0 + p1) * 0.5
	cs.transform = Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), mid + Vector3.UP * (base_y + 4.0))
	body.add_child(cs)
	cs.owner = _root


# ------------------------------------------------------------------ núi đen + hồ dung nham

func _build_backdrop() -> void:
	var g := _group(_root, "Backdrop")
	# núi nhọn: phía bắc cao và gần hơn, phía nam thấp và xa (camera nhìn từ nam)
	for k in 26:
		var a := _rng.randf() * TAU
		var north := -sin(a)   # 1 = bắc (−Z)
		var dist := _rng.randf_range(70.0, 130.0) + (1.0 - north) * 25.0
		var h := lerpf(25.0, 95.0, clampf(0.5 + north * 0.5, 0.0, 1.0)) * _rng.randf_range(0.7, 1.15)
		var peak := MeshInstance3D.new()
		peak.name = "Peak%02d" % k
		var cm := CylinderMesh.new()
		cm.top_radius = _rng.randf_range(0.5, 3.0)
		cm.bottom_radius = h * _rng.randf_range(0.45, 0.7)
		cm.height = h + 70.0
		cm.radial_segments = 7
		cm.rings = 2
		peak.mesh = cm
		peak.material_override = _rock_mat
		peak.position = Vector3(cos(a) * dist, -70.0 + (h + 70.0) * 0.5 - 4.0, sin(a) * dist)
		peak.rotation = Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08))
		peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(g, peak)
	# núi GẦN hai bên đông / tây sân (lấp khoảng trống hai bên), chừa hướng nam (cầu thang, camera) và bắc (rồng trồi lên)
	var near := 0
	for side in [0.0, PI]:
		for j in 5:
			var a2 := side + deg_to_rad(_rng.randf_range(-48.0, 48.0))
			var dist2 := _rng.randf_range(FLOOR_R + 32.0, FLOOR_R + 55.0)
			var h2 := _rng.randf_range(32.0, 70.0)
			var pk := MeshInstance3D.new()
			pk.name = "NearPeak%02d" % near
			var cm2 := CylinderMesh.new()
			cm2.top_radius = _rng.randf_range(0.6, 2.5)
			cm2.bottom_radius = (h2 + 70.0) * _rng.randf_range(0.28, 0.38)
			cm2.height = h2 + 70.0
			cm2.radial_segments = 7
			cm2.rings = 3
			pk.mesh = cm2
			pk.material_override = _rock_mat
			pk.position = Vector3(cos(a2) * dist2, -70.0 + (h2 + 70.0) * 0.5, sin(a2) * dist2)
			pk.rotation = Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf() * TAU, _rng.randf_range(-0.1, 0.1))
			pk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(g, pk)
			near += 1
	# hồ dung nham dưới chân tháp
	var lake := MeshInstance3D.new()
	lake.name = "LavaLake"
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	lake.mesh = pm
	var lm := StandardMaterial3D.new()
	var lt := load(TEX + "lava_rocks_albedo.png") as Texture2D
	lm.albedo_texture = lt
	lm.albedo_color = Color(1.0, 0.4, 0.1)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.35, 0.05)
	lm.emission_texture = lt
	lm.emission_energy_multiplier = 2.2
	lm.uv1_scale = Vector3(40, 40, 40)
	lake.material_override = lm
	lake.position.y = -62.0
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(g, lake)
	var glow := OmniLight3D.new()
	glow.name = "LavaGlow"
	glow.light_color = Color(1.0, 0.4, 0.12)
	glow.light_energy = 2.0
	glow.omni_range = 120.0
	glow.position = Vector3(0, -45, 0)
	_add(g, glow)


# ------------------------------------------------------------------ môi trường: trời tối đỏ, khói

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	# 2 tầng bóng (4 tầng tốn gấp đôi draw call)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.light_energy = 0.75
	sun.light_color = Color(1.0, 0.72, 0.55)
	sun.rotation_degrees = Vector3(-55, 25, 0)
	_add(env_root, sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.09, 0.06, 0.08)
	sky_mat.sky_horizon_color = Color(0.42, 0.16, 0.1)
	sky_mat.ground_horizon_color = Color(0.45, 0.18, 0.08)
	sky_mat.ground_bottom_color = Color(0.2, 0.06, 0.03)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.4, 0.38)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.35, 0.16, 0.12)
	env.fog_density = 0.6
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 200.0
	env.fog_sky_affect = 0.3
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.7
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)
	# tro bụi bay lơ lửng
	var ash := CPUParticles3D.new()
	ash.name = "Embers"
	ash.amount = 120
	ash.lifetime = 8.0
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(40, 2, 40)
	ash.direction = Vector3.UP
	ash.spread = 30.0
	ash.gravity = Vector3(0.4, 0.6, 0)
	ash.initial_velocity_min = 0.3
	ash.initial_velocity_max = 1.0
	var em := SphereMesh.new()
	em.radius = 0.06
	em.height = 0.12
	em.radial_segments = 6
	em.rings = 3
	ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var emat := StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.albedo_color = Color(1.0, 0.5, 0.15)
	emat.emission_enabled = true
	emat.emission = Color(1.0, 0.45, 0.1)
	emat.emission_energy_multiplier = 3.0
	em.material = emat
	ash.mesh = em
	ash.position = Vector3(0, -1, 0)
	_add(env_root, ash)


# ------------------------------------------------------------------ tiện ích

func _group(parent: Node, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_add(parent, g)
	return g


func _add(parent: Node, n: Node) -> void:
	parent.add_child(n)
	n.owner = _root
	_own(n)


func _own(n: Node) -> void:
	if n.scene_file_path != "":
		return
	for c in n.get_children():
		if c.owner == null:
			c.owner = _root
			_own(c)
