class_name SwampDebugStart
extends Node

## CHỈ ĐỂ TEST (map Đầm lầy): chọn `start_at` trong Inspector (node `Gameplay/DebugStart` của swamp.tscn) rồi chạy
## scene (F6) → Foxy bắt đầu ngay ở đảo / câu đố đó, mọi thứ trước đó coi như đã xong: đợt quái đã hạ, đồ đã nhặt,
## mực nước từng hồ đúng tiến trình, cửa đập đã mở, thuyền đã sang ②, checkpoint ở chỗ bắt đầu đã bật. Mọi lựa chọn đều
## coi trận bè mở màn đã thắng (bè đặt sẵn ở bến, `KillCountEncounter.finish_silently`); "① Bến Cổ" = chỉ bỏ qua trận bè.
## NGOÀI ra (mọi bản build) còn dùng để TIẾP TỤC map: vào map từ Bản đồ thế giới / thua trận boss mà SaveManager còn
## checkpoint đã lưu của map này → dựng lại tiến trình tới đảo của checkpoint đó (`RESUME_STAGE`) rồi đứng ở checkpoint.
## Chọn điểm bắt đầu chỉ có tác dụng trong editor / bản build debug (`OS.is_debug_build()`); bản xuất cho người chơi bỏ qua.
## LƯU Ý: chạy lại builder (tools/build_swamp.gd) đặt lại về "Không". Nhớ chọn lại "Không" trước khi commit.
## Chạy thẳng scene (F6) trong editor / bản debug, hoặc chọn điểm bắt đầu: xóa điểm lưu "resume" của map này (lần chơi
## trước để lại) – "Không (đầu màn)" luôn bắt đầu trên bè. Vào map qua Bản đồ thế giới thì vẫn tiếp tục từ checkpoint.

@export_enum(
	"Không (đầu màn)",
	"② Bến tàu (vừa xuống thuyền)",
	"② Vành chảo – nước Vừa – 3 cửa xả",
	"② Đáy chảo – nước Thấp – 3 cá sấu",
	"③ Đầu cầu Rừng Đước",
	"③ Đáy hố – ụ rễ Ấn 2 (chạy lũ)",
	"③ Lối lá sen (đã thoát lũ)",
	"④ Bến Đảo Tổ",
	"① Bến Cổ (bỏ qua trận bè)"
) var start_at := 0

const NAMES := ["", "② Bến tàu", "② Vành chảo", "② Đáy chảo", "③ Đầu cầu", "③ Đáy hố", "③ Lối lá sen", "④ Đảo Tổ", "① Bến Cổ"]

var _lv: Node


## Checkpoint đã lưu → tiến trình map dựng lại tới đó (mọi bản build – khi vào lại map sau khi thoát giữa chừng /
## thua trận boss). Checkpoint không có trong bảng → chỉ đặt Foxy ở đó (Level._apply_resume).
const RESUME_STAGE := {"Tram_BenCo_A": 8, "Tram_BenCo_B": 8, "Tram_BaiBun": 1, "Tram_RungDuoc": 4, "DaTho_Day": 5,
	"DaTho_1": 5, "Checkpoint_01": 6, "Tram_DaoTo": 7, "Tram_DaoTo_BoTay": 7, "Tram_DaoTo_BoDong": 7}

var _resume_cp := ""


## Chạy thẳng scene (F6) / chọn điểm bắt đầu: bỏ tiến trình của lần chơi trước (điểm lưu, đợt quái đã hạ, đồ đã nhặt) –
## "Không" = đầu map (trên bè). Làm ở `_enter_tree`: trước `_ready` của mọi node đọc trạng thái đã lưu.
var _fresh_start := false


