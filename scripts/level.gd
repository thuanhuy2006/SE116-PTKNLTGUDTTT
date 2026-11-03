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
		kz.player_fell.connect(_on_player_fell)
	for goal in get_tree().get_nodes_in_group("level_goal"):
		goal.reached.connect(_on_goal_reached)
	var notes := get_node_or_null("EditorNotes")
	if notes:
		notes.visible = show_notes_in_game


func _on_checkpoint_reached(checkpoint: Node3D) -> void:
	#Đánh dấu checkpoint
	respawn_position = Vector3(checkpoint.global_position.x, checkpoint.global_position.y + 0.5, checkpoint.global_position.z)
	# Checkpoint có trụ đá (va chạm) thì hồi sinh ở điểm riêng cạnh trụ
	if checkpoint.has_method("get_respawn_position"):
		respawn_position = checkpoint.get_respawn_position()


func _on_player_fell(body: Node3D) -> void:
	if is_respawning:
		return
	is_respawning = true
	
	if body is CharacterBody3D:
		body.velocity = Vector3.ZERO
	body.set_physics_process(false)
	body.hide()
		
	await get_tree().create_timer(respawn_delay).timeout
	if not is_inside_tree():
		return
		
	body.global_position = respawn_position
	var health := body.get_node_or_null("Health")
	if health:
		health.heal_full()
	body.show()
	body.set_physics_process(true)
	is_respawning = false

func _on_goal_reached() -> void:
	print("Hoàn thành màn: ", name)
	get_tree().call_group("hud", "flash_message", "Hoàn thành khu Rừng! Hệ sinh thái đã hồi sinh.", 6.0)
	level_completed.emit()
