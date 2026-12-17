extends RefCounted

## Chủ đề giao diện & Thư viện icon vector cho Chế độ Vô Tận (Endless Redesign).
## - Phong cách Rừng Đêm / Đá Cổ / Vàng Kim ăn khớp với EndlessEntryOverlay.
## - Font tiếng Việt đầy đủ dấu (Trajan Pro cho tiêu đề lớn, Segoe UI / Noto Sans cho nội dung).
## - `EndlessIconCanvas`: Control tự vẽ bằng _draw() cho toàn bộ 20 Trang bị, 7 Thẻ Chỉ số,
##   4 Vũ khí, 6 Echo, 16 Lõi Nâng Cấp và các icon HUD/Shop.

const FRAME_PATHS := {
	"forest_swamp": "res://assets/ui/endless/frames/frame_forest_swamp.png",
	"desert": "res://assets/ui/endless/frames/frame_desert.png",
	"lava": "res://assets/ui/endless/frames/frame_lava.png",
	"moon_spirit": "res://assets/ui/endless/frames/frame_moon_spirit.png",
	"forest_sword": "res://assets/ui/endless/frames/frame_forest_sword.png",
}
const ITEM_ICON_DIR := "res://assets/ui/endless/icons/items/"
const ECHO_ICON_DIR := "res://assets/ui/endless/icons/echoes/"
const STAT_ICON_DIR := "res://assets/ui/endless/icons/stats/"
const WEAPON_SVG_PATHS := {
	"sword": "res://assets/ui/icon-sword.svg",
	"fan": "res://assets/ui/icon-fan.svg",
	"gun": "res://assets/ui/icon-gun.svg",
	"hammer": "res://assets/ui/icon-hammer.svg",
}

const RARITY_NAMES: Array[String] = ["Thường", "Hiếm", "Sử Thi", "Huyền Thoại"]
const RARITY_COLORS: Array[Color] = [
	Color("#8CA89A"), # Thường - Xám lục dịu
	Color("#42A5F5"), # Hiếm - Lam ngọc
	Color("#AB47BC"), # Sử Thi - Tím linh thạch
	Color("#FFB300"), # Huyền Thoại - Vàng rực
]
const RARITY_BG_TINTS: Array[Color] = [
	Color(0.055, 0.105, 0.145, 0.95),
	Color(0.045, 0.115, 0.195, 0.96),
	Color(0.115, 0.068, 0.180, 0.96),
	Color(0.165, 0.118, 0.052, 0.97),
]

const COLOR_BG_DEEP := Color(0.020, 0.047, 0.075, 0.96)     # #050C13 Deep Void
const COLOR_PANEL := Color(0.043, 0.102, 0.149, 0.96)       # #0B1A26 Obsidian Teal
const COLOR_PANEL_ALT := Color(0.059, 0.137, 0.196, 0.96)   # #0F2332 Raised Panel
const COLOR_GOLD := Color("#C8AA6E")                        # LoL Antique Gold
const COLOR_GOLD_BRIGHT := Color("#FFE28A")                 # Bright Gold Highlight
const COLOR_GOLD_DIM := Color("#785A28")                    # Dark Brushed Brass
const COLOR_TEXT := Color("#F0E6D2")                        # Parchment Cream
const COLOR_TEXT_MUTED := Color("#A0B4C0")                  # Cool Muted Slate
const COLOR_DANGER := Color("#F26D5B")
const COLOR_SUCCESS := Color("#6EE7A0")
const COLOR_ECHO_CYAN := Color("#6BE5FF")

static var _title_font: Font = null
static var _body_font: SystemFont = null
static var _bold_font: SystemFont = null
static var _frame_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func title_font() -> Font:
	if _title_font == null:
		if ResourceLoader.exists("res://assets/fonts/utm_trajan_pro_bold.ttf"):
			_title_font = load("res://assets/fonts/utm_trajan_pro_bold.ttf")
		else:
			_title_font = bold_font()
	return _title_font


static func body_font() -> Font:
	if _body_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Segoe UI", "Tahoma", "Noto Sans", "DejaVu Sans", "Liberation Sans"])
		sf.font_weight = 400
		_body_font = sf
	return _body_font


static func bold_font() -> Font:
	if _bold_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Segoe UI", "Tahoma", "Noto Sans", "DejaVu Sans", "Liberation Sans"])
		sf.font_weight = 700
		_bold_font = sf
	return _bold_font


