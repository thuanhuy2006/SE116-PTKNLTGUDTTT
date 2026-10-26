extends BaseCharacter

@export var echo_scene: PackedScene = preload("res://entities/echo/echo.tscn")
const STATIC_ECHO_THRESHOLD: float = 0.3
## Echo động ghi tối đa 8 giây (hết giờ thì tự kết thúc ghi)
const MAX_RECORD_TIME: float = 8.0
const DASH_STATE := preload("res://entities/player/states/dash.gd")
const HEALTH_SCRIPT := preload("res://entities/player/player_health.gd")

var active_echo: CharacterBody3D = null
var is_recording_echo: bool = false
var echo_record_timer: float = 0.0
var echo_start_data: Dictionary = {}
var echo_recorded_frames: Array[Dictionary] = []

var _rec_label: Label3D = null
## Echo tĩnh tạo trên không (hiện dưới chân): mỗi lần rời mặt đất thật chỉ được 1 lần,
## đứng trên Echo không tính là chạm đất – tránh xếp Echo leo mãi lên cao.
var air_echo_ready: bool = true
var _air_reset_lock: float = 0.0
var health_node: Node = null

@onready var jump_effect: AnimatedSprite3D = $Jump_Effect
@onready var bullet_factory: Node3D = $Direction/BulletFactory


func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	add_state_node("Dash", DASH_STATE)
	fsm = FSM.new(self, $States, $States/Idle, false)
	jump_effect.hide()
	_setup_rec_indicator()
	# Node "Health" (máu, bất tử nhấp nháy, đẩy lùi): quái / bẫy của màn Rừng gây sát thương qua node này
	health_node = HEALTH_SCRIPT.new()
	health_node.name = "Health"
	health_node.max_hp = max_health
	add_child(health_node)
	health_node.changed.connect(func(hp: int, _max_hp: int): health = hp)
	var hurt_area := get_node_or_null("Direction/HurtArea3D")
	if hurt_area:
		hurt_area.hurt.connect(_on_hurt)
	super._ready()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("echo_cancel"):
		cancel_echo()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("echo") or (event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_O or event.keycode == KEY_O)):
		_handle_echo_input()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_air_reset_lock = maxf(_air_reset_lock - delta, 0.0)
	if is_on_floor() and _air_reset_lock <= 0.0 and not _standing_on_echo():
		air_echo_ready = true
	wall_jump_lock = maxf(wall_jump_lock - delta, 0)
	if not is_on_wall():
		wall_coyote_timer -= delta
	
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
		
	if is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	
	# Ghi lại hành động của Foxy nếu đang trong phiên ghi hình
	if is_recording_echo:
		echo_record_timer += delta
		echo_recorded_frames.append({
			"input": get_movement_input(),
			"jump": is_action_just_pressed("jump"),
			"attack": is_action_just_pressed("attack"),
			"attack2": is_action_just_pressed("attack2"),
			"dash": is_action_just_pressed("dash"),
			"state": fsm.current_state.name.to_lower() if fsm and fsm.current_state else "idle",
			"position": global_position,
			"direction": direction,
			"delta": delta
		})
		
		if echo_record_timer >= MAX_RECORD_TIME:
			_finish_echo_recording()
		
	super._physics_process(delta)


func get_movement_input() -> Vector2:
	return Input.get_vector("left", "right", "up", "down")


func is_action_just_pressed(action_name: String) -> bool:
	return Input.is_action_just_pressed(action_name)


func _handle_echo_input() -> void:
	if not is_recording_echo:
		# Nhấn O khi đang có echo hoạt động: xóa echo hiện tại và bắt đầu lần ghi mới
		if active_echo != null and is_instance_valid(active_echo):
			active_echo.queue_free()
			active_echo = null
		
		_start_echo_recording()
	else:
		# Nhấn O lần nữa: kết thúc quá trình ghi hình
		_finish_echo_recording()


func _start_echo_recording() -> void:
	is_recording_echo = true
	echo_record_timer = 0.0
	echo_recorded_frames.clear()
	
	echo_start_data = {
		"transform": global_transform,
		"velocity": velocity,
		"direction": direction,
		"state": fsm.current_state.name.to_lower() if fsm and fsm.current_state else "idle"
	}
	
	_show_rec_indicator(true)


