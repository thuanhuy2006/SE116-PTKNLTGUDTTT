extends Node3D

## EndlessWaveDirector – điều phối đợt quái trên Đấu trường Endless (TICKET-03).
## - Bể quái `data/endless/enemy_pool.tres` (16 loại Rừng + Sa mạc), phân tầng theo trận:
##   X-1 quái nhẹ, X-2 hỗn hợp, X-3 bầy đông nhiều tiểu đợt nối tiếp, X-4 bắt buộc ≥ 1 Tinh Anh.
## - Scale theo Giai đoạn S / trận R: máu × 1,28^(S-1) × (1 + 0,08(R-1)), sát thương × 1,16^(S-1),
##   tốc độ × min(1 + 0,03(S-1), 1,35) (EndlessRules).
## - Tối đa `max_alive` (7) quái sống cùng lúc; phần dư ra tiếp khi có quái bị hạ. Mỗi quái báo trước bằng
##   vòng sáng `telegraph_time` (0,8 s) ở 1 trong 8 điểm vòng ngoài (bán kính 10–12 m), chọn điểm xa Foxy
##   (≥ `min_player_distance`).
## - Hạ quái: cộng Vàng thẳng vào EndlessRunManager + chữ nổi 3D "+XG". Quái do quái khác gọi ra (ấu trùng,
##   hồn bão, thỏ của Sói…) cũng được theo dõi, tính Vàng và phải bị hạ thì trận mới xong.
## - Quái Endless không rơi nguyên liệu Cốt truyện (`drops_material = false`) → không chạm save "progress".
## Không khai báo class_name; quái được nhận diện bằng duck typing (có `take_hit` + signal `died`).

signal wave_started(stage: int, round_no: int, total: int)
signal enemy_spawned(enemy: Node)
signal enemy_killed(enemy: Node, gold: int)
signal wave_cleared(stage: int, round_no: int)

const Rules := preload("res://data/endless/endless_rules.gd")
const POOL_PATH := "res://data/endless/enemy_pool.tres"

@export var pool: Resource
@export var spawn_radius_min: float = 12.0
@export var spawn_radius_max: float = 14.4
@export var spawn_point_count: int = 8
## Quái không hiện gần Foxy hơn chừng này (m) – Foxy hay đứng sát cổng Bắc lúc bấm "Ra sân!".
@export var min_player_distance: float = 6.0
## Vòng sáng báo trước khi quái hiện hình (giây).
@export var telegraph_time: float = Rules.TELEGRAPH_TIME
@export var max_alive: int = Rules.MAX_ALIVE
## Trên sân chỉ còn quái ẨN NẤP (Rắn cát ngụy trang, Bọ cạp vùi cát, Dơi treo trần) quá chừng này giây thì chúng tự
## chui ra (như ArenaEncounter); vừa ra chưa hạ con nào thì chờ lâu hơn cho kịp phục kích.
const WAKE_HIDDEN_AFTER := 1.5
const WAKE_HIDDEN_FRESH := 8.0
## X-3: số quái mỗi tiểu đợt và quãng nghỉ giữa hai tiểu đợt.
@export var sub_wave_size: int = Rules.SUB_WAVE_SIZE
@export var sub_wave_pause: float = Rules.SUB_WAVE_PAUSE
## Quái luôn chủ động tìm Foxy trên sân (giống ArenaEncounter).
@export var enemy_detect_radius: float = 45.0
@export var enemy_leash_radius: float = 60.0
@export var gold_popups: bool = true

var stage: int = 1
var round_no: int = 1
var running: bool = false
var rng := RandomNumberGenerator.new()

## Thống kê (HUD / autotest).
var spawned_total: int = 0
var killed_total: int = 0
var gold_awarded: int = 0
var max_alive_seen: int = 0
var popups_spawned: int = 0
var last_plan: Array[Dictionary] = []
## Loại quái đã nạp sẵn ở màn tải + kế hoạch từng trận của Giai đoạn `_plans_stage` (`prepare_stage`)
var prepared_kinds: Array[Dictionary] = []
var _plans: Dictionary = {}
var _plans_stage: int = 0
var combat_elapsed: float = 0.0
var overtime_tier: int = 0

var _queue: Array[Dictionary] = []
var _pending: Array[Dictionary] = []
var _alive: Array[Node] = []
var _current_sub: int = 0
var _sub_pause: float = 0.0
var _spawning: bool = false
var _hidden_t: float = 0.0
var _kills_since_spawn: int = 0
var _hp_mult: float = 1.0
var _dmg_mult: float = 1.0
var _speed_mult: float = 1.0

