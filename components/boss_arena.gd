class_name BossArena
extends Area3D

## Sàn đấu boss: Foxy bước vào vùng (CollisionShape3D con – lõi sàn) → đóng `gates`, boss `start_fight()`, camera lia
## tới boss + lùi xa `camera_zoom`, thanh máu boss hiện (HudContract nối signal boss → setter `set_boss_health` /
## `set_boss_active` của `hud` – GameHud).
## Boss bị hạ → mở cổng; boss chìm xuống đất xong (signal `vanished`, nếu có) → vũ khí thưởng (`reward_weapon` –
## WeaponPickup; boss Rừng = Quạt). `gift_by_sylph` (boss Rừng): Sylph lấy lại sức mạnh, nói `gift_line`, hiện ra
## cạnh Foxy, gió của rừng tụ lại trước mặt Foxy thành Quạt rồi bay vào tay (không có bệ rễ, Foxy không phải đi nhặt);
## tắt thì vũ khí trồi trên bệ rễ ở chỗ boss chìm, Foxy tới nhặt. Nhận xong mới hiện Lõi Sự sống + Hổ phách và bật
## `goal` (LevelGoal). `reward_weapon` trống → hiện Lõi ngay. `corruption` (tùy chọn): node trang trí tan dần khi hạ boss.
## Foxy chết / rơi giữa trận (Level gọi `on_player_respawned` qua group "arena") → boss `reset_for_retry()`
## (giữ mốc máu đã qua), mở cổng, bước vào lại thì đánh tiếp.
## Biến `fighting` (không dùng `running` – HUD coi node group "arena" có `running` là đấu trường đếm quái).

signal fight_started
signal boss_defeated

@export var boss: NodePath
@export var gates: Array[NodePath] = []
@export var goal: NodePath
@export var hud: NodePath
@export var corruption: NodePath
@export var camera_zoom := 1.35
@export var reward_amber := 40
## vũ khí rơi lại sau khi hạ boss (WeaponPickup.weapon); trống = không có
@export var reward_weapon: StringName = &"Fan"
@export var reward_weapon_name := "Quạt Gió"
@export_file("*.tscn") var reward_weapon_model := "res://assets/models/weapon/fan/fan.tscn"
@export var reward_save_key := "weapon_fan"
## Sylph trao vũ khí (gió tụ thành Quạt trước mặt Foxy) thay vì vũ khí rơi trên bệ rễ
@export var gift_by_sylph := true
## khung thoại trước khi trao (data/dialogue/<map>.json)
@export var gift_line := "forest.sylph_gift"
## Tinh linh trao vũ khí (id trong speakers.json) – boss Đầm lầy: "gnome", đất bụi tụ lại thay cho gió
@export var gift_speaker := "sylph"
@export var gift_core := Color(0.95, 1.0, 0.97)
@export var gift_edge := Color(0.5, 1.0, 0.75)
@export var gift_sfx: StringName = &"fan_tornado"
## dòng nhỏ dưới "Nhận được …!"
@export var reward_weapon_hint := "Phím 2 – thổi bay đống lá, đẩy lùi quái. Vũ khí của vùng Sa mạc."
@export var defeat_text := "Elderroot đã bị đánh bại! Sinh khí của khu rừng đang trở về."
## Tái đấu (đã có vũ khí thưởng – cờ `reward_save_key` – từ lần hạ boss trước, vd chơi lại màn): không cốt truyện, không
## trao vũ khí, không Lõi Sự sống – chỉ tiêu đề `rematch_text`, rơi `rematch_amber` nguyên liệu và mở Cổng Rễ (đích)
@export var rematch_text := "Đã đánh bại Elderroot!"
@export var rematch_amber := 20

var weapon_pickup: WeaponPickup

var fighting := false
var done := false
var _boss: Node
var _bound := false


func _ready() -> void:
	add_to_group("arena")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	_boss = get_node_or_null(boss)
	if _boss:
		_boss.connect("defeated", _on_defeated)
	body_entered.connect(_on_enter)


