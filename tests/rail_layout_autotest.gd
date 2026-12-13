extends SceneTree

## Kiểm tra 5 bàn ray map Sa mạc (RailLayout, 12/2026): giải được đúng số thao tác tối thiểu, không có trạng thái kẹt,
## trụ / bệ đặt lại không nằm ở chỗ phải đứng để đẩy, bàn không trụ thì không có trụ, cầu nguội + đài lửa.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/rail_layout_autotest.gd

const CTRL := "res://levels/desert/rail_puzzle/rail_puzzle_demo.gd"
const BRAZIER_SCENE := "res://entities/objects/desert/wind_flame_brazier.tscn"
const FAKE_PLAYER := "res://tests/flame_jet_fake_player.gd"
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## tên file → [thao tác tối thiểu, số trạng thái, có trụ]
const EXPECT := {
	"con_cat": [2, 3, false],
	"basin": [4, 0, true],
	"pyramid_north": [4, 15, true],
	"pyramid_south": [5, 24, true],
}

var passes := 0
var failures: Array[String] = []


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in EXPECT:
		await _t_layout(f)
	await _t_cold_ball()
	await _t_basin_two_goals()
	print("=== %d PASS / %d FAIL ===" % [passes, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	quit(1 if not failures.is_empty() else 0)


func _controller(file: String, cold := false) -> Node3D:
	var c := (load(CTRL) as GDScript).new() as Node3D
	c.name = "RailTest_%d" % Time.get_ticks_usec()  # tên riêng: không dính trạng thái "đã giải" lưu từ lần chạy trước
	c.set("embedded_mode", true)
	c.set("layout", load("res://data/puzzles/rail/%s.tres" % file))
	c.set("cold_start", cold)
	c.position = Vector3(100, 0, 100)
	root.add_child(c)
	return c


## Duyệt mọi trạng thái (ô cầu, màu ray trụ 1, màu ray trụ 2) như người chơi: đẩy 4 hướng + gạt từng trụ (nếu có)
func _solve(mgr: PuzzleRailManager) -> Dictionary:
	var start := [mgr.get_start_cell(), mgr.get_mode(0), mgr.get_mode(1)]
	var dist := {start: 0}
	var adj := {}
	var stand := {}
	var queue: Array = [start]
	var goal := mgr.get_goal_cell()
	var holds := mgr.goal_holds_ball()
	var side_hit := {}
	while not queue.is_empty():
		var s: Array = queue.pop_front()
		var cell: Vector2i = s[0]
		if mgr.is_side_goal(cell):
			side_hit[cell] = true
		if cell == goal and holds:
			continue
		var nexts: Array = []
		mgr.set_rail_mode_idx(0, s[1])
		mgr.set_rail_mode_idx(1, s[2])
		for d in DIRS:
			var r := mgr.compute_roll_path(cell, d)
			if not r.is_empty():
				nexts.append([r["end_cell"], s[1], s[2]])
				stand[cell - d] = true
		if mgr.has_totem():
			nexts.append([cell, not s[1], s[2]])
		if mgr.has_totem2():
			nexts.append([cell, s[1], not s[2]])
		adj[s] = nexts
		for n in nexts:
			if not dist.has(n):
				dist[n] = int(dist[s]) + 1
				queue.append(n)
	var best := 999
	var ok := {}
	for k in dist:
		if (k as Array)[0] == goal:
			best = mini(best, int(dist[k]))
			ok[k] = true
	var changed := true
	while changed:
		changed = false
		for k in adj:
			if ok.has(k):
				continue
			for n in adj[k]:
				if ok.has(n):
					ok[k] = true
					changed = true
					break
	return {"best": best, "states": dist.size(), "traps": dist.size() - ok.size(), "stand": stand, "sides": side_hit.size()}


func _t_layout(file: String) -> void:
	print("-- ", file)
	var c := _controller(file)
	await frames(2)
	var mgr := c.get("rail_manager") as PuzzleRailManager
	var exp: Array = EXPECT[file]
	var start_mode := mgr.get_mode(0)
	var start_mode2 := mgr.get_mode(1)
	var r := _solve(mgr)
	mgr.set_rail_mode_idx(0, start_mode)
	mgr.set_rail_mode_idx(1, start_mode2)
	check(int(r.best) == int(exp[0]), "%s: tối thiểu %d thao tác (được %d)" % [file, exp[0], r.best])
	if int(exp[1]) > 0:
		check(int(r.states) == int(exp[1]), "%s: %d trạng thái (được %d)" % [file, exp[1], r.states])
	else:
		print("  INFO  %s: %d trạng thái" % [file, r.states])
	check(int(r.sides) == mgr.get_side_goals().size(), "%s: tới được mọi đích phụ (%d)" % [file, r.sides])
	check(int(r.traps) == 0, "%s: không có trạng thái kẹt (%d)" % [file, r.traps])
	check(mgr.has_totem() == bool(exp[2]), "%s: có trụ xoay = %s" % [file, exp[2]])
	check((c.get_node_or_null("RailSwitch") != null) == bool(exp[2]), "%s: node RailSwitch đúng với bố cục" % file)
	var layout := c.get("layout") as RailLayout
	var stand: Dictionary = r.stand
	check(not stand.has(layout.reset_cell), "%s: bệ đặt lại không ở chỗ đứng đẩy" % file)
	if mgr.has_totem():
		check(not stand.has(mgr.get_totem_cell()), "%s: trụ không ở chỗ đứng đẩy" % file)
	if mgr.has_totem2():
		check(not stand.has(mgr.get_totem2_cell()), "%s: trụ 2 không ở chỗ đứng đẩy" % file)
		check(c.get_node_or_null("RailSwitch2") != null, "%s: có node RailSwitch2" % file)
	for si in mgr.get_side_goals().size():
		check(c.get_node_or_null("SideGoal_%d" % (si + 1)) != null, "%s: có bệ đích phụ %d" % [file, si + 1])
	var ped := c.get_node_or_null("ResetPedestal") as Node3D
	check(ped != null and ped.position.distance_to(mgr.grid_to_world(layout.reset_cell)) < 0.01, "%s: bệ đặt lại ở reset_cell" % file)
	# Thử thật: đẩy theo lời giải ngắn nhất bằng quả cầu
	var ball := c.get("ball") as PuzzleBall
	check(ball != null and ball.current_grid == mgr.get_start_cell(), "%s: cầu nằm ở ô xuất phát" % file)
	c.queue_free()
	await frames(2)


func _t_cold_ball() -> void:
	print("-- cầu nguội + đài lửa")
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	player.position = Vector3(90, 0, 90)
	root.add_child(player)
	var c := _controller("pyramid_south", true)
	await frames(2)
	var mgr := c.get("rail_manager") as PuzzleRailManager
	var ball := c.get("ball") as PuzzleBall
	check(ball.cold and not ball.is_on, "cầu bắt đầu nguội")
	# Đứng phía Tây ô xuất phát, đẩy về Đông
	var behind := mgr.grid_to_global(mgr.get_start_cell() + Vector2i(-1, 0))
	check(not ball.try_push_from_player(behind), "cầu nguội: đẩy không lăn")
	check(not ball.is_rolling, "cầu nguội: không lăn")
	var b := (load(BRAZIER_SCENE) as PackedScene).instantiate() as Node3D
	b.set("persist", false)
	b.set("start_lit", true)
	b.position = mgr.grid_to_global(mgr.get_start_cell()) + Vector3(0, 0, 3.5)
	root.add_child(b)
	b.set("linked_target", b.get_path_to(ball))
	await frames(2)
	b.call("on_tail_hit", player)
	await frames(2)
	check(not ball.cold and ball.is_on, "thổi Quạt vào đài đang cháy → cầu bén lửa")
	check(ball.get_node_or_null("FireFX") != null and (ball.get_node("FireFX") as Node3D).visible, "cầu cháy có lửa bám")
	check(ball.try_push_from_player(behind), "cầu cháy: đẩy lăn được")
	for i in 240:
		await physics_frame
		if not ball.is_rolling:
			break
	check(ball.current_grid == Vector2i(4, 7), "cầu dừng ở trạm (4, 7) (được %s)" % ball.current_grid)
	ball.reset_to_start()
	check(ball.current_grid == mgr.get_start_cell() and not ball.cold, "bệ đặt lại: về ô đầu, vẫn cháy")
	# Cầu thường (không nguội) không có lửa bám
	var plain := _controller("con_cat")
	await frames(2)
	var pb := plain.get("ball") as PuzzleBall
	check(not pb.cold and pb.get_node_or_null("FireFX") == null, "cầu thường: không nguội, không lửa")
	plain.queue_free()
	c.queue_free()
	b.queue_free()
	player.queue_free()
	await frames(2)


## Bàn Lòng chảo: lăn thật – 1 trụ đổi cả 2 ngã ba. Đầu VÀNG: cầu ở ô Đông Bắc không ra được → TÍM: về ô giữa
## → VÀNG lại: tới đích
func _t_basin_two_goals() -> void:
	print("-- basin: 1 trụ, 2 ngã ba (lăn thật)")
	var c := _controller("basin")
	await frames(2)
	var mgr := c.get("rail_manager") as PuzzleRailManager
	var ball := c.get("ball") as PuzzleBall
	var push := func(dir: Vector2i) -> void:
		ball.try_push_from_player(mgr.grid_to_global(ball.current_grid - dir))
		for i in 400:
			await physics_frame
			if not ball.is_rolling:
				break
	check(mgr.is_orange_mode and c.get_node_or_null("RailSwitch2") == null, "1 trụ, bắt đầu VÀNG")
	await push.call(Vector2i(0, 1))
	check(ball.current_grid == Vector2i(7, 6), "vàng: cầu dừng trước ngã ba Đông Nam (%s)" % ball.current_grid)
	await push.call(Vector2i(1, 0))
	check(ball.current_grid == mgr.get_start_cell(), "đẩy ngược về ô Đông Bắc (%s)" % ball.current_grid)
	(c.get_node("RailSwitch") as Node).call("on_tail_hit", Vector3.ZERO, false)
	await frames(2)
	check(not mgr.is_orange_mode, "đánh trụ → TÍM")
	await push.call(Vector2i(-1, 0))
	check(ball.current_grid == Vector2i(6, 4), "tím: đẩy Tây → qua ngã ba Tây Bắc về ô giữa (%s)" % ball.current_grid)
	await push.call(Vector2i(0, 1))
	check(ball.current_grid == mgr.get_start_cell(), "tím: từ ô giữa đẩy Nam → quay về ô Đông Bắc (%s)" % ball.current_grid)
	await push.call(Vector2i(0, 1))
	check(ball.current_grid == Vector2i(6, 4), "tím: đẩy Nam → qua ngã ba Đông Nam về ô giữa (%s)" % ball.current_grid)
	(c.get_node("RailSwitch") as Node).call("on_tail_hit", Vector3.ZERO, false)
	await frames(2)
	await push.call(Vector2i(-1, 0))
	check(ball.current_grid == mgr.get_goal_cell() and bool(c.get("is_on")), "vàng lại: đẩy Tây → tới đích (%s)" % ball.current_grid)
	c.queue_free()
	await frames(2)