## Chế độ kèm Boss (GĐ ≥ Rules.BOSS_MINIONS_FROM_STAGE): giữ tối đa `minion_cap` quái thường quanh tâm sân Boss,
## cứ `minion_interval` s thêm 1 con; không có tinh anh, không bao giờ "xong trận" (cầu nối Boss gọi clear_wave).
var minion_mode: bool = false
var minion_cap: int = 3
var minion_interval: float = 6.0
var _minion_t: float = 0.0
const MINION_SMALL_RATIO := 0.7
const MINION_FIRST_DELAY := 1.5
## Quái kèm rơi khỏi sàn / lọt ra xa tâm sân hơn chừng này (m) thì kéo về – không thì nó chiếm chỗ mãi.
const MINION_STRAY_DIST := 24.0
const MINION_FALL_DEPTH := 6.0
var _minions_frozen: bool = false


func _ready() -> void:
	rng.randomize()
	if pool == null:
		pool = load(POOL_PATH)


# --- Kế hoạch đợt quái ---------------------------------------------------------------------

## Danh sách quái của trận X-R (chưa tạo node): mỗi phần tử = phần tử bể quái + "sub_wave".
func build_wave_plan(p_stage: int, p_round: int, p_rng: RandomNumberGenerator) -> Array[Dictionary]:
	var n := Rules.wave_size(p_stage, p_round)
	var theme := (maxi(p_stage, 1) - 1) % 4
	# tông Giai đoạn xoay vòng 4 vùng (12/2026: thêm quái Đầm lầy / Núi đá – kẻ xâm lấn khắc chế vũ khí)
	var region: String = ["forest", "desert", "swamp", "mountain"][theme]
	var bias := 0.5
	var small := _beatable(pool.of_tier(0))
	var medium := _beatable(pool.of_tier(1))
	var elite := _beatable(pool.of_tier(2))
	var out: Array[Dictionary] = []
	var small_ratio := Rules.wave_small_ratio(p_round)
	var elites := Rules.wave_elites(p_stage, p_round)
	if elites > 0:
		for i in elites:
			out.append(_plan_entry(pool.pick_weighted(elite, p_rng, region, bias), 0))
	while out.size() < n:
		var list := small if p_rng.randf() < small_ratio else medium
		var sub := (out.size() / maxi(sub_wave_size, 1)) if Rules.wave_has_sub_waves(p_round) else 0
		out.append(_plan_entry(pool.pick_weighted(list, p_rng, region, bias), sub))
	return out


## Lập sẵn kế hoạch các trận còn lại của Giai đoạn (gọi ở màn tải) → danh sách loại quái sẽ gặp, để nạp trước model /
## vật liệu. `start_wave` dùng đúng kế hoạch này.
func prepare_stage(p_stage: int, from_round: int) -> Array[Dictionary]:
	_plans.clear()
	_plans_stage = maxi(p_stage, 1)
	prepared_kinds.clear()
	for r in range(clampi(from_round, 1, Rules.WAVE_ROUNDS), Rules.WAVE_ROUNDS + 1):
		_plans[r] = build_wave_plan(_plans_stage, r, rng)
		for e: Dictionary in _plans[r]:
			_add_kind(e)
	# dự phòng cho quái phải thay (lúc lập chưa biết người chơi chọn vũ khí nào) và quái kèm Boss
	for tier in 3:
		if not prepared_kinds.any(func(k: Dictionary) -> bool: return int(k.tier) == tier and String(k.get("immune_to", "")) == ""):
			_add_kind(_plan_entry(pool.of_tier(tier).filter(func(k: Dictionary) -> bool: return String(k.get("immune_to", "")) == "")[0], 0))
	return prepared_kinds.duplicate()


## Loại quái của riêng trận `r` trong kế hoạch lập sẵn (mỗi loại một phần tử)
func kinds_of_round(r: int) -> Array[Dictionary]:
	var ids := {}
	for e: Dictionary in _plans.get(r, []):
		ids[e.id] = true
	return prepared_kinds.filter(func(k: Dictionary) -> bool: return ids.has(k.id))


func _add_kind(e: Dictionary) -> void:
	if not prepared_kinds.any(func(k: Dictionary) -> bool: return k.id == e.id):
		prepared_kinds.append(e)


