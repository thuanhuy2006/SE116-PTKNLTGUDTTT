extends BaseCharacter

@onready var jump_effect = $Jump_Effect

func _ready() -> void:
	fsm = FSM.new(self, $States, $States/Idle, true)
	jump_effect.hide()
	super._ready()
	
func _physics_process(delta: float) -> void:
	wall_jump_lock = maxf(wall_jump_lock - delta, 0)
	if not is_on_wall():
		wall_coyote_timer -= delta
	
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
		
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
		
	super._physics_process(delta)
	

func _on_start_jump() -> void:
	jump_effect.play("default")
	jump_effect.show()

func _on_jump_effect_animation_finished() -> void:
	jump_effect.hide()

@onready var bullet_factory: Node3D = $Direction/BulletFactory

func fire() -> void:
	var bullet := bullet_factory.create() as RigidBody3D
	if bullet == null:
		return
	var direction_vector := forward()
	bullet.apply_central_impulse(direction_vector * 25.0)
