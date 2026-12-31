extends Node3D

## Đấu trường Chế độ Vô Tận (TICKET-03) – sân tròn phẳng bán kính 18 m, tường vô hình + giữ biên cho cả
## Foxy lẫn quái (`Bounds` – EndlessArenaBounds). HUD = HUD/GameHud + HudHost (ADR 0005), Foxy `show_passive_hud = false`.
## - Sân chung Đấu trường Hộ Vệ (`GuardianArena`): phần Ấn sáng theo vùng quái `(Stage - 1) % 4` (Rừng → Sa mạc → Đầm
##   lầy → Núi); từ Giai đoạn 4 ánh sáng ngả tím, vết nứt lan trên đất ngoài sân, Giai đoạn 7 là mức cao nhất.
## - 2 chế độ: WAVE_MODE (trận X-1..X-4, EndlessWaveDirector) và BOSS_MODE (cùng sân, ánh hoàng hôn cho
##   SandstoneGolemBoss – EndlessBossBridge ở TICKET-04 gọi quái Boss ở `BossSpawnPoint`).
## - Dọn sạch quái → Cục Hồi Máu giữa sân (30% Max HP; Sinh Lực Dồi Dào ×2 và +5 Max HP) → nhặt (hoặc tự hút
##   sau 1,5 s) → EndlessRunManager.complete_round(): thưởng (5 + Stage) + Lợi tức + 2 EXP Shop → Auto-Save → quầy mở.
## - Quầy Bác Thợ Rèn (`SmithStall`, ngoài cổng Bắc): chọn xong Vũ khí / Lõi hoặc xong trận → cổng Bắc hạ, Foxy bước
##   vào vòng sáng thì Cửa hàng mở (B / Tab / nút Túi mở từ xa); "Ra sân!" → cổng đóng rồi quái ra.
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
const SMITH_STALL := preload("res://entities/endless/endless_smith_stall.gd")
const HEAL_ORB_SCRIPT := preload("res://entities/endless/endless_heal_orb.gd")
const UIFlow := preload("res://entities/endless/endless_ui_flow.gd")
const FlashLight := preload("res://components/perf/flash_light.gd")
const BOSS_BRIDGE_SCRIPT := preload("res://entities/endless/endless_boss_bridge.gd")

## Số vùng quái / số phần của Ấn (Rừng, Sa mạc, Đầm lầy, Núi).
const REGION_COUNT := 4
## Ánh sáng lúc chưa bị tha hóa (Giai đoạn 1–3), lúc tha hóa hết mức (Giai đoạn 7+) – ở giữa thì trộn – và trận Golem.
## Sàn sáng quá thì lóa, át quái và vòng đỏ báo đòn – đổi độ sáng thì giữ các tông (cả `look()` của cảnh Boss) ngang nhau.
const THEME_CALM: Dictionary = {"name": "Đấu trường Hộ Vệ", "sun_color": Color(1.0, 0.93, 0.80), "sun_energy": 0.78,
	"sun_rot": Vector3(-52, 35, 0), "ambient": Color(0.68, 0.72, 0.74), "ambient_energy": 0.42,
	"sky_top": Color(0.30, 0.45, 0.59), "sky_horizon": Color(0.61, 0.64, 0.61), "fog": Color(0.52, 0.57, 0.56)}
const THEME_CORRUPT: Dictionary = {"name": "Đấu trường Hộ Vệ", "sun_color": Color(0.92, 0.86, 1.0), "sun_energy": 0.76,
	"sun_rot": Vector3(-52, 35, 0), "ambient": Color(0.63, 0.58, 0.78), "ambient_energy": 0.47,
	"sky_top": Color(0.16, 0.11, 0.30), "sky_horizon": Color(0.46, 0.34, 0.62), "fog": Color(0.42, 0.34, 0.58)}
const THEME_BOSS: Dictionary = {"name": "Hoàng hôn", "sun_color": Color(1.0, 0.84, 0.66), "sun_energy": 0.82,
	"sun_rot": Vector3(-34, 55, 0), "ambient": Color(0.72, 0.65, 0.68), "ambient_energy": 0.46,
	"sky_top": Color(0.4, 0.3, 0.5), "sky_horizon": Color(1.0, 0.6, 0.35), "fog": Color(0.86, 0.58, 0.44)}

@export var mode: Mode = Mode.WAVE_MODE
@export var theme_tween_time: float = 1.2
## Chết khi chưa có hộp Hồi sinh (TICKET-04): đợi rồi về Menu chính (run đã Auto-Save trước trận).
@export var death_return_delay: float = 2.4

