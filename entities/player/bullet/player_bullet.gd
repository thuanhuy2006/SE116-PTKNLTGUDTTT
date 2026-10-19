extends RigidBody3D

@export var lifetime: float = 4.0

func _ready() -> void:
	gravity_scale = 0.0
	var material := PhysicsMaterial.new()
	material.bounce = 0.0
	physics_material_override = material

	$HitArea3D.hitted.connect(_on_hitted)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _on_hitted(_area: Area3D) -> void:
	queue_free()

func _on_body_entered(_body: Node3D) -> void:
	pass
