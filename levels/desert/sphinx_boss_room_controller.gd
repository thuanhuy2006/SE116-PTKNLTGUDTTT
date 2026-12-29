class_name SphinxBossRoomController
extends Node3D

## Bộ điều khiển Đấu Trường Thử Nghiệm Boss Tinh Anh Nhân Sư Hộ Mộ (Winged Sphinx — Map 2 Sa Mạc).
## Chạy thẳng bằng F6 trên `res://levels/desert/sphinx_boss_room.tscn`:
##   - Nối tự động Boss HP Bar & đếm ngược Quang Pháo 360° lên HUD (`HudContract` + nhóm `"challenge"`).
##   - Kích hoạt giao chiến ngay khi Foxy bước vào trung tâm sân (hoặc sau 1.0s), gầm khởi trận & đóng ấn sân.
##   - Thả Cầu Hồi Máu (+15 HP) định kỳ để người chơi test trọn vẹn cả 2 giai đoạn.
##   - Bấm [R] sau khi thắng (hoặc bất kỳ lúc nào muốn reset) để đấu lại ngay!

const S_WINGED_SPHINX := preload("res://entities/enemies/desert/desert_winged_sphinx.gd")
const S_HEALTH_PICKUP := preload("res://components/pickups/health_pickup.gd")

@export var boss_path: NodePath
@export var hud_path: NodePath
@export var reward_chest_path: NodePath
@export var heal_spawn_interval: float = 20.0
@export var heal_spawn_amount: int = 15
@export var max_active_heals: int = 2
@export var heal_half_size: float = 11.5

var running: bool = false
var fight_active: bool = false
var defeated: bool = false

var _boss: S_WINGED_SPHINX
var _hud: GameHud
var _reward_chest: Node3D
var _supernova_status_text: String = ""
var _heal_timer: float = 10.0
var _active_heals: Array[Node] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("challenge")
	_boss = get_node_or_null(boss_path) as S_WINGED_SPHINX
	_hud = get_node_or_null(hud_path) as GameHud
	_reward_chest = get_node_or_null(reward_chest_path) as Node3D

	if _reward_chest != null:
		_reward_chest.visible = false
		_reward_chest.set_process(false)

	if _boss != null:
		_boss.start_active = false
		_boss.set_active(false)
		_boss.visible = true
		_boss.phase_changed.connect(_on_boss_phase_changed)
		_boss.supernova_state_changed.connect(_on_boss_supernova_state_changed)
		_boss.sand_shroud_changed.connect(_on_boss_sand_shroud_changed)
		_boss.died.connect(_on_boss_died)
		if _hud != null:
			HudContract.bind(_hud, _boss)
			_hud.set_boss_shield(false)

	var player := _find_player()
	if player != null and player.has_method("face_direction"):
		player.call_deferred("face_direction", Vector3.RIGHT, true)

	get_tree().call_group("hud", "flash_message", "Đấu trường Nhân Sư Hộ Mộ — Mẹo: Né Cào/Vồ & Gió Xoáy; dùng QUẠT [2] phản Sóng Cát & thổi tan Bão Cát P2; nấp 4 Trụ Đá khi Quang Pháo 360°!", 4.6)
	_start_fight_when_ready()


func _start_fight_when_ready() -> void:
	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree() or defeated or fight_active:
		return
	fight_active = true
	if _hud != null:
		_hud.set_boss_stages(1, 2)
		_hud.set_boss_title("NHÂN SƯ HỘ MỘ — VỆ THẦN SA MẠC")
	if _boss != null:
		_boss.begin_combat()
	get_tree().call_group("hud", "flash_message", "NHÂN SƯ HỘ MỘ THỨC TỈNH!", 2.2)


func _process(delta: float) -> void:
	if not fight_active or defeated:
		return
	for i in range(_active_heals.size() - 1, -1, -1):
		if not is_instance_valid(_active_heals[i]):
			_active_heals.remove_at(i)
	_heal_timer -= delta
	if _heal_timer <= 0.0:
		_heal_timer = heal_spawn_interval
		if _active_heals.size() < maxi(max_active_heals, 1):
			_spawn_heal_orb()


func _unhandled_key_input(event: InputEvent) -> void:
	if defeated and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_tree().reload_current_scene()


func status_text() -> String:
	return _supernova_status_text


func _on_boss_phase_changed(phase: int) -> void:
	if _hud == null:
		return
	_hud.set_boss_stages(clampi(phase, 1, 2), 2)
	if phase >= 2:
		_hud.set_boss_title("NHÂN SƯ HỘ MỘ — CUỒNG NỘ MẶT TRỜI")


func _on_boss_sand_shroud_changed(active: bool) -> void:
	if _hud != null:
		_hud.set_boss_shield(active)


func _on_boss_supernova_state_changed(active: bool, remaining_sec: float, is_blasting: bool) -> void:
	if not active:
		running = false
		_supernova_status_text = ""
		if _hud != null:
			_hud.set_counter("")
		return
	if is_blasting:
		_supernova_status_text = "QUANG PHÁO 360° ĐANG NỔ — GIỮ VỊ TRÍ SAU TRỤ ĐÁ!"
	else:
		_supernova_status_text = "QUANG PHÁO NHÂN SƯ 360° — Nấp sau 4 Trụ Đá! (%.1fs)" % maxf(remaining_sec, 0.0)
	running = true
	if _hud != null:
		_hud.set_counter(_supernova_status_text)


func _on_boss_died(_enemy: ForestEnemy) -> void:
	if defeated:
		return
	defeated = true
	fight_active = false
	running = false
	_supernova_status_text = ""
	for h in _active_heals:
		if is_instance_valid(h):
			h.queue_free()
	_active_heals.clear()
	if _hud != null:
		_hud.set_counter("")
		_hud.set_boss_title("")
		_hud.set_boss_stages(0, 0)
		_hud.set_boss_active(false)
	if _reward_chest != null:
		_reward_chest.visible = true
		_reward_chest.set_process(true)
	get_tree().call_group("hud", "flash_message", "CHIẾN THẮNG! Đã hạ gục Nhân Sư Hộ Mộ — Bấm [R] để đấu lại!", 6.0)


func _spawn_heal_orb() -> void:
	var host: Node = get_parent() if get_parent() != null else self
	var chosen := Vector3(0.0, 0.35, 0.0)
	for _attempt in range(16):
		var cand := Vector3(_rng.randf_range(-heal_half_size, heal_half_size), 0.35, _rng.randf_range(-heal_half_size, heal_half_size))
		var ok := true
		for cp in get_tree().get_nodes_in_group(&"solar_cover_pillar"):
			if cp is Node3D and Vector2((cp as Node3D).global_position.x - cand.x, (cp as Node3D).global_position.z - cand.z).length() < 3.4:
				ok = false
				break
		if ok:
			chosen = cand
			break
	var pickup := Area3D.new()
	pickup.name = "SphinxHealOrb_%d" % _rng.randi_range(100, 9999)
	pickup.set_script(S_HEALTH_PICKUP)
	pickup.set("flat_heal_amount", heal_spawn_amount)
	pickup.set("lifetime", 30.0)
	pickup.position = chosen
	host.add_child(pickup)
	_active_heals.append(pickup)
	get_tree().call_group("hud", "flash_message", "Cầu Hồi Máu (+%d HP) xuất hiện trên sân đấu!" % heal_spawn_amount, 1.8)


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null
