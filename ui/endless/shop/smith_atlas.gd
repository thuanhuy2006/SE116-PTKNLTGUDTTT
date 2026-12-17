extends RefCounted

## Hình vẽ sẵn của Quầy Bác Thợ Rèn – SINH BỞI tools/build_smith_shop_atlas.py, đừng sửa tay.
## Mọi hình nằm chung một ảnh nên cả quầy gộp được lần vẽ. Kích thước tính theo hình phác 1600 x 900.

const NineSlice := preload("res://ui/endless/shop/nine_slice_box.gd")
const TEX := preload("res://assets/ui/endless/smith/smith_atlas.webp")
const SCALE := 1.25
## tên → [x, y, rộng, cao (điểm ảnh), phần tràn ra ngoài khung (đơn vị hình phác)]
const CELLS := {
	&"awning": [917, 1010, 200, 130, 0],
	&"badge": [1817, 1289, 48, 48, 2],
	&"bar": [718, 1397, 75, 16, 0],
	&"bar_fill": [796, 1397, 75, 11, 0],
	&"bench": [3, 1010, 225, 145, 20],
	&"btn_close": [1104, 1289, 78, 78, 8],
	&"btn_gold": [1595, 1158, 178, 108, 16],
	&"btn_grey": [1776, 1158, 178, 108, 16],
	&"btn_red": [1233, 1158, 178, 108, 16],
	&"btn_round": [582, 1289, 88, 88, 8],
	&"btn_start": [1088, 406, 458, 232, 18],
	&"btn_start_off": [1549, 406, 458, 232, 18],
	&"btn_teal": [1414, 1158, 178, 108, 16],
	&"bubble": [198, 1289, 125, 100, 10],
	&"card0": [1006, 3, 275, 388, 24],
	&"card1": [1284, 3, 275, 388, 24],
	&"card2": [1562, 3, 275, 388, 24],
	&"card3": [3, 406, 275, 388, 24],
	&"card_glow": [1281, 797, 198, 198, 34],
	&"card_merge": [1675, 797, 172, 172, 24],
	&"chip": [1457, 1289, 92, 60, 2],
	&"close": [610, 1397, 30, 30, 1],
	&"coin": [537, 1397, 35, 35, 1],
	&"core": [849, 1289, 82, 82, 11],
	&"core_off": [934, 1289, 82, 82, 11],
	&"counter": [3, 3, 1000, 400, 0],
	&"dash": [874, 1397, 295, 2, 0],
	&"echo_fan": [216, 797, 210, 210, 22],
	&"echo_glow": [281, 406, 298, 298, 34],
	&"echo_guardian": [429, 797, 210, 210, 22],
	&"echo_gun": [642, 797, 210, 210, 22],
	&"echo_hammer": [855, 797, 210, 210, 22],
	&"echo_none": [1118, 1158, 112, 112, 1],
	&"echo_ring": [1019, 1289, 82, 82, 2],
	&"echo_striker": [1068, 797, 210, 210, 22],
	&"echo_sword": [3, 797, 210, 210, 22],
	&"flame": [1868, 1289, 40, 45, 1],
	&"foxy": [1850, 797, 160, 160, 14],
	&"frame_glow": [582, 406, 260, 260, 34],
	&"gem0": [1573, 1289, 58, 58, 14],
	&"gem1": [1634, 1289, 58, 58, 14],
	&"gem2": [1695, 1289, 58, 58, 14],
	&"gem3": [1756, 1289, 58, 58, 14],
	&"link": [3, 1289, 192, 105, 2],
	&"lock_off": [496, 1397, 38, 38, 1],
	&"lock_on": [455, 1397, 38, 38, 1],
	&"merge": [414, 1397, 38, 38, 1],
	&"next": [693, 1397, 22, 18, 1],
	&"odds": [427, 1289, 152, 92, 1],
	&"paper": [845, 406, 240, 240, 26],
	&"plus": [575, 1397, 32, 32, 1],
	&"price": [673, 1289, 85, 85, 10],
	&"price_off": [761, 1289, 85, 85, 10],
	&"refresh": [287, 1397, 40, 40, 1],
	&"row_hi": [1911, 1289, 75, 42, 0],
	&"row_hit": [3, 1397, 75, 42, 0],
	&"sign_off": [574, 1010, 340, 135, 22],
	&"sign_on": [231, 1010, 340, 135, 22],
	&"slot": [1185, 1289, 65, 65, 1],
	&"slot_bag": [1253, 1289, 65, 65, 1],
	&"slot_empty": [1321, 1289, 65, 65, 1],
	&"slot_hi": [326, 1289, 98, 98, 14],
	&"slot_warn": [1389, 1289, 65, 65, 1],
	&"smith": [1482, 797, 190, 190, 14],
	&"star": [643, 1397, 22, 22, 1],
	&"star_off": [668, 1397, 22, 22, 1],
	&"strap": [1552, 1289, 18, 60, 3],
	&"swap": [330, 1397, 40, 40, 1],
	&"tag_blue": [184, 1397, 100, 42, 0],
	&"tag_gold": [81, 1397, 100, 42, 0],
	&"tails0": [1712, 1010, 220, 128, 3],
	&"tails1": [3, 1158, 220, 128, 3],
	&"tails2": [226, 1158, 220, 128, 3],
	&"tails3": [449, 1158, 220, 128, 3],
	&"tails4": [672, 1158, 220, 128, 3],
	&"tails5": [895, 1158, 220, 128, 3],
	&"thumb0": [1120, 1010, 145, 130, 0],
	&"thumb1": [1268, 1010, 145, 130, 0],
	&"thumb2": [1416, 1010, 145, 130, 0],
	&"thumb3": [1564, 1010, 145, 130, 0],
	&"up": [373, 1397, 38, 38, 1],
}

static var _tex: Dictionary = {}


static func has(id: StringName) -> bool:
	return CELLS.has(id)


## Phần bóng / quầng tràn ra ngoài khung (đơn vị hình phác).
static func spill(id: StringName) -> float:
	return float(CELLS[id][4])


static func tex(id: StringName) -> AtlasTexture:
	if not _tex.has(id):
		var c: Array = CELLS[id]
		var t := AtlasTexture.new()
		t.atlas = TEX
		t.region = Rect2(c[0], c[1], c[2], c[3])
		_tex[id] = t
	return _tex[id]


## Khung co giãn 9 mảnh: `corner` = phần góc giữ nguyên (đơn vị hình phác), `k` = tỉ lệ hình phác → màn hình.
static func box(id: StringName, corner: float, k: float, tint: Color = Color.WHITE) -> StyleBox:
	var c: Array = CELLS[id]
	var s := NineSlice.new()
	s.texture = TEX
	s.region = Rect2(c[0], c[1], c[2], c[3])
	s.margin = (corner + spill(id)) * SCALE
	s.spill = spill(id) * k
	s.scale = k / SCALE
	s.tint = tint
	s.set_content_margin_all(0.0)
	return s
