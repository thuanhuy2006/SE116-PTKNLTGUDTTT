extends Node3D

## Đấu trường Chế độ Vô Tận (TICKET-03) – sân phẳng 28 × 28 m (x, z ∈ [-14, 14]), viền đá + tường vô hình;
## rìa Nam thấp 1 m (≤ 2 m, không che camera của Foxy3D). HUD = HUD/GameHud + HudHost (ADR 0005),
## Foxy `show_passive_hud = false`.
## - Tông sân đổi theo chu kỳ Giai đoạn `(Stage - 1) % 4`: Rừng rậm → Sa mạc nắng → Đêm trăng → Cổ tự.
## - 2 chế độ: WAVE_MODE (trận X-1..X-4, EndlessWaveDirector) và BOSS_MODE (sân Sa mạc hoàng hôn cho
##   SandstoneGolemBoss – EndlessBossBridge ở TICKET-04 gọi quái Boss ở `BossSpawnPoint`).
## - Dọn sạch quái → Cục Hồi Máu giữa sân (30% Max HP; Sinh Lực Dồi Dào ×2 và +5 Max HP) → nhặt (hoặc tự hút
##   sau 1,5 s) → EndlessRunManager.complete_round(): thưởng (5 + Stage) + Lợi tức + 2 EXP Shop → Auto-Save → Shop.
## - TICKET-04: modal Chọn Vũ khí → Chọn Lõi → Cửa hàng / Kho đồ (phím B / Tab mở lại) → Chiến trận; trận X-5
##   gọi EndlessBossBridge (Golem ngay trên sân này, Elderroot / Pharaoh đổi sang scene Boss gốc); Foxy hết máu →
##   Hồi sinh bằng Vàng / Kết thúc Run → Tổng kết (EndlessUIFlow).

signal round_started(stage: int, round_no: int)
signal round_cleared(stage: int, round_no: int, result: Dictionary)
signal heal_orb_spawned(orb: Node3D)
signal boss_round_requested(stage: int)

enum Mode { WAVE_MODE, BOSS_MODE }

const Rules := preload("res://data/endless/endless_rules.gd")
const RunManagerScript := preload("res://autoload/endless_run_manager.gd")
const RS_SELECT_WEAPON := RunManagerScript.RunState.SELECT_WEAPON
const RS_SELECT_AUGMENT := RunManagerScript.RunState.SELECT_AUGMENT
const RS_SELECT_ECHO := RunManagerScript.RunState.SELECT_ECHO
const RS_COMBAT_WAVE := RunManagerScript.RunState.COMBAT_WAVE
const RS_BOSS_COMBAT := RunManagerScript.RunState.BOSS_COMBAT
const RS_SHOP := RunManagerScript.RunState.SHOP
const HUD_OVERLAY := preload("res://ui/endless/endless_hud_overlay.gd")
const HEAL_ORB_SCRIPT := preload("res://entities/endless/endless_heal_orb.gd")
const UIFlow := preload("res://entities/endless/endless_ui_flow.gd")
const BOSS_BRIDGE_SCRIPT := preload("res://entities/endless/endless_boss_bridge.gd")
const ARENA_HALF := 14.0