## Kế hoạch lập sẵn của trận này (chỉ dùng một lần); quái không còn đánh được bằng vũ khí đang có → thay bằng loại cùng
## bậc đã nạp. Không có thì lập mới.
func _take_plan() -> Array[Dictionary]:
	if _plans_stage != stage or not _plans.has(round_no):
		return build_wave_plan(stage, round_no, rng)
	var plan: Array[Dictionary] = _plans[round_no]
	_plans.erase(round_no)
	var ok := _beatable(prepared_kinds)
	for i in plan.size():
		if not ok.any(func(k: Dictionary) -> bool: return k.id == plan[i].id):
			var same := ok.filter(func(k: Dictionary) -> bool: return int(k.tier) == int(plan[i].tier))
			plan[i] = _plan_entry(pool.pick_weighted(same, rng), int(plan[i].sub_wave))
	return plan


## Bỏ quái miễn nhiễm với vũ khí DUY NHẤT người chơi đang có ("immune_to" trong bể – Mạt Từ Thạch hút mọi đạn Súng):
## không có cách nào hạ thì trận không bao giờ xong. Có từ 2 vũ khí trở lên thì đổi vũ khí là đánh được.
func _beatable(list: Array[Dictionary]) -> Array[Dictionary]:
	var erm := _erm()
	var owned: Array = erm.get("unlocked_weapons") if erm != null and bool(erm.get("is_active")) else []
	if owned.size() != 1:
		return list
	return list.filter(func(e: Dictionary) -> bool: return String(e.get("immune_to", "")) != String(owned[0]))


func _plan_entry(e: Dictionary, sub: int) -> Dictionary:
	var d := e.duplicate()
	d["sub_wave"] = sub
	return d


# --- Vòng đời đợt -------------------------------------------------------------------------

## Bắt đầu trận X-R: lập kế hoạch, tính hệ số scale, gọi quái dần theo giới hạn sân.
func start_wave(p_stage: int, p_round: int) -> void:
	clear_wave()
	stage = maxi(p_stage, 1)
	round_no = clampi(p_round, 1, Rules.WAVE_ROUNDS)
	_hp_mult = Rules.enemy_hp_mult(stage, round_no)
	_dmg_mult = Rules.enemy_dmg_mult(stage)
	_speed_mult = Rules.enemy_speed_mult(stage)
	last_plan = _take_plan()
	_queue = last_plan.duplicate()
	_current_sub = 0
	_sub_pause = 0.0
	spawned_total = 0
	killed_total = 0
	gold_awarded = 0
	max_alive_seen = 0
	combat_elapsed = 0.0
	overtime_tier = 0
	_hidden_t = 0.0
	_kills_since_spawn = 0
	running = true
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	wave_started.emit(stage, round_no, last_plan.size())


## Bắt đầu gọi quái kèm Boss (đặt director ở tâm sân Boss trước khi gọi).
func start_minions(p_stage: int, cap: int, interval: float) -> void:
	clear_wave()
	stage = maxi(p_stage, 1)
	round_no = 1
	_hp_mult = Rules.enemy_hp_mult(stage, round_no)
	_dmg_mult = Rules.enemy_dmg_mult(stage)
	_speed_mult = Rules.enemy_speed_mult(stage)
	minion_mode = true
	minion_cap = maxi(cap, 0)
	minion_interval = maxf(interval, 0.1)
	_minion_t = MINION_FIRST_DELAY
	spawn_radius_min = 7.0
	spawn_radius_max = 11.0
	min_player_distance = 4.0
	_minions_frozen = false
	running = true
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


## Mỗi bước: đang cắt cảnh / Boss khóa Foxy (`cinematic_lock`) thì quái kèm đứng im – không cắn lúc Foxy không
## điều khiển được; hết khóa thì đánh tiếp và gọi thêm cho đủ `minion_cap`.
func _tick_minions(delta: float) -> void:
	var p := _player()
	var locked := p != null and "cinematic_lock" in p and bool(p.get("cinematic_lock"))
	if locked != _minions_frozen:
		_minions_frozen = locked
		_prune()
		for e in _alive:
			e.process_mode = Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT
	if locked:
		return
	_tick_pending(delta)
	for e in _alive:
		var d: Vector3 = (e as Node3D).position
		if d.y < -MINION_FALL_DEPTH or Vector2(d.x, d.z).length() > MINION_STRAY_DIST:
			(e as Node3D).position = _pick_spawn_point()
			e.set("velocity", Vector3.ZERO)
	_minion_t -= delta
	if _minion_t <= 0.0 and _alive.size() + _pending.size() < minion_cap:
		_minion_t = minion_interval
		var pos := _pick_spawn_point()
		_pending.append({"entry": _minion_entry(), "pos": pos, "t": telegraph_time, "ring": _make_ring(pos)})


