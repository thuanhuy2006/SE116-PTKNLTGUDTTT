extends Node3D

## EndlessEcho – Linh Ảnh 3D của Ô Echo Chính (Foxy.glb thu nhỏ 0,78×).
## - Bình thường KHÔNG hiện, không bay theo Foxy. EchoSquad tự tung chiêu khi hết hồi và có quái trong tầm
##   (`wants_cast`): Echo hiện ra ngay chỗ tung chiêu, đánh, rồi mờ dần biến mất (`SHOW_TIME`). Không cần bấm phím.
## - Ô Đồ Echo (`equipped_item`): đồ tấn công kích hoạt qua các đòn của Echo;
##   đồ phòng hộ / hồi máu (`badge_endurance`, `vampiric_blade`, `phoenix_heart`) truyền 50% sang Foxy.

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const HOLOGRAM_SHADER := preload("res://assets/shaders/endless_echo_hologram.gdshader")
const FOXY_MODEL := "res://assets/models/foxy/Foxy.glb"
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")

const MODEL_SCALE := 0.78
const HOVER := 0.35
const SCAN_RADIUS := 14.0
const ANCHOR_OFFSET := Vector2(1.25, 1.15)
## Echo hiện bao lâu sau khi tung chiêu (giây), rồi mờ dần trong FADE_TIME.
const SHOW_TIME := 0.75
const FADE_TIME := 0.35
## Echo Hộ Vệ tự tung khi quái tới gần Foxy hơn tầm đẩy lùi + chừng này mét.
const GUARD_TRIGGER_EXTRA := 1.5
const DEFENSIVE_ITEMS: Array[String] = ["badge_endurance", "vampiric_blade", "phoenix_heart"]

var echo_id: String = "echo_sword"
var foxy = null
var mod = null
var equipped_item = null

var hits_dealt: int = 0
var last_damage: float = 0.0
var last_crit: bool = false

var _gauntlet_count: int = 0
var _model: Node3D
var _material: ShaderMaterial
var _show_tween: Tween
var _glow := 0.0
var rng := RandomNumberGenerator.new()


func setup(p_id: String, p_foxy: Node, p_mod: Node, p_item: Variant) -> void:
	echo_id = p_id
	foxy = p_foxy
	mod = p_mod
	equipped_item = p_item


func _ready() -> void:
	top_level = true
	rng.randomize()
	_build_model()
	if foxy != null and is_instance_valid(foxy):
		global_position = anchor_position()
	_set_glow(0.0)


func _build_model() -> void:
	_material = ShaderMaterial.new()
	_material.shader = HOLOGRAM_SHADER
	var def: Resource = Catalog.echo(echo_id)
	var col: Color = def.color if def != null else Color(0.25, 0.95, 0.9)
	_material.set_shader_parameter("echo_color", col)
	var packed: PackedScene = load(FOXY_MODEL) if ResourceLoader.exists(FOXY_MODEL) else null
	if packed != null:
		_model = packed.instantiate()
	else:
		_model = MeshInstance3D.new()
		(_model as MeshInstance3D).mesh = CapsuleMesh.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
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


func anchor_position() -> Vector3:
	if foxy == null or not is_instance_valid(foxy):
		return global_position
	var fwd: Vector3 = foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	return (foxy.global_position as Vector3) + right * ANCHOR_OFFSET.x - fwd * ANCHOR_OFFSET.y + Vector3.UP * HOVER


## Echo đang hiện (trong lúc tung chiêu).
func is_shown() -> bool:
	return visible and _glow > 0.01


## Có quái trong tầm chiêu của Echo này không (EchoSquad hỏi trước khi tự tung).
func wants_cast() -> bool:
	if foxy == null or not is_instance_valid(foxy) or mod == null:
		return false
	var def: Resource = Catalog.echo(echo_id)
	var p: Dictionary = def.active_params if def != null else {}
	match echo_id:
		"echo_sword":
			return nearest_enemy(float(p.get("range", 14.0))) != null
		"echo_fan":
			return nearest_enemy(float(p.get("length", 11.0))) != null
		"echo_gun":
			return not enemies_near(foxy.global_position, float(p.get("range", 18.0))).is_empty()
		"echo_guardian":
			return not enemies_near(foxy.global_position, float(p.get("radius", 4.5)) + GUARD_TRIGGER_EXTRA).is_empty()
	return nearest_enemy(SCAN_RADIUS) != null