## 4 tông sân theo chu kỳ Giai đoạn + tông Sa mạc hoàng hôn cho phòng Boss Golem.
const THEMES: Array[Dictionary] = [
	{"name": "Rừng rậm", "sun_color": Color(1.0, 0.95, 0.82), "sun_energy": 1.0, "sun_rot": Vector3(-50, 35, 0),
		"ambient": Color(0.6, 0.72, 0.58), "ambient_energy": 0.55, "sky_top": Color(0.36, 0.55, 0.72),
		"sky_horizon": Color(0.72, 0.78, 0.7), "fog": Color(0.6, 0.68, 0.6), "ground": Color(0.36, 0.52, 0.3),
		"rim": Color(0.45, 0.47, 0.4)},
	{"name": "Sa mạc nắng", "sun_color": Color(1.0, 0.9, 0.7), "sun_energy": 1.35, "sun_rot": Vector3(-62, 20, 0),
		"ambient": Color(0.85, 0.75, 0.6), "ambient_energy": 0.65, "sky_top": Color(0.42, 0.62, 0.86),
		"sky_horizon": Color(0.95, 0.86, 0.68), "fog": Color(0.92, 0.82, 0.62), "ground": Color(0.86, 0.72, 0.48),
		"rim": Color(0.7, 0.56, 0.38)},
	{"name": "Đêm trăng", "sun_color": Color(0.62, 0.7, 1.0), "sun_energy": 0.45, "sun_rot": Vector3(-55, -30, 0),
		"ambient": Color(0.38, 0.4, 0.66), "ambient_energy": 0.7, "sky_top": Color(0.06, 0.07, 0.18),
		"sky_horizon": Color(0.2, 0.2, 0.38), "fog": Color(0.22, 0.22, 0.4), "ground": Color(0.24, 0.3, 0.36),
		"rim": Color(0.3, 0.32, 0.42)},
	{"name": "Cổ tự", "sun_color": Color(1.0, 0.82, 0.5), "sun_energy": 1.1, "sun_rot": Vector3(-40, 60, 0),
		"ambient": Color(0.78, 0.66, 0.5), "ambient_energy": 0.6, "sky_top": Color(0.5, 0.45, 0.6),
		"sky_horizon": Color(0.95, 0.75, 0.5), "fog": Color(0.8, 0.66, 0.5), "ground": Color(0.55, 0.52, 0.46),
		"rim": Color(0.62, 0.52, 0.36)},
]
const BOSS_DESERT_THEME: Dictionary = {"name": "Sa mạc hoàng hôn", "sun_color": Color(1.0, 0.62, 0.38),
	"sun_energy": 1.05, "sun_rot": Vector3(-22, 70, 0), "ambient": Color(0.82, 0.55, 0.45), "ambient_energy": 0.6,
	"sky_top": Color(0.4, 0.3, 0.5), "sky_horizon": Color(1.0, 0.6, 0.35), "fog": Color(0.9, 0.58, 0.42),
	"ground": Color(0.8, 0.58, 0.4), "rim": Color(0.62, 0.42, 0.3)}

@export var mode: Mode = Mode.WAVE_MODE
@export var theme_tween_time: float = 1.2
## Chết khi chưa có hộp Hồi sinh (TICKET-04): đợi rồi về Menu chính (run đã Auto-Save trước trận).
@export var death_return_delay: float = 2.4

@onready var director: Node3D = $WaveDirector
@onready var player: Node3D = $Player
@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var spawn_point: Marker3D = $SpawnPoint
@onready var boss_spawn_point: Marker3D = $BossSpawnPoint

var theme_index: int = -1
var current_theme: Dictionary = {}
var heal_orb: Node3D = null
var last_result: Dictionary = {}
var _ground_mat: StandardMaterial3D
var _rim_mat: StandardMaterial3D
var _theme_tw: Tween
## EndlessBossBridge của trận Golem trên sân này (null ngoài trận Boss).
var boss_bridge: Node = null


func _ready() -> void:
	_ground_mat = _unique_material($Ground/Mesh as MeshInstance3D)
	_rim_mat = StandardMaterial3D.new()
	_rim_mat.roughness = 1.0
	for rim in $Rims.get_children():
		var mi := rim.get_node_or_null("Mesh") as MeshInstance3D
		if mi != null:
			mi.material_override = _rim_mat
	world_env.environment = world_env.environment.duplicate(true)
	director.wave_cleared.connect(_on_wave_cleared)
	var health = player.get("health_node")
	if health != null:
		health.died.connect(_on_player_died)
	var erm := _erm()
	var s := int(erm.get("stage")) if erm != null and bool(erm.get("is_active")) else 1
	apply_theme(s, false)
	# Mức đồ họa người chơi chọn (bóng mặt trời / glow) – autoload SettingsManager
	var settings := get_tree().root.get_node_or_null("SettingsManager")
	if settings != null:
		settings.call("apply_graphics_to", self)
	player.global_position = spawn_point.global_position
	player.reset_physics_interpolation()
	var piv := player.get("camera_pivot") as Node3D
	if piv != null:
		piv.reset_physics_interpolation()
	HUD_OVERLAY.mount(self, director)
	_announce_state.call_deferred()
	open_state_ui.call_deferred()
	_warmup.call_deferred()


func _warmup() -> void:
	if not is_inside_tree() or get_tree().current_scene != self:
		return
	var tree := get_tree()
	if tree.get_script() != null and not tree.has_meta("warmup_test"):
		return
	if tree.has_meta(&"no_warmup"):
		return
	var ls := LoadingScreen.open(self, 0.0)
	var base := ls.progress()
	var was_paused := tree.paused
	tree.paused = true
	var settings := tree.root.get_node_or_null("SettingsManager")
	var split: bool = settings != null and bool(settings.call("is_mobile")) and not tree.has_meta(&"warmup_full")
	var am := tree.root.get_node_or_null("AudioManager")
	if am and am.has_method("prepare_sfx"):
		am.call("prepare_sfx", split)
		am.call("prepare_bgm", scene_file_path, split)
	await ShaderWarmup.warm(self, func(t: float) -> void:
		ls.report(base + (1.0 - base) * t), "endless", split)
	tree.paused = was_paused
	ls.release()


