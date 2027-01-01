extends SceneTree
## Nướng hoạt ảnh vồ và bước xoay người của Nhân Sư thành clip xương: `sphinx_moves.res` cạnh model (AnimationLibrary: Pounce, Land, Rise, Turn, Fly).
## Chạy lại khi sửa `tools/build_sphinx_rig.gd` hoặc xuất lại model:
## godot --headless --path . --script res://tools/build_sphinx_moves.gd

const Rig := preload("res://tools/build_sphinx_rig.gd")
const DIR := "res://assets/models/enemies/desert/winged_sphinx/"
const FPS := 60.0
const TURN := 0.52            # một vòng nhấc đổi hai cặp chân chéo
const FLY := 0.46             # một nhịp vỗ cánh


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var m: Node3D = load(DIR + "winged_sphinx.glb").instantiate()
	root.add_child(m)
	var ap := m.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var sk := m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var base := str(ap.get_node(ap.root_node).get_path_to(sk))
	ap.active = false
	var rig := Rig.new(sk)
	var lib := AnimationLibrary.new()
	var pounce := _bake(rig, sk, base, Rig.END, func(t: float) -> void:
		rig.over = {}
		rig.pose(t))
	pounce.loop_mode = Animation.LOOP_LINEAR         # clip đang hòa ra mà chạy tới hết thì AnimationPlayer dừng cả clip mới
	lib.add_animation(&"Pounce", pounce)
	for n: StringName in [&"Land", &"Rise"]:        # cùng clip, tên khác: chuyển đoạn thì AnimationPlayer mới hòa được
		lib.add_animation(n, pounce)
	var turn := _bake(rig, sk, base, TURN, func(t: float) -> void:
		var s := sin(t / TURN * TAU)
		rig.over = {fly = maxf(s, 0.0) * 0.13, bry = maxf(s, 0.0) * 0.10, fry = maxf(-s, 0.0) * 0.13, bly = maxf(-s, 0.0) * 0.10, hy = -0.02 * absf(s), hr = s * 0.03}
		rig.pose(0.0))
	turn.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation(&"Turn", turn)
	# vỗ cánh bay tại chỗ: thân giữ dáng đang bay của cú vồ, cánh quạt xuống nhanh, nâng lên chậm, thân nhấp nhô ngược nhịp
	var air := {}
	rig.over = {}
	for c: String in rig.K:
		air[c] = rig.v(c, 1.20)
	var fly := _bake(rig, sk, base, FLY, func(x: float) -> void:
		var a := x / FLY * TAU
		var beat := func(lag: float) -> float: return sin(a - lag + 0.45 * sin(a - lag))
		rig.over = air.duplicate()
		rig.over.merge({hy = 0.55 - 0.07 * beat.call(0.5), hp = -0.10 + 0.03 * beat.call(0.3), sp = 0.04, cp = 0.04, n1 = 0.30, n2 = 0.1, look = 0.10,
			fal = 1.0, far = 1.0, bal = 1.0, bar = 1.0, gay = 0.30, gaz = 0.20, hay = 0.16, haz = -0.10, fpl = 0.35, fpr = 0.35,
			wr = 0.22 + 0.62 * beat.call(0.0), ws = -0.62, wu = 0.05 + 0.18 * beat.call(0.4), wf = -0.08 + 0.34 * beat.call(0.8), wt = 0.30 * beat.call(1.2), tp = 0.10 * beat.call(1.6)}, true)
		rig.pose(1.20))
	fly.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation(&"Fly", fly)
	var err := ResourceSaver.save(lib, DIR + "sphinx_moves.res", ResourceSaver.FLAG_COMPRESS)
	_report(rig, sk, m)
	print("MOVES ", "OK" if err == OK else "LỖI %d" % err, " · chân với quá tầm %.3f m" % rig.stretch)
	quit()


func _bake(rig: Rig, sk: Skeleton3D, base: String, length: float, at: Callable) -> Animation:
	var a := Animation.new()
	a.length = length
	var n := ceili(length * FPS)
	var rows := []
	for k in n + 1:
		at.call(minf(k / FPS, length))
		var row := []
		for i in sk.get_bone_count():
			row.append([sk.get_bone_pose_rotation(i), sk.get_bone_pose_position(i)])
		rows.append(row)
	for i in sk.get_bone_count():
		var path := NodePath(base + ":" + sk.get_bone_name(i))
		var r := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(r, path)
		for k in rows.size():
			a.rotation_track_insert_key(r, minf(k / FPS, length), rows[k][i][0])
		# chỉ hông mới dời chỗ thật; xương khác giữ nguyên độ dài
		var p := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(p, path)
		if rows.any(func(q: Array) -> bool: return (q[i][1] as Vector3).distance_to(rows[0][i][1]) > 0.0005):
			for k in rows.size():
				a.position_track_insert_key(p, minf(k / FPS, length), rows[k][i][1])
		else:
			a.position_track_insert_key(p, 0.0, rows[0][i][1])
	return a


## Chỗ nào còn lọt sàn (đo trên lưới thật)
func _report(rig: Rig, sk: Skeleton3D, m: Node3D) -> void:
	var mi: MeshInstance3D
	for x in m.find_children("*", "MeshInstance3D", true, false):
		if x.skin:
			mi = x
	var low := {}
	rig.over = {}
	for k in 33:
		var t := k * 0.1
		rig.pose(t)
		for su in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(su)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var c := bs.size() / vs.size()
			for i in range(0, vs.size(), 2):
				var y := 0.0
				var top := 0
				for q in c:
					var w := ws[i * c + q]
					if w > 0.0:
						var b := _bone(mi.skin, sk, bs[i * c + q])
						y += w * (sk.get_bone_global_pose(b) * (mi.skin.get_bind_pose(bs[i * c + q]) * vs[i])).y
						if w > ws[i * c + top]:
							top = q
				if y < -0.03:
					var n := sk.get_bone_name(_bone(mi.skin, sk, bs[i * c + top]))
					if not low.has(n) or y < low[n][0]:
						low[n] = [y, t]
	for n in low:
		print("  lọt sàn %s %.2f m lúc %.1f" % [n, low[n][0] * 1.55, low[n][1]])


func _bone(skin: Skin, sk: Skeleton3D, bind: int) -> int:
	var b := skin.get_bind_bone(bind)
	return b if b >= 0 else sk.find_bone(skin.get_bind_name(bind))
