extends SceneTree

const MAT_PATH := "res://assets/materials/desert_arena_wall_material.tres"
const ALBEDO_PATH := "res://assets/textures/desert/bricks_084_albedo.png"
const NORMAL_PATH := "res://assets/textures/desert/bricks_084_normal.png"
const ROUGH_PATH := "res://assets/textures/desert/bricks_084_roughness.png"
const GUN_BULLET_SCRIPT := preload("res://entities/player_3d/gun_bullet.gd")


func _init() -> void:
	call_deferred("_run_tests")


func _fail(msg: String) -> void:
	push_error("TEST FAILURE: %s" % msg)
	print("TEST FAILURE: %s" % msg)
	quit(1)


func _assert(cond: bool, msg: String) -> bool:
	if not cond:
		_fail(msg)
		return false
	return true


func _run_tests() -> void:
	print("--- BEGIN ARENA WALL KIT TESTS ---")

	if not _assert(ResourceLoader.exists(ALBEDO_PATH), "Bricks 084 albedo texture exists"):
		return
	if not _assert(ResourceLoader.exists(NORMAL_PATH), "Bricks 084 normal texture exists"):
		return
	if not _assert(ResourceLoader.exists(ROUGH_PATH), "Bricks 084 roughness texture exists"):
		return
	if not _assert(ResourceLoader.exists(MAT_PATH), "desert_arena_wall_material.tres exists"):
		return

	var mat := load(MAT_PATH) as StandardMaterial3D
	if not _assert(mat != null, "desert_arena_wall_material.tres loads as StandardMaterial3D"):
		return
	if not _assert(mat.albedo_texture != null and mat.albedo_texture.resource_path == ALBEDO_PATH, "Material albedo_texture points to bricks_084_albedo.png"):
		return
	if not _assert(mat.uv1_triplanar, "Material uses uv1_triplanar for clean curved wall mapping"):
		return

	var bullet := GUN_BULLET_SCRIPT.new()
	var pass_body := StaticBody3D.new()
	pass_body.name = "BreachSillBody"
	pass_body.add_to_group("bullet_pass_through")
	var wall_body := StaticBody3D.new()
	wall_body.name = "WallBody"

	var blocked_pass: bool = bullet.call("_is_bullet_blocker", pass_body)
	var blocked_wall: bool = bullet.call("_is_bullet_blocker", wall_body)
	pass_body.free()
	wall_body.free()
	bullet.free()

	if not _assert(not blocked_pass, "GunBullet ignores StaticBody3D in group bullet_pass_through"):
		return
	if not _assert(blocked_wall, "GunBullet still blocks on plain WallBody StaticBody3D"):
		return

	print("ALL ARENA WALL KIT TESTS PASSED")
	quit(0)
