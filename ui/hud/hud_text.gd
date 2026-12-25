extends RefCounted

## Kiểu chữ chung cho mọi chữ hiện lên lúc đánh (số sát thương, chữ nổi, tiêu đề, cảnh báo, thẻ thông báo).
## `const HudText := preload("res://ui/hud/hud_text.gd")`

const INK := Color(0.11, 0.05, 0.03)
const CREAM := Color(1.0, 0.95, 0.82)
const BAND := preload("res://assets/ui/hud/band.png")
const BAND_GOLD := preload("res://assets/ui/hud/band_gold.png")
const BASE := preload("res://assets/fonts/philosopher_bold.ttf")

static var _heavy: FontVariation
static var _slant: FontVariation


## Chữ tiêu đề đậm
static func heavy() -> Font:
	if _heavy == null:
		_heavy = FontVariation.new()
		_heavy.base_font = BASE
		_heavy.variation_embolden = 0.55
	return _heavy


## Chữ đậm hơi nghiêng – số sát thương, chữ nổi
static func slant() -> Font:
	if _slant == null:
		_slant = FontVariation.new()
		_slant.base_font = BASE
		_slant.variation_embolden = 0.7
		_slant.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.16, 1.0), Vector2.ZERO)
	return _slant


## Dải tối mờ hai đầu sau chữ
static func band(gold: bool, side: float, top: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = BAND_GOLD if gold else BAND
	sb.content_margin_left = side
	sb.content_margin_right = side
	sb.content_margin_top = top
	sb.content_margin_bottom = top
	return sb
