extends Node3D

## EndlessEcho – Linh Ảnh 3D hỗ trợ Foxy ở Giai đoạn 5+ (TICKET-05).
## - Hình: Foxy.glb thu nhỏ 0,78×, nổi +0,35 m, phủ shader hologram (assets/shaders/endless_echo_hologram.gdshader)
##   màu theo loại: Lam ngọc (Đồng Hành), Lục gió (Bão Tố), Vàng kim (Hộ Vệ), Tím (Xung Kích).
## - Bất tử, KHÔNG có HurtArea3D / va chạm: gỡ mọi CollisionObject3D trong model, không vào group "enemy".
## - Bay theo 1 trong 4 điểm neo hình vòng cung phía sau-trái / phải Foxy (top_level, bám mượt).
## - AI (bán kính quét 14 m, sát thương nền 55% × Base Proc ATK):
##   companion: chém / bắn phụ mỗi khi Foxy đánh trúng (hồi 0,45 s), rảnh thì tự đánh mỗi 1,5 s.
##   storm: mỗi 1,2 s bắn sóng gió xuyên thấu đẩy lùi quái.
##   guardian: mỗi 10 s tạo Giáp Ảo 20% Max HP cho Foxy + xung chấn đẩy lùi quanh Foxy.
##   striker: Foxy dùng Skill E / Hold → lao vào cụm quái nổ AoE 120% Base Proc ATK.
## - 1 ô Trang bị: đồ tấn công kích hoạt từ đòn của Echo (×1,4 với Cộng Hưởng Linh Ảnh); đồ phòng hộ / hồi máu
##   (Huy Hiệu, Kiếm Hấp Huyết, Tim Phượng Hoàng) truyền 50% sang Foxy – EndlessCombatModifier tính phần đó.

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const HOLOGRAM_SHADER := preload("res://assets/shaders/endless_echo_hologram.gdshader")
const FOXY_MODEL := "res://assets/models/foxy/Foxy.glb"
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")

const MODEL_SCALE := 0.78
const HOVER := 0.35
const SCAN_RADIUS := 14.0
const BASE_RATIO := 0.55
const COMPANION_COOLDOWN := 0.45
const COMPANION_AUTO := 1.5
const STORM_INTERVAL := 1.2
const STORM_LENGTH := 10.0
const STORM_HALF_WIDTH := 1.4
const STORM_PUSH := 9.0
const GUARDIAN_INTERVAL := 10.0
const GUARDIAN_SHIELD := 0.20
const GUARDIAN_PULSE_RADIUS := 3.5
const STRIKER_RATIO := 1.2
const STRIKER_RADIUS := 3.0
const RESONANCE_RATIO := 2.0
const FOLLOW_SHARPNESS := 8.0
## Điểm neo (phải, sau) theo hệ trục của Foxy: 2 điểm gần sau-trái / phải, 2 điểm xa hơn.
const ANCHORS: Array[Vector2] = [Vector2(-1.3, 1.3), Vector2(1.3, 1.3), Vector2(-2.3, 0.4), Vector2(2.3, 0.4)]
const TYPE_COLORS := {
	&"companion": Color(0.25, 0.95, 0.9),
	&"storm": Color(0.45, 1.0, 0.45),
	&"guardian": Color(1.0, 0.82, 0.3),
	&"striker": Color(0.72, 0.4, 1.0),
}
## Đồ phòng hộ / hồi máu: không kích hoạt trên đòn Echo, truyền 50% sang Foxy (modifier).
const DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]

var echo_type: StringName = &"companion"
var slot_index: int = 0
var foxy = null
var mod = null
## {id, star} hoặc null.
var equipped_item = null

## Thống kê (autotest / HUD).
var hits_dealt: int = 0
var last_damage: float = 0.0
var last_crit: bool = false

var _cd: float = 0.0
var _timer: float = 0.0
var _gauntlet_count: int = 0
var _model: Node3D
var _material: ShaderMaterial
var rng := RandomNumberGenerator.new()


func setup(p_type: StringName, p_index: int, p_foxy: Node, p_mod: Node, p_item: Variant) -> void:
	echo_type = p_type
	slot_index = p_index
	foxy = p_foxy
	mod = p_mod
	equipped_item = p_item
	match echo_type:
		&"storm":
			_timer = STORM_INTERVAL
		&"guardian":
			_timer = GUARDIAN_INTERVAL
		_:
			_timer = COMPANION_AUTO


func _ready() -> void:
	top_level = true
	rng.randomize()
	_build_model()
	if foxy != null and is_instance_valid(foxy):
		global_position = anchor_position()


