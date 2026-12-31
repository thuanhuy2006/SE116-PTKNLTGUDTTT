class_name SmithNPC
extends StaticBody3D

## Bác Thợ Rèn (lửng) ở Ngã ba – khu trung tâm Rừng (12/2026). Dựng hình bằng code (cùng kiểu với sóc).
## Cốt truyện:
##   - Sóc ở bãi ong (`squirrel_found`) đã xong, chưa cứu sóc ở thung lũng (`squirrel_rescue`): Foxy lại gần →
##     lời thoại `forest.smith_worried` (bác hỏi về nhóc sóc phụ việc, nhờ đi tìm ở Thung lũng phía đông).
##   - Đã cứu sóc: sóc về ngồi cạnh bác (`squirrel_spot`); Foxy lại gần → `forest.smith_reward` → nhận **Bí kíp Hộ Vệ**
##     (SaveManager progress/skill_book = true – Chơi mới không xóa): vào túi đồ + nút Cây kỹ năng trên HUD (phím K).
##   - `call_line` (Trại Thợ rèn map Rừng đêm – không có sóc): Foxy vào trong `call_radius` (phủ cả trại) mà chưa có Bí kíp →
##     camera lướt tới bác, lời thoại mở ngay ở đó rồi trao Bí kíp – không đi lướt qua được. `warm_forge`: lò lửa thật + ánh lửa.
##   - Ngoài ra: đứng gần bấm T (interact) → câu nói ngắn (toast).
## Còn chuyện muốn nói → dấu "!" vàng trên đầu. DialogueManager không chạy (autotest) → trao Bí kíp ngay.

const MeshMerge := preload("res://components/perf/mesh_merge.gd")
const FIRE := preload("res://components/fx/stylized_fire.gd")
const SQUIRREL := preload("res://entities/npc/squirrel/squirrel_thief.gd")

@export var squirrel_found: NodePath
@export var squirrel_rescue: NodePath
@export var squirrel_spot := Vector3.ZERO
@export var talk_radius := 4.0
## Đoạn lời thoại trao Bí kíp tự chạy khi Foxy vào `call_radius` ("" = tắt, theo cốt truyện sóc)
@export var call_line := ""
@export var call_radius := 15.0
@export var warm_forge := false
## Trại đêm: rương cạnh bác, khóa tới khi bác trao Bí kíp. Mở rương xong đủ Hổ phách thì Sylph chỉ cách mở Bí kíp để học chiêu đầu tiên
@export var gift_chest: NodePath
@export var visual_scale := 1.0
@export_multiline var reward_text := "Nhận được Bí kíp Hộ Vệ!  Bấm K để mở Cây kỹ năng"

var _vis: Node3D
var _arm: Node3D
var _mark: Label3D
var _sparks: CPUParticles3D
var _t := 0.0
var _player: Node3D
var _companion: Node3D
var _busy_id := ""
var _book_told := false
var _just_gave := false      # vừa trao Bí kíp trong lần chơi này (khác với vào lại màn đã có sẵn)
var _cool := 0.0       # vừa nói xong → bỏ qua phím T một lúc (phím T lật trang cuối không bật thêm câu)


func _ready() -> void:
	add_to_group("npc")
	add_to_group("smith")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	_build_visual()
	_vis.scale = Vector3.ONE * visual_scale
	var dm := _dm()
	if dm:
		dm.connect("dialogue_finished", _on_dialogue_finished)


static func has_skill_book() -> bool:
	return SaveManager.get_value("progress", "skill_book", false) == true


func _dm() -> Node:
	return get_node_or_null("/root/DialogueManager")


func _done(path: NodePath) -> bool:
	var n := get_node_or_null(path)
	return n != null and n.has_method("is_finished") and bool(n.call("is_finished"))


## Lời thoại còn chờ: "" = không có
func _pending() -> String:
	var dm := _dm()
	if call_line != "":
		return "" if has_skill_book() else call_line
	if _done(squirrel_rescue):
		if not has_skill_book():
			return "forest.smith_reward"
		return ""
	if _done(squirrel_found) and dm and not bool(dm.call("seen", "forest.smith_worried")):
		return "forest.smith_worried"
	return ""


