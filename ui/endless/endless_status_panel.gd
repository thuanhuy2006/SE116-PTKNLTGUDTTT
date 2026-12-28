extends Control

## Khung Foxy lúc đánh trong Vô Tận: chân dung viền vàng, vòng Nộ quanh chân dung (đầy -> sáng nhịp), thanh máu có phần Giáp Ảo,
## thanh năng lượng chia vạch. Đọc số từ cụm cũ của GameHud (vẫn chạy, chỉ không vẽ) và nằm đúng chỗ cụm đó.

const Bar := preload("res://ui/hud/hud_bar.gd")
const Tile := preload("res://ui/hud/hud_tile.gd")
const PORTRAIT := preload("res://assets/ui/endless/hud/portrait.webp")

var hp: Bar
var energy: Bar
var face: Tile


func _init() -> void:
	name = "StatusPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp = Bar.new()
	hp.name = "Hp"
	hp.danger_below = 0.3
	add_child(hp)
	energy = Bar.new()
	energy.name = "Energy"
	energy.font_size = 16
	energy.put(&"ticks", 4.0)
	add_child(energy)
	face = Tile.new()
	face.name = "Face"
	face.round_shape = true
	face.texture = PORTRAIT
	add_child(face)


func sync(cluster: PlayerStatusCluster, modifier: Object, delta: float) -> void:
	cluster.modulate.a = 0.0
	var c := cluster.get_global_rect()
	var bar := cluster.get_hp_trough_global_rect()
	var d := roundf(minf(c.size.y, 96.0) + 8.0)
	var at := (c.position - Vector2(4, 4)).round()
	face.position = at
	face.size = Vector2(d, d)
	var x := at.x + d * 0.5
	var start := d * 0.5 - 4.0
	hp.place(Rect2(x, roundf(at.y + d * 0.5 - 27.0), maxf(120.0, bar.end.x - x), 27.0), start)
	energy.place(Rect2(x, roundf(at.y + d * 0.5 + 1.0), maxf(96.0, (bar.end.x - x) * 0.8), 20.0), start - 2.0)
	var hp_cur := cluster.hp_current
	var hp_m := cluster.hp_max
	hp.show_amount(hp_cur, hp_m, "%d / %d" % [roundi(hp_cur), roundi(hp_m)], delta)
	var shield := float(modifier.get("virtual_shield")) if modifier != null else 0.0
	hp.put(&"shield", clampf(shield / maxf(hp_m, 1.0), 0.0, 1.0))
	var w_cur := cluster.weapon_current
	var w_m := cluster.weapon_max
	energy.show_amount(w_cur, w_m, str(roundi(w_cur)), delta)
	energy.put(&"color_hi", cluster.weapon_crystal_color.lightened(0.25))
	energy.put(&"color_lo", cluster.weapon_crystal_color.darkened(0.5))
	var u_cur := cluster.ultimate_current
	var u_m := cluster.ultimate_max
	face.ring = clampf(u_cur / maxf(u_m, 1.0), 0.0, 1.0)
	face.glow = face.ring >= 1.0