func _build_model() -> void:
	_material = ShaderMaterial.new()
	_material.shader = HOLOGRAM_SHADER
	_material.set_shader_parameter("echo_color", TYPE_COLORS.get(echo_type, Color(0.25, 0.95, 0.9)))
	var packed: PackedScene = load(FOXY_MODEL) if ResourceLoader.exists(FOXY_MODEL) else null
	if packed != null:
		_model = packed.instantiate()
	else:
		_model = MeshInstance3D.new()
		(_model as MeshInstance3D).mesh = CapsuleMesh.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	# Bất tử + không va chạm: bỏ mọi thân vật lý / vùng va chạm có sẵn trong model
	for n in _model.find_children("*", "CollisionObject3D", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()
	for n in _model.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		gi.material_override = _material
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		for clip in ["Idle", "idle", "Idle_Sword"]:
			if ap.has_animation(clip):
				ap.play(clip)
				break


func hologram_material() -> ShaderMaterial:
	return _material


func model_node() -> Node3D:
	return _model


## Điểm neo đội hình của Echo này (vòng cung phía sau Foxy).
func anchor_position() -> Vector3:
	var fwd: Vector3 = foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var a := ANCHORS[clampi(slot_index, 0, ANCHORS.size() - 1)]
	return (foxy.global_position as Vector3) + right * a.x - fwd * a.y + Vector3.UP * HOVER


func _physics_process(delta: float) -> void:
	if foxy == null or not is_instance_valid(foxy):
		return
	var target := anchor_position()
	global_position = global_position.lerp(target, 1.0 - exp(-FOLLOW_SHARPNESS * delta))
	var fwd: Vector3 = foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD
	if Vector2(fwd.x, fwd.z).length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(fwd.x, fwd.z), 1.0 - exp(-10.0 * delta))
	_cd = maxf(_cd - delta, 0.0)
	_timer -= delta
	match echo_type:
		&"companion":
			if _timer <= 0.0:
				_timer = COMPANION_AUTO
				var t := nearest_enemy()
				if t != null:
					strike(t, 1.0)
		&"storm":
			if _timer <= 0.0:
				_timer = STORM_INTERVAL
				storm_wave()
		&"guardian":
			if _timer <= 0.0:
				_timer = GUARDIAN_INTERVAL
				guardian_pulse()


# --- Hành vi theo loại -----------------------------------------------------------------------

## Đồng Hành: Foxy đánh trúng → chém / bắn phụ vào quái gần nhất (hồi 0,45 s).
func on_foxy_attack_landed(_target: Node) -> void:
	if echo_type != &"companion" or _cd > 0.0:
		return
	var t := nearest_enemy()
	if t == null:
		return
	_cd = COMPANION_COOLDOWN
	_timer = COMPANION_AUTO
	strike(t, 1.0)


## Xung Kích: Foxy dùng Skill E / Hold → lao vào cụm quái, nổ AoE 120% Base Proc ATK.
func on_foxy_cast() -> void:
	if echo_type != &"striker":
		return
	var t := nearest_enemy()
	if t == null:
		return
	var center := _cluster_center(t)
	global_position = center + Vector3.UP * HOVER
	for e in enemies_near(center, STRIKER_RADIUS):
		strike(e, STRIKER_RATIO / BASE_RATIO)
	_flash()


## Cộng Hưởng Linh Ảnh: Foxy dùng Ultimate → mọi Echo tung đòn cường hóa.
func on_foxy_ultimate() -> void:
	var t := nearest_enemy()
	if t != null:
		strike(t, RESONANCE_RATIO)
		_flash()


## Bão Tố: sóng gió xuyên thấu theo hướng quái gần nhất, đẩy lùi mọi quái trên đường đi.
func storm_wave() -> int:
	var t := nearest_enemy()
	if t == null:
		return 0
	var origin := global_position
	var dir: Vector3 = (t as Node3D).global_position - origin
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var n := 0
	for e in enemies_near(origin, STORM_LENGTH + 1.0):
		var rel: Vector3 = (e as Node3D).global_position - origin
		rel.y = 0.0
		var along := rel.dot(dir)
		if along < -0.5 or along > STORM_LENGTH:
			continue
		if (rel - dir * along).length() > STORM_HALF_WIDTH:
			continue
		strike(e, 1.0)
		if foxy.has_method("apply_enemy_displacement"):
			foxy.apply_enemy_displacement(e, dir * STORM_PUSH + Vector3.UP * 1.5, 0.35)
		n += 1
	_flash()
	return n


## Hộ Vệ: Giáp Ảo 20% Max HP cho Foxy + xung chấn đẩy lùi quanh Foxy.
func guardian_pulse() -> void:
	if mod == null or foxy == null:
		return
	var health = foxy.get("health_node")
	var shield := float(health.max_hp) * GUARDIAN_SHIELD if health != null else 0.0
	mod.virtual_shield = maxf(float(mod.virtual_shield), shield)
	var center: Vector3 = foxy.global_position
	for e in enemies_near(center, GUARDIAN_PULSE_RADIUS):
		var away: Vector3 = (e as Node3D).global_position - center
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD
		if foxy.has_method("apply_enemy_displacement"):
			foxy.apply_enemy_displacement(e, away * 11.0 + Vector3.UP * 2.0, 0.45)
	_flash()


