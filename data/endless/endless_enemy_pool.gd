extends Resource

## Bể quái Chế độ Vô Tận (TICKET-03): danh sách loại quái EndlessWaveDirector được phép gọi ra.
## Mỗi phần tử: {id, script, tier, region, weight, gold}
## - tier: 0 quái nhỏ, 1 quái trung / nặng, 2 Tinh Anh (X-4 bắt buộc ≥ 1 con).
## - region: "forest" / "desert" / "swamp" / "mountain" – tông Giai đoạn (xoay vòng 4 vùng) ưu tiên quái cùng vùng.
## - props (tùy chọn): {tên thuộc tính: giá trị} đặt lên quái trước khi vào cây (vd {"always_up": true}).
## - gold: Vàng rơi khi hạ (quái nhỏ 1 → 2 từ GĐ 3; trung 3; Tinh Anh 7) – xem EndlessRules.enemy_gold().
## Thêm quái Đầm lầy / Núi đá sau này: thêm 1 phần tử vào `entries` của data/endless/enemy_pool.tres.
## `summons`: quái do quái khác gọi ra (ấu trùng, hồn bão…) – chỉ để tính Vàng, không tự gọi ra đợt.

const TIER_SMALL := 0
const TIER_MEDIUM := 1
const TIER_ELITE := 2

@export var entries: Array[Dictionary] = []
@export var summons: Array[Dictionary] = []


func ids() -> Array[String]:
	var out: Array[String] = []
	for e in entries:
		out.append(String(e.get("id", "")))
	return out


func entry(id: String) -> Dictionary:
	for e in entries:
		if String(e.get("id", "")) == id:
			return e
	for e in summons:
		if String(e.get("id", "")) == id:
			return e
	return {}


## Phần tử theo tên file script (rabbit, desert_scarab…) – nhận diện quái bất kỳ (kể cả quái gọi ra).
func entry_for_script(script_path: String) -> Dictionary:
	var file := script_path.get_file().get_basename()
	for list in [entries, summons]:
		for e in list:
			if String(e.get("script", "")).get_file().get_basename() == file:
				return e
	return {}


func of_tier(tier: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in entries:
		if int(e.get("tier", 0)) == tier:
			out.append(e)
	return out


## Rút ngẫu nhiên theo trọng số trong `candidates`; `region_bias` (0..1) ưu tiên quái vùng `region`.
static func pick_weighted(candidates: Array[Dictionary], rng: RandomNumberGenerator, region: String = "",
		region_bias: float = 0.0) -> Dictionary:
	if candidates.is_empty():
		return {}
	var total := 0.0
	var weights: Array[float] = []
	for e in candidates:
		var w := float(e.get("weight", 1.0))
		if region != "" and region_bias > 0.0:
			w *= (1.0 + region_bias) if String(e.get("region", "")) == region else (1.0 - region_bias)
		w = maxf(w, 0.001)
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in candidates.size():
		r -= weights[i]
		if r <= 0.0:
			return candidates[i]
	return candidates[candidates.size() - 1]