func _minion_entry() -> Dictionary:
	var region: String = ["forest", "desert", "swamp", "mountain"][(stage - 1) % 4]
	var list := _beatable(pool.of_tier(0) if rng.randf() < MINION_SMALL_RATIO else pool.of_tier(1))
	return _plan_entry(pool.pick_weighted(list, rng, region, 0.5), 0)


## Dừng trận ngay: gỡ mọi quái còn sống / vòng báo (Foxy chết, rời đấu trường, test).
func clear_wave() -> void:
	running = false
	for p in _pending:
		var ring = p.get("ring")
		if ring != null and is_instance_valid(ring):
			ring.queue_free()
	_pending.clear()
	for e in _alive:
		if is_instance_valid(e):
			e.queue_free()
	_alive.clear()
	_queue.clear()
	if is_inside_tree() and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func alive_enemies() -> Array[Node]:
	_prune()
	return _alive.duplicate()


func alive_count() -> int:
	_prune()
	return _alive.size()


func queued_count() -> int:
	return _queue.size() + _pending.size()


func _physics_process(delta: float) -> void:
	if not running:
		return
	if minion_mode:
		_tick_minions(delta)
		return
	var tree := get_tree()
	if tree == null or not tree.paused:
		combat_elapsed += delta
		var par := Rules.par_time_for(round_no)
		var next_tier := Rules.compute_overtime_tier(combat_elapsed, par)
		if next_tier != overtime_tier:
			overtime_tier = next_tier
			_refresh_overtime_on_alive()
	_tick_pending(delta)
	_fill_field(delta)
	_tick_hidden(delta)
	max_alive_seen = maxi(max_alive_seen, _alive.size())
	if _queue.is_empty() and _pending.is_empty() and _alive.is_empty():
		running = false
		if get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.disconnect(_on_node_added)
		Sfx.play(&"checkpoint", -2.5, 0.04, 1.08)
		wave_cleared.emit(stage, round_no)


## Đếm ngược vòng báo, tới lúc thì quái hiện hình.
func _tick_pending(delta: float) -> void:
	_prune()
	for i in range(_pending.size() - 1, -1, -1):
		var p: Dictionary = _pending[i]
		p.t = float(p.t) - delta
		var ring = p.get("ring")
		if ring != null and is_instance_valid(ring):
			var k := 1.0 - clampf(float(p.t) / maxf(telegraph_time, 0.01), 0.0, 1.0)
			ring.scale = Vector3.ONE * (1.4 - 0.5 * k)
		if float(p.t) <= 0.0:
			_pending.remove_at(i)
			if ring != null and is_instance_valid(ring):
				ring.queue_free()
			_spawn(p.entry, p.pos)


func _tick_hidden(delta: float) -> void:
	if _alive.is_empty() or not _pending.is_empty() or not _alive.all(_is_hidden):
		_hidden_t = 0.0
		return
	_hidden_t += delta
	if _hidden_t >= (WAKE_HIDDEN_AFTER if _kills_since_spawn > 0 else WAKE_HIDDEN_FRESH):
		_hidden_t = 0.0
		for e in _alive.duplicate():
			e.call("wake_ambush")


func _is_hidden(e: Node) -> bool:
	return is_instance_valid(e) and e.has_method("is_ambush_hidden") and bool(e.call("is_ambush_hidden"))


## Gọi quái tiếp khi sân còn chỗ (sống + đang báo < max_alive); X-3 chờ tiểu đợt trước bị hạ hết + nghỉ.
func _fill_field(delta: float) -> void:
	if _queue.is_empty():
		return
	var next_sub := int(_queue[0].get("sub_wave", 0))
	if next_sub > _current_sub:
		if not _alive.is_empty() or not _pending.is_empty():
			_sub_pause = sub_wave_pause
			return
		_sub_pause -= delta
		if _sub_pause > 0.0:
			return
		_current_sub = next_sub
	while not _queue.is_empty() and _alive.size() + _pending.size() < max_alive:
		if int(_queue[0].get("sub_wave", 0)) > _current_sub:
			break
		var entry: Dictionary = _queue.pop_front()
		var pos := _pick_spawn_point()
		_pending.append({"entry": entry, "pos": pos, "t": telegraph_time, "ring": _make_ring(pos)})


