extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động chấp nhận HUD (Ticket 06):
## - Khung cáo ngang 8 tinh thể PlayerStatusCluster (351 x 148 @ 648p), shader GL Compatibility,
##   hạt lửa phía sau tinh thể chỉ bật khi đạt 4/4 điểm, tia mặt trời và tia lửa khi nộ đầy 100%.
## - Thanh máu boss ThreeSliceFrame shader (768 x 76 @ 648p), tên dài không cắt, không chồng Hint/SkillTree.
## - WeaponSlot nền tối đặc đọc rõ trên tán lá, LockIcon SVG dựng sẵn trong scene, không func _draw().
## - MessageBanner và Counter phong cách espresso-slate viền vàng cổ với font be_vietnam_pro_medium.ttf.
## - Gỡ bỏ Amber counter khỏi GameHud.
## - HudFeedback và DamageNumbers thụ động dựng sẵn trong .tscn do HudHost tạo.
## - Quét passivity toàn bộ 12 script thành phần và 9 scene thành phần (không bỏ dở sau nhóm [1]).

const GAUGE_SCENE := "res://ui/components/gauge_widget.tscn"
const FRAME_SCENE := "res://ui/components/circular_frame_widget.tscn"
const SLOT_SCENE := "res://ui/hud/weapon_slot.tscn"
const CLUSTER_SCENE := "res://ui/hud/player_status_cluster.tscn"
const BAR_SCENE := "res://ui/hud/weapon_bar.tscn"
const BOSS_SCENE := "res://ui/hud/boss_status_bar.tscn"
const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const FEEDBACK_SCENE := "res://ui/hud/hud_feedback.tscn"
const DAMAGE_SCENE := "res://ui/hud/damage_numbers.tscn"
const CONTRACT_GD := "res://ui/hud/hud_contract.gd"
const HOST_TEST_SCENE := "res://tests/hud_host_test.tscn"
const FOXY_SCENE := "res://entities/player_3d/foxy_3d.tscn"
const HOST_GD := "res://ui/hud/hud_host.gd"

const FOX_ASPECT := 957.0 / 403.0
const BOSS_TEX_SIZE := Vector2(1608.0, 300.0)
const BOSS_APERTURE := Rect2(238.0, 149.0, 1248.0, 64.0)
const BOSS_SLICE_LEFT := 900.0
const BOSS_SLICE_RIGHT := 1150.0

const COMPONENT_SCRIPTS: Array[String] = [
	"res://ui/components/gauge_widget.gd",
	"res://ui/components/circular_frame_widget.gd",
	"res://ui/components/three_slice_frame.gd",
	"res://ui/hud/weapon_slot.gd",
	"res://ui/hud/player_status_cluster.gd",
	"res://ui/hud/weapon_bar.gd",
	"res://ui/hud/boss_status_bar.gd",
	"res://ui/hud/game_hud.gd",
	"res://ui/hud/message_banner.gd",
	"res://ui/hud/hud_feedback.gd",
	"res://ui/hud/damage_numbers.gd",
	"res://ui/hud/hud_contract.gd",
]

const TOOL_SCRIPTS: Array[String] = [
	"res://ui/components/gauge_widget.gd",
	"res://ui/components/circular_frame_widget.gd",
	"res://ui/components/three_slice_frame.gd",
	"res://ui/hud/weapon_slot.gd",
	"res://ui/hud/message_banner.gd",
	"res://ui/hud/player_status_cluster.gd",
	"res://ui/hud/weapon_bar.gd",
	"res://ui/hud/boss_status_bar.gd",
	"res://ui/hud/game_hud.gd",
	"res://ui/hud/hud_feedback.gd",
	"res://ui/hud/damage_numbers.gd",
]

const COMPONENT_SCENES: Array[String] = [
	"res://ui/hud/game_hud.tscn",
	"res://ui/hud/player_status_cluster.tscn",
	"res://ui/hud/weapon_bar.tscn",
	"res://ui/hud/boss_status_bar.tscn",
	"res://ui/hud/weapon_slot.tscn",
	"res://ui/hud/hud_feedback.tscn",
	"res://ui/hud/damage_numbers.tscn",
	"res://ui/components/gauge_widget.tscn",
	"res://ui/components/circular_frame_widget.tscn",
]

const FORBIDDEN_TOKENS: Array[String] = [
	"change_scene", "quit", "mouse_mode", "Input.", "save", "paused",
	"get_nodes_in_group", "DayNight", "Health", "current_weapon", "tr(", "func _draw",
	"add_child", "load(", "preload(", "get_tree", "process_mode",
	"_input", "_unhandled_input", "_unhandled_key_input", "InputMap",
	"GameManager", "SaveManager", "AudioManager", "SettingsManager",
	"EndlessRunManager", "DialogueManager", "get_camera_3d",
]


class FullSource:
	extends RefCounted
	signal player_health_changed(current: float, max_val: float)
	signal ultimate_charge_changed(current: float, max_val: float)
	signal weapon_resource_changed(current: float, max_val: float)
	signal active_weapon_changed(weapon_index: int)
	signal day_phase_changed(is_day: bool)
	signal boss_health_changed(current: float, max_val: float)
	signal boss_active_changed(active: bool)