func _unique_material(mi: MeshInstance3D) -> StandardMaterial3D:
	var src := mi.mesh.surface_get_material(0) if mi.mesh != null else null
	var mat: StandardMaterial3D = (src.duplicate() if src is StandardMaterial3D else StandardMaterial3D.new())
	mi.material_override = mat
	return mat


# --- Tông sân --------------------------------------------------------------------------------

static func theme_for_stage(stage: int) -> int:
	return (maxi(stage, 1) - 1) % THEMES.size()


## Đổi tông theo Giai đoạn (chu kỳ 4). `animate` = tween dần `theme_tween_time` giây.
func apply_theme(stage: int, animate: bool = true) -> void:
	theme_index = theme_for_stage(stage)
	_apply_theme_dict(THEMES[theme_index], animate)


func _apply_theme_dict(t: Dictionary, animate: bool) -> void:
	current_theme = t
	var env := world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if _theme_tw != null and _theme_tw.is_valid():
		_theme_tw.kill()
	if not animate or not is_inside_tree():
		sun.light_color = t.sun_color
		sun.light_energy = t.sun_energy
		sun.rotation_degrees = t.sun_rot
		env.ambient_light_color = t.ambient
		env.ambient_light_energy = t.ambient_energy
		env.fog_light_color = t.fog
		if sky_mat != null:
			sky_mat.sky_top_color = t.sky_top
			sky_mat.sky_horizon_color = t.sky_horizon
			sky_mat.ground_horizon_color = t.sky_horizon
		_ground_mat.albedo_color = t.ground
		_rim_mat.albedo_color = t.rim
		return
	var d := theme_tween_time
	var settings := get_tree().root.get_node_or_null("SettingsManager")
	var is_mob := settings != null and bool(settings.call("is_mobile"))
	_theme_tw = create_tween().set_parallel(true)
	_theme_tw.tween_property(sun, "light_color", t.sun_color, d)
	_theme_tw.tween_property(sun, "light_energy", t.sun_energy, d)
	_theme_tw.tween_property(sun, "rotation_degrees", t.sun_rot, d)
	_theme_tw.tween_property(env, "ambient_light_color", t.ambient, d)
	_theme_tw.tween_property(env, "ambient_light_energy", t.ambient_energy, d)
	_theme_tw.tween_property(env, "fog_light_color", t.fog, d)
	if sky_mat != null:
		if is_mob:
			# Điện thoại: tránh vẽ lại cubemap bầu trời 6 mặt mỗi khung trong suốt 1,2 s tween
			sky_mat.sky_top_color = t.sky_top
			sky_mat.sky_horizon_color = t.sky_horizon
			sky_mat.ground_horizon_color = t.sky_horizon
		else:
			_theme_tw.tween_property(sky_mat, "sky_top_color", t.sky_top, d)
			_theme_tw.tween_property(sky_mat, "sky_horizon_color", t.sky_horizon, d)
			_theme_tw.tween_property(sky_mat, "ground_horizon_color", t.sky_horizon, d)
	_theme_tw.tween_property(_ground_mat, "albedo_color", t.ground, d)
	_theme_tw.tween_property(_rim_mat, "albedo_color", t.rim, d)


## Chế độ phòng Boss trên sân này (SandstoneGolemBoss): tông Sa mạc hoàng hôn, không gọi đợt quái.
func set_mode(new_mode: Mode, animate: bool = true) -> void:
	mode = new_mode
	if mode == Mode.BOSS_MODE:
		director.clear_wave()
		_apply_theme_dict(BOSS_DESERT_THEME, animate)
	else:
		var erm := _erm()
		apply_theme(int(erm.get("stage")) if erm != null else 1, animate)


# --- Luồng trận ------------------------------------------------------------------------------

func can_start_round() -> bool:
	var erm := _erm()
	return erm != null and bool(erm.get("is_active")) and int(erm.get("state")) == RS_SHOP \
			and not bool(director.get("running")) and heal_orb == null