func _pick_spawn_point() -> Vector3:
	var player := _player()
	var best := Vector3.ZERO
	var best_d := -1.0
	for i in 24:
		if i >= 3 and best_d >= min_player_distance:
			break
		var a := TAU * float(rng.randi_range(0, maxi(spawn_point_count, 1) - 1)) / float(maxi(spawn_point_count, 1))
		a += rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(spawn_radius_min, spawn_radius_max)
		var p := Vector3(cos(a) * r, 0.3, sin(a) * r)
		var d := 0.0
		if player != null:
			var g := to_global(p)   # tâm sân Boss không nằm ở gốc tọa độ
			d = Vector2(g.x - player.global_position.x, g.z - player.global_position.z).length()
		if d > best_d:
			best_d = d
			best = p
	return best


func _spawn(entry: Dictionary, pos: Vector3) -> Node:
	var script: Script = load(String(entry.get("script", "")))
	if script == null:
		push_error("EndlessWaveDirector: không nạp được %s" % entry.get("script", ""))
		return null
	var e: Node3D = script.new()
	e.name = String(entry.get("id", "Enemy"))
	e.set("drops_material", false)
	e.set("start_active", true)
	# thuộc tính riêng của loại trong bể (vd Cá sấu bùn `always_up` – kiểu luôn nổi như map Đầm lầy)
	var props: Dictionary = entry.get("props", {})
	for k in props:
		e.set(StringName(k), props[k])
	e.position = pos
	_spawning = true
	add_child(e)
	_spawning = false
	_apply_scaling(e, int(entry.get("tier", 0)))
	_track(e)
	spawned_total += 1
	_kills_since_spawn = 0
	enemy_spawned.emit(e)
	return e


func get_combat_timer_info() -> Dictionary:
	var par := Rules.par_time_for(round_no)
	var next_threshold := par if overtime_tier == 0 else (par + float(overtime_tier) * Rules.OVERTIME_STEP_SEC)
	return {
		"active": running,
		"elapsed": combat_elapsed,
		"par_time": par,
		"overtime_tier": overtime_tier,
		"next_step_in": maxf(next_threshold - combat_elapsed, 0.0),
	}


func set_combat_elapsed_for_test(t: float) -> void:
	combat_elapsed = maxf(t, 0.0)
	var new_tier := Rules.compute_overtime_tier(combat_elapsed, Rules.par_time_for(round_no))
	if new_tier != overtime_tier:
		overtime_tier = new_tier
		_refresh_overtime_on_alive()


func _refresh_overtime_on_alive() -> void:
	_prune()
	for e in _alive:
		if is_instance_valid(e):
			_apply_overtime_to_enemy(e)


## Nhân chỉ số theo Giai đoạn (sau _ready của quái – lúc đó thông số data/enemies/*.tres đã nạp).
func _apply_scaling(e: Node, tier: int) -> void:
	var base_hp := float(e.get("max_hp"))
	var base_dmg := int(e.get("damage"))
	var base_speed := float(e.get("move_speed"))
	var base_rec := float(e.get("recover_time")) if "recover_time" in e else -1.0
	var base_cd := float(e.get("attack_cooldown")) if "attack_cooldown" in e else -1.0
	var base_scd := float(e.get("summon_cooldown")) if "summon_cooldown" in e else -1.0
	e.set_meta("endless_base", {
		"max_hp": base_hp,
		"damage": base_dmg,
		"move_speed": base_speed,
		"recover_time": base_rec,
		"attack_cooldown": base_cd,
		"summon_cooldown": base_scd,
		"windup_time": float(e.get("windup_time")) if "windup_time" in e else -1.0,
	})
	e.set_meta("endless_tier", tier)
	e.set("max_hp", base_hp * _hp_mult)
	e.set("hp", base_hp * _hp_mult)
	_apply_overtime_to_enemy(e)
	e.set("detect_radius", enemy_detect_radius)
	e.set("leash_radius", enemy_leash_radius)


