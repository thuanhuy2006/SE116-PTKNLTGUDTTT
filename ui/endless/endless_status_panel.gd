extends Control

## Khung Foxy lúc đánh trong Vô Tận: chân dung viền vàng, vòng Nộ quanh chân dung (đầy → sáng nhịp), thanh máu có phần Giáp Ảo,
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
	var bar := cluster.health_bar.get_global_rect()
	var d := roundf(c.size.y + 8.0)
	var at := (c.position - Vector2(4, 4)).round()
	face.position = at
	face.size = Vector2(d, d)
	var x := at.x + d * 0.5
	var start := d * 0.5 - 4.0
	hp.place(Rect2(x, roundf(at.y + d * 0.5 - 27.0), bar.end.x - x, 27.0), start)
	energy.place(Rect2(x, roundf(at.y + d * 0.5 + 1.0), (bar.end.x - x) * 0.8, 20.0), start - 2.0)
	var h := cluster.health_bar
	hp.show_amount(h.value, h.max_value, "%d / %d" % [roundi(h.value), roundi(h.max_value)], delta)
	var shield := float(modifier.get("virtual_shield")) if modifier != null else 0.0
	hp.put(&"shield", clampf(shield / maxf(h.max_value, 1.0), 0.0, 1.0))
	var g := cluster.weapon_gauge
	energy.show_amount(g.value, g.max_value, str(roundi(g.value)), delta)
	energy.put(&"color_hi", g.fill_color.lightened(0.25))
	energy.put(&"color_lo", g.fill_color.darkened(0.5))
	var u := cluster.ultimate_meter
	face.ring = clampf(u.value / maxf(u.max_value, 1.0), 0.0, 1.0)
	face.glow = face.ring >= 1.0