func _set_glow(v: float) -> void:
	_glow = v
	visible = v > 0.001
	if _material != null:
		_material.set_shader_parameter("intensity", v)


## Hiện ra ở chỗ đang đứng (quay mặt về `look_at_pos`), lóe sáng, giữ SHOW_TIME rồi mờ dần biến mất.
func _appear(look_at_pos: Vector3) -> void:
	var to := look_at_pos - global_position
	if Vector2(to.x, to.z).length_squared() > 0.0001:
		rotation.y = atan2(to.x, to.z)
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
	_set_glow(2.2)
	_show_tween = create_tween()
	_show_tween.tween_method(_set_glow, 2.2, 1.0, 0.25)
	_show_tween.tween_interval(maxf(SHOW_TIME - 0.25, 0.0))
	_show_tween.tween_method(_set_glow, 1.0, 0.0, FADE_TIME)


# --- Chiêu Chủ Động của 6 Echo (tự tung) ---------------------------------------------------------

func cast_active_skill() -> bool:
	if foxy == null or not is_instance_valid(foxy) or mod == null:
		return false
	var def: Resource = Catalog.echo(echo_id)
	var params: Dictionary = def.active_params if def != null else {}
	match echo_id:
		"echo_sword":
			return _cast_sword(params)
		"echo_fan":
			return _cast_fan(params)
		"echo_gun":
			return _cast_gun(params)
		"echo_hammer":
			return _cast_hammer(params)
		"echo_guardian":
			return _cast_guardian(params)
		"echo_striker":
			return _cast_striker(params)
	return false


func _cast_sword(p: Dictionary) -> bool:
	var rng_dist := float(p.get("range", 14.0))
	var t := nearest_enemy(rng_dist)
	var aoe_r := float(p.get("aoe_radius", 3.0))
	var slashes := maxi(int(p.get("slashes", 4)), 1)
	var per_slash := float(p.get("proc_atk", 2.2)) / float(slashes)
	var center: Vector3 = (t as Node3D).global_position if t != null else (foxy.global_position + foxy.forward() * 2.5)
	if t != null:
		global_position = center + Vector3.UP * HOVER
	var targets := enemies_near(center, aoe_r)
	if targets.is_empty() and t != null:
		targets = [t]
	for s in slashes:
		for e in targets:
			strike(e, per_slash)
	Vfx.cross_slash(self, center, foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD)
	_appear(center)
	return true


func _cast_fan(p: Dictionary) -> bool:
	var t := nearest_enemy(SCAN_RADIUS)
	var length := float(p.get("length", 11.0))
	var half_w := float(p.get("half_width", 1.6))
	var push := float(p.get("push", 11.0))
	var ratio := float(p.get("proc_atk", 1.8))
	var slow_ratio := float(p.get("slow", 0.35))
	var slow_dur := float(p.get("slow_duration", 2.5))
	var origin: Vector3 = foxy.global_position
	var dir: Vector3 = foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD
	if t != null:
		dir = t.global_position - origin
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.FORWARD
	var side := Vector3(-dir.z, 0.0, dir.x)
	global_position = origin + dir * 2.4 + Vector3.UP * HOVER
	for e in enemies_near(origin, length + half_w):
		if not (e is Node3D):
			continue
		var rel: Vector3 = (e as Node3D).global_position - origin
		rel.y = 0.0
		var along := rel.dot(dir)
		var lat := absf(rel.dot(side))
		if along < -0.5 or along > length or lat > half_w:
			continue
		if foxy.has_method("apply_enemy_displacement"):
			foxy.apply_enemy_displacement(e, dir * push, 0.35)
		if foxy.has_method("apply_enemy_slow"):
			foxy.apply_enemy_slow(e, slow_dur, clampf(1.0 - slow_ratio, 0.1, 1.0))
		strike(e, ratio)
	for step_m in [2.5, 6.0, 9.5]:
		Vfx.proc_fx(self, origin + dir * step_m, &"frost")
	_appear(origin + dir * 6.0)
	return true


