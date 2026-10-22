class_name Echo
extends BaseCharacter

enum Mode {
	STATIC,
	DYNAMIC
}

@export var mode: Mode = Mode.STATIC
@export var ghost_color: Color = Color(0.65, 0.85, 1.0, 0.6)

var virtual_input: Vector2 = Vector2.ZERO
var virtual_jump: bool = false
var virtual_attack: bool = false
var virtual_attack2: bool = false
var virtual_dash: bool = false

var _start_data: Dictionary = {}
var _frames: Array[Dictionary] = []
var _frame_index: int = 0
var _player_ref: CollisionObject3D = null

@onready var jump_effect: AnimatedSprite3D = $Jump_Effect
@onready var bullet_factory: Node3D = $Direction/BulletFactory
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var platform_collision: CollisionShape3D = $PlatformCollision


func _get_platform_collision() -> CollisionShape3D:
	if platform_collision == null:
		platform_collision = get_node_or_null("PlatformCollision")
	return platform_collision


func _get_body_collision() -> CollisionShape3D:
	if body_collision == null:
		body_collision = get_node_or_null("CollisionShape3D")
	return body_collision


func _ready() -> void:
	add_to_group("echo")   # quái, công tắc, bẫy của màn Rừng nhận ra Echo qua group này
	add_state_node("Attack", preload("res://entities/player/states/attack.gd"))
	add_state_node("Dash", preload("res://entities/player/states/dash.gd"))
	fsm = FSM.new(self, $States, $States/Idle, false)
	if jump_effect != null:
		jump_effect.hide()
		jump_effect.modulate = ghost_color
	
	_apply_ghost_appearance()
	super._ready()


func _apply_ghost_appearance() -> void:
	if sprite != null:
		sprite.modulate = ghost_color
		sprite.transparency = 0.35


func setup_static(facing_direction: String = "down") -> void:
	mode = Mode.STATIC
	direction = facing_direction
	_next_direction = facing_direction
	_apply_direction()
	velocity = Vector3.ZERO
	movement_enabled = false
	
	# Bật platform collision hình hộp phẳng để player đứng vững như bệ đỡ
	var p_col := _get_platform_collision()
	if p_col != null:
		p_col.disabled = false
	var b_col := _get_body_collision()
	if b_col != null:
		b_col.disabled = true
	
	if fsm != null and fsm.states.has("idle"):
		fsm.change_state(fsm.states.idle)
	change_animation("idle")


func setup_dynamic(start_data: Dictionary, frames: Array[Dictionary], player_node: CollisionObject3D = null) -> void:
	mode = Mode.DYNAMIC
	_start_data = start_data
	_frames = frames
	_player_ref = player_node
	movement_enabled = true
	
	# Bật capsule collision cho di chuyển thông thường
	var p_col := _get_platform_collision()
	if p_col != null:
		p_col.disabled = true
	var b_col := _get_body_collision()
	if b_col != null:
		b_col.disabled = false
	
	# Tránh va chạm trực tiếp giữa Player và Echo động để Foxy không cản trở vòng lặp
	if player_node != null and is_instance_valid(player_node):
		add_collision_exception_with(player_node)
	
	_reset_to_start()


func _reset_to_start() -> void:
	_frame_index = 0
	if _start_data.has("transform"):
		global_transform = _start_data["transform"]
	if _start_data.has("velocity"):
		velocity = _start_data["velocity"]
	if _start_data.has("direction"):
		direction = _start_data["direction"]
		_next_direction = direction
		_apply_direction()
	
	var start_state_name: String = _start_data.get("state", "idle")
	if fsm != null and fsm.states.has(start_state_name):
		fsm.change_state(fsm.states[start_state_name])
	elif fsm != null and fsm.states.has("idle"):
		fsm.change_state(fsm.states.idle)


func _physics_process(delta: float) -> void:
	if mode == Mode.STATIC:
		_check_changed_animation()
		velocity = Vector3.ZERO
		return
	
	if mode == Mode.DYNAMIC:
		if _frames.is_empty():
			return
		
		# Khi đến điểm kết thúc: lặp lại vòng lặp từ đầu
		if _frame_index >= _frames.size():
			_reset_to_start()
			return
		
		var frame: Dictionary = _frames[_frame_index]
		
		# Nạp virtual inputs từ khung hình đã ghi
		virtual_input = frame.get("input", Vector2.ZERO)
		virtual_jump = frame.get("jump", false)
		virtual_attack = frame.get("attack", false)
		virtual_attack2 = frame.get("attack2", false)
		virtual_dash = frame.get("dash", false)
		tick_abilities(delta)
		
		# Cập nhật buffer & coyote timer tương tự Player
		wall_jump_lock = maxf(wall_jump_lock - delta, 0.0)
		if not is_on_wall():
			wall_coyote_timer -= delta
		if is_on_floor():
			coyote_timer = coyote_time
		else:
			coyote_timer = maxf(coyote_timer - delta, 0.0)
			
		if virtual_jump:
			jump_buffer_timer = jump_buffer_time
		else:
			jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
		
		# Đồng bộ state chuyển tiếp nếu có chênh lệch
		var target_state: String = frame.get("state", "")
		if target_state != "" and fsm != null and fsm.states.has(target_state):
			if target_state == "attack2" and fsm.current_state != fsm.states.attack2:
				fsm.change_state(fsm.states.attack2)
			elif target_state == "wallcling" and fsm.current_state != fsm.states.wallcling:
				fsm.change_state(fsm.states.wallcling)
		
		# Thực thi FSM và chuyển động vật lý của BaseCharacter
		_check_changed_animation()
		
		if fsm != null:
			fsm._update(delta)
			
		_update_movement(delta)
		_check_changed_direction()
		
		# Hiệu chỉnh tọa độ nhẹ nhàng nếu có sai lệch vật lý nhỏ
		if frame.has("position"):
			var target_pos: Vector3 = frame["position"]
			var dist := global_position.distance_to(target_pos)
			if dist > 0.05 and dist < 1.5:
				global_position = global_position.lerp(target_pos, 0.2)
			elif dist >= 1.5:
				global_position = target_pos
		
		_frame_index += 1


func get_movement_input() -> Vector2:
	return virtual_input


func is_action_just_pressed(action_name: String) -> bool:
	match action_name:
		"jump":
			return virtual_jump
		"attack":
			return virtual_attack
		"attack2":
			return virtual_attack2
		"dash":
			return virtual_dash
	return false


func _on_start_jump() -> void:
	if jump_effect != null:
		jump_effect.play("default")
		jump_effect.show()


func _on_jump_effect_animation_finished() -> void:
	if jump_effect != null:
		jump_effect.hide()


func fire() -> void:
	if bullet_factory == null:
		return
	var bullet: Node3D = bullet_factory.create()
	if bullet == null:
		return
	if bullet.has_method("launch"):
		bullet.launch(forward())


## Bị quái / bẫy đánh trúng: Echo biến mất
func hit() -> void:
	queue_free()


func is_gone() -> bool:
	return is_queued_for_deletion()
