class_name BaseCharacter
extends CharacterBody3D

## Tọa độ quay trục Y của node Direction theo từng hướng nhìn.
## Vector3.MODEL_FRONT (+Z) quay quanh trục Y.
const DIRECTION_YAW: Dictionary = {
	"up": PI,
	"left": -PI / 2,
	"down": 0.0,
	"right": PI / 2,
}

## Hướng đối diện, dùng cho turn_around()
const OPPOSITE_DIRECTION: Dictionary = {
	"up": "down",
	"down": "up",
	"left": "right",
	"right": "left",
}

signal start_jump

# --- Máu & Chiến đấu ---
@export var attack_damage: int = 1
@export var max_health: int = 3
@onready var health: int = max_health

# --- Di chuyển cơ bản ---
@export var base_movement_speed: float = 6.0
var movement_speed: float = base_movement_speed
@export var gravity: float = 24.0
@export var direction: String = "down"
var jump_speed: float = 12.0
var movement_enabled: bool = true

# --- Coyote time & Jump buffer ---
var coyote_timer: float = 0.0
@export var coyote_time: float = 0.1
var jump_buffer_timer: float = 0.0
@export var jump_buffer_time: float = 0.12

# --- Wall cling & Wall jump ---
var wall_coyote_timer: float = 0.0
@export var wall_coyote_time: float = 0.12
@export var cling_time: float = 0.25
@export var slide_speed: float = 2.0
@export var wall_jump_push: float = 6.0
@export var wall_jump_lock_time: float = 0.2
var wall_jump_lock: float = 0.0
var last_wall_normal: Vector3 = Vector3.ZERO

# --- Corner / Ledge correction ---
@export var ceiling_correction: float = 0.3
@export var ledge_correction: float = 0.3
var correction_steps: int = 6

# --- Node References & FSM ---
var fsm: FSM = null
var current_animation = null
var _next_animation = null
var _next_direction: String = "down"
var _played_direction: String = ""

@onready var sprite: Sprite3D = $Sprite3D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var direction_node: Node3D = get_node_or_null("Direction")


func _ready() -> void:
	_next_direction = direction
	_apply_direction()


func _physics_process(delta: float) -> void:
	_check_changed_animation()

	if fsm != null:
		fsm._update(delta)
		
	_update_movement(delta)
	_check_changed_direction()


func _update_movement(delta: float) -> void:
	if not movement_enabled:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	move_and_slide()


# --- Điều khiển xoay hướng & Animation ---
static func direction_from_input(input: Vector2) -> String:
	if absf(input.x) > absf(input.y):
		return "right" if input.x > 0.0 else "left"
	return "down" if input.y > 0.0 else "up"

static func direction_to(from: Vector3, to: Vector3) -> String:
	var delta := to - from
	if absf(delta.x) > absf(delta.z):
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.z > 0.0 else "up"

func turn_around() -> void:
	if _next_direction != direction:
		return
	_next_direction = OPPOSITE_DIRECTION[direction]

func is_left() -> bool:
	return direction == "left"

func is_right() -> bool:
	return direction == "right"

func turn_left() -> void:
	_next_direction = "left"

func turn_right() -> void:
	_next_direction = "right"

func turn_up() -> void:
	_next_direction = "up"

func turn_down() -> void:
	_next_direction = "down"

func change_animation(new_animation: String) -> void:
	_next_animation = new_animation

func change_direction(new_direction: String) -> void:
	_next_direction = new_direction

func get_animation_name() -> String:
	if current_animation == null:
		return ""
	return "%s_%s" % [current_animation, direction]

func _check_changed_animation() -> void:
	var need_play: bool = false
	if _next_animation != current_animation:
		current_animation = _next_animation
		need_play = true
	if direction != _played_direction:
		_played_direction = direction
		need_play = true
	if need_play and anim_player != null and current_animation != null:
		anim_player.play(get_animation_name())

func _check_changed_direction() -> void:
	if _next_direction != direction:
		direction = _next_direction
		_apply_direction()
		_on_changed_direction()

func _apply_direction() -> void:
	if direction_node != null and DIRECTION_YAW.has(direction):
		direction_node.rotation.y = DIRECTION_YAW[direction]

func _on_changed_direction() -> void:
	pass


# --- Hàm điều hướng Vector ---
## Trả về vector đơn vị chỉ hướng nhìn phía trước trên mặt phẳng XZ
func forward() -> Vector3:
	return Vector3.MODEL_FRONT.rotated(Vector3.UP, DIRECTION_YAW[direction])


# --- Combat & Tương tác ---
func take_damage(damage: int) -> void:
	health -= damage

func can_be_carried() -> bool:
	if fsm == null or not fsm.states.has("carried") or not fsm.states.has("thrown"):
		return false
	return fsm.current_state != fsm.states.carried and fsm.current_state != fsm.states.thrown


# --- Hành vi nhảy & Platforming ---
func jump() -> void:
	velocity.y = jump_speed
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	wall_coyote_timer = 0.0
	start_jump.emit()

func wall_jump(normal: Vector3) -> void:
	jump()
	velocity.x = normal.x * wall_jump_push
	velocity.z = normal.z * wall_jump_push
	wall_jump_lock = wall_jump_lock_time

func stop_move() -> void:
	velocity = Vector3.ZERO

func stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

func get_climbable_wall_normal() -> Vector3:
	if not is_on_wall():
		return Vector3.ZERO
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is Node and collider.is_in_group("climbable"):
			var n := col.get_normal()
			if absf(n.y) < 0.3:
				return n
	return Vector3.ZERO

func try_ceiling_correction(delta: float) -> void:
	if velocity.y <= 0.0:
		return

	var motion := Vector3(0, velocity.y * delta, 0)
	if not test_move(global_transform, motion):
		return
	for i in range(1, correction_steps + 1):
		var distance: float = ceiling_correction * i / correction_steps
		for dir in [-1.0, 1.0]:
			var side := Vector3(dir * distance, 0, 0)
			if not test_move(global_transform, side) and not test_move(global_transform.translated(side), motion):
				global_position += side
				return

func try_ledge_correction(delta: float) -> void:
	if is_zero_approx(velocity.x) or velocity.y > 0.0:
		return

	var motion := Vector3(velocity.x * delta, 0, 0)
	if not test_move(global_transform, motion):
		return
	for i in range(1, correction_steps + 1):
		var up := Vector3(0, ledge_correction * i / correction_steps, 0)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), motion):
			global_position += up
			return