# --- Gây sát thương + hiệu ứng Trang bị trên Echo ----------------------------------------------

## Hệ số hiệu quả Trang bị của Echo (Cộng Hưởng Linh Ảnh +40%).
func item_efficiency() -> float:
	return 1.4 if mod != null and bool(mod.has_augment("echo_resonance")) else 1.0


func _item_def() -> Resource:
	if equipped_item == null:
		return null
	return Catalog.item(String(equipped_item.get("id", "")))


func _item_id() -> String:
	return String(equipped_item.get("id", "")) if equipped_item != null else ""


## Tham số hiệu ứng Trang bị trên Echo (theo sao × hiệu quả); 0 nếu không lắp món `item_id`.
func item_param(item_id: String, param: String) -> float:
	if _item_id() != item_id:
		return 0.0
	var def := _item_def()
	var v = def.effect_params.get(param)
	if v == null:
		return 0.0
	var star := int(equipped_item.get("star", 1))
	var raw := float(v[clampi(star, 1, 3) - 1]) if v is Array else float(v)
	return raw * item_efficiency()


func _item_stat(key: String) -> float:
	var def := _item_def()
	if def == null or DEFENSIVE_ITEMS.has(_item_id()):
		return 0.0
	return float(def.base_stats.get(key, 0.0)) * Rules.star_mult(int(equipped_item.get("star", 1))) * item_efficiency()


## Một đòn của Echo: 55% Base Proc ATK × `mult` + chỉ số / hiệu ứng Trang bị đang lắp.
func strike(target: Node, mult: float = 1.0) -> float:
	if target == null or not is_instance_valid(target) or mod == null:
		return 0.0
	if target.has_method("is_dead") and bool(target.call("is_dead")):
		return 0.0
	var d: float = BASE_RATIO * float(mod.proc_atk()) * mult * (1.0 + _item_stat("atk_pct"))
	if bool(mod.is_elite_or_boss(target)):
		d *= 1.0 + item_param("armor_breaker", "elite_boss_bonus")
	var crown := item_param("eternal_crown", "ratio")
	if crown > 0.0 and "hp" in target and "max_hp" in target:
		d += maxf((float(target.max_hp) - float(target.hp)) * crown, 0.0)
	d += item_param("whetstone", "true_damage")
	var crit_rate := _item_stat("crit_rate")
	last_crit = crit_rate > 0.0 and rng.randf() < crit_rate
	if last_crit:
		d *= 1.5 + _item_stat("crit_dmg")
	mod.deal_proc(target, d)
	hits_dealt += 1
	last_damage = d
	_on_hit_effects(target)
	return d


func _on_hit_effects(target: Node) -> void:
	if not is_instance_valid(target):
		return
	match _item_id():
		"lightning_gauntlet":
			_gauntlet_count += 1
			if _gauntlet_count % 4 == 0:
				var n := 0
				for e in enemies_near((target as Node3D).global_position, 6.0):
					if e == target or n >= 2:
						continue
					mod.deal_proc(e, item_param("lightning_gauntlet", "proc_atk") * float(mod.proc_atk()))
					Vfx.proc_fx(self, (e as Node3D).global_position, &"lightning")
					n += 1
		"fire_ring":
			mod.apply_burn(target, item_param("fire_ring", "proc_atk_per_sec") * float(mod.proc_atk()), 3.0)
			Vfx.proc_fx(self, (target as Node3D).global_position, &"fire")
		"frost_shard":
			if target is Node3D and foxy.has_method("apply_enemy_slow"):
				foxy.apply_enemy_slow(target, 2.0, 1.0 - clampf(item_param("frost_shard", "slow"), 0.0, 0.9))
				Vfx.proc_fx(self, (target as Node3D).global_position, &"frost")
		"storm_eye":
			if last_crit:
				for e in enemies_near((target as Node3D).global_position, 2.5):
					if e != target:
						mod.deal_proc(e, item_param("storm_eye", "proc_atk") * float(mod.proc_atk()))


# --- Tiện ích -----------------------------------------------------------------------------------

func nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var origin: Vector3 = foxy.global_position if foxy != null else global_position
	for e in enemies_near(origin, SCAN_RADIUS):
		var d := (e as Node3D).global_position.distance_to(origin)
		if d < best_d:
			best_d = d
			best = e
	return best


func enemies_near(center: Vector3, radius: float) -> Array:
	return mod.enemies_near(center, radius) if mod != null else []


func _cluster_center(t: Node3D) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for e in enemies_near(t.global_position, STRIKER_RADIUS):
		sum += (e as Node3D).global_position
		n += 1
	return sum / float(n) if n > 0 else t.global_position


func _flash() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("intensity", 2.2)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _material.set_shader_parameter("intensity", v), 2.2, 1.0, 0.25)