@onready var director: Node3D = $WaveDirector
@onready var player: Node3D = $Player
@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var spawn_point: Marker3D = $SpawnPoint
@onready var view: GuardianArena = $GuardianArena
@onready var boss_spawn_point: Marker3D = $BossSpawnPoint

var theme_index: int = -1
var current_theme: Dictionary = {}
var heal_orb: Node3D = null
var last_result: Dictionary = {}
var _theme_tw: Tween
## EndlessBossBridge của trận Boss trên sân này (null ngoài trận Boss).
var boss_bridge: Node = null
## Cảnh riêng của Boss đang đánh (cột che, quan tài…) – null khi Boss không có cảnh
var boss_set: EndlessBossSet = null
var stall: SMITH_STALL
## Script + model quái của Giai đoạn, giữ để lúc quái ra không phải nạp lại từ đĩa
var _ready_res: Array[Resource] = []
## Loại quái chưa nạp (điện thoại – `_load_rest`)
var _load_left: Array = []
var _boss_scene: PackedScene = null
var _warmed_boss := &""
const LOAD_REST_EVERY := 0.35


func _enter_tree() -> void:
	FlashLight.join(self)   # trước khi node con (và đèn của nó) vào cây


func _exit_tree() -> void:
	FlashLight.leave(self)


func _ready() -> void:
	FlashLight.mark_under(view)
	FlashLight.mark_under(player, true)
	world_env.environment = world_env.environment.duplicate(true)
	director.wave_cleared.connect(_on_wave_cleared)
	var health = player.get("health_node")
	if health != null:
		health.died.connect(_on_player_died)
	stall = SMITH_STALL.new()
	stall.name = "SmithStall"
	stall.view = view
	stall.player = player
	stall.visited.connect(open_shop)
	add_child(stall)
	var erm := _erm()
	var s := int(erm.get("stage")) if erm != null and bool(erm.get("is_active")) else 1
	apply_theme(s, false)
	# Mức đồ họa người chơi chọn (bóng mặt trời / glow) – autoload SettingsManager
	var settings := get_tree().root.get_node_or_null("SettingsManager")
	if settings != null:
		settings.call("apply_graphics_to", self)
	_player_to_spawn()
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
	var gm := tree.root.get_node_or_null("GameManager")
	if gm != null:
		gm.call("open_loading", 0.0, scene_file_path)
	var base: float = float(gm.call("loading_progress")) if gm != null else 0.0
	var was_paused := tree.paused
	tree.paused = true
	var settings := tree.root.get_node_or_null("SettingsManager")
	var split: bool = settings != null and bool(settings.call("is_mobile")) and not tree.has_meta(&"warmup_full")
	tree.call_group(&"camera_occlusion_controller", &"prepare", split)
	if gm != null:
		gm.call("loading_mark", "lưới vật che")
	var am := tree.root.get_node_or_null("AudioManager")
	if am and am.has_method("prepare_sfx"):
		am.call("prepare_sfx", split)
		am.call("prepare_bgm", scene_file_path, split)
	var erm := _erm()
	var samples: Array[Node] = []
	if erm != null and bool(erm.get("is_active")):
		var kinds: Array = director.prepare_stage(int(erm.get("stage")), int(erm.get("round_index")))
		if split:
			var first: Array = director.kinds_of_round(int(erm.get("round_index")))
			_load_left = kinds.filter(func(k: Dictionary) -> bool: return not first.has(k))
			kinds = first
		samples = _make_ready(kinds)
	if gm != null:
		gm.call("loading_mark", "nạp quái của Giai đoạn")
	await ShaderWarmup.warm(self, func(t: float) -> void:
		if gm != null:
			gm.call("report_loading", base + (1.0 - base) * t), "endless", split, samples, [[Vector3(0.0, 2.0, 0.0), 40.0]])
	for n in samples:
		n.queue_free()
	tree.paused = was_paused
	if gm != null:
		gm.call("release_loading")
	_load_rest()
	_load_boss_set()


## Biết Boss của Giai đoạn rồi (đã chọn vũ khí / Giai đoạn 5+) → nạp trước cảnh của nó.
func _load_boss_set() -> void:
	var erm := _erm()
	if erm != null and bool(erm.get("is_active")):
		var kind := StringName(erm.call("boss_kind"))
		_boss_scene = EndlessBossSet.preload_set(kind)
		_warm_boss_set(kind)


