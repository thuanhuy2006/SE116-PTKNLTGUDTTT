extends SceneTree

## Tạo file thông số cân bằng `res://data/enemies/<vùng>/<tên script>.tres` (EnemyStats) cho mọi loại quái còn thiếu
## file – <vùng> lấy theo thư mục script (entities/enemies/forest → data/enemies/forest).
## Số khởi đầu = số trong `_init()` của script quái, thời gian báo đòn / hồi đòn đã nhân nhịp chậm 11/2026
## (báo đòn ×1,35, tối thiểu 0,6 s; hồi ×1,5; chờ thêm 0,8 s) – đúng như trong game trước khi có file.
## KHÔNG ghi đè file đã có (giữ số người chơi thử đã cân bằng). Muốn tạo lại hết: thêm `-- force`.
##   godot --headless --path . --script res://tools/generate_enemy_stats.gd [-- force]

const DIRS := ["res://entities/enemies/forest/", "res://entities/enemies/desert/", "res://entities/enemies/swamp/",
	"res://entities/enemies/mountain/"]
const OUT := "res://data/enemies/"
## Boss / lính lăng mộ đặt số trong màn boss; trứng của Mẹ Trứng đặt số trong code (không dùng file thông số)
const SKIP := ["forest_enemy.gd", "pharaoh_mummy_boss.gd", "sandstone_golem_boss.gd", "tomb_minion.gd",
	"swamp_brood_egg.gd"]


func _initialize() -> void:
	var force := OS.get_cmdline_user_args().has("force")
	var made := 0
	for d in DIRS:
		if not DirAccess.dir_exists_absolute(d):
			continue
		var region: String = d.trim_suffix("/").get_file()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + region))
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd") or f in SKIP:
				continue
			var out := OUT + region + "/" + f.get_basename() + ".tres"
			if ResourceLoader.exists(out) and not force:
				continue
			var script := load(d + f) as Script
			if script == null or not script.can_instantiate():
				continue
			var e = script.new()
			if not (e is ForestEnemy):
				if e is Object and not (e is RefCounted):
					e.free()
				continue
			var st := EnemyStats.new()
			st.display_name = e.display_name
			st.max_hp = e.max_hp
			st.damage = e.damage
			st.move_speed = e.move_speed
			st.detect_radius = e.detect_radius
			st.windup_time = _round2(maxf(e.windup_time * e.windup_scale, e.min_windup))
			st.recover_time = _round2(e.recover_time * e.recover_scale)
			st.attack_cooldown = e.attack_cooldown
			st.attack_speed = 1.0
			var err := ResourceSaver.save(st, out)
			print("%s → %s (err=%d)" % [f, out, err])
			made += 1
			e.free()
	print("Tạo %d file thông số" % made)
	quit()


## Làm tròn 2 chữ số (qua chuỗi để file .tres ghi gọn "0.95" thay vì "0.9500000000000001")
static func _round2(x: float) -> float:
	return ("%.2f" % x).to_float()
