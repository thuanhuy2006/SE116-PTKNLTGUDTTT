class_name LevelSelect
extends Control

## Bản đồ thế giới (GDD 8.1, 8.3) - bản rút gọn: các map trong GameManager.LEVELS (Rừng rậm, Sa mạc, Đầm lầy, Núi) xếp thành một hàng 4 ô.
## Host luồng của màn chọn màn: đọc tiến trình từ GameManager, đẩy trạng thái vào từng ô,
## nối tín hiệu của ô và nút về màn hình tiêu đề.
## Scene tác giả lưới "Preview" để mở trong editor thấy bố cục; _ready xoá lưới đó rồi dựng
## lại đúng một ô cho mỗi GameManager.LEVELS. Đây là ngoại lệ dựng cây duy nhất của menu,
## ghi ở ADR 0006; không component nào được dựng control.
## Ô đã mở: bấm để vào màn, ghi trạng thái khu vực "Bị chiếm" / "Đã hồi sinh".
## Ô khóa: mờ, có ổ khóa, không nhận focus. Màn chưa làm: báo "sắp ra mắt".

const TILE_SCENE := preload("res://ui/level_select/level_tile.tscn")
const NOTICE_SECONDS := 2.5

## Chuỗi trạng thái khu vực do host sở hữu và đẩy xuống LevelTile (ADR 0006).
const LOCKED_TEXT := "Chưa mở khóa"
const OCCUPIED_TEXT := "Bị chiếm"
const RESURRECTED_TEXT := "Đã hồi sinh"

## Ảnh minh họa 4 vùng đất tương ứng với GameManager.LEVELS.
const BIOME_THUMBS: Array[Texture2D] = [
	preload("res://assets/ui/level_select/thumb_forest.webp"),
	preload("res://assets/ui/level_select/thumb_desert.webp"),
	preload("res://assets/ui/level_select/thumb_swamp.webp"),
	preload("res://assets/ui/level_select/thumb_mountain.webp"),
]

## Các ô runtime, đúng thứ tự GameManager.LEVELS.
var tiles: Array[LevelTile] = []
@onready var back_button: TexturedActionButton = $BackButton
@onready var notice: MenuNotice = $Notice

@onready var _grid: GridContainer = $Center/Grid


func _ready() -> void:
	_build_tiles()
	back_button.pressed.connect(GameManager.go_to_title)
	GameManager.progress_changed.connect(_refresh)
	_refresh()
	tiles[_last_unlocked()].grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		GameManager.go_to_title()


## Xoá lưới Preview do scene tác giả rồi dựng một LevelTile cho mỗi màn trong LEVELS.
func _build_tiles() -> void:
	for child in _grid.get_children():
		child.free()
	tiles.clear()
	for i in GameManager.LEVELS.size():
		var tile: LevelTile = TILE_SCENE.instantiate()
		tile.name = "Tile%d" % (i + 1)
		tile.level_index = i
		_grid.add_child(tile)
		tile.pressed.connect(_on_tile_pressed.bind(i))
		tiles.append(tile)


func _refresh() -> void:
	for i in tiles.size():
		var data: Dictionary = GameManager.LEVELS[i]
		var unlocked := GameManager.is_level_unlocked(i)
		var completed := GameManager.is_level_completed(i)
		var status_text := RESURRECTED_TEXT if completed else OCCUPIED_TEXT
		tiles[i].set_level(data["code"], data["name"])
		if i < BIOME_THUMBS.size():
			tiles[i].set_thumbnail(BIOME_THUMBS[i])
		tiles[i].set_state(unlocked, completed, status_text, LOCKED_TEXT)
		tiles[i].disabled = not unlocked
		tiles[i].focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE


func _on_tile_pressed(index: int) -> void:
	if not GameManager.is_level_unlocked(index):
		return
	if GameManager.start_level(index):
		return
	notice.set_message("Màn %s – %s: sắp ra mắt!" % [GameManager.LEVELS[index]["code"],
			GameManager.LEVELS[index]["name"]], NOTICE_SECONDS)


func _last_unlocked() -> int:
	return clampi(GameManager.unlocked_count - 1, 0, tiles.size() - 1)