class SubsetSource:
	extends RefCounted
	signal player_health_changed(current: float, max_val: float)
	signal day_phase_changed(is_day: bool)


class WrongAritySource:
	extends RefCounted
	signal player_health_changed(current: float, max_val: float, extra: int)
	signal day_phase_changed(is_day: bool)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE

	print("[1] Check 1: cấu trúc scene authored (1152x648) + tool script")
	await _section_authored_preview()

	print("[2] Check 2 + 13: sizing theo tỷ lệ trên 4 canvas + không chồng lấn")
	await _section_ratio_sizing_anchors()

	print("[3] Check 3 + 4: cụm cáo 8 tinh thể (hạt lửa 4/4, tia sáng nộ 100%, vệt mất máu)")
	await _section_fox_cluster_behavior()

	print("[4] Check 7 + 8: weapon gauge màu + weapon bar nền tối + LockIcon SVG")
	await _section_weapon_gauge_bar()

	print("[5] Check 9: ngày-đêm indicator")
	await _section_day_night()

	print("[6] Check 10: boss bar ThreeSliceFrame + tên dài không cắt + dọn khoảng SkillTree")
	await _section_boss_bar()

	print("[7] Check 11: hợp đồng bind nguồn -> setter")
	await _section_contract()

	print("[8] Check 12: quét passivity toàn bộ 12 script và 9 scene")
	await _section_passivity()

	print("[9] Check 14: unique names + scene_file_path + host scene")
	await _section_hygiene_host_scene()

	print("[10] Seam D: host wiring headless (signal thật + HudFeedback + DamageNumbers)")
	await _section_host_wiring()

	print("[11] ADR 0008: chuyển tiếp export composite và ranh giới GameHud")
	await _section_composite_export_forwarding()

	_report_and_quit()


func _checked_load(path: String) -> PackedScene:
	var packed: PackedScene = load(path)
	check(packed != null, "load được " + path)
	return packed


func _make_hud(packed: PackedScene) -> Control:
	var hud := packed.instantiate() as Control
	root.add_child(hud)
	await frames(2)
	return hud


func _set_canvas(w: int, h: int) -> void:
	root.size = Vector2i(w, h)
	await frames(2)


func _is_slot_active(slot: Control) -> bool:
	return slot.get_theme_stylebox("panel") == (slot.get("active_style") as StyleBox)


func _boss_expected_size(w: float, h: float) -> Vector2:
	var side_margin := 0.038580 * h
	var outer_w := minf(0.666667 * w, maxf(1.0, w - 2.0 * side_margin))
	var outer_h := maxf(1.0, 0.117284 * h)
	var s := outer_h / BOSS_TEX_SIZE.y
	var caps := (BOSS_SLICE_LEFT + BOSS_TEX_SIZE.x - BOSS_SLICE_RIGHT) * s
	if caps > outer_w:
		s *= outer_w / caps
		outer_h = BOSS_TEX_SIZE.y * s
	return Vector2(outer_w, outer_h)


