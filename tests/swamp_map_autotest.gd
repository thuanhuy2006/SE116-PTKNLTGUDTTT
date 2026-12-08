extends SceneTree
# Kiểm tra map Đầm lầy – bản v8 "4 ĐẢO CHIA BÃI": hồ riêng từng đảo, đập + cửa đập, trạm; chơi trọn tuyến bằng vật lý
# thật: ⓪ trận bè mở màn trên hồ ① (bè chạy thật vào bến Bến Cổ), ① A → C → B → thuyền, ② chảo cá sấu, cầu phao, ③ lòng hồ cạn + chạy lũ (đá thờ), lối lá sen, ④ đảo dâng + hút cạn.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/swamp_map_autotest.gd

const L := preload("res://tools/swamp_layout.gd")
var lvl: Node3D
var p: CharacterBody3D
var ctrl: Node
var terr: Node
var lmap: Node
var fails := 0


func _initialize() -> void:
	# SaveManager nhớ vật đã phá / đã chém theo đường dẫn node (dây leo…) – xóa để mỗi lần chạy test bắt đầu từ đầu
	var sm := get_root().get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "progress_world", "cleared_nodes", [])
		sm.call("set_value", "progress_world", "node_states", {})
	lvl = load("res://levels/swamp/swamp.tscn").instantiate()
	get_root().add_child(lvl)
	p = lvl.get("player")
	p.set("camera_focus_enabled", false)
	ctrl = lvl.get_node("Gameplay/Lakes/Ho_BenCo")
	terr = lvl.get_node("Terrain")
	lmap = lvl.get_node("Gameplay/LakeMap")
	await frames(20)
	await run()
	print("DONE fails=", fails)
	quit()


func _wy(at: Vector3) -> float:
	var c: Node = lmap.call("ctrl_at", at)
	return float(c.call("water_y")) if c else -99.0


func _any_moving() -> bool:
	for c in lvl.get_node("Gameplay/Lakes").get_children():
		if c.has_method("water_y") and (bool(c.get("moving")) or bool(c.get("surging"))):
			return true
	return false


func check(name: String, ok: bool, info := "") -> void:
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func secs(s: float) -> void:
	await frames(int(s * 60))


func node(path: String) -> Node:
	return lvl.get_node(path)


func flo(n: String) -> Node3D:
	return node("Gameplay/Floating/" + n) as Node3D


func h(x: float, z: float) -> float:
	return float(terr.call("height_at", x, z))


func tp(x: float, z: float, dy := 0.6) -> void:
	for i in 300:
		if p.visible:
			break
		await physics_frame
	p.global_position = Vector3(x, h(x, z) + dy, z)
	p.velocity = Vector3.ZERO
	p.get_node("Health").heal_full()
	await frames(15)


func idx(lake := "") -> int:
	return int(lk(lake).get("index"))


func lk(lake := "") -> Node:
	return ctrl if lake == "" else node("Gameplay/Lakes/" + lake)


func wait_water() -> void:
	await frames(5)
	var g := 0
	while _any_moving() and g < 2400:
		await physics_frame
		g += 1
	await frames(10)


func jump() -> void:
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")


## Đi bộ qua các điểm; phía trước là nước sâu (không có vật nổi) hoặc bờ cao hơn → nhảy. false nếu rơi nước
func walk(pts: Array, speed := 6.0, hop := false) -> bool:
	for q in pts:
		var tgt := Vector3(q[0], 0, q[1])
		var stuck := 0
		for i in 900:
			var d := tgt - p.global_position
			d.y = 0.0
			if d.length() < 0.7:
				break
			d = d.normalized()
			if hop and p.is_on_floor():
				var ahead := p.global_position + d * 1.2
				var wy := _wy(ahead)
				var g := h(ahead.x, ahead.z)
				var deep := g < wy - 0.5 and not _float_under(ahead)
				var bank := g > p.global_position.y + 0.6
				# kẹt vào mép vật (bậc, lá sen, cầu tàu cao hơn chân) → nhảy
				stuck = stuck + 1 if Vector2(p.get_real_velocity().x, p.get_real_velocity().z).length() < 0.6 else 0
				if deep or bank or stuck > 12:
					stuck = 0
					await jump()
			p.velocity.x = d.x * speed
			p.velocity.z = d.z * speed
			await physics_frame
			if not p.visible:
				print("  walk: chìm/hồi sinh ở ", p.global_position, " → ", q)
				return false
			if i == 899:
				var cs := []
				for k in p.get_slide_collision_count():
					cs.append(str((p.get_slide_collision(k).get_collider() as Node).get_path()).get_slice("Swamp/", 1))
				print("  walk: kẹt ở ", p.global_position, " → ", q, " ", cs)
	p.velocity = Vector3.ZERO
	await frames(10)
	return p.visible


func _float_under(q: Vector3) -> bool:
	for f in node("Gameplay/Floating").get_children():
		var n := f as Node3D
		if n.global_position.y < _wy(n.global_position):
			continue
		var half := 4.6 if str(f.get("kind")) == "boat" else (3.1 if str(f.get("kind")) == "log" else 2.4)
		if Vector2(n.global_position.x - q.x, n.global_position.z - q.z).length() < half:
			return true
	return false




## Quay về phía vật rồi bấm bắn (Súng thật)
func shoot_at(t: Node3D) -> void:
	p.call("switch_weapon", &"Gun")
	await frames(5)
	for k in 3:
		var d := t.global_position - p.global_position
		d.y = 0.0
		p.call("face_direction", d.normalized(), true)
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(40)
		if t.get("is_on") == true or t.get("lit") == true:
			break
	p.call("switch_weapon", &"Sword")
	await frames(5)


## Đã nhặt (node nhặt xong tự xóa)
func picked(n: String) -> bool:
	var g := lvl.get_node_or_null("Gameplay/Props/" + n)
	if g == null:
		g = lvl.get_node_or_null("Gameplay/Floating/Boat_XacThuyen/" + n)
	return g == null or bool(g.get("taken"))


func lever(n: String) -> Node3D:
	var t := lvl.get_node_or_null("Gameplay/Trams/" + n)
	return (t if t else node("Gameplay/Puzzles/" + n)) as Node3D


func puzzle(n: String) -> Node:
	return node("Gameplay/Puzzles/" + n)


## Đứng lên phà rồi chờ phà chạy hết tuyến
func ride(f: Node3D) -> void:
	await secs(1.3)
	for i in 3600:
		if not bool(f.get("moving")):
			break
		await physics_frame
	await frames(10)


func near(a: Vector3, x: float, z: float, r: float) -> bool:
	return Vector2(a.x, a.z).distance_to(Vector2(x, z)) < r










func cp(n: String) -> Node3D:
	return node("Gameplay/Checkpoints/" + n) as Node3D


func touch(n: String) -> void:
	var c := cp(n)
	for i in 300:
		if p.visible:
			break
		await physics_frame
	p.global_position = c.global_position + Vector3(0, 0.5, 0.6)
	p.velocity = Vector3.ZERO
	await frames(20)


func hit(n: String) -> void:
	lever(n).call("on_tail_hit", p.global_position, false)


func set_water(tram: String, lake: String, to: int) -> void:
	for k in 4:
		if idx(lake) == to:
			return
		hit("Lever_%s_%s" % [tram, "Ha" if to < idx(lake) else "Dang"])
		await wait_water()
		await secs(1.1)


func leap(x: float, z: float, speed := 5.0) -> void:
	await jump()
	for k in 120:
		var d := Vector3(x, 0, z) - p.global_position
		d.y = 0.0
		if d.length() < 0.3:
			p.velocity.x = 0.0
			p.velocity.z = 0.0
		else:
			d = d.normalized() * speed
			p.velocity.x = d.x
			p.velocity.z = d.z
		await physics_frame
		if k > 8 and p.is_on_floor():
			break
	p.velocity = Vector3.ZERO
	await frames(6)
	print("  leap → (%.1f, %.1f): %s" % [x, z, p.global_position])