func _cast_gun(p: Dictionary) -> bool:
	var rng_dist := float(p.get("range", 18.0))
	var shots := maxi(int(p.get("shots", 5)), 1)
	var per_shot := float(p.get("proc_atk", 2.4)) / float(shots)
	var list := enemies_near(foxy.global_position, rng_dist)
	list.sort_custom(func(ea: Node, eb: Node) -> bool:
		var elite_a := bool(mod.is_elite_or_boss(ea))
		var elite_b := bool(mod.is_elite_or_boss(eb))
		if elite_a != elite_b:
			return elite_a
		var da := (ea as Node3D).global_position.distance_squared_to(foxy.global_position)
		var db := (eb as Node3D).global_position.distance_squared_to(foxy.global_position)
		return da < db)
	var first: Node3D = null
	for c in list:
		if is_instance_valid(c):
			first = c
			break
	if first != null:
		var aim: Vector3 = first.global_position - foxy.global_position
		aim.y = 0.0
		aim = aim.normalized() if aim.length_squared() > 0.01 else Vector3.FORWARD
		global_position = (foxy.global_position as Vector3) + aim * 1.6 + Vector3(-aim.z, 0.0, aim.x) * 0.9 + Vector3.UP * HOVER
	for i in shots:
		var target: Node = null
		for c in list:
			if is_instance_valid(c) and not (c.has_method("is_dead") and bool(c.call("is_dead"))):
				target = c
				break
		if target != null:
			strike(target, per_shot)
			Vfx.proc_fx(self, (target as Node3D).global_position, &"lightning")
	_appear(first.global_position if first != null and is_instance_valid(first) else global_position + Vector3.FORWARD)
	return true


func _cast_hammer(p: Dictionary) -> bool:
	var t := nearest_enemy(SCAN_RADIUS)
	var radius := float(p.get("radius", 4.0))
	var ratio := float(p.get("proc_atk", 2.5))
	var stun_dur := float(p.get("stun_duration", 1.2))
	var center: Vector3 = _cluster_center(t, radius) if t != null else (foxy.global_position + foxy.forward() * 2.5)
	global_position = center + Vector3.UP * HOVER
	for e in enemies_near(center, radius):
		strike(e, ratio)
		if e.has_method("apply_stun"):
			e.call("apply_stun", stun_dur, true)
		if foxy.has_method("apply_enemy_slow"):
			foxy.apply_enemy_slow(e, stun_dur, 0.5)
	Vfx.proc_fx(self, center, &"aftershock")
	_appear(center + (center - foxy.global_position))
	return true


func _cast_guardian(p: Dictionary) -> bool:
	var health = foxy.get("health_node")
	var shield_ratio := float(p.get("shield_ratio", 0.25))
	var shield := float(health.max_hp) * shield_ratio if health != null else 0.0
	mod.virtual_shield = maxf(float(mod.virtual_shield), shield)
	var center: Vector3 = foxy.global_position
	var radius := float(p.get("radius", 4.5))
	var push := float(p.get("push", 11.0))
	var ratio := float(p.get("proc_atk", 1.2))
	for e in enemies_near(center, radius):
		var away: Vector3 = (e as Node3D).global_position - center
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD
		if foxy.has_method("apply_enemy_displacement"):
			foxy.apply_enemy_displacement(e, away * push + Vector3.UP * 2.0, 0.45)
		strike(e, ratio)
	global_position = anchor_position()
	_appear(center + (foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD) * 3.0)
	return true