static func frame_texture(biome_key: String) -> Texture2D:
	var key := biome_key if FRAME_PATHS.has(biome_key) else "forest_swamp"
	if not _frame_cache.has(key):
		var path: String = FRAME_PATHS[key]
		_frame_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return _frame_cache[key] as Texture2D


static func rarity_color(r: int) -> Color:
	return RARITY_COLORS[clampi(r, 0, RARITY_COLORS.size() - 1)]


static func rarity_name(r: int) -> String:
	return RARITY_NAMES[clampi(r, 0, RARITY_NAMES.size() - 1)]


static func tag_label_and_color(tag: String) -> Dictionary:
	match tag.to_lower():
		"sword":
			return {"text": "Kiếm", "color": Color("#70E8DE")}
		"fan":
			return {"text": "Quạt", "color": Color("#6EE7A0")}
		"gun":
			return {"text": "Súng", "color": Color("#6CB4FF")}
		"hammer":
			return {"text": "Búa", "color": Color("#FF9D4D")}
	return {"text": "Thông Dụng", "color": Color("#C9D6CE")}


static func item_icon_texture(icon_id: String) -> Texture2D:
	var key := icon_id.to_lower()
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	for base_dir in [ITEM_ICON_DIR, ECHO_ICON_DIR, STAT_ICON_DIR]:
		var png_path: String = base_dir + key + ".png"
		if ResourceLoader.exists(png_path):
			var tex := load(png_path) as Texture2D
			_tex_cache[key] = tex
			return tex
	if WEAPON_SVG_PATHS.has(key):
		var svg_path: String = WEAPON_SVG_PATHS[key]
		if ResourceLoader.exists(svg_path):
			var wtex := load(svg_path) as Texture2D
			_tex_cache[key] = wtex
			return wtex
	_tex_cache[key] = null
	return null


static func make_panel_style(bg: Color = COLOR_PANEL, border: Color = COLOR_GOLD_DIM, border_w: int = 2, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_w
	s.border_width_top = border_w
	s.border_width_right = border_w
	s.border_width_bottom = border_w
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_right = radius
	s.corner_radius_bottom_left = radius
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 2)
	return s


static func make_button_style(bg: Color, border: Color, border_w: int = 2, radius: int = 6) -> StyleBoxFlat:
	var s := make_panel_style(bg, border, border_w, radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func apply_button_styles(btn: Button, bg: Color = Color(0.075, 0.165, 0.220, 0.96), border: Color = COLOR_GOLD_DIM, radius: int = 6) -> void:
	btn.add_theme_font_override("font", bold_font())
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", COLOR_GOLD_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.62, 0.65, 0.55))
	btn.add_theme_stylebox_override("normal", make_button_style(bg, border, 2, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(bg.lightened(0.16), COLOR_GOLD, 2, radius))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.20), COLOR_GOLD_BRIGHT, 2, radius))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.04, 0.08, 0.11, 0.72), Color(0.26, 0.34, 0.38, 0.52), 1, radius))
	var foc := make_button_style(bg, COLOR_GOLD_BRIGHT, 2, radius)
	btn.add_theme_stylebox_override("focus", foc)


static func create_icon(icon_id: String, min_size: Vector2 = Vector2(36, 36), tint: Color = COLOR_GOLD_BRIGHT) -> Control:
	var key := icon_id.to_lower()
	var tex := null if WEAPON_SVG_PATHS.has(key) else item_icon_texture(key)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = min_size
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate = tint if (tint.v < 0.48 or tint.a < 0.95) else Color.WHITE
		return tr
	if WEAPON_SVG_PATHS.has(key):
		var wtex := item_icon_texture(key)
		if wtex != null:
			var wtr := TextureRect.new()
			wtr.texture = wtex
			wtr.custom_minimum_size = min_size
			wtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			wtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			wtr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wtr.modulate = tint
			return wtr
	var c := EndlessIconCanvas.new()
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.icon_id = icon_id
	c.tint = tint
	return c