## Dịch dần vật liệu của Boss lúc bảng chọn / Cửa hàng đang mở (web: để tới lúc Boss hiện ra thì khựng 2–2,6 s).
func _warm_boss_set(kind: StringName) -> void:
	var tree := get_tree()
	if _warmed_boss == kind or tree.current_scene != self or tree.has_meta(&"no_warmup") \
			or (tree.get_script() != null and not tree.has_meta(&"warmup_test")):
		return
	_warmed_boss = kind
	while is_inside_tree() and UIFlow.find_open_modal(self) == null:      # đợi bảng kế tiếp mở ra
		await get_tree().create_timer(0.25, true, false, true).timeout
	if not is_inside_tree() or boss_set != null or _warmed_boss != kind:
		return
	var s := EndlessBossSet.make(kind)
	if s == null:
		return
	s._build_decor()
	FlashLight.mark_under(s)
	ShaderWarmup.trickle(self, s, func() -> bool: return boss_set == null and UIFlow.find_open_modal(self) != null)


## Điện thoại: quái các trận sau (~0,15 s mỗi loại) nạp dần, chỉ lúc đang mở bảng chọn / Cửa hàng – không khựng khi chạy
func _load_rest() -> void:
	while not _load_left.is_empty() and is_inside_tree():
		await get_tree().create_timer(LOAD_REST_EVERY, true, false, true).timeout
		if is_inside_tree() and not _load_left.is_empty() and UIFlow.find_open_modal(self) != null:
			_load_kind(_load_left.pop_front())


## Nạp script + model của một loại quái (giữ trong `_ready_res`)
func _load_kind(k: Dictionary) -> Script:
	var script := load(String(k.script)) as Script
	if script == null:
		return null
	_ready_res.append(script)
	var e: Node3D = script.new()
	var mp := String(e.get("model_path"))
	if mp != "" and ResourceLoader.exists(mp):
		_ready_res.append(load(mp))
	e.free()
	return script


## Nạp trước script + model của các loại quái, trả về mỗi loại một con mẫu (đứng yên, ẩn) để vẽ trước vật liệu;
## vẽ xong thì bỏ con mẫu, script và model vẫn giữ trong `_ready_res` tới khi rời sân.
func _make_ready(kinds: Array) -> Array[Node]:
	var out: Array[Node] = []
	var store := Node3D.new()
	store.name = "EnemySamples"
	store.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(store)
	out.append(store)
	for k: Dictionary in kinds:
		var script := _load_kind(k)
		if script == null:
			continue
		var e: Node3D = script.new()
		for p in k.get("props", {}):
			e.set(StringName(p), k.props[p])
		e.set("start_active", false)
		e.set("drops_material", false)
		store.add_child(e)
		e.remove_from_group("enemy")
	return out


func _player_to_spawn() -> void:
	player.global_position = spawn_point.global_position
	player.reset_physics_interpolation()
	var piv := player.get("camera_pivot") as Node3D
	if piv != null:
		piv.reset_physics_interpolation()


# --- Tông sân --------------------------------------------------------------------------------

static func theme_for_stage(stage: int) -> int:
	return (maxi(stage, 1) - 1) % REGION_COUNT


## Mức tha hóa của Vorath: 0 tới hết Giai đoạn 3, tăng đều, 1 từ Giai đoạn 7.
static func corruption_for_stage(stage: int) -> float:
	return clampf((stage - 3) / 4.0, 0.0, 1.0)


## Ánh sáng trộn giữa THEME_CALM và THEME_CORRUPT theo mức tha hóa.
static func _mixed_theme(amount: float) -> Dictionary:
	var out := THEME_CALM.duplicate()
	for k: String in out:
		if k != "name":
			out[k] = lerp(THEME_CALM[k], THEME_CORRUPT[k], amount)
	return out


## Đổi sân theo Giai đoạn: phần Ấn của vùng quái, vết nứt, ánh sáng. `animate` = chuyển dần `theme_tween_time` giây.
func apply_theme(stage: int, animate: bool = true) -> void:
	theme_index = theme_for_stage(stage)
	var corr := corruption_for_stage(stage)
	view.set_region(theme_index, animate)
	view.set_corruption(corr, animate)
	view.set_floor_tint(GuardianArena.FLOOR_TINT, animate)
	view.set_river(GuardianArena.RIVER, animate)
	_apply_theme_dict(_mixed_theme(corr), animate)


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