func _cast_striker(p: Dictionary) -> bool:
	var radius := float(p.get("radius", 3.5))
	var ratio := float(p.get("proc_atk", 2.1))
	var chain_n := int(p.get("chain_targets", 3))
	var chain_ratio := float(p.get("chain_proc_atk", 0.65))
	var center := _densest_cluster_center(radius)
	global_position = center + Vector3.UP * HOVER
	var hit_set := {}
	for e in enemies_near(center, radius):
		strike(e, ratio)
		hit_set[e.get_instance_id()] = true
		Vfx.proc_fx(self, (e as Node3D).global_position, &"lightning")
	var chained := 0
	for e in enemies_near(center, radius + 6.5):
		if chained >= chain_n:
			break
		if hit_set.has(e.get_instance_id()):
			continue
		strike(e, chain_ratio)
		Vfx.proc_fx(self, (e as Node3D).global_position, &"lightning")
		chained += 1
	_appear(center + (center - foxy.global_position))
	return true


# --- Gây sát thương + Trang bị trên Echo Chính -------------------------------------------------

func item_param(item_id: String, param: String) -> float:
	if _item_id() != item_id:
		return 0.0
	var def := _item_def()
	if def == null:
		return 0.0
	var v = def.effect_params.get(param)
	if v == null:
		return 0.0
	var star := int(equipped_item.get("star", 1))
	return float(v[clampi(star, 1, 3) - 1]) if v is Array else float(v)


func item_stat(key: String) -> float:
	var def := _item_def()
	if def == null or DEFENSIVE_ITEMS.has(_item_id()):
		return 0.0
	return float(def.base_stats.get(key, 0.0)) * Rules.star_mult(int(equipped_item.get("star", 1)))


func _item_def() -> Resource:
	return Catalog.item(_item_id()) if _item_id() != "" else null


func _item_id() -> String:
	return String(equipped_item.get("id", "")) if equipped_item is Dictionary else ""


func strike(target: Node, ratio: float = 1.0) -> float:
	if target == null or not is_instance_valid(target) or mod == null:
		return 0.0
	if target.has_method("is_dead") and bool(target.call("is_dead")):
		return 0.0
	var d: float = ratio * float(mod.proc_atk()) * (1.0 + item_stat("atk_pct"))
	if bool(mod.is_elite_or_boss(target)):
		d *= 1.0 + item_param("armor_breaker", "elite_boss_bonus")
	var crown := item_param("eternal_crown", "ratio")
	if crown > 0.0 and "hp" in target and "max_hp" in target:
		var bonus := maxf((float(target.max_hp) - float(target.hp)) * crown, 0.0)
		if bool(mod.is_elite_or_boss(target)):
			bonus = minf(bonus, item_param("eternal_crown", "boss_cap_proc_atk") * float(mod.proc_atk()))
		d += bonus
	d += item_param("whetstone", "true_damage")
	var crit_rate := item_stat("crit_rate")
	last_crit = crit_rate > 0.0 and rng.randf() < crit_rate
	if last_crit:
		d *= 1.5 + item_stat("crit_dmg")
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

func nearest_enemy(radius: float = SCAN_RADIUS) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var origin: Vector3 = foxy.global_position if foxy != null else global_position
	for e in enemies_near(origin, radius):
		var d := (e as Node3D).global_position.distance_to(origin)
		if d < best_d:
			best_d = d
			best = e
	return best


func enemies_near(center: Vector3, radius: float) -> Array:
	return mod.enemies_near(center, radius) if mod != null else []


func _cluster_center(t: Node3D, radius: float) -> Vector3:
	if t == null:
		return global_position
	var sum := Vector3.ZERO
	var n := 0
	for e in enemies_near(t.global_position, radius):
		sum += (e as Node3D).global_position
		n += 1
	return sum / float(n) if n > 0 else t.global_position


func _densest_cluster_center(radius: float) -> Vector3:
	var list := enemies_near(foxy.global_position, SCAN_RADIUS)
	if list.is_empty():
		return foxy.global_position + (foxy.forward() if foxy.has_method("forward") else Vector3.FORWARD) * 3.0
	var best_pos: Vector3 = (list[0] as Node3D).global_position
	var best_count := -1
	for e in list:
		var pos := (e as Node3D).global_position
		var cnt := enemies_near(pos, radius).size()
		if cnt > best_count:
			best_count = cnt
			best_pos = pos
	return best_pos