## Nhảy tới (x, z), nhảy lại nếu chưa tới (cú nhảy đầu có thể bị nuốt ngay sau hồi sinh)
## Nhảy về (x, z), lướt trên không sau 0,22 s (vượt khe ~7,5 m)
func dash_leap(x: float, z: float) -> void:
	var d0 := Vector3(x, 0, z) - p.global_position
	d0.y = 0.0
	p.call("face_direction", d0.normalized(), true)
	Input.action_release("jump")
	await physics_frame
	Input.action_press("jump")   # giữ nút nhảy (nhảy cao hết cỡ như người chơi)
	for k in 150:
		var d := Vector3(x, 0, z) - p.global_position
		d.y = 0.0
		if k == 22:
			Input.action_release("jump")
		if k == 27:
			Input.action_press("dash")   # lướt ở đỉnh cú nhảy (lướt trên không xóa đà lên)
		if k == 29:
			Input.action_release("dash")
		if k < 27 or k > 44:
			if d.length() < 0.3:
				p.velocity.x = 0.0
				p.velocity.z = 0.0
			else:
				d = d.normalized() * 6.5
				p.velocity.x = d.x
				p.velocity.z = d.z
		await physics_frame
		if k > 10 and p.is_on_floor():
			break
	Input.action_release("jump")
	p.velocity = Vector3.ZERO
	await frames(6)
	print("  dash_leap → (%.1f, %.1f): %s" % [x, z, p.global_position])


func hop(x: float, z: float, speed := 5.0) -> void:
	for t in 3:
		await leap(x, z, speed)
		if near(p.global_position, x, z, 1.6):
			return


## ③ → ④: chờ lá sen của hàng `row` trôi tới trước mặt (lệch x < 1,4 m) rồi nhảy theo lá (bám vị trí lá đang trôi)
func ride_leap(row: int) -> bool:
	var pads: Array = []
	for k in int(L.LILY_ROWS[row - 1][5]):
		pads.append(flo("Pad_%d_%d" % [row, k + 1]))
	var tgt: Node3D = null
	var prev := {}
	for i in 900:
		# canh thời gian: lá sẽ tới trước mặt sau ~0,7 s (lúc Foxy rơi xuống) – đón đầu theo vận tốc lá
		for pd in pads:
			var x := (pd as Node3D).global_position.x
			var vx := (x - float(prev.get(pd, x))) * 60.0
			prev[pd] = x
			# chỉ nhảy khi lá đang trôi đều (không sắp quay đầu ở cuối hàng)
			if absf(vx) > 1.5 and absf(x + vx * 0.7 - p.global_position.x) < 0.9 and absf(x - p.global_position.x) < 3.0 \
					and absf(x + vx * 0.7 - clampf(x + vx * 0.7, 209.5, 230.5)) < 0.01:
				tgt = pd
		if tgt:
			break
		# đang đứng trên lá hàng trước: bước ra mép nam lá (gần hàng kế) và trôi theo lá
		var cur := _pad_under(row - 1)
		if cur:
			var d := cur.global_position + Vector3(0, 0, -0.9) - p.global_position
			d.y = 0.0
			var v := d * 6.0 if d.length() > 0.05 else Vector3.ZERO
			if v.length() > 6.0:
				v = v.normalized() * 6.0
			p.velocity.x = v.x
			p.velocity.z = v.z
		else:
			p.velocity.x = 0.0
			p.velocity.z = 0.0
		await physics_frame
	if tgt == null:
		print("  ride_leap: không có lá hàng ", row)
		return false
	await jump()
	for k in 120:
		var d := tgt.global_position - p.global_position
		d.y = 0.0
		var v := d.normalized() * minf(6.0, d.length() * 8.0) if d.length() > 0.05 else Vector3.ZERO
		p.velocity.x = v.x
		p.velocity.z = v.z
		await physics_frame
		if k > 8 and p.is_on_floor():
			break
	p.velocity.x = 0.0
	p.velocity.z = 0.0
	await frames(4)
	var on := p.visible and Vector2(tgt.global_position.x - p.global_position.x, tgt.global_position.z - p.global_position.z).length() < 1.7
	print("  ride_leap hàng %d: %s lá=%s" % [row, p.global_position, tgt.global_position])
	return on


func _pad_under(row: int) -> Node3D:
	if row < 1:
		return null
	for k in int(L.LILY_ROWS[row - 1][5]):
		var pd := flo("Pad_%d_%d" % [row, k + 1]) as Node3D
		var d := pd.global_position - p.global_position
		if Vector2(d.x, d.z).length() < 2.0:
			return pd
	return null


## Đứng trên lá hàng cuối: chờ lá trôi ngang cửa đập ③ (x 217–223) rồi nhảy lên bến ④
func board_dock() -> void:
	for i in 900:
		var cur := _pad_under(L.LILY_ROWS.size())
		if absf(p.global_position.x - 220.0) < 1.5 and (cur == null or p.global_position.z < cur.global_position.z - 0.6):
			break
		if cur:
			var d := cur.global_position + Vector3(0, 0, -1.0) - p.global_position
			d.y = 0.0
			var v := d * 6.0
			if v.length() > 6.0:
				v = v.normalized() * 6.0
			p.velocity.x = v.x
			p.velocity.z = v.z
		else:
			p.velocity.x = 0.0
			p.velocity.z = 0.0
		await physics_frame
	await leap(clampf(p.global_position.x, 217.5, 222.5), 158.5, 6.0)


func flo_y(n: String) -> float:
	return flo(n).global_position.y


func wave(n: String) -> Node:
	return node("Gameplay/Waves/" + n)


## Chờ đợt quái bắt đầu rồi hạ dần từng con đã ra (quái ra lần lượt) tới khi xong đợt
func clear_wave(n: String) -> bool:
	var w := wave(n)
	for i in 600:
		if bool(w.get("running")) or bool(w.get("done")):
			break
		await physics_frame
	for k in 40:
		if bool(w.get("done")):
			break
		await secs(1.0)
		for e in w.get_children():
			if e.has_method("take_hit") and bool(e.get("active")) and not e.call("is_dead"):
				e.call("take_hit", 5000.0, Vector3(1, 0, 0))
	await secs(1.0)
	return bool(w.get("done"))



# ------------------------------------------------------------------ ⓪ trận bè mở màn (Gameplay/RaftStage)
var enc: Node
var R := Vector3.ZERO   # tâm bè lúc đánh (mặt nước)


func rhp() -> int:
	return int(p.get_node("Health").hp)


func heal() -> void:
	p.get_node("Health").heal_full()


func leeches() -> Array:
	var out := []
	for e in enc.get("_leeches"):
		if is_instance_valid(e) and not e.is_dead():
			out.append(e)
	return out


func frogs() -> Array:
	var out := []
	var d: Dictionary = enc.get("_frogs")
	for k in d:
		if is_instance_valid(d[k]) and not d[k].is_dead():
			out.append(d[k])
	return out


func enemy_children() -> int:
	var n := 0
	for c in enc.get_children():
		if c is ForestEnemy:
			n += 1
	return n


func rkill(e: Node) -> void:
	var guard := 0
	while is_instance_valid(e) and not e.call("is_dead") and guard < 30:
		e.call("trap_hit", 50.0, (e as Node3D).global_position + Vector3(1, 0, 0))
		await frames(8)
		guard += 1


func stand(local: Vector3) -> void:
	p.global_position = R + local
	p.velocity = Vector3.ZERO
	heal()


