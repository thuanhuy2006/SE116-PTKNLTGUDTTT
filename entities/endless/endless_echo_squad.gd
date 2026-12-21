extends Node

## Đội hình Echo của Foxy (1 Echo Chính tự tung chiêu + tối đa 2 Echo Dự Bị [Bị động]):
## - Spawn tối đa 1 mô hình 3D (Echo Chính) đi theo Foxy giữa Đấu trường và các màn Boss.
## - Echo Dự Bị KHÔNG spawn thân 3D; chỉ cộng chỉ số nền & kích hoạt kỹ năng Bị Động riêng.

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const ECHO_SCRIPT := preload("res://entities/endless/endless_echo.gd")
const Vfx := preload("res://entities/endless/endless_vfx_helper.gd")

var mod = null
var foxy = null
var echoes: Array[Node] = []
var main_echo: String = ""
var sub_echoes: Array[String] = []

var _main_cd_left: float = 0.0
var _sub_cds: Dictionary = {}
var _signature: String = ""
## Echo Chính tự tung chiêu khi hết hồi và có quái trong tầm (tắt chỉ để test đo từng chiêu).
var auto_cast := true


func setup(p_mod: Node, p_foxy: Node) -> void:
	mod = p_mod
	foxy = p_foxy
	if foxy.has_signal("attack_landed") and not foxy.is_connected("attack_landed", _on_attack_landed):
		foxy.connect("attack_landed", _on_attack_landed)
	sync()


## Đồng bộ đội hình Chính + Dự Bị + Trang bị Echo Chính từ EndlessRunManager.
func sync() -> void:
	if mod == null:
		return
	var next_main := String(mod._run_get("main_echo", ""))
	var raw_subs: Array = mod._run_get("sub_echoes", [])
	var next_subs: Array[String] = []
	for s in raw_subs:
		var sid := String(s)
		if sid != "" and sid != next_main and Catalog.echo(sid) != null and not next_subs.has(sid) and next_subs.size() < Rules.MAX_SUB_ECHOES:
			next_subs.append(sid)
	var item = mod._run_get("echo_item", null)
	var sig := "%s|%s|%s" % [next_main, var_to_str(next_subs), var_to_str(item)]
	if sig == _signature and echoes.size() == (1 if next_main != "" and Catalog.echo(next_main) != null else 0):
		if not echoes.is_empty():
			echoes[0].set("equipped_item", item)
		return
	_signature = sig
	if next_main != main_echo:
		_main_cd_left = 0.0
	main_echo = next_main
	sub_echoes = next_subs
	for sid in sub_echoes:
		if not _sub_cds.has(sid):
			_sub_cds[sid] = 0.0
	for k in _sub_cds.keys():
		if not sub_echoes.has(String(k)):
			_sub_cds.erase(k)

	for e in echoes:
		if is_instance_valid(e):
			e.queue_free()
	echoes.clear()
	if main_echo != "" and Catalog.echo(main_echo) != null:
		var echo: Node3D = ECHO_SCRIPT.new()
		echo.name = "MainEcho_%s" % main_echo
		echo.call("setup", main_echo, foxy, mod, item)
		add_child(echo)
		echoes.append(echo)


func _physics_process(delta: float) -> void:
	if _main_cd_left > 0.0:
		_main_cd_left = maxf(_main_cd_left - delta, 0.0)
	elif auto_cast and main_echo != "" and not echoes.is_empty() and mod != null and bool(mod.call("_in_combat")):
		var eco := echoes[0]
		if is_instance_valid(eco) and bool(eco.call("wants_cast")):
			trigger_active_skill()
	for sid in _sub_cds.keys():
		if float(_sub_cds[sid]) > 0.0:
			_sub_cds[sid] = maxf(float(_sub_cds[sid]) - delta, 0.0)
	if sub_echoes.has("echo_guardian") and mod != null and bool(mod.call("_in_combat")):
		if float(_sub_cds.get("echo_guardian", 0.0)) <= 0.0:
			_trigger_sub_guardian()


## Hồi năng lượng trên món Echo Chính đeo → chiêu Echo hồi nhanh hơn (một nửa phần trăm).
func _echo_item_energy() -> float:
	if mod == null:
		return 0.0
	var item = mod._run_get("echo_item", null)
	if not (item is Dictionary):
		return 0.0
	var def: Resource = Catalog.item(String(item.get("id", "")))
	if def == null or ECHO_SCRIPT.DEFENSIVE_ITEMS.has(String(item.get("id", ""))):
		return 0.0
	return float(def.base_stats.get("passive_gain_pct", 0.0)) * Rules.star_mult(int(item.get("star", 1)))


func get_main_cd_total() -> float:
	var def: Resource = Catalog.echo(main_echo)
	var base := float(def.active_cooldown) if def != null else 8.0
	return maxf(base / (1.0 + maxf(_echo_item_energy(), 0.0) * 0.5), 1.5)


