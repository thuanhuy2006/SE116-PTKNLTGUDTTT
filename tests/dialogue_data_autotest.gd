extends SceneTree

## Kiểm dữ liệu lời thoại (data/dialogue/*.json) khớp với game: người nói có khai báo, trigger trỏ tới đoạn có thật,
## node / scene / class quái / chuỗi HUD được nhắc tới đều tồn tại, {mã nút} có trong bảng, câu không quá dài.
## Chạy: godot --headless --path . --script res://tests/dialogue_data_autotest.gd

const DIR := "res://data/dialogue/"
const PAGE_MAX := 170      # khung thoại: ~3 dòng
const TOAST_MAX := 85
## thư mục có thể phát dòng HUD / bia đá (tìm chuỗi "match")
const SOURCES := ["res://components", "res://levels", "res://entities", "res://scripts", "res://autoload", "res://ui"]
var _fails := 0
var _src := ""
var _classes := {}


func check(n: String, ok: bool, extra := "") -> void:
	if not ok:
		_fails += 1
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])


func _initialize() -> void:
	_run.call_deferred()


func _collect(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			_src += FileAccess.get_file_as_string(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_collect(dir + "/" + d)


func _run() -> void:
	var dm := root.get_node("DialogueManager")
	var speakers: Dictionary = dm.get("speakers")
	var keys: Dictionary = (dm.get_script() as Script).get_script_constant_map()["KEY_NAMES"]
	for d: String in SOURCES:
		_collect(d)
	for c in ProjectSettings.get_global_class_list():
		_classes[str(c["class"])] = true
	for sid: String in speakers:
		for k: String in ["portrait", "model"]:
			var p := str((speakers[sid] as Dictionary).get(k, ""))
			if p != "":
				check("speaker_%s_%s" % [sid, k], ResourceLoader.exists(p), p)
	for f in DirAccess.get_files_at(DIR):
		if f == "speakers.json" or not f.ends_with(".json"):
			continue
		_check_map(f.get_basename(), speakers, keys)
	print("DIALOGUE DATA: %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails > 0 else 0)


func _check_map(map: String, speakers: Dictionary, keys: Dictionary) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + map + ".json"))
	check(map + "_json", data is Dictionary)
	if not data is Dictionary:
		return
	var lines: Dictionary = data["lines"]
	var bad: Array[String] = []
	var re := RegEx.create_from_string("\\{(\\w+)\\}")
	for id: String in lines:
		var e: Dictionary = lines[id]
		var total := 0
		if str(e["mode"]) == "guide":
			if not (load("res://ui/tutorial/tutorial_overlay.gd") as Script).get_script_constant_map()["STEPS"].has(e.get("press", "")):
				bad.append("%s: bước %s" % [id, e.get("press", "")])
		for pg: Array in (e["pages"] as Array) + (e.get("touch", []) as Array):
			if not speakers.has(pg[0]) and not (pg[0] == "guide" and str(e["mode"]) == "guide"):
				bad.append("%s: người nói %s" % [id, pg[0]])
			for m in re.search_all(str(pg[1])):
				if not keys.has(m.get_string(1)):
					bad.append("%s: mã nút {%s}" % [id, m.get_string(1)])
			var text := str(pg[1]).replace("[b]", "").replace("[/b]", "")
			for k: String in keys:
				text = text.replace("{%s}" % k, str(keys[k][1]))
			total += text.length()
			if str(e["mode"]) == "play" and text.length() > PAGE_MAX:
				bad.append("%s: trang dài %d" % [id, text.length()])
		if str(e["mode"]) == "toast" and total > TOAST_MAX and map in ["swamp", "mountain"]:
			bad.append("%s: lời nhắc dài %d" % [id, total])
	check(map + "_lines", bad.is_empty(), str(bad))
	bad.clear()
	var scenes := {}
	var used := {}
	for tr: Dictionary in data["triggers"]:
		var id := str(tr["id"])
		used[id] = true
		if not lines.has(id):
			bad.append("%s: không có đoạn thoại" % id)
		if tr.has("scene") and not FileAccess.file_exists("res://levels/%s/%s" % [map, tr["scene"]]):
			bad.append("%s: không có scene %s" % [id, tr["scene"]])
		match str(tr["on"]):
			"near":
				if tr.has("node"):
					var sc := str(tr["scene"])
					if not scenes.has(sc):
						scenes[sc] = _paths(load("res://levels/%s/%s" % [map, sc]))
					if not (scenes[sc] as Dictionary).has(str(tr["node"])):
						bad.append("%s: không có node %s" % [id, tr["node"]])
			"enemy":
				if not _classes.has(str(tr["class"])):
					bad.append("%s: không có class %s" % [id, tr["class"]])
			"after":
				if not lines.has(str(tr["match"])):
					bad.append("%s: không có đoạn %s" % [id, tr["match"]])
			"flash", "hint":
				if not _in_source(str(tr["match"])):
					bad.append("%s: game không phát dòng '%s'" % [id, tr["match"]])
	if map in ["swamp", "mountain"]:
		check(map + "_triggers", bad.is_empty(), str(bad))
		# đoạn không có trigger phải được gọi từ code / scene
		var orphan: Array[String] = []
		for id: String in lines:
			if not used.has(id) and not _src.contains("\"%s\"" % id):
				orphan.append(id)
		check(map + "_no_orphans", orphan.is_empty(), str(orphan))
	elif not bad.is_empty():
		print("NOTE %s (map cũ): %s" % [map, bad])


## Chuỗi gốc có thể chứa số điền lúc chạy ("Ấn Ký %d / 3 …") → so cả dạng đã thay số bằng %d
func _in_source(m: String) -> bool:
	if _src.contains(m):
		return true
	var first := RegEx.create_from_string("\\d+").sub(m, "%d")
	var all := RegEx.create_from_string("\\d+").sub(m, "%d", true)
	var name := m.replace("Nhận được ", "")
	return _src.contains(first) or _src.contains(all) or (m.begins_with("Nhận được ") and _src.contains("\"%s\"" % name))


## Đường dẫn mọi node trong scene (không dựng scene)
func _paths(ps: PackedScene) -> Dictionary:
	var out := {}
	var st := ps.get_state()
	for i in st.get_node_count():
		out[str(st.get_node_path(i)).trim_prefix("./")] = true
	return out
