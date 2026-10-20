extends BaseCharacter

@export var echo_scene: PackedScene = preload("res://entities/echo/echo.tscn")
const STATIC_ECHO_THRESHOLD: float = 0.3
const MAX_RECORD_TIME: float = 30.0

var active_echo: CharacterBody3D = null
var is_recording_echo: bool = false
var echo_record_timer: float = 0.0
var echo_start_data: Dictionary = {}
var echo_recorded_frames: Array[Dictionary] = []

var _rec_label: Label3D = null

@onready var jump_effect: AnimatedSprite3D = $Jump_Effect
@onready var bullet_factory: Node3D = $Direction/BulletFactory


func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	fsm = FSM.new(self, $States, $States/Idle, false)
	jump_effect.hide()
	_setup_rec_indicator()
	super._ready()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("echo") or (event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_O or event.keycode == KEY_O)):
		_handle_echo_input()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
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
	var bullet := bullet_factory.create() as RigidBody3D
	if bullet == null:
		return
	var direction_vector := forward()
	bullet.apply_central_impulse(direction_vector * 25.0)
