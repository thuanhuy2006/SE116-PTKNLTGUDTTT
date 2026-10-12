class_name BaseCharacter
extends CharacterBody3D

## Y rotation of the Direction node for each facing.
## A Node3D looks along -Z, and the topdown camera sits on +Z, so -Z is "up" on screen.
const DIRECTION_YAW: Dictionary = {
	"up": 0.0,
	"left": PI / 2,
	"down": PI,
	"right": -PI / 2,
}

## The opposite facing, used by turn_around().
const OPPOSITE_DIRECTION: Dictionary = {
	"up": "down",
	"down": "up",
	"left": "right",
	"right": "left",
}

signal start_jump

#Coyote time và Jump buffer
var coyote_timer:float = 0.0	 
@export var coyote_time := 0.1
var jump_buffer_timer:float = 0.0
@export var jump_buffer_time := 0.12

#Wall cling và Wall jump
var wall_coyote_timer:float = 0.0 #Coyote timer cho wall cling
@export var wall_coyote_time = 0.12
@export var cling_time := 0.25        # đứng yên trên tường trước khi trượt
@export var slide_speed := 2.0        # tốc độ trượt xuống tối đa
@export var wall_jump_push := 6.0     # lực bật ra khỏi tường
@export var wall_jump_lock_time := 0.2     # thời gian khóa input sau khi bật
var wall_jump_lock = 0
var last_wall_normal := Vector3.ZERO  # Vecto pháp tuyến của lần chạm tường trước

#Corner correction
@export var ceiling_correction = 0.3
@export var ledge_correction = 0.3
var correction_steps = 6

@export var base_movement_speed: float = 6.0
var movement_speed = base_movement_speed
@export var gravity: float = 24.0
@export var direction: String = "down"

var jump_speed: float = 12.0
var fsm: FSM = null
var current_animation = null

@onready var sprite: Sprite3D = $Sprite3D
@onready var anim_player: AnimationPlayer = $AnimationPlayer

var _next_animation = null
var _next_direction: String = "down"
var _played_direction: String = ""

func _ready() -> void:
	_next_direction = direction


func _physics_process(delta: float) -> void:
	_check_changed_animation()

	if fsm != null:
		fsm._update(delta)
	_update_movement(delta)
	_check_changed_direction()


func _update_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	
	move_and_slide()

# Pick the facing from the input vector: whichever axis is stronger wins
static func direction_from_input(input: Vector2) -> String:
	if absf(input.x) > absf(input.y):
		return "right" if input.x > 0.0 else "left"
	return "down" if input.y > 0.0 else "up"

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

func jump() -> void:
	velocity.y = jump_speed
	coyote_timer = 0.0
	jump_buffer_timer = 0.0 
	wall_coyote_timer = 0.0
	start_jump.emit()

## Trả về pháp tuyến của tường bám được đang chạm. Không có thì trả về Vector3.ZERO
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

func wall_jump(normal: Vector3) -> void:
	jump()
	velocity.x = normal.x * wall_jump_push
	velocity.z = normal.z * wall_jump_push
	wall_jump_lock = wall_jump_lock_time

func stop_move() -> void:
	velocity = Vector3.ZERO

#Dùng cho jump
func try_ceiling_correction(delta: float) -> void:	
	if velocity.y <= 0:
		return
		
	var motion := Vector3(0, velocity.y * delta, 0)
	if not test_move(global_transform, motion):
		return
	for i in range(1, correction_steps + 1):
		var distance = ceiling_correction * i / correction_steps
		for dir in [-1.0, 1.0]:
			var side = Vector3(dir * distance, 0, 0)
			if not test_move(global_transform, side) and not test_move(global_transform.translated(side), motion):
				global_position += side
				return
				
#Dùng cho fall và dash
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

# Stop horizontal movement, keep the falling velocity
func stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

func change_animation(new_animation: String) -> void:
	_next_animation = new_animation

func change_direction(new_direction: String) -> void:
	_next_direction = new_direction

# The actual animation name played on AnimationPlayer, e.g. "run" + "left" -> "run_left"
func get_animation_name() -> String:
	if current_animation == null:
		return ""
	return "%s_%s" % [current_animation, direction]

func _check_changed_animation() -> void:
	var need_play: bool = false
	if _next_animation != current_animation:
		current_animation = _next_animation
		need_play = true
	# Changing facing must replay the animation too: each facing is its own animation
	if direction != _played_direction:
		_played_direction = direction
		need_play = true
	if need_play and anim_player != null and current_animation != null:
		anim_player.play(get_animation_name())

func _check_changed_direction() -> void:
	if _next_direction != direction:
		direction = _next_direction
		_on_changed_direction()

func _on_changed_direction() -> void:
	pass