func _apply_overtime_to_enemy(e: Node) -> void:
	var base: Dictionary = e.get_meta("endless_base", {})
	if base.is_empty():
		return
	var ot_dmg := Rules.overtime_dmg_mult(overtime_tier)
	var ot_spd := Rules.overtime_speed_mult(overtime_tier)
	e.set("damage", maxi(roundi(float(base.damage) * _dmg_mult * ot_dmg), 1))
	e.set("move_speed", float(base.move_speed) * _speed_mult * ot_spd)
	if float(base.get("recover_time", -1.0)) > 0.0 and "recover_time" in e:
		e.set("recover_time", float(base.recover_time) / ot_spd)
	if float(base.get("attack_cooldown", -1.0)) > 0.0 and "attack_cooldown" in e:
		e.set("attack_cooldown", float(base.attack_cooldown) / ot_spd)
	if float(base.get("summon_cooldown", -1.0)) > 0.0 and "summon_cooldown" in e:
		e.set("summon_cooldown", float(base.summon_cooldown) / ot_spd)


func _track(e: Node) -> void:
	if _alive.has(e):
		return
	_alive.append(e)
	if e.has_signal("died") and not e.is_connected("died", _on_enemy_died):
		e.connect("died", _on_enemy_died, CONNECT_ONE_SHOT)


## Quái do quái khác gọi ra trong lúc đánh: không rơi nguyên liệu, scale, theo dõi và tính Vàng.
func _on_node_added(node: Node) -> void:
	if _spawning or not running or not node.has_signal("died") or not node.has_method("take_hit"):
		return
	if _alive.has(node):
		return
	# kèm Boss: chỉ nhận quái do quái kèm gọi ra (con của director) – lính của Boss do Boss lo
	if minion_mode and node.get_parent() != self:
		return
	node.set("drops_material", false)
	_adopt_summon.call_deferred(node)


func _adopt_summon(node: Node) -> void:
	if not is_instance_valid(node) or not running or _alive.has(node):
		return
	if node.has_method("is_dead") and bool(node.call("is_dead")):
		return
	var entry: Dictionary = pool.entry_for_script(node.get_script().resource_path) if node.get_script() != null else {}
	_apply_scaling(node, int(entry.get("tier", 0)))
	_track(node)


func _on_enemy_died(enemy: Node) -> void:
	_alive.erase(enemy)
	_kills_since_spawn += 1
	# phân thân Ảo Ảnh Sương / trứng Mẹ Trứng: gọi ra không giới hạn → không tính Vàng, không tính số quái hạ
	if enemy.has_meta("no_reward"):
		return
	killed_total += 1
	var tier := int(enemy.get_meta("endless_tier", 0)) if enemy.has_meta("endless_tier") else 0
	var gold := Rules.enemy_gold(tier, stage)
	gold_awarded += gold
	if gold > 0:
		var erm := _erm()
		if erm != null and bool(erm.get("is_active")):
			erm.call("add_gold", gold)
		if gold_popups and enemy is Node3D:
			_gold_popup((enemy as Node3D).global_position + Vector3.UP * 1.6, gold)
	enemy_killed.emit(enemy, gold)


func _prune() -> void:
	for i in range(_alive.size() - 1, -1, -1):
		var e := _alive[i]
		if not is_instance_valid(e):
			_alive.remove_at(i)
		elif e.has_method("is_dead") and bool(e.call("is_dead")):
			_alive.remove_at(i)


# --- Hiệu ứng ----------------------------------------------------------------------------

## Vòng sáng cam trên đất báo chỗ quái sắp hiện.
func _make_ring(pos: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.name = "SpawnTelegraph"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.75
	torus.outer_radius = 0.95
	torus.rings = 24
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.1)
	torus.material = mat
	mi.mesh = torus
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(1.4, 0.15, 1.4)
	add_child(mi)
	mi.position = Vector3(pos.x, 0.06, pos.z)
	return mi


## Chữ nổi 3D "+X Vàng" bay lên rồi mờ dần (0,9 s).
func _gold_popup(pos: Vector3, gold: int) -> void:
	var l := Label3D.new()
	l.name = "GoldPopup"
	l.text = "+%d Vàng" % gold
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.012
	l.font_size = 56
	l.outline_size = 12
	l.modulate = Color(1.0, 0.85, 0.2)
	l.outline_modulate = Color(0.25, 0.15, 0.0)
	add_child(l)
	l.global_position = pos
	popups_spawned += 1
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3.UP * 1.2, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func _erm() -> Node:
	return get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null


func _player() -> Node3D:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("player") as Node3D