func _finish_echo_recording() -> void:
	is_recording_echo = false
	_show_rec_indicator(false)
	
	if echo_scene == null:
		return
	# Echo tĩnh trên không: hết lượt thì không tạo. Echo tĩnh dưới đất nhấc Foxy lên đầu nó, cũng tính
	# là đã dùng lượt – phải chạm mặt đất thật mới tạo Echo trên không được (không chồng Echo leo vách).
	if echo_record_timer <= STATIC_ECHO_THRESHOLD:
		if not is_on_floor() and not air_echo_ready:
			return
		air_echo_ready = false
		_air_reset_lock = 0.3   # vài khung đầu Foxy vừa được nhấc lên Echo, chưa tính là chạm đất
	
	var echo_instance = echo_scene.instantiate()
	if echo_instance == null:
		return
	
	get_parent().add_child(echo_instance)
	active_echo = echo_instance
	
	if echo_record_timer <= STATIC_ECHO_THRESHOLD:
		# === DẠNG TĨNH (STATIC ECHO) ===
		# Nhấn O lần 2 trong vòng 0.3s -> spawn ngay điểm cuối và đứng dưới chân Foxy làm 1 platform
		var spawn_pos: Vector3 = global_position
		if is_on_floor():
			var lift := Vector3(0, 1.85, 0)
			if not test_move(global_transform, lift):
				echo_instance.global_position = spawn_pos
				global_position += lift
				velocity.y = 0.0
			else:
				echo_instance.global_position = spawn_pos
		else:
			echo_instance.global_position = Vector3(spawn_pos.x, spawn_pos.y - 1.8, spawn_pos.z)
			velocity.y = 0.0
			
		echo_instance.setup_static(direction)
	else:
		# === DẠNG ĐỘNG (DYNAMIC ECHO) ===
		# Nhấn O sau 0.3s -> echo lặp lại hành vi từ lúc bắt đầu đến khi kết thúc ghi hình trong vòng lặp
		echo_instance.setup_dynamic(echo_start_data, echo_recorded_frames, self)


func _setup_rec_indicator() -> void:
	_rec_label = Label3D.new()
	_rec_label.text = "● REC"
	_rec_label.modulate = Color(1.0, 0.2, 0.2, 0.95)
	_rec_label.font_size = 28
	_rec_label.outline_size = 6
	_rec_label.outline_modulate = Color(0, 0, 0, 0.8)
	_rec_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rec_label.position = Vector3(0, 2.5, 0)
	_rec_label.visible = false
	add_child(_rec_label)


func _show_rec_indicator(enabled: bool) -> void:
	if _rec_label != null:
		_rec_label.visible = enabled


func _on_start_jump() -> void:
	jump_effect.play("default")
	jump_effect.show()


func _on_jump_effect_animation_finished() -> void:
	jump_effect.hide()


func fire() -> void:
	var bullet: Node3D = bullet_factory.create()
	if bullet == null:
		return
	if bullet.has_method("launch"):
		bullet.launch(forward())


## Nhận đòn từ HurtArea3D (Direction/HurtArea3D phát tín hiệu hurt) → node Health xử lý
## (trừ máu, bất tử nhấp nháy, đẩy lùi; hết máu thì Level đưa về checkpoint và hồi máu).
func _on_hurt(hit_direction: Vector3, damage: float) -> void:
	if health_node:
		health_node.damage(int(damage), global_position - hit_direction)


## R: đang ghi thì bỏ bản ghi, đang có Echo thì thu hồi Echo
func cancel_echo() -> void:
	if is_recording_echo:
		is_recording_echo = false
		echo_recorded_frames.clear()
		_show_rec_indicator(false)
		return
	clear_echo()


func clear_echo() -> void:
	if active_echo != null and is_instance_valid(active_echo):
		active_echo.queue_free()
	active_echo = null


## Dòng trạng thái Echo cho HUD
func echo_status_text() -> String:
	if is_recording_echo:
		return "Echo: đang ghi %.1f / %.0f s" % [echo_record_timer, MAX_RECORD_TIME]
	if active_echo != null and is_instance_valid(active_echo):
		return "Echo: đang hoạt động (R để thu hồi)"
	return "Echo: sẵn sàng"


func _standing_on_echo() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -0.4, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.collider is Node and (hit.collider as Node).is_in_group("echo")
