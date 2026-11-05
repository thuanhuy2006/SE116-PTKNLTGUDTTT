extends SceneTree

## Vá forest_main.tscn (đã chỉnh tay): thêm Nhện rừng (entities/enemies/forest/spider.gd)
##   - Hành lang bắc: 1 con đứng riêng (giới thiệu) + đá gợi ý
##   - Rừng trăng: 2 con trên nền
##   - Đấu trường tán cổ thụ: 1 con trong đợt 2
## Chạy 1 lần: godot --path . --script res://tools/patch_forest_spiders.gd

const LEVEL := "res://levels/forest/forest_main.tscn"

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	_patch()
	quit()
	return false


func _patch() -> void:
	var b = load("res://tools/forest_main_builder.gd").new()
	b._parse()
	var scene: Node3D = (load(LEVEL) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	b._root = scene
	b._gp = scene.get_node("Gameplay")
	b._notes = scene.get_node("EditorNotes")
	for n in scene.find_children("*", "", true, false):
		if n.get_script() and (n.get_script() as Script).resource_path == b.S_SPIDER:
			print("Đã có nhện – bỏ qua.")
			scene.free()
			return
	var corr: Node3D = scene.get_node("Gameplay/Corridor")
	b._enemy(corr, b.S_SPIDER, 100, 52, PI)
	b._hint(corr, 100, 58, b.SPIDER_HINT)
	var z4: Node3D = scene.get_node("Gameplay/Z4_RungTrang")
	b._enemy(z4, b.S_SPIDER, 54, 45, PI)
	b._enemy(z4, b.S_SPIDER, 64, 37, PI)
	var w2: Node3D = scene.get_node("Gameplay/Z5_DauTruong/Arena/Wave2")
	b._enemy(w2, b.S_SPIDER, 159, 31, 0.0, false)
	var ps := PackedScene.new()
	var err := ps.pack(scene)
	if err == OK:
		err = ResourceSaver.save(ps, LEVEL)
	print("Đã thêm nhện vào %s (err=%d)" % [LEVEL, err])
	scene.free()