func trigger_active_skill() -> bool:
	if main_echo == "" or _main_cd_left > 0.0 or echoes.is_empty():
		return false
	var eco := echoes[0]
	if not is_instance_valid(eco):
		return false
	eco.set("equipped_item", mod._run_get("echo_item", null))
	if bool(eco.call("cast_active_skill")):
		_main_cd_left = get_main_cd_total()
		return true
	return false


func get_hud_state() -> Dictionary:
	var subs: Array = []
	for sid in sub_echoes:
		var def: Resource = Catalog.echo(sid)
		var tot := float(def.passive_cooldown) if def != null else 5.0
		subs.append({"id": sid, "cd_left": float(_sub_cds.get(sid, 0.0)), "cd_total": tot})
	return {
		"main_echo": main_echo,
		"main_cd_left": _main_cd_left,
		"main_cd_total": get_main_cd_total() if main_echo != "" else 0.0,
		"sub_echoes": subs,
	}


## Cộng dồn chỉ số nền từ tối đa 2 Echo Dự Bị.
func sub_passive_stats() -> Dictionary:
	var out := {}
	for sid in sub_echoes:
		var def: Resource = Catalog.echo(sid)
		if def == null:
			continue
		for k in def.passive_stats:
			out[String(k)] = float(out.get(String(k), 0.0)) + float(def.passive_stats[k])
	return out


# --- Bị động của 2 Echo Dự Bị ---------------------------------------------------------------

func _on_attack_landed(target: Node) -> void:
	if mod == null or foxy == null or sub_echoes.is_empty():
		return
	if target == null or not is_instance_valid(target):
		return
	var cw: String = String(mod.call("current_weapon"))
	for sid in sub_echoes:
		if float(_sub_cds.get(sid, 0.0)) > 0.0:
			continue
		var def: Resource = Catalog.echo(sid)
		if def == null:
			continue
		var p: Dictionary = def.passive_params
		match sid:
			"echo_sword":
				if cw == "Sword":
					_sub_cds[sid] = float(def.passive_cooldown)
					mod.call("deal_proc", target, float(p.get("proc_atk", 0.65)) * float(mod.call("proc_atk")))
					if target is Node3D:
						Vfx.proc_fx(foxy, (target as Node3D).global_position, &"frost")
			"echo_fan":
				if cw == "Fan":
					_sub_cds[sid] = float(def.passive_cooldown)
					var origin: Vector3 = (target as Node3D).global_position if target is Node3D else foxy.global_position
					for e in mod.call("enemies_near", origin, 3.0):
						mod.call("deal_proc", e, float(p.get("proc_atk", 0.55)) * float(mod.call("proc_atk")))
						if foxy.has_method("apply_enemy_displacement"):
							var away: Vector3 = (e as Node3D).global_position - foxy.global_position
							away.y = 0.0
							away = away.normalized() if away.length_squared() > 0.001 else foxy.forward()
							foxy.apply_enemy_displacement(e, away * 5.0, 0.25)
			"echo_gun":
				if cw == "Gun":
					_sub_cds[sid] = float(def.passive_cooldown)
					mod.call("deal_proc", target, float(p.get("proc_atk", 0.60)) * float(mod.call("proc_atk")))
					if target is Node3D:
						Vfx.proc_fx(foxy, (target as Node3D).global_position, &"lightning")
			"echo_hammer":
				if cw == "Hammer":
					_sub_cds[sid] = float(def.passive_cooldown)
					mod.call("deal_proc", target, float(p.get("proc_atk", 0.75)) * float(mod.call("proc_atk")))
					if target.has_method("apply_stun"):
						target.call("apply_stun", float(p.get("stun_duration", 0.15)), false)


func on_cast_started() -> void:
	if mod == null or foxy == null or not sub_echoes.has("echo_striker"):
		return
	if float(_sub_cds.get("echo_striker", 0.0)) > 0.0:
		return
	var def: Resource = Catalog.echo("echo_striker")
	if def == null:
		return
	var list: Array = mod.call("enemies_near", foxy.global_position, 14.0)
	if list.is_empty():
		return
	var best: Node3D = null
	var best_d := INF
	for e in list:
		var d := (e as Node3D).global_position.distance_squared_to(foxy.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best != null:
		_sub_cds["echo_striker"] = float(def.passive_cooldown)
		mod.call("deal_proc", best, float(def.passive_params.get("proc_atk", 0.75)) * float(mod.call("proc_atk")))
		foxy.add_passive(int(def.passive_params.get("passive_gain", 1)))
		Vfx.proc_fx(foxy, best.global_position, &"lightning")


func _trigger_sub_guardian() -> void:
	var def: Resource = Catalog.echo("echo_guardian")
	if def == null or foxy == null:
		return
	var health = foxy.get("health_node")
	if health == null:
		return
	_sub_cds["echo_guardian"] = float(def.passive_cooldown)
	var ratio := float(def.passive_params.get("shield_ratio", 0.08))
	mod.add_virtual_shield(float(health.max_hp) * ratio, float(def.passive_params.get("shield_duration", 4.0)))
