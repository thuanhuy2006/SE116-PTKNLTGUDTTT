class_name Level
extends Node3D

## Gốc của một màn chơi: quản lý điểm hồi sinh, rơi xuống vực và về đích.
## Tự tìm các node trong group "checkpoint", "kill_zone", "level_goal" (xem components/).

signal level_completed

@export var player: BaseCharacter
@export var spawn_point: Marker3D
## Hiện các nhãn ghi chú (node EditorNotes) khi chạy game
@export var show_notes_in_game := false

var respawn_position := Vector3.ZERO
@export var respawn_delay := 1.0
## Chết / rơi là thua màn: màn tối rồi chơi lại từ đầu – nạp mới `restart_scene` (trống = chính màn này; màn boss
## Rừng = map rừng levels/forest/forest.tscn), xóa điểm lưu trước boss. Màn không phải current_scene (autotest add tay)
## thì hồi sinh tại chỗ như thường.
@export var restart_on_death := false
@export_file("*.tscn") var restart_scene := ""
## Checkpoint thuộc group "resume_checkpoint" (checkpoint trước boss): chạm vào thì lưu (SaveManager, mục "resume") –
## lần sau vào lại màn này (sau khi thoát game / crash mà chưa hạ boss) thì bắt đầu ngay ở checkpoint đó. Hạ boss
## (về đích) thì xóa.
const RESUME_GROUP := "resume_checkpoint"
var is_respawning := false

func _ready() -> void:
	respawn_position = spawn_point.global_position if spawn_point else Vector3.ZERO
	if player:
		player.add_to_group("player")
		player.global_position = respawn_position
		var health := player.get_node_or_null("Health")
		if health:
			health.died.connect(func(): _on_player_fell(player))
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		cp.reached.connect(_on_checkpoint_reached)
	for kz in get_tree().get_nodes_in_group("kill_zone"):
		kz.player_fell.connect(_on_player_fell.bind(bool(kz.get("instant_respawn"))))
	for goal in get_tree().get_nodes_in_group("level_goal"):
		goal.reached.connect(_on_goal_reached)
	var notes := get_node_or_null("EditorNotes")
	if notes:
		notes.visible = show_notes_in_game
	_apply_resume.call_deferred()


static func _save_manager() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("SaveManager") if ml else null


## Vào màn từ menu mà còn điểm lưu checkpoint trước boss của màn này → bắt đầu ở đó
func _apply_resume() -> void:
	if not is_inside_tree() or get_tree().current_scene != self or scene_file_path == "":
		return
	var sm := _save_manager()
	if sm == null:
		return
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null)
	if not (r is Array) or (r as Array).size() < 2 or r[0] != scene_file_path:
		return
	var cp := find_child(str(r[1]), true, false) as Node3D
	if cp == null:
		return
	if cp is Checkpoint:
		(cp as Checkpoint).activated = true
		Checkpoint._current = cp as Checkpoint
		cp.call("_apply_look")
	respawn_position = cp.call("get_respawn_position") if cp.has_method("get_respawn_position") else cp.global_position + Vector3.UP * 0.5
	if player:
		player.global_position = respawn_position
		player.velocity = Vector3.ZERO

func _on_checkpoint_reached(checkpoint: Node3D) -> void:
	if get_tree().current_scene == self and scene_file_path != "":
		var sm := _save_manager()
		if sm:
			sm.call("set_value", "resume", "checkpoint", [scene_file_path, String(checkpoint.name)])
	respawn_position = Vector3(checkpoint.global_position.x, checkpoint.global_position.y + 0.5, checkpoint.global_position.z)
	if checkpoint.has_method("get_respawn_position"):
		respawn_position = checkpoint.get_respawn_position()

func _on_player_fell(body: Node3D, instant: bool = false) -> void:
	if is_respawning:
		return
	if instant:
		if body is CharacterBody3D:
			body.velocity = Vector3.ZERO
		body.global_position = respawn_position
		if "_air_top_y" in body:
			body.set("_air_top_y", body.global_position.y)
		is_respawning = false
		get_tree().call_group("arena", "on_player_respawned")
		return
	is_respawning = true
	
	if body is CharacterBody3D:
		body.velocity = Vector3.ZERO
	body.set_physics_process(false)
	body.hide()
		
	await get_tree().create_timer(respawn_delay).timeout
	if not is_inside_tree():
		return
		
	if restart_on_death and get_tree().current_scene == self:
		get_tree().call_group("hud", "flash_message", "Thất bại – chơi lại từ đầu màn", 1.6)
		var sm := _save_manager()
		if sm:
			sm.call("set_value", "resume", "checkpoint", null)
		RegionTravel.restart(self, restart_scene)
		return
	body.global_position = respawn_position
	var health := body.get_node_or_null("Health")
	if health:
		health.heal_full()
	body.show()
	body.set_physics_process(true)
	is_respawning = false
	# Đấu trường đang đánh dở thì tạm dừng + mở cổng (ArenaEncounter.on_player_respawned)
	get_tree().call_group("arena", "on_player_respawned")

func _on_goal_reached() -> void:
	print("Hoàn thành màn: ", name)
	var sm := _save_manager()
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)
	get_tree().call_group("hud", "flash_message", "Hoàn thành khu Rừng! Hệ sinh thái đã hồi sinh.", 6.0)
	level_completed.emit()