## Không phải đấu trường đếm quái – HUD không hiện bộ đếm
func remaining() -> int:
	return 0


func _on_enter(b: Node3D) -> void:
	if fighting or done or _boss == null or not b.is_in_group("player"):
		return
	fighting = true
	_bind_hud()
	for p in gates:
		var g := get_node_or_null(p)
		if g and g.has_method("close"):
			g.call("close")
	if b.has_method("set_camera_zoom"):
		b.call("set_camera_zoom", camera_zoom, 1.0)
	if not _boss.has_method("handles_intro_camera"):
		CameraFocus.show(_boss, (_boss as Node3D).global_position + Vector3.UP * 2.5, 2.2)
	Sfx.play(&"wave_horn", 0.0, 0.02, 0.8)
	_boss.call("start_fight")
	fight_started.emit()


func _bind_hud() -> void:
	if _bound:
		return
	_bound = true
	var h := get_node_or_null(hud)
	if h:
		HudContract.bind(h, _boss)


func on_player_respawned() -> void:
	if not fighting or done:
		return
	fighting = false
	_boss.call("reset_for_retry")
	for p in gates:
		var g := get_node_or_null(p)
		if g and g.has_method("open"):
			g.call("open", false)
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("set_camera_zoom"):
		pl.call("set_camera_zoom", 1.0, 0.5)


func _on_defeated() -> void:
	fighting = false
	done = true
	boss_defeated.emit()
	get_tree().create_timer(1.2).timeout.connect(Sfx.play.bind(&"jingle_victory", 0.0, 0.0))   # sau tiếng gục của boss
	var bpos := (_boss as Node3D).global_position
	var rematch := reward_weapon != &"" and reward_save_key != "" and WeaponPickup.has_weapon(reward_save_key)
	var line := rematch_text if rematch else defeat_text
	if line != "":
		get_tree().call_group("hud", "flash_message", line, 4.0)
	# vệt tím ngoài hành tinh tan dần
	var c := get_node_or_null(corruption) as Node3D
	if c:
		var tw := c.create_tween()
		tw.tween_property(c, "scale", Vector3(1, 0.01, 1), 2.5).set_delay(1.0)
		tw.tween_callback(c.hide)
	await get_tree().create_timer(2.6).timeout
	for p in gates:
		var g := get_node_or_null(p)
		if g and g.has_method("open"):
			g.call("open", false)
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("set_camera_zoom"):
		pl.call("set_camera_zoom", 1.0, 1.0)
	if rematch:
		if _boss.has_signal("vanished"):
			await _boss.vanished
		bpos = (_boss as Node3D).global_position
		if pl is Node3D:
			var dq := Vector2(bpos.x - (pl as Node3D).global_position.x, bpos.z - (pl as Node3D).global_position.z)
			if dq.length() < 3.0:
				bpos += Vector3(0, 0, -3.5)
		_finish_rematch(bpos)
		return
	if reward_weapon != &"":
		if _boss.has_signal("vanished"):
			await _boss.vanished
		bpos = (_boss as Node3D).global_position
		if gift_by_sylph and pl is Node3D:
			await _sylph_gift(pl as Node3D)
			# Lõi Sự sống hiện ở chỗ boss chìm – lệch ra nếu Foxy đang đứng đúng đó
			var dq := Vector2(bpos.x - (pl as Node3D).global_position.x, bpos.z - (pl as Node3D).global_position.z)
			if dq.length() < 3.0:
				bpos += Vector3(0, 0, -3.5)
			_finish_reward(bpos)
			return
		weapon_pickup = WeaponPickup.new()
		weapon_pickup.name = "WeaponReward"
		weapon_pickup.weapon = reward_weapon
		weapon_pickup.display_name = reward_weapon_name
		weapon_pickup.hint = reward_weapon_hint
		weapon_pickup.model_scene = reward_weapon_model
		weapon_pickup.save_key = reward_save_key
		get_parent().add_child(weapon_pickup)
		weapon_pickup.global_position = bpos
		CameraFocus.show(weapon_pickup, bpos + Vector3.UP * 2.0, 1.2)
		await weapon_pickup.picked
		# Foxy đang đứng chỗ bệ vũ khí → Lõi Sự sống hiện lùi về phía bắc, không chạm đích ngay
		bpos += Vector3(0, 0, -3.5)
	_finish_reward(bpos)


