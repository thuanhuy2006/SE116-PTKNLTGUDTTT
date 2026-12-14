extends SceneTree

## Rơi nước / khe / dung nham + chết ở map Núi và hang (12/2026): dùng chung hoạt ảnh với 3 map kia.
## Map Núi không dùng KillZone mà dùng LavaHazardZone – vùng này gọi Level.fall_to khi màn là current_scene:
## - nước / khe: màn tối dần có chữ → về checkpoint, giữ máu → sáng lại
## - dung nham: trừ máu, rồi như trên; hết máu vì dung nham → gục ngã TẠI CHỖ (không dịch chuyển xác)
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_fall_autotest.gd

const REGION := "res://levels/mountain/mountain_region.tscn"
const CAVES := "res://levels/mountain/mountain_caves.tscn"
var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _fade_alpha() -> float:
	var sf := root.get_node_or_null("ScreenFade")
	if sf == null:
		return 0.0
	return (sf.get("_rect") as ColorRect).color.a


## Gọi vùng nguy hiểm, theo dõi: màn tối hẳn, dịch chuyển lúc tối, sáng lại
func _fall(tag: String, lv: Node, p: CharacterBody3D, zone: Node) -> void:
	var hp := p.get_node("Health")
	await frames(70)  # hết bất tử của lần trước
	var hp0 := int(hp.get("hp"))
	# đặt Foxy vào giữa vùng (như vừa rơi xuống nước / khe / dung nham)
	p.global_position = (zone as Node3D).global_position
	p.velocity = Vector3.ZERO
	p.set("_air_top_y", p.global_position.y)
	var start := p.global_position
	zone.call("trigger_burn", p)
	check(tag + "_starts_respawning", bool(lv.get("is_respawning")))
	check(tag + "_not_moved_instantly", p.global_position.distance_to(start) < 0.5)
	var max_a := 0.0
	var moved_dark := false
	var prev := p.global_position
	for i in 150:
		await physics_frame
		var a := _fade_alpha()
		max_a = maxf(max_a, a)
		# dịch chuyển = nhảy vọt > 2 m trong 1 khung, đúng lúc màn đang tối
		if a > 0.9 and p.global_position.distance_to(prev) > 2.0:
			moved_dark = true
		prev = p.global_position
	check(tag + "_fades_to_black", max_a > 0.95, "max alpha %.2f" % max_a)
	check(tag + "_teleports_while_dark", moved_dark)
	await frames(60)
	check(tag + "_fades_back", _fade_alpha() < 0.05 and not bool(lv.get("is_respawning")), "a=%.2f" % _fade_alpha())
	var lost := hp0 - int(hp.get("hp"))
	var want := int(zone.get("damage_amount"))
	check(tag + "_hp", lost == want, "mất %d (cần %d)" % [lost, want])


func _load(path: String) -> Node:
	change_scene_to_file(path)
	await frames(120)
	var lv := current_scene
	check("loaded_" + path.get_file(), lv != null and lv.scene_file_path == path)
	# quái đứng gần checkpoint đánh Foxy lúc test chờ → làm sai số máu
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	return lv


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)
	# ---------------- map Núi
	var lv: Node = await _load(REGION)
	var p := lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	var hz := lv.get_node("Gameplay/Hazards")
	await _fall("region_water", lv, p, hz.get_node("WaterHazardZone_SongNuiXanh"))
	await _fall("region_gorge", lv, p, hz.get_node("GorgeReturnZone"))
	await _fall("region_lava", lv, p, hz.get_node("LavaHazardZone_Upper"))
	# hết máu vì dung nham → gục tại chỗ
	await frames(70)
	var hp := p.get_node("Health")
	hp.set("hp", 5)
	var at := p.global_position
	hz.get_node("LavaHazardZone_Upper").call("trigger_burn", p)
	await frames(40)
	var st := str(p.get("fsm").get("current_state").name).to_lower()
	check("lava_death_dead_state", st == "dead" and p.visible, "state=%s" % st)
	check("lava_death_stays_in_place", p.global_position.distance_to(at) < 1.0, "%s → %s" % [at, p.global_position])
	# đợi về menu rồi thử hang
	for i in 600:
		await physics_frame
		if current_scene != lv:
			break
	await frames(60)
	# ---------------- hang
	lv = await _load(CAVES)
	p = lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	await _fall("caves_water", lv, p, lv.get_node("Gameplay/Cave1_Mine1/WaterHazard_Mine1"))
	await _fall("caves_lava", lv, p, lv.get_node("Gameplay/Cave3_MagmaMine/LavaHazardZone_CaveMagma"))
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