func _enter_tree() -> void:
	if Engine.is_editor_hint() or not OS.is_debug_build() or not (start_at > 0 or _run_directly()):
		return
	_fresh_start = true
	var lv := get_parent().get_parent() if get_parent() else null
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if lv == null or sm == null or lv.scene_file_path == "":
		return
	if start_at == 0 and str(sm.call("get_value", "resume", "after_boss_death", "")) == lv.scene_file_path:
		return   # vừa thua trận boss → tiếp tục ở checkpoint
	Level.reset_map_progress(sm, lv.scene_file_path)


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_lv = get_parent().get_parent() if get_parent() else null
	# vừa thua trận boss của map này → luôn tiếp tục ở checkpoint đã lưu (kể cả chạy F6), dùng một lần
	var after_boss := false
	var smb := get_tree().root.get_node_or_null("SaveManager")
	if smb and _lv and str(smb.call("get_value", "resume", "after_boss_death", "")) == _lv.scene_file_path:
		after_boss = true
		smb.call("set_value", "resume", "after_boss_death", null)
	if _fresh_start and not (after_boss and start_at == 0):
		if start_at > 0:
			_apply.call_deferred()
		return
	# vào map (từ Bản đồ thế giới / thua trận boss) mà còn checkpoint đã lưu → dựng lại tiến trình tới checkpoint đó
	_resume_cp = _saved_checkpoint()
	if RESUME_STAGE.has(_resume_cp):
		_apply.call_deferred()


## Scene chạy thẳng bằng F6 (không qua GameManager.start_level / RegionTravel)
func _run_directly() -> bool:
	var gm := get_tree().root.get_node_or_null("GameManager")
	return gm == null or int(gm.get("current_level")) < 0


## Tên checkpoint đã lưu của map này (map phải là current_scene – như Level._apply_resume); "" nếu không có
func _saved_checkpoint() -> String:
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm == null or _lv == null or _lv.scene_file_path == "":
		return ""
	var r: Array = sm.call("checkpoint_of", _lv.scene_file_path)
	return str(r[1]) if r.size() >= 2 and str(r[0]) == _lv.scene_file_path else ""


func _n(path: String) -> Node:
	return _lv.get_node_or_null(path) if _lv else null


func _apply() -> void:
	for i in 3:
		await get_tree().physics_frame
	var resuming := _resume_cp != ""
	var s: int = int(RESUME_STAGE[_resume_cp]) if resuming else start_at
	# ---- trận bè mở màn coi như đã thắng: bè đặt sẵn ở bến
	var enc := _n("Gameplay/RaftStage/RaftEncounter")
	if enc and enc.has_method("finish_silently"):
		enc.call("finish_silently")
	if s == 8:
		if resuming:
			await _go(_resume_cp, Vector3.INF)
			return
		var land := _n("Gameplay/RaftLanding")
		await _go("Tram_BenCo_A", (land.get("land_point") as Vector3) + Vector3.UP * 0.5 if land else Vector3.INF)
		get_tree().call_group("hud", "flash_message", "DEBUG – bắt đầu ở %s" % NAMES[s], 3.0)
		return
	# ---- xong ①
	_waves(["Wave_BenCo_1", "Wave_BenCo_2", "Wave_BenCo_3"])
	_level("Ho_BenCo", 2)
	_open_gate("Gate_BenCo")
	var boat := _n("Gameplay/Floating/Boat_XacThuyen")
	if boat:
		boat.set("_released", true)
		boat.set("_dist", float(boat.get("_rlen")))
		boat.set("_ferry_dir", -1.0)
	var cp := "Tram_BaiBun"
	var at := Vector3.INF
	if s >= 2:
		_waves(["Wave_BaiBun_1"])
		_level("Ho_BaiBun", 1)
		at = Vector3(221.6, 2.9, 316)   # vành chảo phía tây
	if s >= 3:
		for d in _kids("Gameplay/Puzzles/DrainSet"):
			if d.has_method("clear") and not bool(d.get("is_on")):
				d.call("clear")
		_waves(["Wave_BaiBun_2"])
		_level("Ho_BaiBun", 0)
		at = Vector3(234, 1.0, 321)   # đáy chảo
	if s >= 4:
		_waves(["Wave_CaSau"])
		_take("Gameplay/Props/Seal_1")
		var g := _n("Gameplay/Puzzles/Gate_BaiBun")
		if g:
			g.set("raise_ctrl", NodePath())
		_open_gate("Gate_BaiBun")
		_level("Ho_RungDuoc", 2)
		cp = "Tram_RungDuoc"
		at = Vector3.INF
	if s >= 5:
		_waves(["Wave_RungDuoc_1", "Wave_RungDuoc_2"])
		for rb in ["Roots_Doc2", "Roots_Hem"]:
			var r := _n("Gameplay/Puzzles/RootBarriers/" + rb)
			if r:
				r.call("open", false)
		cp = "DaTho_Day"
		at = Vector3(219.0, -9.3, 197.5)   # đáy hố, chân dốc khe sườn đá – ụ rễ + Golem phía tây
	if s >= 6:
		var cg := _n("Gameplay/Puzzles/SealCage")
		if cg:
			cg.call("open", false)
		_take("Gameplay/Props/Seal_2")
		var fr := _n("Gameplay/Puzzles/FloodRun")
		if fr:
			fr.call("apply_done_state")
		for rb in ["Roots_Thoat"]:
			var r := _n("Gameplay/Puzzles/RootBarriers/" + rb)
			if r:
				r.call("open", false)
		_level("Ho_LongHo", 1)
		_waves(["Wave_RungDuoc_3", "Wave_RungDuoc_Bay", "Wave_RungDuoc_4"])
		_open_gate("Gate_RungDuoc")
		cp = "Checkpoint_01"
		at = Vector3(222, 5.0, 185)   # bờ cao gần miếu – lối lá sen phía bắc
	if s >= 7:
		cp = "Tram_DaoTo"
		at = Vector3.INF
	if resuming:
		await _go(_resume_cp, Vector3.INF)
		return
	await _go(cp, at)
	get_tree().call_group("hud", "flash_message", "DEBUG – bắt đầu ở %s" % NAMES[s], 3.0)


