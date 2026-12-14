class_name FlameBrazierFireball
extends Node3D

## Cầu lửa bay thẳng từ Trụ Pháo Lửa (WindFireballBrazier) tới đích hoặc vật cản, rồi nổ bung tàn lửa.
## Dựng theo trục thế giới (`top_level = true`) – không nhận xoay/phóng của node cha.


static func spawn(host: Node, from: Vector3, dir: Vector3, dist: float, speed: float = 20.0) -> Node3D:
	var fb := (load("res://components/fx/flame_brazier_fireball.gd") as GDScript).new() as Node3D
	fb.name = "FlameBrazierFireball"
	fb.top_level = true
	host.add_child(fb)
	fb.global_transform = Transform3D(Basis(), from)
	fb._launch(dir, dist, speed)
	return fb


func _launch(dir: Vector3, dist: float, speed: float) -> void:
	var core := MeshInstance3D.new()
	core.name = "Core"
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	sm.radial_segments = 12
	sm.rings = 6
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(1.0, 0.88, 0.35)
	sm.material = cmat
	core.mesh = sm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	var om := SphereMesh.new()
	om.radius = 0.42
	om.height = 0.84
	om.radial_segments = 12
	om.rings = 6
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.albedo_color = Color(1.0, 0.45, 0.08, 0.52)
	om.material = omat
	shell.mesh = om
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)

	var glow := StylizedFire.make_glow(3.2)
	(glow.material_override as ShaderMaterial).set_shader_parameter("strength", 1.0)
	add_child(glow)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.60, 0.18)
	light.light_energy = 2.6
	light.omni_range = 6.0
	add_child(light)

	var trail := CPUParticles3D.new()
	trail.name = "TrailEmbers"
	trail.amount = 28
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.22
	trail.direction = -dir + Vector3(0.0, 0.25, 0.0)
	trail.spread = 32.0
	trail.initial_velocity_min = 1.2
	trail.initial_velocity_max = 3.0
	trail.gravity = Vector3(0.0, 1.8, 0.0)
	StylizedFire.setup_ember_look(trail, 0.05, 0.12)
	trail.emitting = true
	add_child(trail)

	var travel_t := clampf(dist / maxf(speed, 1.0), 0.06, 0.80)
	var dest := global_position + dir * dist
	var tw := create_tween()
	tw.tween_property(self, "global_position", dest, travel_t)
	tw.tween_callback(func() -> void:
		core.visible = false
		shell.visible = false
		trail.emitting = false
		_spawn_burst(light, glow))
	tw.tween_interval(0.45)
	tw.tween_callback(queue_free)


func _spawn_burst(light: OmniLight3D, glow: Node3D) -> void:
	var burst := CPUParticles3D.new()
	burst.name = "ImpactBurst"
	burst.one_shot = true
	burst.amount = 24
	burst.lifetime = 0.40
	burst.explosiveness = 0.92
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.25
	burst.direction = Vector3(0.0, 0.5, 0.0)
	burst.spread = 180.0
	burst.initial_velocity_min = 2.2
	burst.initial_velocity_max = 5.4
	burst.gravity = Vector3(0.0, -3.5, 0.0)
	StylizedFire.setup_ember_look(burst, 0.06, 0.14)
	burst.emitting = true
	add_child(burst)

	var gm := glow.get("material_override") as ShaderMaterial
	var btw := create_tween().set_parallel(true)
	btw.tween_property(light, "light_energy", 0.0, 0.35)
	if gm != null:
		btw.tween_property(gm, "shader_parameter/strength", 0.0, 0.35)
