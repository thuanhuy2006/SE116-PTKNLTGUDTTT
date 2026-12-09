extends HitArea3D

## Đạn của Foxy: Area3D tự bay thẳng (không dùng vật lý RigidBody).
## - Trúng HurtArea3D (lớp enemy_hurt): gây sát thương qua HitArea3D rồi biến mất.
## - Chạm vật rắn (lớp world: địa hình, Echo...): biến mất.
## collision_layer = bullet (32), collision_mask = world (1) + enemy_hurt (16) – đặt trong PlayerBullet.tscn.

@export var speed: float = 25.0
@export var lifetime: float = 4.0

var velocity := Vector3.ZERO


func _ready() -> void:
	hitted.connect(_on_hitted)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


## Gọi ngay sau khi sinh đạn: bay theo hướng dir (được làm phẳng trên mặt XZ)
func launch(dir: Vector3) -> void:
	dir.y = 0.0
	velocity = dir.normalized() * speed


func _physics_process(delta: float) -> void:
	global_position += velocity * delta


func _on_hitted(_area: Area3D) -> void:
	queue_free()


func _on_body_entered(_body: Node3D) -> void:
	queue_free()