## Chạm checkpoint (để bật điểm hồi sinh + mở khóa cần gạt ở trạm) rồi tới chỗ bắt đầu
func _go(cp_name: String, at: Vector3) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var cp := _n("Gameplay/Checkpoints/" + cp_name) as Node3D
	if p == null:
		return
	if cp:
		p.global_position = cp.global_position + Vector3(0, 0.5, 0.6)
		if p is CharacterBody3D:
			(p as CharacterBody3D).velocity = Vector3.ZERO
		for i in 20:
			await get_tree().physics_frame
	if at != Vector3.INF:
		p.global_position = at
		if p is CharacterBody3D:
			(p as CharacterBody3D).velocity = Vector3.ZERO


func _kids(path: String) -> Array:
	var n := _n(path)
	return n.get_children() if n else []


func _waves(names: Array) -> void:
	for nm in names:
		var w := _n("Gameplay/Waves/" + str(nm))
		if w == null:
			continue
		for e in w.get_children():
			if e.has_method("set_active"):
				e.call("set_active", false)
				(e as Node3D).visible = false
				e.set("hp", 0.0)
		w.set("running", false)
		w.set("done", true)


func _take(path: String, alt := "") -> void:
	var g := _n(path)
	if g == null and alt != "":
		g = _n(alt)
	if g == null:
		return
	g.set("_done", true)
	(g as Node3D).visible = false
	g.set_deferred("monitoring", false)
	var t := g.get_node_or_null(g.get("gauge")) if not (g.get("gauge") as NodePath).is_empty() else null
	if t and t.has_method("unlock"):
		t.call("unlock")


func _level(lake: String, idx: int) -> void:
	var c := _n("Gameplay/Lakes/" + lake)
	if c:
		c.call("set_level_now", idx)


func _open_gate(nm: String) -> void:
	var g := _n("Gameplay/Puzzles/" + nm)
	if g and not bool(g.get("is_open")):
		g.set("announce", false)
		g.call("open")