func raft_section() -> void:
	var sm := get_root().get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "progress", "swamp_raft_done", false)
	enc = node("Gameplay/RaftStage/RaftEncounter")
	var stage := node("Gameplay/RaftStage") as Node3D
	var raft := node("Gameplay/RaftStage/Raft") as Node3D
	var landing := node("Gameplay/RaftLanding") as Node3D
	R = stage.global_position
	check("raft_start_on_raft", p.visible and absf(p.global_position.x - R.x) < 8.0 and absf(p.global_position.z - R.z) < 7.0 and p.global_position.y > R.y + 0.3 and absf(R.y - _wy(R)) < 0.05, "pos=%s R=%s" % [p.global_position, R])
	check("raft_south_of_benco", R.z > 400.0 and landing.global_position.z < R.z - 30.0)
	# --- mở màn yên tĩnh
	await secs(2.0)
	check("intro_calm", not enc.get("running") and leeches().is_empty())
	var t := 0
	while not enc.get("running") and t < 600:
		await physics_frame
		t += 1
	check("starts_after_intro", enc.get("running") and t > 120, "frames=%d" % t)
	check("hud_text", str(enc.call("status_text")) == "Hạ quái: 0 / 20")
	# --- đỉa trồi lên: gợn nước báo trước, rồi nhảy lên bè
	await secs(0.5)
	var ls := leeches()
	var l0: Node3D = ls[0] if ls.size() > 0 else null
	check("leech_emerging", l0 != null and l0.call("is_emerging") and l0.global_position.y < R.y)
	var landed_alert := false
	for i in 96:
		await physics_frame
		if is_instance_valid(l0) and not l0.call("is_emerging") and int(l0.get("state")) == ForestEnemy.State.CHASE and l0.call("is_alert_visible"):
			landed_alert = true
	check("leech_alert_on_land", landed_alert)
	check("leech_on_raft", l0 != null and is_instance_valid(l0) and not l0.call("is_emerging") and l0.global_position.y > R.y + 0.3
		and absf(l0.global_position.x - R.x) < 8.0, "pos=%s" % (l0.global_position if l0 else Vector3.ZERO))
	# --- báo đòn rồi cắn
	stand(Vector3(0, 0.9, 2))
	var saw_windup := false
	var hp0 := rhp()
	var slowed := false
	for i in 360:
		await physics_frame
		for e in leeches():
			if int(e.get("state")) == ForestEnemy.State.WINDUP:
				saw_windup = true
		if rhp() < hp0:
			slowed = float(p.get("_slow_t")) > 0.0 if "_slow_t" in p else true
			break
	check("leech_windup_then_bite", saw_windup and rhp() < hp0, "hp %d→%d" % [hp0, rhp()])
	check("leech_bite_slows", slowed)
	check("max_3_leeches_phase1", leeches().size() <= 3, "n=%d" % leeches().size())
	var k0: int = enc.get("kills")
	for e in leeches():
		await rkill(e)
	await frames(10)
	check("kills_counted", int(enc.get("kills")) >= k0 + 1, "kills=%d" % enc.get("kills"))
	check("no_frog_phase1", frogs().is_empty())
	# --- ếch: lặn thì miễn sát thương, nổi lên mới bắn Súng được
	var phases0: Array = enc.get("phases")
	enc.set("phases", [[0, 0, 1, 1.3]])
	enc.call("_clear_all", false)
	await frames(2)
	enc.set("kills", 5)
	await secs(0.5)
	var fr := frogs()
	check("phase2_one_frog", fr.size() == 1, "n=%d" % fr.size())
	var f: Node3D = fr[0] if fr.size() > 0 else null
	if f:
		check("frog_far", Vector2(f.global_position.x - R.x, f.global_position.z - R.z).length() >= 15.0)
		var fhp: float = f.get("hp")
		f.call("take_hit", 20.0, Vector3.RIGHT)
		check("frog_under_invulnerable", bool(f.get("under")) and is_equal_approx(float(f.get("hp")), fhp))
		var lx := f.global_position.x - R.x
		var lz := f.global_position.z - R.z
		var edge := Vector3(signf(lx) * 6.5 if absf(lx) > 1.0 else 0.0, 0.55, -5.5 if absf(lx) <= 1.0 else clampf(lz, -5.5, 5.5))
		p.call("switch_weapon", &"Gun")
		var k1: int = enc.get("kills")
		var shots := 0
		var surfaced_once := false
		for i in 1500:
			if not is_instance_valid(f) or f.call("is_dead"):
				break
			if i % 30 == 0:
				heal()
				if p.global_position.distance_to(R + edge) > 0.5:
					stand(edge)
			if not bool(f.get("under")):
				surfaced_once = true
				if f.call("is_aimable") and i % 12 == 0:
					var d := f.global_position - p.global_position
					d.y = 0.0
					p.call("face_direction", d.normalized().rotated(Vector3.UP, deg_to_rad(10.0)), true)
					Input.action_press("attack")
					await frames(2)
					Input.action_release("attack")
					shots += 1
					await frames(3)
			await physics_frame
		check("frog_surfaces", surfaced_once)
		check("frog_killed_by_gun", not is_instance_valid(f) or f.call("is_dead"), "shots=%d" % shots)
		await secs(0.3)
		check("frog_counts_one", int(enc.get("kills")) == k1 + 1, "kills %d→%d" % [k1, enc.get("kills")])
		p.call("switch_weapon", &"Sword")
	enc.set("phases", phases0)
	# --- giai đoạn 3: nhiều đỉa hơn, 2–3 ếch
	enc.set("kills", 15)
	var maxl := 0
	var maxf := 0
	for i in 600:
		await physics_frame
		if i % 30 == 0:
			stand(Vector3(0, 0.9, 2))
		maxl = maxi(maxl, leeches().size())
		maxf = maxi(maxf, frogs().size())
	check("phase3_more", maxl >= 4 and maxl <= 5 and maxf >= 2, "leech=%d frog=%d" % [maxl, maxf])
	# --- chết giữa trận → chơi lại từ 0, hồi sinh trên bè
	enc.set("kills", 7)
	heal()
	p.get_node("Health").damage(999, p.global_position + Vector3.RIGHT)
	await secs(1.6)
	check("death_resets", int(enc.get("kills")) == 0 and not enc.get("running") and leeches().is_empty() and frogs().is_empty(),
		"kills=%d running=%s" % [enc.get("kills"), enc.get("running")])
	check("respawn_on_raft", p.visible and absf(p.global_position.x - R.x) < 7.5 and absf(p.global_position.z - R.z) < 6.5 and p.global_position.y > R.y + 0.3, "pos=%s" % p.global_position)
	t = 0
	while not enc.get("running") and t < 600:
		await physics_frame
		t += 1
	check("restarts_after_intro", enc.get("running"))
	# --- rơi xuống hồ ① → chơi lại từ 0
	enc.set("kills", 4)
	stand(Vector3(0, 1.0, 12.0))
	var hidden := false
	for i in 150:
		await physics_frame
		hidden = hidden or not p.visible
	await secs(1.0)
	check("water_resets", hidden and int(enc.get("kills")) == 0 and absf(p.global_position.z - R.z) < 6.5, "kills=%d pos=%s" % [enc.get("kills"), p.global_position])
	t = 0
	while not enc.get("running") and t < 600:
		await physics_frame
		t += 1
	# --- viền bè giữ không rơi
	stand(Vector3(-7.2, 0.6, 0))
	p.call("face_direction", Vector3(-1, 0, 0), true)
	Input.action_press("left")
	await secs(1.2)
	Input.action_release("left")
	check("rim_holds", p.visible and p.global_position.y > R.y + 0.3 and p.global_position.x > R.x - 8.3, "pos=%s" % p.global_position)
	# --- thắng → bè chạy THẬT lên bắc cập cầu ván Bến Cổ (không chuyển scene)
	await secs(1.0)
	enc.set("kills", 24)
	var guard := 0
	while leeches().is_empty() and guard < 300:
		await physics_frame
		guard += 1
	var victim: Node = leeches()[0] if leeches().size() > 0 else null
	if victim:
		await rkill(victim)
	await frames(5)
	check("win_done", enc.get("done") and not enc.get("running"))
	check("win_saved", sm != null and bool(sm.call("get_value", "progress", "swamp_raft_done", false)))
	var drift := node("Gameplay/RaftStage/Drift")
	check("drift_stops_at_once", float(drift.get("speed")) < 0.01)
	var lv_rp: Vector3 = lvl.get("respawn_position")
	check("respawn_moves_ashore", lv_rp.z < 370.0 and lv_rp.y > 4.0, "rp=%s" % lv_rp)
	var z_start := raft.global_position.z
	var vmax := 0.0
	var dock_t := 0
	var rim_closed_mid := false
	var carried := false
	var lastz := raft.global_position.z
	stand(Vector3(0, 0.9, 2))
	var off0 := p.global_position.z - raft.global_position.z
	while not landing.get("arrived") and dock_t < 1800:
		await physics_frame
		dock_t += 1
		vmax = maxf(vmax, (lastz - raft.global_position.z) * 60.0)
		lastz = raft.global_position.z
		if dock_t == 240:
			carried = absf((p.global_position.z - raft.global_position.z) - off0) < 1.2 and p.global_position.y > raft.global_position.y + 0.3
		if dock_t == 300:
			p.global_position = raft.global_position + Vector3(0, 0.6, -5.5)
			p.velocity = Vector3.ZERO
			Input.action_press("up")
		if dock_t == 390:
			Input.action_release("up")
			rim_closed_mid = p.global_position.z > raft.global_position.z - 7.3 and p.global_position.y > raft.global_position.y + 0.3
	check("raft_carries_foxy", carried)
	check("dock_slow_approach", vmax > 2.6 and vmax < 3.6 and dock_t > 8 * 60, "vmax=%.2f t=%.1fs" % [vmax, dock_t / 60.0])
	check("rim_closed_until_docked", rim_closed_mid)
	await secs(0.5)
	check("enemies_retreat", leeches().is_empty() and frogs().is_empty() and enemy_children() == 0)
	check("dock_arrived", landing.get("arrived") and Vector2(raft.global_position.x - landing.global_position.x, raft.global_position.z - landing.global_position.z).length() < 0.1
		and z_start - raft.global_position.z > 30.0, "z %.1f→%.1f" % [z_start, raft.global_position.z])
	# bè cập sát sàn cập bè của bến gỗ: mép bắc bè chạm mép ngoài sàn, mặt sàn ngang mặt bè
	var pier := node("Gameplay/Props/RaftPier") as Node3D
	var edge_z := pier.global_position.z + float(pier.call("landing_edge"))
	var land_y := pier.global_position.y - float(pier.get("drop"))
	check("dock_touches_pier", absf((raft.global_position.z - L.RAFT_SIZE.y * 0.5) - edge_z) < 0.6 and absf(land_y - (raft.global_position.y + L.RAFT_DECK)) < 0.3, "raft=%s edge=%.1f land_y=%.2f" % [raft.global_position, edge_z, land_y])
	check("pier_reaches_land", h(pier.global_position.x, pier.global_position.z) > pier.global_position.y - 0.3, "h=%.2f" % h(pier.global_position.x, pier.global_position.z))
	# bước lên bờ: sàn cập bè → cầu dốc → cầu ván → bãi A
	var landed := [false]
	landing.connect("landed", func() -> void: landed[0] = true)
	p.global_position = raft.global_position + Vector3(0, 0.9, -3)
	p.velocity = Vector3.ZERO
	p.call("face_direction", Vector3(0, 0, -1), true)
	Input.action_press("up")
	await secs(3.5)
	Input.action_release("up")
	check("walk_onto_benco", landed[0] and p.visible and p.global_position.y > 4.2 and p.global_position.z < 370.0, "pos=%s" % p.global_position)
	check("replay_not_skipped", not bool(enc.get("skip_if_done")))
	# lần sau mực nước ① đổi: cả trận bè nổi theo mặt nước
	await frames(5)
	check("raft_floats_on_lake", absf(stage.global_position.y - _wy(stage.global_position)) < 0.05)