func _section_authored_preview() -> void:
	var cluster_packed := _checked_load(CLUSTER_SCENE)
	var bar_packed := _checked_load(BAR_SCENE)
	var boss_packed := _checked_load(BOSS_SCENE)
	var hud_packed := _checked_load(HUD_SCENE)
	var fb_packed := _checked_load(FEEDBACK_SCENE)
	var dn_packed := _checked_load(DAMAGE_SCENE)
	if not all_valid([cluster_packed, bar_packed, boss_packed, hud_packed, fb_packed, dn_packed]):
		return

	print("    [1a] PlayerStatusCluster: khung cáo ngang 8 tinh thể 351x148")
	var cluster := cluster_packed.instantiate() as Control
	root.add_child(cluster)
	await frames(2)
	var aura := cluster.get_node_or_null("%BehindReadyAura") as ColorRect
	var fire_root := cluster.get_node_or_null("%CrystalFire") as Control
	var avatar := cluster.get_node_or_null("%Avatar") as Control
	var fills := cluster.get_node_or_null("%GaugeFills") as ColorRect
	var frame := cluster.get_node_or_null("%Frame") as TextureRect
	var hp_lbl := cluster.get_node_or_null("%HpReadout") as Label
	var key_lbl := cluster.get_node_or_null("%UltKeyLabel") as Label
	var ult_sparks := cluster.get_node_or_null("%UltReadySparks") as CPUParticles2D
	check(all_valid([aura, fire_root, avatar, fills, frame, hp_lbl, key_lbl, ult_sparks]),
		"cluster: đủ 8 lớp chuẩn của khung cáo 8 tinh thể")
	check(absf(cluster.size.x - 351.0) <= 0.5 and absf(cluster.size.y - 148.0) <= 0.5,
		"cluster preview 351x148 (thực tế %s)" % cluster.size)
	check(aura.get_index() < fire_root.get_index()
		and fire_root.get_index() < avatar.get_index()
		and avatar.get_index() < fills.get_index()
		and fills.get_index() < frame.get_index()
		and frame.get_index() < key_lbl.get_index(),
		"cluster: thứ tự lớp sau-tới-trước đúng đặc tả (aura < lửa < avatar < fills < frame < R)")
	check(fire_root.get_child_count() == 8, "cluster: đủ 8 node CrystalFire_0..7 phía sau khung")
	check(frame.texture != null and frame.texture.resource_path == "res://assets/ui/frame_player_fox.webp",
		"cluster: Frame dùng res://assets/ui/frame_player_fox.webp")
	var gm := fills.material as ShaderMaterial
	var mask_tex := gm.get_shader_parameter("mask_tex") as Texture2D if gm != null else null
	var pot_tex := gm.get_shader_parameter("ult_potion_tex") as Texture2D if gm != null else null
	check(mask_tex != null and mask_tex.resource_path == "res://assets/ui/mask_player_fox_apertures.webp"
		and pot_tex != null and pot_tex.resource_path == "res://assets/ui/fill_totem_ult_potion.webp",
		"cluster: GaugeFills shader gắn đủ mask và ult_potion texture")
	check(cluster.get("crystal_texture") == null and not FileAccess.file_exists("res://assets/ui/fill_totem_crystal.webp"),
		"cluster: đã gỡ bỏ texture năng lượng cũ fill_totem_crystal.webp")
	check(key_lbl.text == "R", "cluster: UltKeyLabel authored chữ 'R'")
	check(hp_lbl.text == "100 / 100", "cluster: HpReadout authored '100 / 100'")
	cluster.free()

	print("    [1b] WeaponBar: 4 ô 48x48 nền espresso-slate đặc + viền đồng/vàng + LockIcon SVG")
	var bar := bar_packed.instantiate() as Control
	root.add_child(bar)
	await frames(2)
	var slots := bar.get_node("Slots") as VBoxContainer
	check(slots != null and slots.get_child_count() == 4, "bar có 4 slot")
	check(slots.get_theme_constant("separation") == 8, "Slots separation 8")
	check(absf(bar.size.x - 48.0) <= 0.5 and absf(bar.size.y - 216.0) <= 0.5,
		"bar preview 48x216 (thực tế %s)" % bar.size)
	var slot_ok := true
	for i in 4:
		var slot := slots.get_child(i) as Control
		var n_sb := slot.get("normal_style") as StyleBoxFlat
		var a_sb := slot.get("active_style") as StyleBoxFlat
		var lock_node := slot.get_node_or_null("LockIcon") as TextureRect
		if n_sb == null or a_sb == null or n_sb.bg_color.a < 0.80 or a_sb.bg_color.a < 0.90:
			slot_ok = false
		if lock_node == null or lock_node.texture == null or lock_node.texture.resource_path != "res://assets/ui/icon-lock.svg":
			slot_ok = false
	check(slot_ok, "bốn WeaponSlot có nền tối đặc (>=0.80 alpha) và LockIcon icon-lock.svg dựng sẵn")
	bar.free()

	print("    [1c] BossStatusBar: 768x76, ThreeSliceFrame TextureRect khớp root frame_texture")
	var boss := boss_packed.instantiate() as Control
	root.add_child(boss)
	await frames(2)
	check(not boss.visible, "boss root authored visible = false")
	check(absf(boss.size.x - 768.0) <= 0.5 and absf(boss.size.y - 76.0) <= 0.5,
		"boss preview 768x76 (thực tế %s)" % boss.size)
	var boss_frame := boss.get_node_or_null("Frame") as TextureRect
	var boss_root_tex := boss.get("frame_texture") as Texture2D
	var boss_gauge := boss.get_node_or_null("%Gauge") as Control
	var boss_title := boss.get_node_or_null("%Title") as Label
	check(boss_frame != null and boss_frame.get_index() > boss_gauge.get_index(),
		"boss Frame là TextureRect nằm trên Gauge")
	check(boss_frame != null and boss_frame.texture == boss_root_tex
		and boss_frame.texture != null and boss_frame.texture.resource_path.ends_with("frame_boss_dragon.png"),
		"boss Frame texture khớp root frame_texture (frame_boss_dragon.png)")
	check(boss_frame != null and boss_frame.material is ShaderMaterial,
		"boss Frame gắn ShaderMaterial 3 lát")
	check(boss_title != null and not boss_title.visible and boss_title.size.x >= 400.0,
		"boss Title ẩn mặc định và mở rộng >= 400px tại 648p (thực tế %.1f)" % boss_title.size.x)
	boss.free()

	print("    [1d] GameHud: Amber đã gỡ, MessageBanner & Counter espresso-slate, chừa khoảng WeaponBar")
	await _set_canvas(1152, 648)
	var hud := hud_packed.instantiate() as Control
	root.add_child(hud)
	await frames(2)
	check(hud.get_node_or_null("%Amber") == null and hud.get("amber_font_ratio") == null,
		"GameHud đã gỡ bỏ Amber counter")
	var pc := hud.get_node("PlayerCluster") as Control
	var wb := hud.get_node("WeaponBar") as Control
	check(pc.position.y + pc.size.y <= wb.position.y - 10.0,
		"PlayerCluster (end.y=%.1f) chừa khoảng sạch trên WeaponBar (top=%.1f)" % [pc.position.y + pc.size.y, wb.position.y])
	var banner := hud.get_node("%MessageBanner") as Label
	var counter := hud.get_node("%Counter") as Label
	var b_sb := banner.get_theme_stylebox("normal") as StyleBoxFlat
	var c_sb := counter.get_theme_stylebox("normal") as StyleBoxFlat
	check(b_sb != null and b_sb.bg_color.r < 0.2 and b_sb.border_width_left == 1,
		"MessageBanner dùng StyleBoxFlat espresso-slate viền vàng mảnh")
	check(c_sb != null and c_sb.bg_color.r < 0.2 and c_sb.border_width_left == 1,
		"Counter dùng StyleBoxFlat espresso-slate viền vàng mảnh")
	var b_font := banner.get_theme_font("font")
	check(b_font != null and b_font.resource_path.ends_with("be_vietnam_pro_medium.ttf"),
		"MessageBanner dùng be_vietnam_pro_medium.ttf")
	var boss_in_hud := hud.get_node("BossBar") as Control
	check(absf(boss_in_hud.position.x - 192.0) <= 0.5 and absf(boss_in_hud.position.y - 556.0) <= 0.5,
		"BossBar tại (192, 556) trên 1152x648 (thực tế %s)" % boss_in_hud.position)
	hud.free()

	print("    [1e] HudFeedback & DamageNumbers scenes + assets + @tool")
	var fb := fb_packed.instantiate() as Control
	root.add_child(fb)
	await frames(2)
	var bag_icon := fb.get_node_or_null("%Bag/Icon") as TextureRect
	var skill_icon := fb.get_node_or_null("%SkillTree/Icon") as TextureRect
	check(bag_icon != null and bag_icon.texture != null and bag_icon.texture.resource_path == "res://assets/ui/icon-hud-book.svg",
		"HudFeedback Bag dùng icon-hud-book.svg")
	check(skill_icon != null and skill_icon.texture != null and skill_icon.texture.resource_path == "res://assets/ui/icon-hud-skill-tree.svg",
		"HudFeedback SkillTree dùng icon-hud-skill-tree.svg")
	var mat_icons: Dictionary = fb.get("material_icons")
	check(mat_icons.has("amber") and mat_icons.has("sand_gem") and mat_icons.has("swamp_scale")
		and mat_icons.has("fire_stone") and mat_icons.has("skill_book"),
		"HudFeedback gắn đủ 5 icon nguyên liệu mat_*.webp")
	fb.free()

	var dn := dn_packed.instantiate() as Control
	root.add_child(dn)
	await frames(2)
	check(dn.get_child_count() == 24, "DamageNumbers có sẵn 24 slot trong scene")
	dn.free()

	var tool_ok := true
	for path in TOOL_SCRIPTS:
		var text := FileAccess.get_file_as_string(path)
		if text == "" or not text.contains("@tool"):
			tool_ok = false
			print("    - %s thiếu @tool" % path)
	check(tool_ok, "%d script thành phần đều là @tool" % TOOL_SCRIPTS.size())