class EndlessIconCanvas extends Control:
	var icon_id: String = "":
		set(v):
			if icon_id != v:
				icon_id = v
				queue_redraw()
	var tint: Color = COLOR_GOLD_BRIGHT:
		set(v):
			if tint != v:
				tint = v
				queue_redraw()

	func _draw() -> void:
		if icon_id == "":
			return
		var sz := size
		var side := minf(sz.x, sz.y)
		if side <= 2.0:
			return
		var c := sz * 0.5
		var r := side * 0.38
		var col := tint
		var hi := col.lightened(0.35)
		var dark := col.darkened(0.45)

		match icon_id:
			# --- Vũ khí ---
			"Sword", "echo_sword", "weapon_sword":
				var echo_col := Color("#40F2E4") if icon_id == "echo_sword" else col
				_draw_sword(c, r, echo_col)
				if icon_id == "echo_sword":
					_draw_echo_halo(c, r * 1.12, echo_col)
			"Fan", "echo_fan", "weapon_fan":
				var fan_col := Color("#6EE7A0") if icon_id == "echo_fan" else col
				_draw_fan(c, r, fan_col)
				if icon_id == "echo_fan":
					_draw_echo_halo(c, r * 1.12, fan_col)
			"Gun", "echo_gun", "weapon_gun":
				var gun_col := Color("#5CB8FF") if icon_id == "echo_gun" else col
				_draw_gun(c, r, gun_col)
				if icon_id == "echo_gun":
					_draw_echo_halo(c, r * 1.12, gun_col)
			"Hammer", "echo_hammer", "weapon_hammer":
				var ham_col := Color("#FF9E40") if icon_id == "echo_hammer" else col
				_draw_hammer(c, r, ham_col)
				if icon_id == "echo_hammer":
					_draw_echo_halo(c, r * 1.12, ham_col)
			"echo_guardian":
				_draw_shield(c, r * 0.9, Color("#FFD14D"))
				_draw_echo_halo(c, r * 1.12, Color("#FFD14D"))
			"echo_striker":
				_draw_lightning(c, r * 0.95, Color("#C780FF"))
				_draw_echo_halo(c, r * 1.12, Color("#C780FF"))

			# --- 20 Trang bị ---
			"badge_endurance", "root_aegis":
				var sh_col := Color("#5EE68E") if icon_id == "root_aegis" else Color("#72D69A")
				_draw_shield(c, r, sh_col)
				draw_line(c + Vector2(-r * 0.3, 0), c + Vector2(r * 0.3, 0), Color.WHITE, 2.2, true)
				draw_line(c + Vector2(0, -r * 0.3), c + Vector2(0, r * 0.3), Color.WHITE, 2.2, true)
			"whetstone":
				var pts := PackedVector2Array([
					c + Vector2(-r * 0.85, r * 0.35), c + Vector2(r * 0.35, -r * 0.75),
					c + Vector2(r * 0.85, -r * 0.35), c + Vector2(-r * 0.35, r * 0.75),
				])
				draw_colored_polygon(pts, col)
				draw_polyline(pts + PackedVector2Array([pts[0]]), hi, 2.0, true)
				draw_line(c + Vector2(-r * 0.25, r * 0.1), c + Vector2(r * 0.45, -r * 0.55), Color.WHITE, 2.0, true)
			"swift_feather":
				draw_arc(c + Vector2(r * 0.15, r * 0.15), r * 0.85, PI * 0.9, PI * 1.85, 16, hi, 3.2, true)
				draw_line(c + Vector2(-r * 0.65, r * 0.65), c + Vector2(r * 0.75, -r * 0.75), col, 2.6, true)
				draw_line(c + Vector2(0.0, 0.0), c + Vector2(r * 0.5, -r * 0.08), hi, 2.0, true)
				draw_line(c + Vector2(r * 0.2, -r * 0.2), c + Vector2(r * 0.65, -r * 0.28), hi, 2.0, true)
			"sword_tassel":
				_draw_sword(c + Vector2(0, -r * 0.15), r * 0.78, Color("#70E8DE"))
				draw_line(c + Vector2(-r * 0.2, r * 0.45), c + Vector2(-r * 0.5, r * 0.9), Color("#FF6B6B"), 2.8, true)
				draw_line(c + Vector2(-r * 0.15, r * 0.45), c + Vector2(-r * 0.25, r * 0.95), Color("#FFB86C"), 2.4, true)
			"gun_powder_pouch":
				var bag := PackedVector2Array([
					c + Vector2(-r * 0.6, -r * 0.15), c + Vector2(r * 0.6, -r * 0.15),
					c + Vector2(r * 0.78, r * 0.75), c + Vector2(-r * 0.78, r * 0.75),
				])
				draw_colored_polygon(bag, col.darkened(0.2))
				draw_circle(c + Vector2(0, -r * 0.45), r * 0.28, hi)
				draw_line(c + Vector2(-r * 0.35, -r * 0.2), c + Vector2(r * 0.35, -r * 0.2), Color("#FFD27D"), 2.8, true)
			"vampiric_blade", "berserker":
				_draw_sword(c, r * 0.9, Color("#FF4D6A"))
				draw_circle(c + Vector2(r * 0.48, r * 0.55), r * 0.22, Color("#FF2A4E"))
			"lightning_gauntlet", "thunder_step", "chain_crit":
				_draw_lightning(c, r, Color("#B57BFF") if icon_id == "lightning_gauntlet" else Color("#FFE066"))
			"fire_ring":
				draw_arc(c + Vector2(0, r * 0.18), r * 0.62, 0.0, TAU, 24, Color("#FFB347"), 3.2, true)
				var flame := PackedVector2Array([c + Vector2(0, -r * 0.95), c + Vector2(r * 0.28, -r * 0.32), c + Vector2(-r * 0.28, -r * 0.32)])
				draw_colored_polygon(flame, Color("#FF5E2B"))
			"frost_shard":
				for i in 3:
					var ang := float(i) * PI / 3.0
					var v := Vector2(cos(ang), sin(ang)) * r * 0.88
					draw_line(c - v, c + v, Color("#7CE8FF"), 2.6, true)
				draw_circle(c, r * 0.24, Color.WHITE)
			"fan_gale_charm":
				_draw_fan(c, r * 0.82, Color("#6EE7A0"))
				draw_arc(c, r * 0.95, -0.4, 2.2, 16, Color("#B8FFDF"), 2.0, true)
			"hammer_heavy_core":
				var oct := PackedVector2Array([
					c + Vector2(-r * 0.4, -r * 0.85), c + Vector2(r * 0.4, -r * 0.85),
					c + Vector2(r * 0.85, -r * 0.4), c + Vector2(r * 0.85, r * 0.4),
					c + Vector2(r * 0.4, r * 0.85), c + Vector2(-r * 0.4, r * 0.85),
					c + Vector2(-r * 0.85, r * 0.4), c + Vector2(-r * 0.85, -r * 0.4),
				])
				draw_colored_polygon(oct, col.darkened(0.25))
				draw_polyline(oct + PackedVector2Array([oct[0]]), hi, 2.2, true)
				draw_circle(c, r * 0.32, Color("#FF9D4D"))
			"armor_breaker":
				_draw_shield(c, r * 0.88, dark)
				draw_line(c + Vector2(-r * 0.75, r * 0.75), c + Vector2(r * 0.85, -r * 0.85), Color("#FFD27D"), 3.0, true)
			"storm_eye":
				draw_arc(c, r * 0.86, 0.2, 4.2, 20, Color("#72F2EB"), 2.8, true)
				draw_arc(c, r * 0.52, 2.0, 6.0, 18, hi, 2.4, true)
				draw_circle(c, r * 0.22, Color.WHITE)
			"energy_core", "endless_passive":
				draw_arc(c, r * 0.82, 0.0, TAU, 6, Color("#5CD6FF"), 2.6, true)
				draw_circle(c, r * 0.42, Color("#8CFFEE"))
				draw_circle(c, r * 0.18, Color.WHITE)
			"sword_echo_crest":
				_draw_sword(c + Vector2(-r * 0.15, 0), r * 0.8, Color("#70E8DE"))
				_draw_sword(c + Vector2(r * 0.22, 0.05), r * 0.65, Color("#FFE28A"))
			"fan_cyclone_jade":
				draw_arc(c, r * 0.75, 0.0, TAU, 24, Color("#3EE895"), 4.0, true)
				draw_arc(c, r * 0.35, 0.5, 4.8, 16, Color("#C2FFE2"), 2.4, true)
			"gun_ricochet_scope":
				draw_arc(c, r * 0.72, 0.0, TAU, 24, Color("#6CB4FF"), 2.4, true)
				draw_line(c + Vector2(-r * 0.95, 0), c + Vector2(r * 0.95, 0), hi, 1.8, true)
				draw_line(c + Vector2(0, -r * 0.95), c + Vector2(0, r * 0.95), hi, 1.8, true)
				draw_circle(c, r * 0.18, Color("#FFD27D"))
			"hammer_seismic_anvil":
				var anvil := PackedVector2Array([
					c + Vector2(-r * 0.85, -r * 0.45), c + Vector2(r * 0.85, -r * 0.45),
					c + Vector2(r * 0.5, r * 0.15), c + Vector2(r * 0.75, r * 0.75),
					c + Vector2(-r * 0.75, r * 0.75), c + Vector2(-r * 0.5, r * 0.15),
				])
				draw_colored_polygon(anvil, Color("#FF9D4D"))
				draw_polyline(anvil + PackedVector2Array([anvil[0]]), Color.WHITE, 1.8, true)
			"eternal_crown", "interest_king":
				_draw_crown(c, r, Color("#FFD24D"))
			"phoenix_heart", "abundant_vitality", "life_insurance":
				_draw_heart(c, r * 0.85, Color("#FF6E48") if icon_id == "phoenix_heart" else Color("#6EE7A0"))

			# --- Thẻ Chỉ Số & Lõi còn lại ---
			"stat_max_hp":
				_draw_heart(c, r * 0.82, Color("#5EE68E"))
			"stat_atk", "omni_weapon", "weapon_master":
				_draw_sword(c + Vector2(-r * 0.1, 0), r * 0.82, col)
				_draw_sword(c + Vector2(r * 0.15, 0), r * 0.82, hi)
			"stat_atk_speed", "enduring_gladiator":
				_draw_lightning(c, r * 0.88, Color("#70E8DE"))
			"stat_crit_rate", "stat_crit_dmg":
				_draw_star(c, r * 0.9, Color("#FFCA58"))
			"stat_move_stamina":
				draw_arc(c, r * 0.78, -2.5, 1.2, 18, Color("#79F2A8"), 3.2, true)
				draw_circle(c + Vector2(r * 0.35, -r * 0.3), r * 0.22, Color.WHITE)
			"stat_passive":
				draw_circle(c, r * 0.72, col.darkened(0.35))
				draw_arc(c, r * 0.72, 0.0, TAU, 24, Color("#80E8FF"), 2.8, true)
				draw_circle(c, r * 0.32, Color("#D8FFFF"))
			"greedy_treasure", "hot_money", "midas_ascension", "scholar", "vip_customer", "coin":
				_draw_coin(c, r * 0.84, Color("#FFD24D"))
				if icon_id == "hot_money":
					_draw_lightning(c, r * 0.6, Color("#FF5E2B"))
				elif icon_id == "scholar":
					draw_rect(Rect2(c - Vector2(r * 0.4, r * 0.45), Vector2(r * 0.8, r * 0.9)), Color("#6CB4FF"), false, 2.2)

			# --- Biểu tượng UI nhỏ ---
			"lock_closed":
				draw_arc(c + Vector2(0, -r * 0.25), r * 0.42, PI, TAU, 14, col, 2.6, true)
				draw_rect(Rect2(c + Vector2(-r * 0.58, -r * 0.15), Vector2(r * 1.16, r * 0.95)), col, true)
				draw_circle(c + Vector2(0, r * 0.3), r * 0.16, COLOR_BG_DEEP)
			"lock_open":
				draw_arc(c + Vector2(-r * 0.22, -r * 0.35), r * 0.42, PI, TAU, 14, col, 2.4, true)
				draw_rect(Rect2(c + Vector2(-r * 0.58, -r * 0.1), Vector2(r * 1.16, r * 0.92)), col, false, 2.2)
			"streak_flame":
				var outer := PackedVector2Array([
					c + Vector2(0, -r * 0.95), c + Vector2(r * 0.68, r * 0.15),
					c + Vector2(r * 0.38, r * 0.88), c + Vector2(-r * 0.38, r * 0.88),
					c + Vector2(-r * 0.68, r * 0.15),
				])
				draw_colored_polygon(outer, Color("#FF7336"))
				var inner := PackedVector2Array([
					c + Vector2(0, -r * 0.4), c + Vector2(r * 0.32, r * 0.35), c + Vector2(-r * 0.32, r * 0.35),
				])
				draw_colored_polygon(inner, Color("#FFE270"))
			"dice":
				draw_rect(Rect2(c - Vector2.ONE * r * 0.72, Vector2.ONE * r * 1.44), col, false, 2.4)
				for o in [Vector2(-0.34, -0.34), Vector2(0.34, -0.34), Vector2(0, 0), Vector2(-0.34, 0.34), Vector2(0.34, 0.34)]:
					draw_circle(c + o * r, r * 0.13, hi)
			"eye":
				draw_arc(c + Vector2(0, r * 0.45), r * 1.0, PI * 1.22, PI * 1.78, 16, hi, 2.4, true)
				draw_arc(c + Vector2(0, -r * 0.45), r * 1.0, PI * 0.22, PI * 0.78, 16, hi, 2.4, true)
				draw_circle(c, r * 0.28, col)
			"star":
				_draw_star(c, r * 0.85, col)
			_:
				draw_arc(c, r * 0.75, 0.0, TAU, 20, col, 2.5, true)
				draw_circle(c, r * 0.28, hi)

	func _draw_sword(c: Vector2, r: float, col: Color) -> void:
		draw_line(c + Vector2(-r * 0.72, r * 0.72), c + Vector2(r * 0.82, -r * 0.82), col, 3.4, true)
		draw_line(c + Vector2(-r * 0.55, r * 0.15), c + Vector2(-r * 0.15, r * 0.55), col.lightened(0.3), 3.0, true)

	func _draw_fan(c: Vector2, r: float, col: Color) -> void:
		draw_arc(c + Vector2(0, r * 0.55), r * 1.15, PI * 1.18, PI * 1.82, 18, col, 4.0, true)
		for a in [-0.45, 0.0, 0.45]:
			var dir := Vector2(sin(a), -cos(a))
			draw_line(c + Vector2(0, r * 0.55), c + Vector2(0, r * 0.55) + dir * r * 1.1, col.lightened(0.25), 2.0, true)

	func _draw_gun(c: Vector2, r: float, col: Color) -> void:
		draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.35), Vector2(r * 1.7, r * 0.42)), col, true)
		draw_rect(Rect2(c + Vector2(-r * 0.75, r * 0.05), Vector2(r * 0.42, r * 0.65)), col.darkened(0.25), true)
		draw_circle(c + Vector2(r * 0.9, -r * 0.14), r * 0.15, Color.WHITE)

	func _draw_hammer(c: Vector2, r: float, col: Color) -> void:
		draw_line(c + Vector2(-r * 0.65, r * 0.75), c + Vector2(r * 0.35, -r * 0.25), col.darkened(0.3), 3.2, true)
		draw_rect(Rect2(c + Vector2(-r * 0.25, -r * 0.82), Vector2(r * 1.05, r * 0.58)), col, true)

	func _draw_shield(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(-r * 0.72, -r * 0.78), c + Vector2(r * 0.72, -r * 0.78),
			c + Vector2(r * 0.72, r * 0.05), c + Vector2(0, r * 0.92),
			c + Vector2(-r * 0.72, r * 0.05),
		])
		draw_colored_polygon(pts, col.darkened(0.25))
		draw_polyline(pts + PackedVector2Array([pts[0]]), col.lightened(0.35), 2.2, true)

	func _draw_lightning(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(r * 0.25, -r * 0.95), c + Vector2(-r * 0.45, r * 0.05),
			c + Vector2(r * 0.05, r * 0.05), c + Vector2(-r * 0.25, r * 0.95),
			c + Vector2(r * 0.52, -r * 0.1), c + Vector2(-r * 0.02, -r * 0.1),
		])
		draw_colored_polygon(pts, col)

	func _draw_crown(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(-r * 0.8, r * 0.55), c + Vector2(-r * 0.85, -r * 0.45),
			c + Vector2(-r * 0.32, r * 0.05), c + Vector2(0, -r * 0.78),
			c + Vector2(r * 0.32, r * 0.05), c + Vector2(r * 0.85, -r * 0.45),
			c + Vector2(r * 0.8, r * 0.55),
		])
		draw_colored_polygon(pts, col)

	func _draw_heart(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c + Vector2(-r * 0.36, -r * 0.22), r * 0.42, col)
		draw_circle(c + Vector2(r * 0.36, -r * 0.22), r * 0.42, col)
		var tri := PackedVector2Array([c + Vector2(-r * 0.76, -r * 0.08), c + Vector2(r * 0.76, -r * 0.08), c + Vector2(0, r * 0.82)])
		draw_colored_polygon(tri, col)

	func _draw_star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var ang := -PI * 0.5 + float(i) * PI / 5.0
			var rad := r if i % 2 == 0 else r * 0.42
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, col)

	func _draw_coin(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c, r, col)
		draw_arc(c, r * 0.72, 0.0, TAU, 20, col.darkened(0.35), 2.0, true)

	func _draw_echo_halo(c: Vector2, r: float, col: Color) -> void:
		draw_arc(c, r, -PI * 0.85, -PI * 0.15, 16, col.lightened(0.45), 2.0, true)
		draw_arc(c, r, PI * 0.15, PI * 0.85, 16, col.lightened(0.45), 2.0, true)