func run() -> void:
	# ================= địa hình + hồ
	var islands := {"Ho_BenCo": [118, 344], "Ho_BaiBun": [236, 312], "Ho_RungDuoc": [222, 236], "Ho_DaoTo": [197, 130], "Ho_LongHo": [213, 211]}
	var own := true
	for k in islands:
		own = own and bool(lk(k).call("owns", Vector3(islands[k][0], 0, islands[k][1])))
	check("lakes_own_islands", own)
	check("lake_levels_start", idx("Ho_BenCo") == 1 and idx("Ho_BaiBun") == 2 and idx("Ho_RungDuoc") == 0 and idx("Ho_DaoTo") == 1 and idx("Ho_LongHo") == 0)
	check("dams_built", node("Gameplay/Dams/DamWalls").get_child_count() > 20)
	var tram_dry := true
	for t in L.TRAMS:
		var mx := 2.5 if str(t[0]).begins_with("DaoTo_Bo") else 4.0
		if str(t[0]) == "DaoTo":
			continue
		tram_dry = tram_dry and h(t[1], t[2]) > mx + 0.3
	check("trams_dry", tram_dry)
	check("bay_low", absf(h(129, 359) - L.TIER_Y[0]) < 0.25)
	check("chao_low", absf(h(240, 320) - L.TIER_Y[0]) < 0.25)
	check("basin_floor", absf(h(213, 211) - (-9.5)) < 0.3 and absf(h(195, 211) - 4.45) < 0.3, "h=%.2f" % h(213, 211))
	check("borders_decor", node("Decor").get_child_count() > 300)
	# ================= ⓪ Trận bè mở màn (ngay trong map) → bè cập cầu ván Bến Cổ
	await raft_section()
	# ================= ① Bến Cổ – tuyến thẳng A → C → B → thuyền
	check("spawn_dry", p.visible and p.global_position.y > 4.3, "pos=%s" % p.global_position)
	hit("Lever_BenCo_A_Ha")
	await secs(1.1)
	check("tram_locked_before_touch", idx("Ho_BenCo") == 1)
	await touch("Tram_BenCo_A")
	check("tram_a_down_only", not bool(lever("Lever_BenCo_A_Ha").get("locked")) and lvl.get_node_or_null("Gameplay/Trams/Lever_BenCo_A_Dang") == null)
	# quái không dính chồng lên nhau
	var w1 := wave("Wave_BenCo_1")
	for i in 300:
		if bool(w1.get("running")):
			break
		await physics_frame
	await secs(1.5)
	var act := 0
	for e in w1.get_children():
		if e.has_method("set_active") and (bool(e.get("active")) or (e.has_method("is_emerging") and e.call("is_emerging"))):
			act += 1
	check("wave_staggered", act >= 1 and act <= 3 and int(w1.call("remaining")) == 6, "đang ra=%d" % act)
	# mỗi quái chỉ một model (không có bản model đứng im thừa chồng lên)
	var one_model := true
	for wv in node("Gameplay/Waves").get_children():
		for e in wv.get_children():
			if not e.has_method("set_active"):
				continue
			var vis := e.get_children().filter(func(c: Node) -> bool: return str(c.name).begins_with("Visual"))
			one_model = one_model and vis.size() == 1
	check("one_model_per_enemy", one_model)
	var pair: Array = []
	for e in w1.get_children():
		if str(e.name).begins_with("Rabbit") or str(e.name).begins_with("MireBlob"):
			pair.append(e)
	if pair.size() >= 2:
		var at := Vector3(96, h(96, 362) + 0.1, 362)
		for e in pair:
			e.call("set_active", true)
		(pair[0] as Node3D).global_position = at
		(pair[1] as Node3D).global_position = at + Vector3(0.05, 0, 0)
		await secs(1.0)
		var dd := Vector2((pair[0] as Node3D).global_position.x - (pair[1] as Node3D).global_position.x, (pair[0] as Node3D).global_position.z - (pair[1] as Node3D).global_position.z).length()
		check("enemies_separate", dd > 0.9, "d=%.2f" % dd)
	else:
		check("enemies_separate", false, "thiếu thỏ")
	check("wave1_near", await clear_wave("Wave_BenCo_1"))
	var boat := flo("Boat_XacThuyen")
	check("wreck_sunk_mid", boat.global_position.y < 1.5, "boat=%s" % boat.global_position)
	await set_water("BenCo_A", "Ho_BenCo", 0)
	check("lower_benco", idx("Ho_BenCo") == 0 and idx("Ho_BaiBun") == 2)
	var ok := await walk([[100, 359], [108, 359], [118, 359]], 6.0, true)
	check("path_a_to_c", ok and p.global_position.y < 1.5, "pos=%s" % p.global_position)
	check("wave2_on_low", await clear_wave("Wave_BenCo_2"))
	check("gate1_open_from_start", bool(puzzle("Gate_BenCo").get("is_open")) and lvl.find_child("Helm_XacThuyen", true, false) == null)
	ok = await walk([[134, 357], [141, boat.global_position.z - 1.2]], 5.0, true)
	await frames(10)
	ok = await walk([[130, 350], [124, 342], [127, 334], [130, 327]], 5.0, true)
	check("steps_c_to_b", ok and p.global_position.y > 4.3, "pos=%s" % p.global_position)
	await touch("Tram_BenCo_B")
	await set_water("BenCo_B", "Ho_BenCo", 2)
	check("raise_high", idx("Ho_BenCo") == 2)
	check("boat_floats_high", boat.global_position.y > 4.2, "y=%.2f" % boat.global_position.y)
	# đứng trên cầu tàu bắn Súng trúng ếch dưới nước (ếch thấp hơn Foxy)
	var w3 := wave("Wave_BenCo_3")
	for i in 300:
		if bool(w3.get("running")):
			break
		await physics_frame
	var frog: Node3D = null
	for e in w3.get_children():
		if str(e.name).begins_with("Frog") and e.global_position.distance_to(Vector3(152, 4, 342)) < 2.0:
			frog = e
	await touch("Tram_BenCo_B")
	await walk([[138, 327], [141, 331], [141, 342]], 5.0, true)
	if frog:
		frog.call("set_active", true)
		for i in 600:
			if frog.call("is_aimable"):
				break
			await physics_frame
		var hp0 := float(frog.get("hp"))
		p.call("switch_weapon", &"Gun")
		await frames(5)
		# ếch lặn / nổi ngẫu nhiên: bắn tới khi trúng (tối đa 4 lần, mỗi lần chờ ếch nổi)
		for attempt in 4:
			for i in 600:
				if frog.call("is_aimable"):
					break
				await physics_frame
			var d := frog.global_position - p.global_position
			d.y = 0.0
			p.call("face_direction", d.normalized(), true)
			Input.action_press("attack")
			await frames(2)
			Input.action_release("attack")
			await frames(40)
			if float(frog.get("hp")) < hp0:
				break
		p.call("switch_weapon", &"Sword")
		check("gun_hits_frog_from_dock", float(frog.get("hp")) < hp0, "hp %.0f → %.0f, p=%s frog=%s" % [hp0, float(frog.get("hp")), p.global_position, frog.global_position])
	else:
		check("gun_hits_frog_from_dock", false, "không thấy ếch")
	check("wave3_on_high", await clear_wave("Wave_BenCo_3"))
	await touch("Tram_BenCo_B")
	ok = await walk([[138, 327], [141, 331], [141, 348]], 5.0, true)
	ok = await walk([[141, 352.5]], 4.0, true)
	await secs(2.0)
	check("boat_departs_with_rider", bool(boat.get("moving")) and p.global_position.y > 4.2, "p=%s" % p.global_position)
	# rơi xuống nước giữa đường → hồi sinh ở trạm B, thuyền quay về cầu tàu ①
	await secs(3.0)
	p.global_position = Vector3(boat.global_position.x, 1.0, boat.global_position.z + 9.0)
	var fell := false
	for i in 200:
		await physics_frame
		fell = fell or not p.visible
	for i in 1800:
		if p.visible and not bool(boat.get("moving")):
			break
		await physics_frame
	await secs(1.0)
	check("fall_boat_returns", fell and near(boat.global_position, 141, 355, 0.8) and near(p.global_position, 128, 323, 4.0), "boat=%s p=%s" % [boat.global_position, p.global_position])
	ok = await walk([[138, 327], [141, 331], [141, 348]], 5.0, true)
	ok = await walk([[141, 352.5]], 4.0, true)
	await secs(2.0)
	await ride(boat)
	check("boat_to_baibun", near(boat.global_position, 186.8, 332, 0.8) and p.visible, "boat=%s p=%s" % [boat.global_position, p.global_position])
	ok = await walk([[190.5, 332], [196, 332], [203, 330]], 5.0, true)
	check("land_baibun", ok and p.global_position.y > 4.3 and p.global_position.x > 196, "pos=%s" % p.global_position)
	# ================= ② Bãi Bùn
	await touch("Tram_BaiBun")
	check("wave_baibun1", await clear_wave("Wave_BaiBun_1"))
	await set_water("BaiBun", "Ho_BaiBun", 1)
	check("lower_baibun_vua", idx("Ho_BaiBun") == 1 and idx("Ho_BenCo") == 2)
	var ds := puzzle("DrainSet")
	hit("Lever_BaiBun_Ha")
	await wait_water()
	await secs(1.1)
	check("lever_blocked_by_drains", idx("Ho_BaiBun") == 1 and not bool(ds.get("is_on")))
	check("wave_baibun2_rim", await clear_wave("Wave_BaiBun_2"))
	var d1 := ds.get_node("Drain_TayBac") as Node3D
	# đứng trên sàn đá nóc cống (sau tường đầu) bắn xuống đống rác trước miệng cống
	var side := d1.global_position + d1.global_transform.basis.z * 1.3
	await tp(side.x, side.z, 2.6)
	await shoot_at(d1)
	check("drain_shot_clears", bool(d1.get("is_on")) and p.visible, "p=%s d=%s" % [p.global_position, d1.global_position])
	check("drain_hud_count", int(ds.call("count_open")) == 1 and not bool(ds.get("is_on")))
	for d in ds.get_children():
		if not bool(d.get("is_on")):
			d.call("on_shot", d.global_position)
	await frames(10)
	check("drains_all_open", bool(ds.get("is_on")))
	await touch("Tram_BaiBun")
	await set_water("BaiBun", "Ho_BaiBun", 0)
	check("lower_baibun_thap", idx("Ho_BaiBun") == 0)
	var cw := wave("Wave_CaSau")
	var seal := node("Gameplay/Props/Seal_1") as Node3D
	var spos := seal.global_position
	check("seal1_on_bed", seal.visible and seal.global_position.y < 1.0 and lk("Ho_BaiBun").call("water_y") < seal.global_position.y)
	var crocs: Array = cw.get_children().filter(func(c: Node) -> bool: return c is SwampMudCroc)
	var croc := crocs[0] as Node3D
	for i in 300:
		if bool(croc.get("active")):
			break
		await physics_frame
	check("croc_up_hittable", crocs.size() == 3 and bool(croc.get("active")) and not bool(croc.get("_burrowed")) and int((croc.get("_hurt_area") as Area3D).collision_layer) == 16, "n=%d" % crocs.size())
	await tp(croc.global_position.x - 6.0, croc.global_position.z)
	var seen := {}
	var most := 0
	for i in 600:
		if int(croc.get("state")) == 4:   # ATTACK
			seen[int(croc.get("_croc_move"))] = true
		most = maxi(most, crocs.filter(func(c: Node) -> bool: return bool(c.get("active")) and not c.call("is_dead")).size())
		await physics_frame
	check("croc_attacks", seen.size() >= 1, "moves=%s" % [seen.keys()])
	check("crocs_paced", most == 2, "most=%d" % most)
	var hp0 := float(croc.get("hp"))
	croc.call("take_hit", 20.0, Vector3(1, 0, 0))
	check("croc_takes_damage", float(croc.get("hp")) < hp0)
	# quái rơi xuống nước sâu / hố không tự lên được → đợt đưa về chỗ cũ
	var deep := Vector3.INF
	for gx in range(200, 280, 2):
		for gz in range(280, 350, 2):
			if deep == Vector3.INF and h(gx, gz) < -1.0 and bool(lk("Ho_BaiBun").call("owns", Vector3(gx, 0, gz))):
				deep = Vector3(gx, h(gx, gz) + 0.1, gz)
	var c2 := crocs[1] as Node3D
	c2.global_position = deep
	await secs(3.0)
	check("stuck_enemy_rescued", deep != Vector3.INF and c2.global_position.y > 0.2 and c2.global_position.distance_to(Vector3(float(L.CROCS[1][0]), c2.global_position.y, float(L.CROCS[1][1]))) < 4.0, "deep=%s now=%s" % [deep, c2.global_position])
	# ao giữa chảo giờ nông: không còn hố kẹt
	check("pond_shallow", h(228.5, 317.5) > -0.4 and h(226.0, 314.0) > -0.4, "h=%.2f %.2f" % [h(228.5, 317.5), h(226.0, 314.0)])
	# Ấn 1 nhặt được giữa trận (không cần hạ cá sấu)
	if not picked("Seal_1"):
		await tp(spos.x - 2.0, spos.z)
		ok = await walk([[spos.x, spos.z]], 5.0)
		await frames(30)
	check("seal1_mid_fight", picked("Seal_1") and not bool(cw.get("done")))
	await frames(30)
	check("seal1_on_face", int(puzzle("SealFace").call("placed_count")) == 1)
	check("gate2_closed_while_crocs", not bool(puzzle("Gate_BaiBun").get("is_open")))
	# nhảy + lướt từ cầu tàu qua song cửa đập (trước đây song chỉ cao hơn cầu 1,5 m – vượt được)
	var minz := 999.0
	for sx in [233.0, 236.0, 239.0]:
		await tp(sx, 262.5, 6.2)   # mặt cầu tàu 4,5 (h() = đáy lạch −1,6)
		Input.action_press("up")
		for k in 4:
			await jump()
			await frames(8)
			Input.action_press("dash")
			await frames(3)
			Input.action_release("dash")
			for i in 40:
				await physics_frame
				if p.visible:
					minz = minf(minz, p.global_position.z)
		Input.action_release("up")
	check("gate2_no_jump_over", minz > 257.0, "minz=%.1f" % minz)
	check("wave_crocs", await clear_wave("Wave_CaSau"))
	await frames(30)
	check("gate2_opens", bool(puzzle("Gate_BaiBun").get("is_open")))
	# ================= cầu phao: mở cửa đập ② → nước tràn vào lạch, hồ ③ lên Cao, 4 phao nổi thành cầu liền
	check("no_tram_caupao", lvl.get_node_or_null("Gameplay/Trams/Tram_CauPhao") == null and lvl.get_node_or_null("Gameplay/Puzzles/Pillar_1") == null)
	await wait_water()
	var pys := []
	for k in 4:
		pys.append(snappedf(flo_y("Pontoon_%d" % (k + 1)), 0.01))
	check("bridge_rises_on_gate", idx("Ho_RungDuoc") == 2 and pys.all(func(y: float) -> bool: return y > 4.2 and y < 4.8), "idx=%d y=%s" % [idx("Ho_RungDuoc"), pys])
	await tp(235, 275)
	ok = await walk([[235, 266], [235, 256], [235, 246], [235, 236], [235, 232]], 4.5)
	check("reach_rungduoc", ok and p.global_position.y > 4.3 and p.global_position.z < 236, "pos=%s" % p.global_position)
	# ================= ③ Rừng Đước: lối xuống hố men vách đông (đánh dần xuống) → đáy → chạy lũ
	await touch("Tram_RungDuoc")
	var rbar := func(n: String) -> bool: return bool(puzzle("RootBarriers/" + n).get("is_open"))
	# hàng rễ chống đước quanh mép hố: nhảy tắt xuống hố không được
	ok = await walk([[213, 235]], 5.0, true)
	for i in 3:
		await leap(213, 228, 6.5)
	check("rim_roots_block_jump", p.global_position.y > 4.0 and p.global_position.z > 233.0, "pos=%s" % p.global_position)
	# dốc 1 → chiếu nghỉ 1: đợt 1; rễ chắn dốc 2 tới khi hạ hết
	ok = await walk([[225.5, 236.3], [235.5, 235], [235.5, 221]], 5.0)
	check("ramp1_down", ok and p.global_position.y < 1.5 and p.global_position.y > 0.0, "pos=%s" % p.global_position)
	check("ramp2_blocked", not rbar.call("Roots_Doc2"))
	# rễ chắn chặn thật (đi thẳng vào – không lọt qua khi chưa hạ hết quái)
	ok = await walk([[235.5, 207.0]], 5.0)
	check("ramp2_roots_stop", p.global_position.z > 212.0 and p.global_position.y > 0.0, "pos=%s" % p.global_position)
	check("wave_rd1", await clear_wave("Wave_RungDuoc_1"))
	check("ramp2_opens", rbar.call("Roots_Doc2"))
	ok = await walk([[235.5, 206], [235.5, 199]], 5.0)
	check("ramp2_down", ok and p.global_position.y < -4.0, "pos=%s" % p.global_position)
	ok = await walk([[233.5, 195.5], [226.0, 195.5]], 5.0)
	check("notch_roots_stop", p.global_position.x > 231.5 and p.global_position.y < -4.0, "pos=%s" % p.global_position)
	check("wave_rd2", await clear_wave("Wave_RungDuoc_2"))
	check("notch_opens", rbar.call("Roots_Hem"))
	# khe sườn đá → dốc 3 xuống đáy hố (không mất máu, không đổi góc camera)
	var hp_before := int(p.get_node("Health").get("hp"))
	ok = await walk([[233, 195.5], [221, 195.5], [219, 198]], 5.0)
	check("walk_down_to_floor", ok and p.global_position.y < -9.0 and int(p.get_node("Health").get("hp")) == hp_before, "pos=%s hp %d → %d" % [p.global_position, hp_before, int(p.get_node("Health").get("hp"))])
	check("no_camera_tilt", absf(float(p.call("get_camera_tilt"))) < 0.01)
	var fr := puzzle("FloodRun")
	check("dam_trickles", (fr.get("_trickles") as Array).size() > 0 and puzzle("RootDam").visible)
	# hàng rào dây gỗ quấn Ấn 2: chặn thật, chưa nhặt được khi đợt 3 chưa hạ
	await walk([[214, 208], [211, 205]], 4.0)
	await frames(20)
	check("seal2_caged", not picked("Seal_2") and Vector2(p.global_position.x - 211, p.global_position.z - 205).length() > 1.4, "pos=%s" % p.global_position)
	await walk([[214, 208]], 4.0)
	check("wave_rd3_basin", await clear_wave("Wave_RungDuoc_3"))
	await frames(10)
	check("seal_cage_opens", bool(puzzle("SealCage").get("is_open")))
	await secs(1.5)
	# nhặt Ấn 2: cắt cảnh (không lia) – màn dừng, camera riêng trước mặt tượng đá, Ấn bay vào hốc, rồi về camera Foxy
	var sface := puzzle("SealFace")
	p.set("camera_focus_enabled", true)
	var cut := [false]
	var on_place := func(_i: int) -> void:
		var vc := p.get_viewport().get_camera_3d()
		cut[0] = paused and vc != null and vc.name == "CutCamera"
	sface.connect("seal_placed", on_place)
	ok = await walk([[211, 205]], 4.0)
	var cut_seen := false
	for i in 400:
		await physics_frame
		if cut[0] or not bool(sface.get("placing")) and int(sface.call("placed_count")) >= 2:
			break
	cut_seen = cut[0]
	sface.disconnect("seal_placed", on_place)
	check("seal2_mound", picked("Seal_2"), "pos=%s" % p.global_position)
	check("seal2_cut_to_face", cut_seen)
	for i in 400:
		await physics_frame
		if not bool(sface.get("placing")):
			break
	var vc2 := p.get_viewport().get_camera_3d()
	check("seal2_on_face", int(sface.call("placed_count")) == 2 and not paused and vc2 != null and vc2.name != "CutCamera" and not bool(sface.get("is_open")))
	p.set("camera_focus_enabled", false)
	var lh := lk("Ho_LongHo")
	await secs(1.0)
	check("pit_bridge_hidden", not flo("Phao_LongHo_5").visible and not rbar.call("Roots_CauGo"))
	check("flood_waits_for_cine", bool(fr.get("escaping")) and float(lh.call("water_y")) < -9.6, "wy=%.2f" % float(lh.call("water_y")))
	await secs(2.0)
	check("flood_starts", float(lh.call("water_y")) > -9.6, "wy=%.2f" % float(lh.call("water_y")))
	check("floor_respawn_point", bool(cp("DaTho_Day").call("is_current")))
	var rfs := puzzle("Rockfall_Hem").get_child(0) as CollisionShape3D
	check("dam_breaks_rockfall", not rfs.disabled and not puzzle("RootDam").visible and (fr.get("_trickles") as Array).is_empty() and rbar.call("Roots_Thoat"))
	# (đường chạy bằng hàm test chậm hơn người chơi – nước bò chậm lại khi đứng; kiểm tra bò lên ở cuối)
	fr.set("creep", 0.12)
	# quái bay quấy rối: ra khi đang chạy lũ, bay ngang tầm Foxy (không sà xuống đáy / dưới nước)
	var wb := wave("Wave_RungDuoc_Bay")
	for i in 120:
		if bool(wb.get("running")):
			break
		await physics_frame
	await secs(1.0)
	var fl: Node3D = null
	for e in wb.get_children():
		if e.has_method("set_active") and bool(e.get("active")):
			fl = e
	check("flyers_harass", bool(wb.get("running")) and fl != null and bool(fl.get("track_player_height")), "running=%s" % wb.get("running"))
	# (tắt quái bay để kiểm tra đường chạy không bị đòn đánh làm lệch)
	wb.set("max_alive", 0)
	for e in wb.get_children():
		if e.has_method("set_active"):
			e.call("set_active", false)
	# lối cũ bị sạt lở bịt: đi ngược lên khe không được (hàm test chậm – tạm giữ mực nước)
	fr.set("_resume_t", 9.0)
	ok = await walk([[221, 195.5]], 5.0)
	for i in 90:
		p.velocity.x = 9.0
		p.velocity.z = 0.0
		await physics_frame
	check("rockfall_blocks_old_path", p.global_position.x < 226.0 and p.global_position.y < -5.0, "pos=%s" % p.global_position)
	# leo vách tây: gờ 1 → 2 → ván mục 3 → 4 → gờ đá thờ
	ok = await walk([[203.6, 198]], 5.0)
	await hop(200.7, 198.2)
	await walk([[200.7, 199.6]], 4.0)
	await hop(200.7, 203.3)
	await walk([[200.7, 205.0]], 4.0)
	var p3 := node("Gameplay/Puzzles/FloodPlanks/Plank_P3")
	await hop(200.7, 208.4)
	check("rotten_touched", bool(p3.get("touched")), "pos=%s" % p.global_position)
	await hop(200.7, 214.0, 6.5)
	await secs(0.6)
	check("rotten_collapses", bool(p3.get("collapsed")) and p.global_position.y > -4.6, "pos=%s" % p.global_position)
	await walk([[200.7, 216.0]], 4.0)
	await hop(201.0, 219.6)
	await walk([[200.6, 221.0]], 3.0)
	await frames(20)
	check("flood_stone", bool(cp("DaTho_1").call("is_current")), "pos=%s" % p.global_position)
	var wy0 := float(lh.call("water_y"))
	check("water_at_heels", wy0 > p.global_position.y - 4.0 and wy0 < p.global_position.y - 0.5, "wy=%.2f foxy=%.2f" % [wy0, p.global_position.y])
	# đứng lại → nước bò lên (0,45 m/s sau 1,2 s)
	fr.set("creep", 0.45)
	await secs(3.2)
	var wy1 := float(lh.call("water_y"))
	check("idle_water_creeps", wy1 - wy0 > 0.7, "%.2f → %.2f" % [wy0, wy1])
	fr.set("creep", 0.12)
	# cầu mục sụp ngay sau lưng → bệ cột → khe 6 m: nhảy không lướt → rơi, hồi sinh ở đá thờ, nước lùi
	var b1 := node("Gameplay/Puzzles/FloodPlanks/Plank_Cau_1")
	ok = await walk([[203.5, 220.5], [212.4, 220.5]], 6.5)
	await hop(215.4, 220.5)
	await secs(0.5)
	check("bridge_collapses_behind", bool(b1.get("touched")) and bool(b1.get("collapsed")) and p.global_position.y > -3.0, "pos=%s" % p.global_position)
	await walk([[216.7, 220.5]], 4.0)
	await leap(225.1, 220.5, 6.5)
	for i in 400:
		if p.visible and i > 30:
			break
		await physics_frame
	await frames(20)
	var wy := float(lh.call("water_y"))
	check("gap_needs_dash", near(p.global_position, 200.0, 221.6, 3.0), "pos=%s" % p.global_position)
	await secs(2.2)
	for e in wb.get_children():
		if e.has_method("set_active"):
			e.call("set_active", false)
	check("flood_reset_on_respawn", absf(wy - (-6.0)) < 0.3 and not bool(p3.get("collapsed")) and not bool(b1.get("collapsed")), "wy=%.2f" % wy)
	# lại: cầu → bệ cột → nhảy + lướt trên không
	for t in 3:
		ok = await walk([[203.5, 220.5], [212.4, 220.5]], 6.5)
		await hop(215.4, 220.5)
		await walk([[216.7, 220.5]], 4.0)
		await dash_leap(225.1, 220.5)
		if p.global_position.x > 222.0 or not p.visible:
			break
	check("gap_dash_lands", near(p.global_position, 225.1, 220.5, 2.2) and p.global_position.y > -2.5, "pos=%s" % p.global_position)
	# gờ 7 (vách đông): mành dây leo chặn → chém đứt
	ok = await walk([[225.1, 210.8]], 5.0)
	check("vine_blocks", p.global_position.z > 212.4, "pos=%s" % p.global_position)
	var vine := puzzle("Vine_Flood")
	p.call("face_direction", Vector3(0, 0, -1), true)
	for k in 3:
		if bool(vine.get("is_on")):
			break
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(30)
	check("vine_cut", bool(vine.get("is_on")))
	ok = await walk([[225.1, 210.6]], 5.0)
	await hop(225.1, 206.8)
	await hop(225.1, 201.6, 6.5)
	await walk([[223.9, 199.4]], 4.0)
	await hop(222.0, 193.8, 7.0)
	await hop(220.6, 188.6, 6.5)
	ok = await walk([[217.8, 187.4]], 5.0)
	await secs(0.5)
	check("flood_escaped", bool(fr.get("done")) and p.global_position.y > 4.2, "pos=%s wy=%.2f" % [p.global_position, float(lh.call("water_y"))])
	for e in wb.get_children():
		if e.has_method("is_dead") and not e.call("is_dead"):
			e.call("take_hit", 5000.0, Vector3(1, 0, 0))
	check("exit_checkpoint", bool(node("Gameplay/Checkpoints/Checkpoint_01").call("is_current")), "pos=%s" % p.global_position)
	await secs(3.5)
	check("north_roots_stay", not rbar.call("Roots_DongBac") and not rbar.call("Roots_Bac_Tay") and not rbar.call("Roots_Nam"))
	# lối quay về ②: hố đầy nước lũ → cầu phao lòng hố trồi lên, rễ đầu nam héo → đi bộ về mép nam (trạm + cầu phao ②) rồi lên lại
	for i in 600:
		if float(lh.call("water_y")) > 4.0:
			break
		await physics_frame
	await secs(1.5)
	var ph9 := flo("Phao_LongHo_9")
	check("pit_bridge_up", flo("Phao_LongHo_1").visible and ph9.visible and absf(ph9.global_position.y - float(lh.call("water_y")) - 0.45) < 0.35 and rbar.call("Roots_CauGo"), "y=%.2f wy=%.2f" % [ph9.global_position.y, float(lh.call("water_y"))])
	ok = await walk([[219.7, 189.5], [219.7, 200], [219.7, 215], [219.7, 229], [219.7, 236.0]], 6.0)
	check("pit_bridge_to_south", p.global_position.z > 233.5 and p.global_position.y > 4.2 and p.visible, "pos=%s" % p.global_position)
	ok = await walk([[219.7, 229], [219.7, 210], [219.7, 193], [219.7, 188.5]], 6.0)
	check("pit_bridge_back_north", p.global_position.z < 190.2 and p.global_position.y > 4.2 and p.visible, "pos=%s" % p.global_position)
	ok = await walk([[221, 185], [223, 184]], 5.0, true)
	await frames(30)
	check("no_lotus_charm", lvl.get_node_or_null("Gameplay/Props/Bua_Sen") == null)
	# lối lá sen thấy ngay khi tới bờ ③ (trước khi mở cửa ③); đợt 4 đứng trên bờ cao, không có quái dưới hồ
	check("pads_visible_early", flo("Pad_1_1").visible and flo("Pad_2_1").visible and flo("Pad_1_1").global_position.y > 4.2)
	var rd4_land := true
	for e in wave("Wave_RungDuoc_4").get_children():
		if e is Node3D and not e.is_in_group("flying") and str(e.name).begins_with("Spider"):
			rd4_land = rd4_land and (e as Node3D).global_position.y > 4.0
	check("wave_rd4_on_bank", rd4_land and wave("Wave_RungDuoc_4").find_children("Frog*", "", false).is_empty())
	check("wave_rd4", await clear_wave("Wave_RungDuoc_4"))
	await frames(20)
	check("gate3_opens", bool(puzzle("Gate_RungDuoc").get("is_open")))
	# ================= ③ → ④ lối lá sen: 2 hàng trôi qua lại ngược chiều (tới đầu hàng quay đầu – không chìm), canh lá mà nhảy
	await secs(1.5)
	var row_n := L.LILY_ROWS.size()
	var pad_ok := true
	for r in row_n:
		for k in int(L.LILY_ROWS[r][5]):
			var pd := flo("Pad_%d_%d" % [r + 1, k + 1])
			pad_ok = pad_ok and pd.visible and pd.global_position.y > 4.2
	check("pads_risen", pad_ok)
	var miny := 99.0
	var turns := 0
	var opp := 0
	var same := 0
	var px1 := flo("Pad_1_1").global_position.x
	var px2 := flo("Pad_2_1").global_position.x
	var dir1 := 0.0
	for i in 900:
		await physics_frame
		for r in row_n:
			for k in int(L.LILY_ROWS[r][5]):
				miny = minf(miny, flo("Pad_%d_%d" % [r + 1, k + 1]).global_position.y)
		var nx1 := flo("Pad_1_1").global_position.x
		var nx2 := flo("Pad_2_1").global_position.x
		var v1 := nx1 - px1
		var v2 := nx2 - px2
		if absf(v1) > 0.01:
			if dir1 != 0.0 and signf(v1) != dir1:
				turns += 1
			dir1 = signf(v1)
		if absf(v1) > 0.01 and absf(v2) > 0.01:
			if signf(v1) != signf(v2):
				opp += 1
			else:
				same += 1
		px1 = nx1
		px2 = nx2
	check("pads_turn_not_sink", turns >= 1 and miny > 4.2, "turns=%d miny=%.2f" % [turns, miny])
	check("rows_opposite", row_n == 2 and opp > same, "opp=%d same=%d" % [opp, same])
	await touch("Checkpoint_01")
	ok = await walk([[222, 183], [220, 181], [220, 178.6]], 5.0, true)
	var crossed := true
	for r in row_n:
		crossed = crossed and await ride_leap(r + 1)
	await board_dock()
	await frames(20)
	if p.global_position.y > 4.0 and p.global_position.z < 162.5:
		await walk([[220, 158.5]], 5.0)
	check("lily_crossing", crossed and p.global_position.y > 4.3 and p.global_position.z < 160.5, "pos=%s" % p.global_position)
	# ================= ④ Đảo Tổ – BÃI ĐẤU NHỊP TRIỀU: nước luôn ngập mắt cá, đợt quái theo pha triều, bờ cao / ván nổi
	# tránh triều, quái đất ngập đứng im, quái bơi nổi; tinh anh rơi Ấn 3 → hốc gốc cây → hồ cạn → hầm boss
	await touch("Tram_DaoTo")
	var tt := puzzle("TideTree")
	var lkt := lk("Ho_DaoTo")
	check("tide_idle_on_dock", str(tt.get("phase")) == "idle")
	check("no_arena_lock", lvl.get_node_or_null("Gameplay/Puzzles/Roots_KhoaBai") == null)
	tt.set("low_hold", 90.0)
	ok = await walk([[218.5, 150], [218.5, 145.5], [210, 146], [204, 146]], 5.0, true)
	check("tide_started", str(tt.get("phase")) == "low" and bool(lkt.get("flooding")), "phase=%s" % tt.get("phase"))
	check("ankle_water", p.visible and float(lkt.call("water_y")) > p.global_position.y + 0.1, "pos=%s wy=%.2f" % [p.global_position, float(lkt.call("water_y"))])
	check("wave_dt1", int(tt.get("released")) == 1 and await clear_wave("Wave_DaoTo_1"))
	check("wave2_waits_rise", int(tt.get("released")) == 1)
	await tp(204, 146)
	# báo trước → đợt 2 (quái bơi) → dâng → chạy lên bờ cao đông
	tt.set("low_hold", 0.2)
	for i in 120:
		if str(tt.get("phase")) == "warn":
			break
		await physics_frame
	await secs(1.6)
	check("tide_warns_dip", str(tt.get("phase")) == "warn" and float(lkt.call("water_y")) < 0.6 and int(tt.get("released")) == 2)
	ok = await walk([[204, 140], [204, 136.3], [212, 136.5]], 5.0, true)
	await touch("Tram_DaoTo_BoDong")
	for i in 1800:
		if str(tt.get("phase")) == "high":
			break
		await physics_frame
	check("tide_high_ledge_dry", str(tt.get("phase")) == "high" and absf(float(lkt.call("water_y")) - 2.5) < 0.05 and p.visible and p.global_position.y > 3.0, "pos=%s wy=%.2f" % [p.global_position, float(lkt.call("water_y"))])
	check("planks_float_high", flo("Plank_2").global_position.y > 2.6, "y=%.2f" % flo("Plank_2").global_position.y)
	var w2 := wave("Wave_DaoTo_2")
	var swim_ok := true
	var nswim := 0
	for e in w2.get_children():
		if e is CharacterBody3D and bool(e.get("active")) and not e.call("is_dead"):
			nswim += 1
			swim_ok = swim_ok and (e as Node3D).global_position.y > 1.9
	check("swimmers_float", nswim > 0 and swim_ok, "n=%d" % nswim)
	# lội nước tới ngực: chưa chết; ngập quá đầu: chết → hồi sinh trên bờ cao
	tt.set("high_hold", 999.0)
	tt.set("tide_y", 1.5)
	await tp(204, 146, 0.3)
	await secs(1.2)
	check("tide_wade_alive", p.visible and near(p.global_position, 204, 146, 2.5), "pos=%s" % p.global_position)
	tt.set("tide_y", 2.5)
	var died := false
	for i in 240:
		await physics_frame
		died = died or not p.visible
	await secs(1.5)
	check("tide_drown_respawn_ledge", died and p.visible and p.global_position.y > 2.55 and near(p.global_position, 213, 136.5, 5.5), "pos=%s" % p.global_position)
	check("wave_dt2", await clear_wave("Wave_DaoTo_2"))
	tt.set("high_hold", 8.0)
	tt.set("low_hold", 90.0)
	tt.call("force_phase", "fall")
	for i in 900:
		if str(tt.get("phase")) == "low":
			break
		await physics_frame
	await frames(10)
	check("wave3_on_low", int(tt.get("released")) == 3)
	# đợt 3: quái đất ngập thì đứng im + miễn sát thương, quái bay không; nước rút thì đánh tiếp
	var wv3 := wave("Wave_DaoTo_3")
	for i in 600:
		if bool(wv3.get("running")):
			break
		await physics_frame
	await secs(5.0)
	tt.call("force_phase", "high")
	await secs(1.0)
	var frozen_ok := false
	var fly_free := true
	for e in wv3.get_children():
		if not (e is CharacterBody3D) or not bool(e.get("active")) or e.call("is_dead"):
			continue
		var fn := (e.get_script() as Script).resource_path.get_file()
		if fn.begins_with("desert_vulture"):
			fly_free = fly_free and not bool(tt.call("is_frozen", e))
		elif (e as Node3D).global_position.y < 1.5:
			frozen_ok = frozen_ok or (bool(tt.call("is_frozen", e)) and not e.is_in_group("enemy") and e.process_mode == Node.PROCESS_MODE_DISABLED)
	check("ground_enemy_frozen", frozen_ok)
	check("flyer_not_frozen", fly_free)
	tt.call("force_phase", "low")
	await secs(1.0)
	var thawed := true
	for e in wv3.get_children():
		if e is CharacterBody3D and not e.call("is_dead"):
			thawed = thawed and not bool(tt.call("is_frozen", e))
	check("ground_enemy_thawed", thawed)
	check("wave_dt3", await clear_wave("Wave_DaoTo_3"))
	# đợt 4 (cá sấu + đỉa + ong) ra lúc báo triều dâng
	tt.set("low_hold", 0.2)
	for i in 120:
		if int(tt.get("released")) == 4:
			break
		await physics_frame
	check("wave4_on_warn", int(tt.get("released")) == 4 and str(tt.get("phase")) == "warn")
	check("wave_dt4", await clear_wave("Wave_DaoTo_4"))
	tt.set("low_hold", 90.0)
	tt.call("force_phase", "fall")
	for i in 900:
		if str(tt.get("phase")) == "low":
			break
		await physics_frame
	await frames(10)
	check("elite_on_low", int(tt.get("released")) == 5)
	# tinh anh rơi Ấn 3; triều dâng thì Ấn nổi, dạt vào bờ cao
	check("wave_dt5", await clear_wave("Wave_DaoTo_5"))
	await secs(2.0)
	var s3 := node("Gameplay/Props/Seal_3") as Node3D
	check("seal3_dropped", s3.visible and bool(tt.get("arena_done")), "seal=%s" % s3.global_position)
	s3.global_position = Vector3(200, h(200, 147), 147)
	var sd0 := 99.0
	for dp in tt.get("dry_spots"):
		sd0 = minf(sd0, Vector2(dp.x - 200, dp.z - 147).length())
	tt.call("force_phase", "high")
	await secs(3.0)
	var sd1 := 99.0
	for dp in tt.get("dry_spots"):
		sd1 = minf(sd1, Vector2(dp.x - s3.global_position.x, dp.z - s3.global_position.z).length())
	check("seal3_floats_drifts", s3.global_position.y > 1.4 and sd1 < sd0 - 2.0, "seal=%s sd0=%.1f sd1=%.1f" % [s3.global_position, sd0, sd1])
	tt.call("force_phase", "low")
	await secs(2.0)
	var sp3 := s3.global_position
	var face := puzzle("SealFace")
	check("face_mouth_closed", not bool(face.get("is_open")) and not bool(face.get("mouth_open")))
	await tp(sp3.x + 1.5, sp3.z + 1.5)
	if not picked("Seal_3"):
		ok = await walk([[sp3.x, sp3.z]], 4.0)
	await frames(30)
	check("seal3_picked", picked("Seal_3"), "pos=%s seal=%s" % [p.global_position, sp3])
	await secs(1.0)
	check("seal_face_placed", bool(face.get("is_open")) and int(face.call("placed_count")) == 3, "pos=%s" % p.global_position)
	await secs(4.0)
	await tp(201, 131)
	check("nest_drained", idx("Ho_DaoTo") == 0 and str(tt.get("phase")) == "done" and bool(face.get("mouth_open")))
	await secs(1.5)
	ok = await walk([[201, 125.5]], 3.0)
	check("mouth_walkable", p.global_position.z < 126.3, "pos=%s" % p.global_position)
	var wyd := float(lkt.call("water_y"))
	check("arena_dry_outside_water", wyd < h(200, 146) - 0.15 and wyd > h(172, 140) + 1.0, "wy=%.2f bai=%.2f ngoai=%.2f" % [wyd, h(200, 146), h(172, 140)])
	var ld := lvl.find_child("LilyDecor_3", true, false)
	check("lily_decor_no_block", ld != null and ld.is_in_group("bullet_pass_through"))
	# ================= hồi sinh khô
	await touch("Tram_BaiBun")
	p.global_position = Vector3(215, 1.0, 370)
	var hid := false
	for i in 200:
		await physics_frame
		hid = hid or not p.visible
	await secs(1.0)
	check("drown_respawn_dry", hid and p.visible and p.global_position.y > 4.2, "pos=%s" % p.global_position)


func ok_step(name: String, ok: bool) -> void:
	check(name, ok, "pos=%s" % p.global_position)