## Vào trận kế: X-1..X-4 gọi đợt quái; X-5 chuyển BOSS_MODE và phát `boss_round_requested` (TICKET-04).
func start_round() -> bool:
	if not can_start_round():
		return false
	close_ui()
	var erm := _erm()
	erm.call("start_combat")
	var s := int(erm.get("stage"))
	var r := int(erm.get("round_index"))
	var mod = player.get("combat_modifier")
	if mod != null:
		mod.call("reset_fight")
	if bool(erm.call("is_boss_round")):
		boss_round_requested.emit(s)
		if bool(erm.call("boss_in_arena")):
			set_mode(Mode.BOSS_MODE)
			boss_bridge = BOSS_BRIDGE_SCRIPT.attach(self)
			HUD_OVERLAY.mount(self, boss_bridge)
		else:
			erm.call("go_to_boss_scene")
		_flash("Giai đoạn %d – Phòng Boss: %s" % [s, String(erm.call("boss_name", s))], 2.5)
		return true
	if mode != Mode.WAVE_MODE:
		set_mode(Mode.WAVE_MODE)
	director.call("start_wave", s, r)
	round_started.emit(s, r)
	_flash("Trận %d-%d" % [s, r], 2.0)
	return true


func _on_wave_cleared(s: int, r: int) -> void:
	spawn_heal_orb(Rules.HEAL_ORB_ROUND)
	_flash("Dọn sạch sân! Nhặt Cục Hồi Máu (trận %d-%d)" % [s, r], 2.0)


## Cục Hồi Máu giữa sân (xóa cục cũ chưa nhặt). Sinh Lực Dồi Dào: hồi ×2, +5 Max HP vĩnh viễn.
func spawn_heal_orb(base_ratio: float) -> Node3D:
	if heal_orb != null and is_instance_valid(heal_orb):
		heal_orb.queue_free()
	var orb: Node3D = HEAL_ORB_SCRIPT.new()
	orb.name = "HealOrb"
	var erm := _erm()
	var vitality := erm != null and bool(erm.call("has_augment", "abundant_vitality"))
	orb.heal_ratio = base_ratio * (2.0 if vitality else 1.0)
	orb.max_hp_bonus = 5 if vitality else 0
	orb.auto_attract_delay = Rules.HEAL_ORB_AUTO_ATTRACT
	orb.position = Vector3(0.0, 0.0, 0.0)
	add_child(orb)
	orb.collected.connect(_on_heal_orb_collected)
	heal_orb = orb
	heal_orb_spawned.emit(orb)
	return orb


## Nhặt Cục Hồi Máu = kết thúc dọn sân: thưởng + Lợi tức + 2 EXP → Auto-Save → mở Cửa hàng.
func _on_heal_orb_collected(_orb: Node3D, _healed: int) -> void:
	heal_orb = null
	var erm := _erm()
	if erm == null or int(erm.get("state")) != RS_COMBAT_WAVE:
		return
	var s := int(erm.get("stage"))
	var r := int(erm.get("round_index"))
	var ot := int(director.get("overtime_tier")) if director != null and "overtime_tier" in director else 0
	last_result = erm.call("complete_round", ot)
	round_cleared.emit(s, r, last_result)
	open_state_ui.call_deferred()


func _on_player_died() -> void:
	var erm := _erm()
	if erm == null or not bool(erm.get("is_active")):
		return
	if boss_bridge != null and is_instance_valid(boss_bridge):
		return  # trận Golem: EndlessBossBridge lo hộp Hồi sinh
	UIFlow.handle_player_death(self, player)


## Trận Golem xong (EndlessBossBridge gọi sau complete_boss): gỡ bridge, về sân thường, mở bước chuẩn bị GĐ mới.
func on_boss_round_finished() -> void:
	if boss_bridge != null and is_instance_valid(boss_bridge):
		boss_bridge.queue_free()
	boss_bridge = null
	set_mode(Mode.WAVE_MODE)
	HUD_OVERLAY.mount(self, director)
	player.global_position = spawn_point.global_position
	player.reset_physics_interpolation()
	var piv := player.get("camera_pivot") as Node3D
	if piv != null:
		piv.reset_physics_interpolation()
	open_state_ui.call_deferred()


# --- Giao diện (TICKET-04) ------------------------------------------------------------------------

