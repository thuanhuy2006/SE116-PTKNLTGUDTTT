extends SceneTree

## Chết / rơi khi đang chơi thật (12/2026): màn là current_scene (đổi scene như từ menu).
## - Rơi xuống nước / vực: màn tối dần (ScreenFade) → về checkpoint, giữ máu → sáng lại.
## - Hết máu: Foxy gục ngã (state dead, vẫn hiện) → đợi hoạt ảnh → màn tối + chữ → về Menu chính (title_screen).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/death_fall_autotest.gd

const MAP := "res://levels/desert/desert.tscn"
const TITLE := "res://ui/title/title_screen.tscn"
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


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)
	change_scene_to_file(MAP)
	await frames(90)
	var lv := current_scene
	check("map_is_current_scene", lv != null and lv.scene_file_path == MAP)
	var p := lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	var spawn: Vector3 = lv.get("respawn_position")
	var hp := p.get_node("Health")
	hp.call("damage", 15.0, p.global_position + Vector3(1, 0, 0))
	await frames(60)
	var hp0 := int(hp.get("hp"))
	# ---- rơi xuống Sông Nam (có KillZone nước)
	p.global_position = Vector3(-45.0, 4.0, 55.0)
	p.velocity = Vector3.ZERO
	var max_a := 0.0
	var teleported_while_dark := false
	for i in 150:
		await physics_frame
		var a := _fade_alpha()
		max_a = maxf(max_a, a)
		if a > 0.9 and p.global_position.distance_to(spawn) < 3.0:
			teleported_while_dark = true
	check("fall_fades_to_black", max_a > 0.95, "max alpha %.2f" % max_a)
	check("fall_teleports_while_dark", teleported_while_dark)
	await frames(60)
	check("fall_fades_back", _fade_alpha() < 0.05 and p.global_position.distance_to(spawn) < 3.0, "a=%.2f pos=%s" % [_fade_alpha(), p.global_position])
	check("fall_keeps_hp", int(hp.get("hp")) == hp0, "%d → %d" % [hp0, int(hp.get("hp"))])
	# ---- hết máu
	hp.call("damage", 999.0, p.global_position + Vector3(1, 0, 0))
	await frames(40)
	var st := str(p.get("fsm").get("current_state").name).to_lower()
	check("death_dead_state_visible", st == "dead" and p.visible and current_scene == lv, "state=%s" % st)
	await frames(90)
	check("death_waits_for_anim", current_scene == lv and _fade_alpha() < 0.1, "a=%.2f" % _fade_alpha())
	var went := false
	for i in 600:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == TITLE:
			went = true
			break
	check("death_goes_to_title_menu", went)
	await frames(90)
	check("menu_fades_in", _fade_alpha() < 0.05, "a=%.2f" % _fade_alpha())
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