func _section_ratio_sizing_anchors() -> void:
	for canvas: Vector2i in [Vector2i(1920, 1080), Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1536, 648)]:
		await _set_canvas(canvas.x, canvas.y)
		var hud := await _make_hud(_checked_load(HUD_SCENE))
		var w := float(canvas.x)
		var h := float(canvas.y)
		var pc := hud.get_node("PlayerCluster") as Control
		var bar := hud.get_node("WeaponBar") as Control
		var boss := hud.get_node("BossBar") as Control
		var hint := hud.get_node("%Hint") as Label
		var exp_ch := roundf(0.228395 * h)
		var exp_cw := roundf(exp_ch * FOX_ASPECT)
		check(absf(pc.size.x - exp_cw) <= 1.5 and absf(pc.size.y - exp_ch) <= 1.5,
			"canvas %s: PlayerCluster ≈ %.0fx%.0f (thực tế %s)" % [canvas, exp_cw, exp_ch, pc.size])
		check(pc.position.y + pc.size.y <= bar.position.y + 0.5,
			"canvas %s: PlayerCluster (%.1f) không chồng WeaponBar (%.1f)" % [canvas, pc.position.y + pc.size.y, bar.position.y])
		var exp_boss := _boss_expected_size(w, h)
		check(absf(boss.size.x - exp_boss.x) <= 1.5 and absf(boss.size.y - exp_boss.y) <= 1.5,
			"canvas %s: BossBar ≈ %.1fx%.1f (thực tế %s)" % [canvas, exp_boss.x, exp_boss.y, boss.size])
		check(boss.position.x >= 0.038580 * h - 1.5 and boss.position.x + boss.size.x <= w - 0.038580 * h + 1.5,
			"canvas %s: BossBar nằm gọn trong lề ngang" % canvas)
		hud.call("show_hint", "Nhấn T để tương tác")
		hud.call("set_boss_active", true)
		await frames(2)
		var hint_bottom := hint.global_position.y + float(maxi(1, hint.get_visible_line_count())) * float(hint.get_line_height())
		check(hint_bottom <= boss.global_position.y + 0.5,
			"canvas %s: Hint (%.1f) không chồng BossBar (%.1f)" % [canvas, hint_bottom, boss.global_position.y])
		hud.free()
	await _set_canvas(1152, 648)


