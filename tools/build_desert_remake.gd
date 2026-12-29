@tool
extends EditorScript
## File → Run: dựng lại scene chơi thử map Sa mạc làm lại (GHI ĐÈ levels/desert/desert_remake*.{tscn,res,scn}).
func _run() -> void:
	var e: Error = load("res://tools/desert_remake_builder.gd").new().build()
	print("Dựng desert_remake: ", error_string(e))
