extends SceneTree
## Dựng sẵn dữ liệu va chạm vuông đã chia spacing (`collision_size`, `collision_heights`) cho các file ForestTerrainData
## để lúc vào màn không phải đệm NaN và chạy vòng lặp hàng trăm nghìn phần tử trong GDScript.
## Chạy headless: godot --headless --path . --script res://tools/build_terrain_collision.gd

const TERRAIN_PATHS := [
	"res://levels/forest/forest_v2_terrain.res",
	"res://levels/forest/forest_boss_terrain.res",
	"res://levels/desert/desert_terrain.res",
	"res://levels/swamp/swamp_terrain.res",
	"res://levels/mountain/mountain_region_terrain.res",
	"res://levels/mountain/mountain_caves_terrain.res",
]

func _initialize() -> void:
	for p: String in TERRAIN_PATHS:
		var data := load(p) as ForestTerrainData
		if data == null or data.width < 2 or data.depth < 2:
			print("  bỏ qua ", p)
			continue
		var w := data.width
		var d := data.depth
		var n := maxi(w, d)
		var hs := PackedFloat32Array()
		if w == d:
			hs = data.heights.duplicate()
		else:
			var pad_row := PackedFloat32Array()
			pad_row.resize(n - w)
			pad_row.fill(NAN)
			for j in d:
				hs.append_array(data.heights.slice(j * w, j * w + w))
				if n > w:
					hs.append_array(pad_row)
			if n > d:
				var tail := PackedFloat32Array()
				tail.resize((n - d) * n)
				tail.fill(NAN)
				hs.append_array(tail)
		var inv := 1.0 / data.spacing
		for k in hs.size():
			hs[k] *= inv
		data.collision_size = n
		data.collision_heights = hs
		var err := ResourceSaver.save(data, p, ResourceSaver.FLAG_COMPRESS)
		print("  %s → %dx%d (%s)" % [p.get_file(), n, n, "OK" if err == OK else "LỖI %d" % err])
	quit()