## Mở modal theo trạng thái run: Chọn Vũ khí → Chọn Lõi → Cửa hàng / chuẩn bị trận.
func open_state_ui() -> Control:
	var erm := _erm()
	if erm == null or not bool(erm.get("is_active")) or not is_inside_tree():
		return null
	match int(erm.get("state")):
		RS_SELECT_WEAPON:
			var m := UIFlow.get_modal(self, UIFlow.WEAPON_SELECT)
			if not m.is_connected(&"weapon_chosen", _on_weapon_chosen):
				m.connect(&"weapon_chosen", _on_weapon_chosen)
			m.call("open")
			return m
		RS_SELECT_AUGMENT, RS_SELECT_ECHO:
			var m := UIFlow.get_modal(self, UIFlow.AUGMENT_SELECT)
			if not m.is_connected(&"augment_chosen", _on_augment_chosen):
				m.connect(&"augment_chosen", _on_augment_chosen)
			if m.has_signal(&"echo_chosen") and not m.is_connected(&"echo_chosen", _on_augment_chosen):
				m.connect(&"echo_chosen", _on_augment_chosen)
			m.call("open")
			return m
		RS_SHOP:
			if heal_orb != null:
				return null
			return open_shop()
	return null


func open_shop() -> Control:
	var m := UIFlow.get_modal(self, UIFlow.SHOP_OVERLAY)
	if not m.is_connected(&"start_requested", _on_shop_start):
		m.connect(&"start_requested", _on_shop_start)
		m.connect(&"inventory_changed", _refresh_player_build)
		m.connect(&"closed", _refresh_player_build)
	m.call("open")
	return m


## Đóng mọi modal Endless đang mở (trả lại pause / chuột).
func close_ui() -> void:
	var layer := get_node_or_null(UIFlow.UI_LAYER_NAME)
	if layer == null:
		return
	for c in layer.get_children():
		if bool(c.get("is_open")):
			c.call("close")


func _on_weapon_chosen(_w: StringName) -> void:
	_sync_player_weapons()
	open_state_ui.call_deferred()


func _on_augment_chosen(_id: String) -> void:
	var erm := _erm()
	apply_theme(int(erm.get("stage")))
	_refresh_player_build()
	open_state_ui.call_deferred()


func _on_shop_start() -> void:
	start_round()


## Build thay đổi (mua / lắp đồ, Lõi mới) → modifier tính lại chỉ số + Max HP.
func _refresh_player_build() -> void:
	var mod = player.get("combat_modifier")
	if mod != null:
		mod.call("refresh_stats")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode != KEY_B and key.physical_keycode != KEY_TAB:
		return
	var erm := _erm()
	if erm == null or not bool(erm.get("is_active")):
		return
	var st := int(erm.get("state"))
	if st != RS_SHOP and st != RS_COMBAT_WAVE and st != RS_BOSS_COMBAT:
		return
	if UIFlow.find_open_modal(self) != null:
		return
	get_viewport().set_input_as_handled()
	open_shop()


## Đi tiếp bằng lựa chọn mặc định: chọn vũ khí / Lõi đầu tiên, hoặc vào trận kế khi đang chuẩn bị.
func advance_with_defaults() -> void:
	var erm := _erm()
	if erm == null or not bool(erm.get("is_active")):
		return
	match int(erm.get("state")):
		RS_SELECT_WEAPON:
			var choices: Array = erm.get("weapon_choices")
			if not choices.is_empty() and bool(erm.call("choose_weapon", choices[0])):
				_sync_player_weapons()
		RS_SELECT_AUGMENT:
			erm.call("choose_augment", 0)
			apply_theme(int(erm.get("stage")))
		RS_SELECT_ECHO:
			erm.call("choose_echo", 0)
			apply_theme(int(erm.get("stage")))
		RS_SHOP:
			start_round()
	_announce_state()


## Vũ khí vừa mở trong run → cho Foxy đổi sang được (modifier đọc lại danh sách).
func _sync_player_weapons() -> void:
	var allowed: Array[StringName] = []
	var erm := _erm()
	for w in erm.get("unlocked_weapons"):
		allowed.append(StringName(w))
	player.set("allowed_weapons", allowed)
	var mod = player.get("combat_modifier")
	if mod == null:
		player.call("_attach_endless_modifier")
	elif String(erm.get("current_weapon")) != String(player.get("current_weapon")):
		player.call("switch_weapon", StringName(String(erm.get("current_weapon"))))
	else:
		mod.call("refresh_stats")


func _announce_state() -> void:
	pass


func _flash(text: String, seconds: float) -> void:
	if is_inside_tree():
		get_tree().call_group("hud", "flash_message", text, seconds)


func _erm() -> Node:
	return get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