func _section_fox_cluster_behavior() -> void:
	var cluster := _checked_load(CLUSTER_SCENE).instantiate() as Control
	root.add_child(cluster)
	cluster.call("apply_viewport_height", 648.0)
	await frames(2)
	var fills := cluster.get_node("%GaugeFills") as ColorRect
	var aura := cluster.get_node("%BehindReadyAura") as ColorRect
	var gmat := fills.material as ShaderMaterial
	var amat := aura.material as ShaderMaterial
	var fires := cluster.get_node("%CrystalFire") as Control
	var sparks := cluster.get_node("%UltReadySparks") as CPUParticles2D

	# Kiểm tra tỷ lệ 8 tinh thể trên toàn bộ thanh năng lượng + trượt mượt + lửa chỉ bật khi viên đầy 1.0
	cluster.call("set_weapon_resource", 0.0, 20.0)
	await frames(16)
	check(is_equal_approx(float(gmat.get_shader_parameter("weapon_crystals")), 0.0)
		and not fires.get_node("CrystalFire_0").emitting,
		"0/20 năng lượng: weapon_crystals = 0.0 và tắt lửa cả 8 tinh thể")

	cluster.call("set_weapon_resource", 20.0, 20.0)
	await frames(2)
	var mid_crystals := float(gmat.get_shader_parameter("weapon_crystals"))
	check(mid_crystals > 0.0 and mid_crystals < 8.0,
		"0 -> 20/20 trượt mượt giữa chừng sau 2 khung (thực tế %.2f)" % mid_crystals)
	await frames(16)
	var all_lit := true
	for i in 8:
		if not fires.get_node("CrystalFire_%d" % i).emitting:
			all_lit = false
	check(is_equal_approx(float(gmat.get_shader_parameter("weapon_crystals")), 8.0) and all_lit,
		"20/20 năng lượng: lấp đầy đủ 8 tinh thể và bật lửa cả 8 viên")

	cluster.call("set_weapon_resource", 1.0, 20.0)
	await frames(16)
	check(absf(float(gmat.get_shader_parameter("weapon_crystals")) - 0.4) <= 0.01
		and not fires.get_node("CrystalFire_0").emitting,
		"1/20 năng lượng: tinh thể #1 đầy 0.4 (chưa bật lửa)")

	cluster.call("set_weapon_resource", 7.0, 20.0)
	await frames(16)
	check(absf(float(gmat.get_shader_parameter("weapon_crystals")) - 2.8) <= 0.01
		and fires.get_node("CrystalFire_0").emitting
		and fires.get_node("CrystalFire_1").emitting
		and not fires.get_node("CrystalFire_2").emitting
		and not fires.get_node("CrystalFire_7").emitting,
		"7/20 năng lượng: 2.8 tinh thể -> chỉ 2 viên đầy phát lửa (viên #3 ở 0.8 tắt lửa)")

	cluster.call("set_weapon_resource", 7.5, 20.0)
	await frames(16)
	check(absf(float(gmat.get_shader_parameter("weapon_crystals")) - 3.0) <= 0.01
		and fires.get_node("CrystalFire_2").emitting
		and not fires.get_node("CrystalFire_3").emitting,
		"7.5/20 năng lượng: 3.0 tinh thể -> viên #3 vừa đầy bật lửa")
	check(is_equal_approx(float(gmat.get_shader_parameter("weapon_crystals")), 3.0)
		and is_equal_approx(float(amat.get_shader_parameter("weapon_crystals")), 3.0),
		"weapon_crystals đẩy đồng bộ tới cả hai shader")

	cluster.call("set_weapon_resource", 30.0, 30.0)
	await frames(16)
	var endless_lit := true
	for i in 8:
		if not fires.get_node("CrystalFire_%d" % i).emitting:
			endless_lit = false
	check(is_equal_approx(float(gmat.get_shader_parameter("weapon_crystals")), 8.0) and endless_lit,
		"30/30 năng lượng (Vô Tận): lấp đầy đủ 8 tinh thể và bật lửa cả 8 viên")

	cluster.call("set_weapon_resource", 19.999, 20.0)
	await frames(16)
	check(float(gmat.get_shader_parameter("weapon_crystals")) < 8.0
		and not fires.get_node("CrystalFire_7").emitting,
		"19.999/20 năng lượng: chặn dưới 8.0 và tắt lửa tinh thể #8")

	cluster.call("set_weapon_resource", 2.499, 20.0)
	await frames(16)
	check(not fires.get_node("CrystalFire_0").emitting,
		"2.499/20 năng lượng: chưa đủ 2.5 nên tắt lửa tinh thể #1")

	cluster.call("set_weapon_resource", 25.0, 20.0)
	await frames(16)
	var over_lit := true
	for i in 8:
		if not fires.get_node("CrystalFire_%d" % i).emitting:
			over_lit = false
	check(is_equal_approx(float(cluster.get("weapon_current")), 20.0)
		and is_equal_approx(float(gmat.get_shader_parameter("weapon_crystals")), 8.0) and over_lit,
		"25/20 năng lượng: kẹp về 20/20, lấp đầy 8.0 và bật lửa cả 8 viên")

	cluster.call("set_weapon_resource", 29.999, 30.0)
	await frames(16)
	check(float(gmat.get_shader_parameter("weapon_crystals")) < 8.0
		and not fires.get_node("CrystalFire_7").emitting,
		"29.999/30 năng lượng (Vô Tận): chặn dưới 8.0 và tắt lửa tinh thể #8")

	# Nộ 100% -> tia sáng + hạt vàng
	cluster.call("set_ultimate", 100.0, 100.0)
	await frames(2)
	check(sparks.emitting and float(amat.get_shader_parameter("ult_ratio")) >= 0.999,
		"Nộ 100% bật UltReadySparks và tia mặt trời trên BehindReadyAura")
	cluster.call("set_ultimate", 40.0, 100.0)
	await frames(2)
	check(not sparks.emitting, "Nộ < 100% tắt UltReadySparks")

	# Máu mất -> vệt damage_ratio lớn hơn hp_ratio
	cluster.call("set_hp", 60.0, 100.0)
	await frames(2)
	check((cluster.get_node("%HpReadout") as Label).text == "60 / 100", "HpReadout cập nhật '60 / 100'")
	check(float(gmat.get_shader_parameter("hp_damage_ratio")) > float(gmat.get_shader_parameter("hp_ratio")),
		"Mất máu để lại vệt hp_damage_ratio > hp_ratio")
	cluster.call("set_hp", 100.0, 100.0)
	await frames(2)
	check(is_equal_approx(float(gmat.get_shader_parameter("hp_damage_ratio")), 1.0),
		"Hồi đầy máu cắt vệt damage indicator")
	cluster.free()