## Tái đấu: nguyên liệu văng ra + Cổng Rễ (vòng xoáy lá dưới đất + cột sáng) ở chỗ boss chìm = đích
func _finish_rematch(bpos: Vector3) -> void:
	if rematch_amber > 0:
		GameMaterials.spawn(get_parent(), bpos + Vector3(0, 0.5, 2.5), GameMaterials.kind_for_node(self), rematch_amber)
	_spawn_exit(bpos)
	var g2 := get_node_or_null(goal)
	if g2:
		(g2 as Node3D).global_position = bpos + Vector3.UP * 1.0
		if g2.has_method("activate"):
			g2.call("activate")


func _spawn_exit(pos: Vector3) -> void:
	var ex := Node3D.new()
	ex.name = "RootExit"
	get_parent().add_child(ex)
	ex.global_position = pos
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.6, 3.6)
	ring.mesh = pm
	ring.material_override = WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.9, 1.0, 0.85, 1.0), "color_edge": Color(0.45, 0.95, 0.5, 1.0),
		"alpha_strength": 0.85, "rot_speed": 1.6, "ring_radius": 0.86, "ring_width": 0.06,
		"swirl_arms": 5.0, "swirl_twist": 5.0, "inward_scroll": 1.2, "inner_mist": 0.45})
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.06
	ex.add_child(ring)
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 1.2
	cm.height = 6.0
	cm.cap_top = false
	cm.cap_bottom = false
	col.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 1.0, 0.6, 0.18)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(0.45, 1.0, 0.55)
	col.material_override = m
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	col.position.y = 3.0
	ex.add_child(col)
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 1.0, 0.6)
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.position.y = 1.0
	ex.add_child(light)
	ex.scale = Vector3.ONE * 0.1
	ex.create_tween().tween_property(ex, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish_reward(bpos: Vector3) -> void:
	_spawn_core(bpos)
	if reward_amber > 0:
		GameMaterials.spawn(get_parent(), bpos + Vector3(0, 0.5, 2.5), GameMaterials.kind_for_node(self), reward_amber)
	var g2 := get_node_or_null(goal)
	if g2:
		(g2 as Node3D).global_position = bpos + Vector3.UP * 1.0
		if g2.has_method("activate"):
			g2.call("activate")


## Lõi Sự sống xanh lục bay lên ở chỗ boss gục (chạm vào = LevelGoal ngay đó)
func _spawn_core(pos: Vector3) -> void:
	var core := Node3D.new()
	core.name = "LifeCore"
	get_parent().add_child(core)
	core.global_position = pos + Vector3.UP * 0.3
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 1.0, 0.6)
	m.emission_enabled = true
	m.emission = Color(0.35, 1.0, 0.5)
	m.emission_energy_multiplier = 3.0
	mi.material_override = m
	core.add_child(mi)
	# 2 vòng sáng quay chéo + vương miện lá: khác hẳn một viên hạt / bình máu
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.85, 1.0, 0.7)
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.emission_enabled = true
	rm.emission = Color(0.7, 1.0, 0.6)
	rm.emission_energy_multiplier = 2.0
	for i in 2:
		var piv := Node3D.new()
		piv.rotation = Vector3(deg_to_rad(60.0 + 50.0 * i), deg_to_rad(40.0 * i), 0)
		core.add_child(piv)
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.0
		tm.rings = 36
		tm.ring_segments = 4
		r.mesh = tm
		r.material_override = rm
		piv.add_child(r)
		var st := piv.create_tween().set_loops()
		st.tween_property(r, "rotation:y", TAU * (1.0 if i == 0 else -1.0), 3.0 + i).from(0.0)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.35, 0.85, 0.35)
	lm.emission_enabled = true
	lm.emission = Color(0.3, 0.8, 0.3)
	for i in 5:
		var leaf := MeshInstance3D.new()
		var pm2 := PrismMesh.new()
		pm2.size = Vector3(0.28, 0.6, 0.06)
		leaf.mesh = pm2
		leaf.material_override = lm
		var a := TAU * float(i) / 5.0
		leaf.position = Vector3(cos(a) * 0.3, 0.62, sin(a) * 0.3)
		leaf.rotation = Vector3(sin(a) * 0.5, -a, -cos(a) * 0.5)
		core.add_child(leaf)
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 1.0, 0.6)
	light.light_energy = 2.0
	light.omni_range = 7.0
	core.add_child(light)
	var tw := core.create_tween()
	tw.tween_property(core, "global_position:y", pos.y + 1.6, 1.2).set_trans(Tween.TRANS_SINE)
	var spin := core.create_tween().set_loops()
	spin.tween_property(mi, "scale", Vector3.ONE * 1.12, 0.6).set_trans(Tween.TRANS_SINE)
	spin.tween_property(mi, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- Sylph trao Quạt

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")


func _sylph_gift(pl: Node3D) -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	var live: bool = dm != null and bool(dm.call("is_active"))
	# chờ khung thoại hạ boss đóng
	if live:
		for i in 900:
			if not bool(dm.call("_busy")):
				break
			await get_tree().process_frame
		if dm.call("start", gift_line, true):
			while true:
				var fid: String = await dm.dialogue_finished
				if fid == gift_line:
					break
	if not is_instance_valid(pl):
		return
	pl.set("cinematic_lock", true)
	if pl is CharacterBody3D:
		(pl as CharacterBody3D).velocity = Vector3.ZERO
	# tinh linh (đã hồi đủ sức) hiện cạnh Foxy
	var sp: SpiritPresence = null
	if live:
		var spk: Dictionary = dm.call("speaker", gift_speaker)
		sp = SpiritPresence.new()
		var c = spk.get("color", Color(0.56, 0.91, 0.66))
		sp.color = c if c is Color else Color(str(c))
		sp.strength = 1.0
		sp.model_script = str(spk.get("model", ""))
		get_parent().add_child(sp)
		sp.follow(pl)
	# gió của rừng tụ lại trước mặt Foxy (phía camera nhìn thấy)
	var at := pl.global_position + Vector3(0, 0, -3.0)
	Sfx.play(gift_sfx, 0.0, 0.03, 1.1)
	Sfx.play(&"day_night_switch", -4.0, 0.02, 1.2)
	if pl.has_method("set_camera_zoom"):
		pl.call("set_camera_zoom", 0.75, 0.8)
	await _gift_wind(at)
	weapon_pickup = WeaponPickup.new()
	weapon_pickup.name = "WeaponReward"
	weapon_pickup.weapon = reward_weapon
	weapon_pickup.display_name = reward_weapon_name
	weapon_pickup.hint = reward_weapon_hint
	weapon_pickup.glow = gift_edge
	weapon_pickup.model_scene = reward_weapon_model
	weapon_pickup.save_key = reward_save_key
	weapon_pickup.show_pedestal = false
	weapon_pickup.auto_collect = false
	get_parent().add_child(weapon_pickup)
	weapon_pickup.global_position = at + Vector3.DOWN * 0.9
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(pl):
		weapon_pickup.give_to(pl)
		await weapon_pickup.picked
	if is_instance_valid(sp):
		sp.leave()
	if is_instance_valid(pl) and pl.has_method("set_camera_zoom"):
		pl.call("set_camera_zoom", 1.0, 0.8)


## Vòng gió xoáy dưới đất + 3 dải lụa gió cuộn lên + hạt sáng xanh từ khắp sàn bay về một điểm, rồi bùng sáng
func _gift_wind(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "SylphGiftWind"
	get_parent().add_child(root)
	root.global_position = at + Vector3.DOWN * 0.95
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7, 7)
	ring.mesh = pm
	var rm := WIND_VFX.create_ground_ring_material({
		"color_core": gift_core, "color_edge": gift_edge,
		"alpha_strength": 0.0, "rot_speed": 4.0, "ring_radius": 0.85, "ring_width": 0.05,
		"swirl_arms": 6.0, "swirl_twist": 6.0, "inward_scroll": 2.5, "inner_mist": 0.4})
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.06
	root.add_child(ring)
	var spin := Node3D.new()
	root.add_child(spin)
	var mats: Array[ShaderMaterial] = [rm]
	for i in 3:
		var phase := TAU * float(i) / 3.0
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		var sides := PackedVector3Array()
		for k in 22:
			var u := float(k) / 21.0
			var ang := phase + u * TAU * 1.3
			var r := lerpf(2.2, 0.4, u)
			var radial := Vector3(cos(ang), 0, sin(ang))
			pts.append(Vector3(radial.x * r, lerpf(0.1, 3.0, u), radial.z * r))
			sides.append(Vector3.UP * 0.8 + radial * 0.5)
			widths.append(lerpf(0.08, 0.26, sin(u * PI)))
		var fm := WIND_VFX.create_wind_flow_material({
			"color_core": gift_core, "color_edge": gift_edge,
			"alpha_strength": 0.0, "emission_boost": 1.6, "scroll_speed": Vector2(-3.2, 0.2),
			"noise_scale": Vector2(2.2, 5.0), "threshold": 0.22, "feather": 0.42,
			"edge_fade_u": Vector2(0.14, 0.18), "edge_fade_v": Vector2(0.3, 0.3), "time_offset": float(i) * 0.7})
		mats.append(fm)
		var rib := MeshInstance3D.new()
		rib.mesh = WIND_VFX.build_ribbon_mesh(pts, widths, sides, true)
		rib.material_override = fm
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin.add_child(rib)
	var fade_in := root.create_tween()
	for m in mats:
		fade_in.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("alpha_strength", v), 0.0, 0.9, 0.5)
	var spin_tw := spin.create_tween().set_loops(8)
	spin_tw.tween_property(spin, "rotation:y", TAU, 0.6).from(0.0)
	# hạt sinh khí xanh từ khắp nơi bay về
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = gift_edge.lightened(0.3)
	om.emission_enabled = true
	om.emission = gift_edge
	om.emission_energy_multiplier = 3.0
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = om
	for i in 26:
		var o := MeshInstance3D.new()
		o.mesh = sm
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(o)
		var a := randf() * TAU
		var from := at + Vector3(cos(a) * randf_range(5.0, 10.0), randf_range(0.5, 4.0), sin(a) * randf_range(5.0, 10.0))
		o.global_position = from
		var tw := o.create_tween()
		tw.tween_interval(randf() * 0.7)
		tw.tween_property(o, "global_position", at, randf_range(0.6, 0.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(o.queue_free)
	var light := OmniLight3D.new()
	light.light_color = gift_edge
	light.light_energy = 0.0
	light.omni_range = 6.0
	light.position.y = 1.0
	root.add_child(light)
	root.create_tween().tween_property(light, "light_energy", 3.0, 1.4)
	await get_tree().create_timer(1.6).timeout
	# bùng sáng – Quạt hiện ra
	var burst := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.5
	bs.height = 1.0
	burst.mesh = bs
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(gift_core, 0.9)
	burst.material_override = bm
	root.add_child(burst)
	burst.global_position = at
	var bt := burst.create_tween()
	bt.tween_property(burst, "scale", Vector3.ONE * 4.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.parallel().tween_property(bm, "albedo_color:a", 0.0, 0.35)
	var out := root.create_tween()
	out.tween_interval(0.4)
	for m in mats:
		out.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("alpha_strength", v), 0.9, 0.0, 0.8)
	out.parallel().tween_property(light, "light_energy", 0.0, 1.2)
	out.tween_callback(root.queue_free)
