class_name BossArena
extends Area3D

## Sàn đấu boss: Foxy bước vào vùng (CollisionShape3D con – lõi sàn) → đóng `gates`, boss `start_fight()`, camera lia
## tới boss + lùi xa `camera_zoom`, thanh máu boss hiện (HudContract nối signal boss → setter `set_boss_health` /
## `set_boss_active` của `hud` – JungleHud hoặc GameHud).
## Boss bị hạ → mở cổng; boss chìm xuống đất xong (signal `vanished`, nếu có) → ở chỗ đó trồi lên bệ rễ có vũ khí
## thưởng (`reward_weapon` – WeaponPickup; boss Rừng = Quạt); Foxy nhặt xong mới hiện Lõi Sự sống + Hổ phách và bật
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
	CameraFocus.show(_boss, (_boss as Node3D).global_position + Vector3.UP * 2.5, 2.2)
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
	var bpos := (_boss as Node3D).global_position
	get_tree().call_group("hud", "flash_message", "Elderroot đã được thanh tẩy! Lõi Sự sống rừng hồi sinh.", 4.0)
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
	if reward_weapon != &"":
		if _boss.has_signal("vanished"):
			await _boss.vanished
		bpos = (_boss as Node3D).global_position
		weapon_pickup = WeaponPickup.new()
		weapon_pickup.name = "WeaponReward"
		weapon_pickup.weapon = reward_weapon
		weapon_pickup.display_name = reward_weapon_name
		weapon_pickup.model_scene = reward_weapon_model
		weapon_pickup.save_key = reward_save_key
		get_parent().add_child(weapon_pickup)
		weapon_pickup.global_position = bpos
		CameraFocus.show(weapon_pickup, bpos + Vector3.UP * 2.0, 1.2)
		await weapon_pickup.picked
		# Foxy đang đứng chỗ bệ vũ khí → Lõi Sự sống hiện lùi về phía bắc, không chạm đích ngay
		bpos += Vector3(0, 0, -3.5)
	_spawn_core(bpos)
	if reward_amber > 0:
		AmberPickup.spawn(get_parent(), bpos + Vector3(0, 0.5, 2.5), reward_amber)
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