func _section_weapon_gauge_bar() -> void:
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	var pc := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var slots := bar.get_node("Slots") as VBoxContainer
	var colors: Array = hud.get("weapon_colors")

	hud.call("set_weapon_resource", 16.0, 20.0)
	check(float(pc.get("weapon_current")) == 16.0 and float(pc.get("weapon_max")) == 20.0,
		"set_weapon_resource(16, 20) đẩy đúng sang PlayerCluster")
	hud.call("set_active_weapon", 1)
	check(_is_slot_active(slots.get_child(1) as Control) and not _is_slot_active(slots.get_child(0) as Control),
		"set_active_weapon(1) chỉ làm sáng ô Fan")
	check((pc.get("weapon_crystal_color") as Color).is_equal_approx(colors[1]),
		"màu tinh thể chuyển theo weapon_colors[1]")

	var inactive_slot := slots.get_child(0) as Control
	var icon0 := inactive_slot.get_node("Icon") as TextureRect
	check(inactive_slot.modulate.a >= 0.99 and icon0.self_modulate.a < 0.9,
		"ô không chọn giữ nền đặc (modulate.a=1) và chỉ làm dịu icon")

	hud.call("set_weapon_locks", [false, false, true, false])
	var locked_slot := slots.get_child(2) as Control
	var lock_icon := locked_slot.get_node("LockIcon") as TextureRect
	var locked_w_icon := locked_slot.get_node("Icon") as TextureRect
	check(lock_icon.visible and locked_w_icon.self_modulate.a <= 0.35,
		"ô khóa hiện LockIcon SVG và làm mờ bóng vũ khí phía sau")
	hud.free()


func _section_day_night() -> void:
	await _set_canvas(1152, 1080)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	var ind := hud.get_node("DayNightIndicator") as Control
	var pivot := ind.get_node("ApertureClip/DialPivot") as Control
	check(ind.visible, "DayNightIndicator luôn hiện")
	hud.call("set_day_phase", false)
	await frames(25)
	check(absf(pivot.rotation_degrees + 180.0) <= 0.5, "set_day_phase(false) xoay -180 deg")
	hud.call("set_day_phase", true)
	await frames(25)
	check(absf(pivot.rotation_degrees) <= 0.5, "set_day_phase(true) xoay 0 deg")
	hud.free()
	await _set_canvas(1152, 648)