func _process(delta: float) -> void:
	_t += delta
	_cool = maxf(_cool - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_anim(delta)
	if _done(squirrel_rescue) and _companion == null and squirrel_spot != Vector3.ZERO:
		_spawn_companion()
	_guide_book()
	var pend := _pending()
	_mark.visible = pend != ""
	_mark.position.y = 2.35 * visual_scale + sin(_t * 3.0) * 0.08
	if _player == null or _busy_id != "":
		return
	var d := _player.global_position - global_position
	d.y = 0.0
	if call_line != "" and pend == call_line and d.length() <= call_radius:
		_call_over(d)
		return
	if d.length() > talk_radius:
		return
	# quay mặt về phía Foxy
	var turn := _turn_node()
	turn.rotation.y = lerp_angle(turn.rotation.y, atan2(d.x, d.z) - rotation.y, 4.0 * delta)
	if pend != "":
		_talk(pend)


## Rương của bác: có Bí kíp rồi thì mở khóa; nhặt đủ Hổ phách cho chiêu rẻ nhất → hướng dẫn mở sổ (một lần)
func _guide_book() -> void:
	if gift_chest.is_empty() or not has_skill_book():
		return
	var c := get_node_or_null(gift_chest) as TreasureChest
	if c == null:
		return
	if c.is_locked:
		c.unlock(not _just_gave)
	var dm := _dm()
	if _book_told or not c.is_open or dm == null or not bool(dm.call("is_active")) or bool(dm.call("_busy")):
		return
	if _player == null or _player.get("cinematic_lock") == true or not WeaponSkills.nodes(&"Sword").any(
			func(n: Dictionary) -> bool: return n["id"] != "basic" and WeaponSkills.check(&"Sword", n["id"])[0]):
		return
	_book_told = true
	dm.call("start", "forest.guide_book")


func _unhandled_input(ev: InputEvent) -> void:
	if not ev.is_action_pressed("interact") or _player == null or _busy_id != "" or _cool > 0.0:
		return
	var d := _player.global_position - global_position
	d.y = 0.0
	if d.length() > talk_radius or _pending() != "":
		return
	var dm := _dm()
	if dm and bool(dm.call("is_active")):
		var lines := ["Kiếm còn sắc chứ? Gặp quái cứ chém thẳng tay!", "Lò rèn của bác lúc nào cũng đỏ lửa, ghé chơi nhé!"]
		if has_skill_book():
			lines = ["Bí kíp đó quý lắm, giữ cẩn thận nhé cháu!", "Nhóc sóc cứ khoe mãi chuyện cháu cứu nó đấy, haha!" if call_line == "" else "Trong sương ánh sáng tàn nhanh lắm, thấy đèn là lại gần ngay nhé!"]
		dm.call("say", "smith", lines[randi() % lines.size()], true)
		get_viewport().set_input_as_handled()


## Foxy vừa vào trại: camera lướt tới bác thợ rèn, tới nơi thì mở lời thoại (game dừng), nói xong camera về lại Foxy.
## Chờ Foxy đứng trên đất và không bận cảnh khác; nói xong mới có Bí kíp nên lỡ dở thì lần sau vào lại vẫn gọi.
func _call_over(d: Vector3) -> void:
	if _player.get("cinematic_lock") == true or not (_player as CharacterBody3D).is_on_floor():
		return
	if _player.has_method("is_dead") and bool(_player.call("is_dead")):
		return
	var dm := _dm()
	if dm and bool(dm.call("is_active")) and bool(dm.call("_busy")):
		return
	_busy_id = call_line
	_turn_node().rotation.y = atan2(d.x, d.z) - rotation.y
	if _player.has_method("face_direction"):
		_player.call("face_direction", -d.normalized(), true)
	if d.length() < 5.0 or not _player.has_method("focus_camera_on"):
		_open_call()
	else:
		_player.call("focus_camera_on", global_position + d.normalized() * 1.2, 0.4, _open_call)


## Quay mặt: trại đêm chỉ quay người (đe, lò lửa đứng yên – không thì lửa che mặt bác)
func _turn_node() -> Node3D:
	return _vis if call_line == "" else _vis.get_node("Body") as Node3D


func _open_call() -> void:
	var dm := _dm()
	var id := _busy_id
	if dm and bool(dm.call("is_active")):
		if not bool(dm.call("start", id, true, true)):
			_busy_id = ""
			_after(id)
	else:
		_busy_id = ""
		_after(id)


func _talk(id: String) -> void:
	var dm := _dm()
	if dm and bool(dm.call("is_active")):
		_busy_id = id
		if not bool(dm.call("start", id)):
			_busy_id = ""
			_after(id)
	else:
		_after(id)


func _on_dialogue_finished(id: String) -> void:
	_cool = 0.8
	if id == _busy_id:
		_busy_id = ""
		_after(id)


func _after(id: String) -> void:
	if (id == "forest.smith_reward" or (call_line != "" and id == call_line)) and not has_skill_book():
		SaveManager.set_value("progress", "skill_book", true)
		_just_gave = true
		get_tree().call_group("hud", "flash_message", reward_text, 4.0)
		get_tree().call_group("hud", "refresh_skill_button")
		Sfx.play(&"weapon_unlock", 0.0, 0.02)


## Nhóc sóc phụ việc về ngồi cạnh bác sau khi được cứu
func _spawn_companion() -> void:
	var sq: Node3D = SQUIRREL.new()
	sq.name = "SmithSquirrel"
	sq.set("route", PackedVector3Array())
	get_parent().add_child(sq)
	sq.global_position = squirrel_spot
	sq.visible = true
	sq.call("_set_state", 8)   # SquirrelThief.State.DONE – ngồi yên vẫy đuôi
	var gem: Node3D = sq.get("_amber_gem")
	if gem:
		gem.visible = false
	var vis: Node3D = sq.get("_vis")
	if vis:
		var to := global_position - squirrel_spot
		vis.rotation.y = atan2(to.x, to.z)
	_companion = sq


var _prev_ph := 0.0


func _anim(delta: float) -> void:
	# gõ búa lên đe mỗi 1,4 s: nhấc lên chậm, nện xuống nhanh, tóe lửa đúng lúc chạm (nghỉ khi đang nói chuyện / Foxy đứng sát)
	var ph := fmod(_t, 1.4)
	var idle := _busy_id == "" and (_player == null or _player.global_position.distance_to(global_position) > talk_radius)
	if idle:
		var up := smoothstep(0.0, 0.9, ph) * (1.0 - smoothstep(0.9, 1.0, ph))
		_arm.rotation.x = lerpf(-1.0, -2.3, up)
		if _prev_ph < 1.0 and ph >= 1.0:
			_sparks.restart()
			# camera ở xa nên âm 3D gần như không nhỏ đi: tự giảm theo quãng tới Foxy, xa quá 20 m thì thôi
			var far := _player.global_position.distance_to(global_position) if _player != null else 99.0
			if far < 20.0:
				Sfx.play_3d(&"anvil_ring", global_position, -6.0 - far * 0.45, 0.05)
	else:
		_arm.rotation.x = lerpf(_arm.rotation.x, -0.35, minf(1.0, 6.0 * delta))
	_prev_ph = ph
	_vis.get_node("Body").position.y = absf(sin(_t * 1.5)) * 0.02


# ------------------------------------------------------------- hình

func _build_visual() -> void:
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	var body := Node3D.new()
	body.name = "Body"
	_vis.add_child(body)
	var fur := Vis.mat(Color(0.4, 0.4, 0.43))
	var fur_dark := Vis.mat(Color(0.17, 0.17, 0.19))
	var white := Vis.mat(Color(0.93, 0.92, 0.88))
	var leather := Vis.mat(Color(0.45, 0.27, 0.14))
	var leather_dark := Vis.mat(Color(0.3, 0.17, 0.09))
	var metal := Vis.mat(Color(0.32, 0.33, 0.36))
	var shirt := Vis.mat(Color(0.72, 0.6, 0.42))
	# chân + thân tròn chắc nịch
	for s in [-1.0, 1.0]:
		Vis.node(body, "Leg%d" % int(s), Vis.cyl(0.13, 0.15, 0.45), fur_dark, Vector3(s * 0.2, 0.22, 0))
		Vis.node(body, "Boot%d" % int(s), Vis.sphere(0.16), leather_dark, Vector3(s * 0.2, 0.06, 0.06)).scale = Vector3(1, 0.6, 1.4)
	var torso := Vis.node(body, "Torso", Vis.sphere(0.5), fur, Vector3(0, 0.88, 0))
	torso.scale = Vector3(1.0, 1.05, 0.85)
	Vis.node(body, "Shirt", Vis.sphere(0.46), shirt, Vector3(0, 0.95, 0.04)).scale = Vector3(0.98, 0.95, 0.8)
	# tạp dề da + dây đeo
	var apron := Vis.node(body, "Apron", Vis.box(Vector3(0.62, 0.78, 0.06)), leather, Vector3(0, 0.78, 0.4), Vector3(-0.12, 0, 0))
	apron.scale = Vector3(1, 1, 1)
	Vis.node(body, "Pocket", Vis.box(Vector3(0.3, 0.16, 0.07)), leather_dark, Vector3(0, 0.62, 0.44), Vector3(-0.12, 0, 0))
	for s in [-1.0, 1.0]:
		Vis.node(body, "Strap%d" % int(s), Vis.box(Vector3(0.07, 0.5, 0.05)), leather_dark, Vector3(s * 0.22, 1.2, 0.3), Vector3(-0.35, 0, s * 0.1))
	Vis.node(body, "Belt", Vis.cyl(0.47, 0.47, 0.09, 14), leather_dark, Vector3(0, 0.62, 0))
	# đầu lửng: đầu xám, sọc trắng giữa mặt, mặt nạ mắt đen, mõm dài
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.55, 0.06)
	body.add_child(head)
	Vis.node(head, "Skull", Vis.sphere(0.34), fur, Vector3.ZERO).scale = Vector3(1.0, 0.92, 1.0)
	Vis.node(head, "Stripe", Vis.sphere(0.2), white, Vector3(0, 0.1, 0.16)).scale = Vector3(0.6, 1.25, 1.2)
	for s in [-1.0, 1.0]:
		Vis.node(head, "Mask%d" % int(s), Vis.sphere(0.13), fur_dark, Vector3(s * 0.17, 0.02, 0.22)).scale = Vector3(0.8, 1.5, 0.7)
		Vis.node(head, "Eye%d" % int(s), Vis.sphere(0.045), Vis.mat(Color(0.05, 0.05, 0.06)), Vector3(s * 0.15, 0.05, 0.31))
		Vis.node(head, "EyeHi%d" % int(s), Vis.sphere(0.015), Vis.mat(Color(1, 1, 1), true), Vector3(s * 0.14, 0.07, 0.35))
		Vis.node(head, "Cheek%d" % int(s), Vis.sphere(0.14), white, Vector3(s * 0.2, -0.12, 0.17)).scale = Vector3(1, 0.8, 0.9)
		Vis.node(head, "Ear%d" % int(s), Vis.sphere(0.1), fur_dark, Vector3(s * 0.25, 0.25, -0.04)).scale = Vector3(1, 1, 0.5)
		Vis.node(head, "EarRim%d" % int(s), Vis.sphere(0.07), white, Vector3(s * 0.25, 0.25, -0.01)).scale = Vector3(1, 1, 0.5)
	Vis.node(head, "Snout", Vis.sphere(0.15), white, Vector3(0, -0.07, 0.34)).scale = Vector3(0.85, 0.7, 1.1)
	Vis.node(head, "Nose", Vis.sphere(0.06), Vis.mat(Color(0.08, 0.07, 0.08)), Vector3(0, -0.03, 0.5))
	# râu mép bạc (bác lớn tuổi)
	for s in [-1.0, 1.0]:
		Vis.node(head, "Whisk%d" % int(s), Vis.sphere(0.07), white, Vector3(s * 0.08, -0.14, 0.42), Vector3(0, 0, s * 0.5)).scale = Vector3(1.6, 0.6, 0.7)
	# khăn quấn đầu (thợ rèn)
	Vis.node(head, "Bandana", Vis.cyl(0.3, 0.33, 0.12, 14), Vis.mat(Color(0.68, 0.18, 0.14)), Vector3(0, 0.2, -0.02), Vector3(-0.25, 0, 0))
	# tay trái chống hông, tay phải cầm búa (xoay để gõ)
	var arm_l := Vis.node(body, "ArmL", Vis.cyl(0.1, 0.12, 0.55), fur, Vector3(-0.5, 1.0, 0.05), Vector3(0, 0, -0.6))
	arm_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Vis.node(body, "HandL", Vis.sphere(0.12), fur_dark, Vector3(-0.62, 0.78, 0.12))
	_arm = Node3D.new()
	_arm.name = "ArmR"
	_arm.position = Vector3(0.5, 1.22, 0.05)
	body.add_child(_arm)
	Vis.node(_arm, "Upper", Vis.cyl(0.1, 0.12, 0.55), fur, Vector3(0, -0.25, 0))
	Vis.node(_arm, "Hand", Vis.sphere(0.12), fur_dark, Vector3(0, -0.52, 0))
	Vis.node(_arm, "Handle", Vis.cyl(0.035, 0.035, 0.6), Vis.mat(Color(0.5, 0.33, 0.18)), Vector3(0, -0.52, 0.22), Vector3(PI * 0.5, 0, 0))
	Vis.node(_arm, "HammerHead", Vis.box(Vector3(0.16, 0.16, 0.3)), metal, Vector3(0, -0.52, 0.5), Vector3(0, PI * 0.5, 0))
	_arm.rotation.x = -1.0
	# đe sắt + lò than nhỏ (than phát sáng, không dùng đèn cho nhẹ)
	var anvil := Node3D.new()
	anvil.name = "Anvil"
	anvil.position = Vector3(0.75, 0, 0.75)
	_vis.add_child(anvil)
	Vis.node(anvil, "Stump", Vis.cyl(0.28, 0.32, 0.45, 10), Vis.mat(Color(0.42, 0.28, 0.16)), Vector3(0, 0.22, 0))
	Vis.node(anvil, "Base", Vis.box(Vector3(0.3, 0.12, 0.22)), metal, Vector3(0, 0.5, 0))
	Vis.node(anvil, "Top", Vis.box(Vector3(0.52, 0.12, 0.26)), metal, Vector3(0, 0.62, 0))
	Vis.node(anvil, "Horn", Vis.cyl(0.0, 0.11, 0.24, 8), metal, Vector3(0.36, 0.62, 0), Vector3(0, 0, -PI * 0.5))
	var forge := Node3D.new()
	forge.name = "Forge"
	forge.position = Vector3(-0.95, 0, 0.55)
	_vis.add_child(forge)
	for k in 7:
		var a := TAU * k / 7.0
		Vis.node(forge, "Stone%d" % k, Vis.sphere(0.15), Vis.mat(Color(0.45, 0.43, 0.4)), Vector3(cos(a) * 0.38, 0.12, sin(a) * 0.38)).scale = Vector3(1, 0.8, 1)
	var coal := Vis.mat(Color(1.0, 0.45, 0.12), true).duplicate() as StandardMaterial3D
	coal.emission_energy_multiplier = 2.5
	Vis.node(forge, "Coals", Vis.sphere(0.3), coal, Vector3(0, 0.1, 0)).scale = Vector3(1, 0.35, 1)
	if warm_forge:   # trại đêm: lửa lò thật + ánh lửa ấm quanh bác, từ xa đã thấy
		var fire: Node3D = FIRE.new()
		fire.name = "Fire"
		fire.set("radius", 0.26)
		fire.set("height", 0.8)
		fire.set("tongues", 5)
		fire.set("glow_radius", 6.0)
		fire.set("glow_offset", Vector3(0.95, 0.4, 0.3))
		fire.position = Vector3(-0.95, 0.18, 0.55)
		_vis.add_child(fire)
	# tia lửa khi búa chạm đe
	_sparks = CPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 8
	_sparks.lifetime = 0.45
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector3.UP
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 1.5
	_sparks.initial_velocity_max = 3.0
	_sparks.gravity = Vector3(0, -6, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.albedo_color = Color(1.0, 0.75, 0.3)
	qm.material = pm
	_sparks.mesh = qm
	_sparks.position = Vector3(0, 0.7, 0)
	anvil.add_child(_sparks)
	for c in _vis.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for part: Node3D in [body, head, _arm, anvil, forge]:   # 48 khối → mỗi bộ phận 1 lần vẽ
		MeshMerge.merge_colors(part)
	# dấu "!" khi còn chuyện muốn nói
	_mark = Label3D.new()
	_mark.name = "Mark"
	_mark.text = "!"
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.font_size = 96
	_mark.outline_size = 18
	_mark.modulate = Color(1.0, 0.82, 0.25)
	_mark.outline_modulate = Color(0.25, 0.14, 0.05)
	_mark.pixel_size = 0.01
	_mark.no_depth_test = true
	_mark.position = Vector3(0, 2.35, 0)
	_mark.visible = false
	add_child(_mark)
