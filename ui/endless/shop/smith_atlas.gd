extends RefCounted

## Hình vẽ sẵn của Quầy Bác Thợ Rèn – SINH BỞI tools/build_smith_shop_atlas.py, đừng sửa tay.
## Mọi hình nằm chung một ảnh nên cả quầy gộp được lần vẽ. Kích thước tính theo hình phác 1600 x 900.

const NineSlice := preload("res://ui/endless/shop/nine_slice_box.gd")
const TEX := preload("res://assets/ui/endless/smith/smith_atlas.webp")
const SCALE := 1.25
## tên → [x, y, rộng, cao (điểm ảnh), phần tràn ra ngoài khung (đơn vị hình phác)]
const CELLS := {
	&"awning": [1273, 1018, 200, 130, 0],
	&"badge": [186, 1455, 48, 48, 2],
	&"bar": [1032, 1455, 75, 16, 0],
	&"bar_fill": [1110, 1455, 75, 11, 0],
	&"bench": [359, 1018, 225, 145, 20],
	&"btn_close": [1466, 1344, 78, 78, 8],
	&"btn_gold": [3, 1344, 178, 108, 16],
	&"btn_grey": [184, 1344, 178, 108, 16],
	&"btn_red": [1604, 1211, 178, 108, 16],
	&"btn_round": [944, 1344, 88, 88, 8],
	&"btn_start": [1088, 406, 458, 232, 18],
	&"btn_start_off": [1549, 406, 458, 232, 18],
	&"btn_teal": [1785, 1211, 178, 108, 16],
	&"bubble": [560, 1344, 125, 100, 10],
	&"card0": [1006, 3, 275, 388, 24],
	&"card1": [1284, 3, 275, 388, 24],
	&"card2": [1562, 3, 275, 388, 24],
	&"card3": [3, 406, 275, 388, 24],
	&"card_glow": [1707, 797, 198, 198, 34],
	&"chip": [1819, 1344, 92, 60, 2],
	&"close": [924, 1455, 30, 30, 1],
	&"coin": [851, 1455, 35, 35, 1],
	&"core": [1211, 1344, 82, 82, 11],
	&"core_off": [1296, 1344, 82, 82, 11],
	&"counter": [3, 3, 1000, 400, 0],
	&"dash": [1188, 1455, 295, 2, 0],
	&"echo_fan": [437, 797, 210, 210, 22],
	&"echo_glow": [281, 406, 298, 298, 34],
	&"echo_guardian": [650, 797, 210, 210, 22],
	&"echo_gun": [863, 797, 210, 210, 22],
	&"echo_hammer": [1076, 797, 210, 210, 22],
	&"echo_none": [1489, 1211, 112, 112, 1],
	&"echo_ring": [1381, 1344, 82, 82, 2],
	&"echo_striker": [1289, 797, 210, 210, 22],
	&"echo_sword": [224, 797, 210, 210, 22],
	&"flame": [237, 1455, 40, 45, 1],
	&"foxy": [196, 1018, 160, 160, 14],
	&"frame_glow": [582, 406, 260, 260, 34],
	&"gem0": [1935, 1344, 58, 58, 14],
	&"gem1": [3, 1455, 58, 58, 14],
	&"gem2": [64, 1455, 58, 58, 14],
	&"gem3": [125, 1455, 58, 58, 14],
	&"link": [365, 1344, 192, 105, 2],
	&"lock_off": [810, 1455, 38, 38, 1],
	&"lock_on": [769, 1455, 38, 38, 1],
	&"next": [1007, 1455, 22, 18, 1],
	&"odds": [789, 1344, 152, 92, 1],
	&"paper": [845, 406, 240, 240, 26],
	&"plus": [889, 1455, 32, 32, 1],
	&"price": [1035, 1344, 85, 85, 10],
	&"price_off": [1123, 1344, 85, 85, 10],
	&"refresh": [642, 1455, 40, 40, 1],
	&"ring2": [1502, 797, 202, 202, 36],
	&"ring3": [3, 797, 218, 218, 42],
	&"row_hi": [280, 1455, 75, 42, 0],
	&"row_hit": [358, 1455, 75, 42, 0],
	&"sign_off": [930, 1018, 340, 135, 22],
	&"sign_on": [587, 1018, 340, 135, 22],
	&"slot": [1547, 1344, 65, 65, 1],
	&"slot_bag": [1615, 1344, 65, 65, 1],
	&"slot_empty": [1683, 1344, 65, 65, 1],
	&"slot_hi": [688, 1344, 98, 98, 14],
	&"slot_warn": [1751, 1344, 65, 65, 1],
	&"smith": [3, 1018, 190, 190, 14],
	&"star": [957, 1455, 22, 22, 1],
	&"star_off": [982, 1455, 22, 22, 1],
	&"strap": [1914, 1344, 18, 60, 3],
	&"swap": [685, 1455, 40, 40, 1],
	&"tag_blue": [539, 1455, 100, 42, 0],
	&"tag_gold": [436, 1455, 100, 42, 0],
	&"tails0": [151, 1211, 220, 128, 3],
	&"tails1": [374, 1211, 220, 128, 3],
	&"tails2": [597, 1211, 220, 128, 3],
	&"tails3": [820, 1211, 220, 128, 3],
	&"tails4": [1043, 1211, 220, 128, 3],
	&"tails5": [1266, 1211, 220, 128, 3],
	&"thumb0": [1476, 1018, 145, 130, 0],
	&"thumb1": [1624, 1018, 145, 130, 0],
	&"thumb2": [1772, 1018, 145, 130, 0],
	&"thumb3": [3, 1211, 145, 130, 0],
	&"up": [728, 1455, 38, 38, 1],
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