func _section_boss_bar() -> void:
	await _set_canvas(1152, 648)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	var fb := _checked_load(FEEDBACK_SCENE).instantiate() as Control
	root.add_child(fb)
	fb.call("apply_viewport_size", Vector2(1152.0, 648.0))
	fb.call("set_skill_visible", true)
	await frames(2)
	var boss := hud.get_node("BossBar") as Control
	var title_lbl := boss.get_node("%Title") as Label
	var skill_btn := fb.get_node("%SkillTree") as Control
	hud.call("set_boss_active", true)
	var long_title := "Elderroot - Cổ Thụ Hộ Vệ"
	hud.call("set_boss_title", long_title)
	await frames(2)
	var tfont := title_lbl.get_theme_font("font")
	var tfs := title_lbl.get_theme_font_size("font_size")
	var text_w := tfont.get_string_size(long_title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
	check(title_lbl.visible and title_lbl.size.x >= text_w,
		"BossBar Title (%.1f px) chứa trọn '%s' (%.1f px)" % [title_lbl.size.x, long_title, text_w])
	check(boss.position.x + boss.size.x <= skill_btn.position.x - 16.0,
		"BossBar mép phải (%.1f) cách sạch SkillTree (%.1f)" % [boss.position.x + boss.size.x, skill_btn.position.x])
	var boss_gauge := boss.get_node("%Gauge") as Control
	var boss_fill := boss_gauge.get_node("Fill") as ColorRect
	hud.call("set_boss_shield", true)
	check(boss_fill.color.is_equal_approx(Color(0.55, 0.6, 0.65)), "set_boss_shield(true) -> màu khiên")
	hud.call("set_boss_shield", false)
	check(boss_fill.color.is_equal_approx(Color("#EB3434")), "set_boss_shield(false) -> #EB3434")
	hud.call("set_boss_stages", 1, 2)
	check((boss.get_node("%StagePips") as HBoxContainer).visible, "set_boss_stages hiện StagePips")
	hud.call("set_boss_health", 70.0, 100.0)
	check((boss_gauge.get_node("Value") as Label).text == "70 / 100", "Boss readout '70 / 100'")
	fb.free()
	hud.free()


func _section_contract() -> void:
	var contract_script: Script = load(CONTRACT_GD)
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	var pc := hud.get_node("PlayerCluster") as Control
	var boss := hud.get_node("BossBar") as Control
	var full := FullSource.new()
	check(int(contract_script.call("bind", hud, full)) == 7, "FullSource -> bind trả 7")
	full.player_health_changed.emit(70.0, 100.0)
	check(float(pc.get("hp_current")) == 70.0, "player_health_changed đẩy sang PlayerCluster")
	full.boss_active_changed.emit(true)
	full.boss_health_changed.emit(80.0, 100.0)
	check(boss.visible and float((boss.get_node("Gauge") as Control).get("value")) == 80.0,
		"boss signal đẩy tới BossBar")
	check(int(contract_script.call("bind", hud, full)) == 0, "bind idempotent trả 0")
	var subset := SubsetSource.new()
	check(int(contract_script.call("bind", hud, subset)) == 2, "SubsetSource -> bind trả 2")
	var wrong := WrongAritySource.new()
	check(int(contract_script.call("bind", hud, wrong)) == 1, "WrongAritySource -> bind trả 1")
	hud.free()


func _section_passivity() -> void:
	var token_ok := true
	for path in COMPONENT_SCRIPTS:
		var text := FileAccess.get_file_as_string(path)
		if text == "":
			token_ok = false
			print("    - không đọc được %s" % path)
			continue
		for token in FORBIDDEN_TOKENS:
			if text.contains(token):
				token_ok = false
				print("    - token cấm '%s' trong %s" % [token, path])
		var is_contract := path == CONTRACT_GD
		var is_hud_root := path == "res://ui/hud/game_hud.gd"
		for raw_line in text.split("\n"):
			var line := raw_line.strip_edges()
			if line.begins_with("#"):
				continue
			var code_line := line
			var hash_idx := code_line.find("#")
			if hash_idx != -1:
				code_line = code_line.substr(0, hash_idx).strip_edges()
			if code_line.begins_with("signal ") and code_line != "signal layout_changed":
				token_ok = false
				print("    - khai báo signal cấm ngoài layout_changed: %s :: '%s'" % [path, line])
			if not code_line.contains("connect("):
				continue
			var ok_line := code_line.contains("source.connect(") if is_contract else code_line.contains("resized.connect")
			if is_hud_root and code_line.contains("layout_changed.connect("):
				ok_line = true
			if not ok_line:
				token_ok = false
				print("    - connect sai hình dạng: %s :: '%s'" % [path, line])
	check(token_ok, "%d script thành phần sạch toàn bộ %d token cấm, quy tắc signal và connect"
		% [COMPONENT_SCRIPTS.size(), FORBIDDEN_TOKENS.size()])

	var conn_ok := true
	for path in COMPONENT_SCENES:
		var text := FileAccess.get_file_as_string(path)
		if text == "" or text.contains("[connection]"):
			conn_ok = false
			print("    - %s chứa [connection] hoặc không đọc được" % path)
	check(conn_ok, "%d scene HUD không có [connection]" % COMPONENT_SCENES.size())

	var hud := await _make_hud(_checked_load(HUD_SCENE))
	var mf_bad: Array[String] = []
	var stack: Array[Node] = [hud]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Control and node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			mf_bad.append(str(node.get_path()))
		for child in node.get_children():
			stack.append(child)
	check(mf_bad.is_empty(), "mọi Control trong game_hud đều mouse_filter = IGNORE (vi phạm: %s)" % [mf_bad])
	hud.free()


func _section_hygiene_host_scene() -> void:
	var hud := await _make_hud(_checked_load(HUD_SCENE))
	var cluster := hud.get_node("PlayerCluster") as Control
	var bar := hud.get_node("WeaponBar") as Control
	var boss := hud.get_node("BossBar") as Control
	var ok := true
	for up in ["%PlayerCluster", "%WeaponBar", "%DayNightIndicator", "%BossBar", "%Counter", "%MessageBanner", "%Hint"]:
		if hud.get_node_or_null(up) == null:
			ok = false
	for up in ["%BehindReadyAura", "%CrystalFire", "%Avatar", "%GaugeFills", "%Frame", "%HpReadout", "%UltKeyLabel", "%UltReadySparks"]:
		if cluster.get_node_or_null(up) == null:
			ok = false
	if bar.get_node_or_null("%Slots") == null:
		ok = false
	for up in ["%Gauge", "%Title", "%StagePips"]:
		if boss.get_node_or_null(up) == null:
			ok = false
	check(ok, "toàn bộ unique name của GameHud/PlayerCluster/WeaponBar/BossBar resolve đầy đủ")
	hud.free()

	var host_packed: PackedScene = load(HOST_TEST_SCENE)
	check(host_packed != null, "load được " + HOST_TEST_SCENE)


func _section_host_wiring() -> void:
	await _set_canvas(1152, 648)
	var host_script: Script = load(HOST_GD)
	var foxy_packed := _checked_load(FOXY_SCENE)
	var hud_packed := _checked_load(HUD_SCENE)
	var layer := CanvasLayer.new()
	var hud := hud_packed.instantiate() as Control
	var foxy := foxy_packed.instantiate() as Node3D
	var host: Node = host_script.new()
	host.set("hud", hud)
	host.set("player", foxy)
	root.add_child(layer)
	layer.add_child(hud)
	root.add_child(foxy)
	root.add_child(host)
	host.call("bind")
	await frames(5)

	var pc := hud.get_node("PlayerCluster") as Control
	var health_node := foxy.get_node("Health")
	check(float(pc.get("hp_current")) == float(health_node.get("hp")), "host nối HP thật của Foxy3D")
	check(host.get("_fx") != null and host.get("_fx").scene_file_path == FEEDBACK_SCENE,
		"host nạp HudFeedback từ scene hud_feedback.tscn")
	check(host.get("_dn") != null and host.get("_dn").scene_file_path == DAMAGE_SCENE,
		"host nạp DamageNumbers từ scene damage_numbers.tscn")
	foxy.call("switch_weapon", &"Hammer")
	await frames(2)
	check(_is_slot_active(hud.get_node("WeaponBar/%Slots").get_child(3) as Control),
		"switch_weapon Hammer làm sáng SlotHammer")
	foxy.call("switch_weapon", &"Sword")
	await frames(2)
	host.call("pop_damage", foxy.global_position + Vector3.UP * 1.5, 42.0, "", Color.WHITE, 20)
	await frames(2)
	check(bool(host.get("_dn").call("has_active_entries")), "host.pop_damage hiển thị số trên DamageNumbers thụ động")

	host.free()
	foxy.free()
	layer.free()


func _section_composite_export_forwarding() -> void:
	var editable_clean := true
	for path in COMPONENT_SCENES:
		var tscn := FileAccess.get_file_as_string(path)
		if tscn == "" or tscn.contains("editable = true") or tscn.contains("[editable path="):
			editable_clean = false
			print("    - Editable Children trong %s" % path)
	check(editable_clean, "%d scene HUD không dùng Editable Children" % COMPONENT_SCENES.size())

	var cluster := _checked_load(CLUSTER_SCENE).instantiate() as Control
	var bar := _checked_load(BAR_SCENE).instantiate() as Control
	var boss := _checked_load(BOSS_SCENE).instantiate() as Control
	var hud := _checked_load(HUD_SCENE).instantiate() as Control
	root.add_child(cluster)
	root.add_child(bar)
	root.add_child(boss)
	root.add_child(hud)
	await frames(2)

	var c_groups := _exported_groups(cluster)
	check(str(c_groups.get("avatar_caption", "")) == "Avatar"
		and str(c_groups.get("health_value", "")) == "HP Bar"
		and str(c_groups.get("ultimate_glow_when_full", "")) == "Ultimate Meter"
		and str(c_groups.get("ultimate_full_effect", "")) == "Ultimate Meter"
		and str(c_groups.get("weapon_glow_when_full", "")) == "Weapon Gauge"
		and str(c_groups.get("weapon_full_effect", "")) == "Weapon Gauge"
		and not c_groups.has("frame_rail_top_ratio")
		and not c_groups.has("frame_gap_extra"),
		"PlayerStatusCluster chuyển tiếp glow_when_full/full_effect và đã gỡ export chết")

	var b_groups := _exported_groups(bar)
	check(str(b_groups.get("inactive_alpha", "")) == "Slots"
		and str(b_groups.get("sword_key_label", "")) == "Slot Sword"
		and str(b_groups.get("sword_locked", "")) == "Slot Sword"
		and str(b_groups.get("hammer_key_label", "")) == "Slot Hammer"
		and str(b_groups.get("hammer_locked", "")) == "Slot Hammer",
		"WeaponBar chuyển tiếp inactive_alpha, key_label và locked (ADR 0008)")
	bar.set("gun_key_label", "G")
	bar.set("gun_locked", true)
	var gun_slot := bar.get_node("%Slots").get_child(2) as Control
	check(str(gun_slot.get("key_label")) == "G" and bool(gun_slot.get("locked")) == true,
		"WeaponBar đẩy live key_label và locked xuống SlotGun")

	var h_groups := _exported_groups(hud)
	var hud_clean := true
	for leaked in ["health_value", "ultimate_value", "weapon_value", "active_weapon_index", "sword_key_label", "boss_title"]:
		if h_groups.has(leaked):
			hud_clean = false
	check(hud_clean, "GameHud không chuyển tiếp export của component con (ADR 0008)")

	cluster.free()
	bar.free()
	boss.free()
	hud.free()