## Chế độ phòng Boss trên sân này (SandstoneGolemBoss): cùng sân, ánh hoàng hôn, không gọi đợt quái.
func set_mode(new_mode: Mode, animate: bool = true) -> void:
	mode = new_mode
	if mode == Mode.BOSS_MODE:
		director.clear_wave()
		apply_boss_look(boss_set.look() if boss_set != null else THEME_BOSS, animate)
	else:
		var erm := _erm()
		apply_theme(int(erm.get("stage")) if erm != null else 1, animate)


## Ánh sáng + sắc sàn của trận Boss; Boss sang giai đoạn mới thì cảnh của nó gọi lại với tông khác.
func apply_boss_look(t: Dictionary, animate: bool = true) -> void:
	_apply_theme_dict(t, animate)
	view.set_floor_tint(t.get("floor", GuardianArena.FLOOR_TINT), animate)
	view.set_river(t.get("river", GuardianArena.RIVER), animate)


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
	stall.set_open(false)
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
			_player_to_spawn()      # Foxy đang đứng ở quầy, trùm hiện phía Bắc
			boss_set = EndlessBossSet.make(StringName(erm.call("boss_kind")))
			set_mode(Mode.BOSS_MODE)
			if boss_set != null:
				add_child(boss_set)
			boss_bridge = BOSS_BRIDGE_SCRIPT.attach(self)
			HUD_OVERLAY.mount(self, boss_bridge)
			if boss_set != null:
				boss_set.rise()
		else:
			erm.call("go_to_boss_scene")
		return true
	if mode != Mode.WAVE_MODE:
		set_mode(Mode.WAVE_MODE)
	Sfx.play(&"wave_horn", -3.0, 0.02, 1.15)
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


## Nhặt Cục Hồi Máu = kết thúc dọn sân: thưởng + Lợi tức + 2 EXP → Auto-Save → quầy thợ rèn mở.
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
		return  # trận Boss: EndlessBossBridge lo hộp Hồi sinh
	UIFlow.handle_player_death(self, player)


## Boss vừa gục (EndlessBossBridge gọi, 2,5 s trước khi chốt trận): cột, quan tài… rút xuống sàn ngay trước mắt.
func on_boss_down() -> void:
	get_tree().create_timer(0.8).timeout.connect(Sfx.play.bind(&"jingle_victory", 0.0, 0.0))
	if boss_set != null and is_instance_valid(boss_set):
		boss_set.sink()


## Trận Boss xong (EndlessBossBridge gọi sau complete_boss): bỏ cảnh Boss, gỡ bridge, về sân thường, mở bước
## chuẩn bị Giai đoạn mới.
func on_boss_round_finished() -> void:
	if boss_set != null and is_instance_valid(boss_set):
		boss_set.close()
	boss_set = null
	if boss_bridge != null and is_instance_valid(boss_bridge):
		boss_bridge.queue_free()
	boss_bridge = null
	set_mode(Mode.WAVE_MODE)
	HUD_OVERLAY.mount(self, director)
	_player_to_spawn()
	open_state_ui.call_deferred()
	# sân không nạp lại nên tự chuẩn bị quái (và Boss) của Giai đoạn mới, làm dần lúc các bảng chọn đang mở
	var erm := _erm()
	_ready_res.clear()
	_boss_scene = null
	var busy := not _load_left.is_empty()
	_load_left = director.prepare_stage(int(erm.get("stage")), int(erm.get("round_index")))
	if not busy:
		_load_rest()
	_load_boss_set()


# --- Giao diện (TICKET-04) ------------------------------------------------------------------------

## Mở bước kế theo trạng thái run: Chọn Vũ khí → Chọn Lõi → quầy Bác Thợ Rèn mở cổng (Foxy tự đi tới).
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
			stall.first_time = int(erm.get("stage")) == 1 and int(erm.get("round_index")) == 1
			stall.set_open(true)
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
	_load_boss_set.call_deferred()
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
	if key.physical_keycode in [KEY_B, KEY_TAB] and request_shop():
		get_viewport().set_input_as_handled()


## Mở Cửa hàng từ xa: phím B / Tab, nút Túi trên điện thoại (GameManager.toggle_inventory). Đang đánh thì chỉ xem.
func request_shop() -> bool:
	var erm := _erm()
	if erm == null or not bool(erm.get("is_active")):
		return false
	var st := int(erm.get("state"))
	if st != RS_SHOP and st != RS_COMBAT_WAVE:      # đang đánh Boss thì không mở
		return false
	if UIFlow.find_open_modal(self) != null:
		return false
	open_shop()
	return true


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
