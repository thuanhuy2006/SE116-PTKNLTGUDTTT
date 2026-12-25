class_name MothArena
extends Node3D

## Trận miniboss Bướm đêm ở Hồ Trăng (map Rừng đêm) – luật của trận, thân bướm ở `NightMoth`, bóng ở `MothShade`.
##   ÁNH SÁNG LÀ VŨ KHÍ: thắp xong một ngọn đèn thì ánh sáng bùng ra – bướm ở gần lóa mắt rơi xuống, bóng ôm đèn đó cháy.
##   Đủ 4 ĐÈN SÁNG thì trăng rọi (`hold_time` giây, dừng đếm khi có đèn đang bị ôm) → bướm lóa lâu hơn.
##   BÓNG TỐI LÀ NGUY HIỂM: bướm ôm đèn nào đèn đó chắc chắn tắt. Dập xong nó bỏ CÁI BÓNG lại giữ đèn đó
##   (`MothShade`, pha thường luôn chỉ có một): còn bóng thì đèn không thắp được, phá bóng thì bướm khựng. Bóng còn một việc nữa: Foxy trú trong
##   vùng đèn quá `siege_after` giây thì bóng tới rìa sáng bắn vào (`siege_shot_after`) – ánh sáng là chỗ nạp, không phải chỗ trốn.
##   Thắp đèn = đứng cạnh `lamp_time` giây, ánh sáng của Foxy vẫn tàn; bướm vẫn quạt phấn: né ra khỏi vòng / bị hất ra thì phần đã thắp tụt dần chứ không mất, quay lại thắp tiếp. Đèn vừa tắt thắp lại được ngay.
##   Mở màn: 4 đèn sáng sẵn, bướm sà xuống dập đèn phía bắc. Bướm vùng dậy sau trăng rọi → gió cánh thổi tắt 2 đèn xa Foxy nhất.
##   50% máu – PHA SƯƠNG (một lần, điểm nhấn của trận): dập còn `fog_lit` 1 đèn, bướm biến mất, sương tràn kín sân; chỉ thấy quanh Foxy
##   (theo số đom đóm) và quanh đèn sáng. Phải thắp lại 3 đèn = 3 CHẶNG, ở mỗi đèn tắt có một bóng (`MothShade`) ôm chặt – chém
##   một nhát cho nó tan rồi mới thắp được:
##   Bướm ĐÁP TRẢ THEO HÀNH ĐỘNG của Foxy (không theo đồng hồ) nên chơi nhanh cỡ nào cũng gặp đủ đòn – `MothPhantom` trắng bạc, đúng động
##   tác quạt phấn pha 1:
##     sương vừa phủ   quạt 1 sóng lớn · bóng ôm khóa mỗi đèn tắt
##     sáng đèn thứ 2  quạt 2 sóng, hết sóng này mới tới sóng kia
##     sáng đèn thứ 3  (một lần) đáp xuống ôm + dập một đèn khác – chém được – rồi quạt 2 sóng lần lượt từ hai phía
##     thắp lại        quạt 1 sóng; chần chừ thì cứ `phantom_every` giây thêm 1 sóng
##   Thắp xong mỗi đèn thì bướm để yên `calm_time` giây. ĐÈN ĐÃ THẮP LÀ AN TOÀN trước sương, không tự tắt (như mọi đèn trong map) – trừ một lần bướm ôm; chỉ
##   sóng phấn và quả cầu của bóng mới với tới. Đủ 4 đèn → trăng xé sương, quật bướm xuống: mất 25% máu + choáng.
##   MẤT ĐÈN PHẢI THẤY ĐƯỢC (pha 1): mỗi đèn tắt cả sân tối đi một bậc (`dim_by_lit` → `ForestMood.dim`); còn 1 đèn thì sương mỏng bò vào,
##   tim đập; TẮT SẠCH → sương phủ kín như lối sương P3 – P5, bướm thôi ra đòn, lượn quanh chờ. Còn ánh sáng thì vẫn cứu được bằng cách
##   thắp lại một đèn (mũi tên chỉ đèn gần nhất). Hết sáng thì Foxy mất tỉnh táo dần (`FireflySwarm.mind`), tới đỉnh
##   điểm là bướm lao xuống kết liễu – không chữ, không để kéo dài.
## Bốn đèn là bốn trạm nạp, trong sân không có chỗ nạp khác.
## Foxy gục trong trận: KHÔNG về Menu – hồi sinh ngay ở checkpoint trước sân, đầy máu, đầy đom đóm, đánh lại TỪ ĐẦU (bướm đầy máu, không bỏ qua pha nào).
## (Rừng đêm mở lại map là chơi lại từ đầu – `NightLock.fresh_start` – nên trận này phải tự hồi sinh tại chỗ.)

signal fight_started
signal defeated

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const MOTH := preload("res://entities/bosses/forest/night_moth.gd")
const SHADE := preload("res://entities/bosses/forest/moth_shade.gd")
const WAVE := preload("res://entities/bosses/forest/moth_dust_wave.gd")
const PHANTOM := preload("res://entities/bosses/forest/moth_phantom.gd")
const ORB := preload("res://entities/bosses/forest/moth_orb.gd")   # khai ở đây để ShaderWarmup vẽ trước vật liệu
const INK := preload("res://entities/bosses/forest/moth_ink.gd")
const FOG_SHADER := preload("res://assets/shaders/night_fog.gdshader")
const MOON := Color(0.72, 0.82, 1.0)

@export var lamps: Array[NodePath] = []
@export var gates: Array[NodePath] = []
@export var radius := 14.0
@export var trigger_radius := 9.0
@export var hold_time := 6.0
## Giây đứng cạnh đèn để thắp trong trận (bằng ngoài đường): ánh sáng của Foxy vẫn tàn trong lúc thắp
@export var lamp_time := 1.5
## Đèn vừa thắp lại được miễn dập bấy nhiêu giây
@export var relight_grace := 4.0
## Bướm vùng dậy sau trăng rọi: thổi tắt đèn nhưng chừa ít nhất chừng này
@export var keep_lit := 2
## Pha sương bắt đầu với bấy nhiêu đèn sáng
@export var fog_lit := 1
## Pha sương: giây giữa hai lần bướm hiện ra quạt sóng lớn
@export var phantom_every := 8.0
## Foxy đứng trong đèn bấy nhiêu giây thì bóng gần nhất rời đèn tới vây / được gom cầu (+1 giây gom = phát đầu ở giây thứ 3, đủ để hồi phần lớn ánh sáng); ra ngoài quá
## `siege_leave` giây thì nó quay về
@export var siege_after := 0.8
@export var siege_shot_after := 2.0
@export var siege_leave := 1.2
## Đáp trả 2 sóng: sóng trước quét xong và phấn tan hết rồi, nghỉ bấy nhiêu giây mới tới sóng sau (không bao giờ 2 sóng cùng lúc)
@export var second_phantom := 0.8
@export var calm_time := 3.0
## Độ sáng cả sân theo số đèn còn sáng (0..4) ở pha 1; trong pha sương giữ cố định `fog_dim`
@export var dim_by_lit: Array[float] = [0.1, 0.14, 0.27, 0.45, 1.0]
## Đèn vừa tắt: cả sân chớp tối xuống còn bấy nhiêu lần mức mới rồi mới dịu lại; đèn vừa sáng: bừng lên bấy nhiêu lần – mắt nhận ra sự
## THAY ĐỔI dễ hơn là độ sáng (góp ý: tối từ từ thì không ai để ý)
@export var snuff_dip := 0.25
@export var light_pop := 1.5
@export var fog_dim := 0.8
## Độ dày sương khi còn đúng 1 đèn (pha 1)
@export var thin_fog := 0.3
@export var camera_zoom := 1.35
@export var reward_amber := 8

var fighting := false
var done := false
var shade_phase := false
var moon := 0.0
var shades: Array[MothShade] = []
var boss: NightMoth
var _lamps: Array[FireflyLamp] = []
var _gates: Array[MothGate] = []
var _grace := {}
var _player: Node3D
var _seen_intro := false
var _camp_t := 0.0
var _out_t := 0.0
var _sieger: MothShade      # bóng đang được cử đi vây (mỗi lúc một con)
var _phantom_t := 0.0
var _calm := 0.0
var _volley: Array[float] = []   # giây nghỉ trước từng sóng đáp trả (chỉ đếm khi sân đã quang)
var _stole := false
var _stealing := false
var _phantom_side := 1.0
var _beat_t := 0.0
var _ember: MeshInstance3D      # đốm sáng xuyên sương ở ngọn đèn gần nhất lúc tắt sạch mà còn cứu được
var _ember_t := 0.0
var _mood: ForestMood
var _dim := 1.0
var _dim_lit := 4
var _emerging := false
var _dying := false
var _level: Node
var turning := false          # đang diễn cảnh chuyển pha
var _turn_t := 0.0
var _turn_i := 0
var _turn_speed := 1.0
var _turn_seen := false
var _turn_lamps: Array[FireflyLamp] = []
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _pool: MeshInstance3D
var _pool_mat: StandardMaterial3D
var _arrow: GuideArrow
var _flash := 0.0
var _told := {}
var _fog: NightFog


func _ready() -> void:
	add_to_group("arena")
	for p in lamps:
		var l := get_node_or_null(p) as FireflyLamp
		if l:
			_lamps.append(l)
			l.light_time = lamp_time
			l.lit_up.connect(_on_lit.bind(l))
	for p in gates:
		var g := get_node_or_null(p) as MothGate
		if g:
			_gates.append(g)
	_build_moon()
	_build_fog()
	WAVE.prewarm()
	var n: Node = get_parent()
	while n and not (n is Level):
		n = n.get_parent()
	_level = n
	done = SaveManager.is_cleared(self)
	_setup.call_deferred()


func _setup() -> void:
	for l in _lamps:
		l.force_lit()
	if done:
		for g in _gates:
			g.open()
		return
	boss = MOTH.new() as NightMoth
	boss.name = "NightMoth"
	boss.arena = self
	boss.position = Vector3.ZERO
	add_child(boss)
	boss.turned.connect(_begin_turn)
	boss.daze_ended.connect(_gust)
	boss.died.connect(_on_defeated.unbind(1))


func center() -> Vector3:
	return global_position


## Sương pha 2: cùng loại sương với P3–P5 (đèn / đom đóm khoét lỗ), 2 lớp thay vì 3, tắt hẳn khi không dùng
func _build_fog() -> void:
	var c := global_position
	_fog = NightFog.new()
	_fog.name = "ArenaFog"
	_fog.level = 0.0
	_fog.dynamic = true
	_fog.fade_speed = 0.8
	_fog.rect = Vector4(c.x - radius - 5.0, c.z - radius - 5.0, c.x + radius + 5.0, c.z + radius + 9.0)
	_fog.floor_y = c.y
	_fog.solid = 0.45
	_fog.custom_layers = [[2.4, 0.95, 0.0], [5.5, 0.93, 0.37]]
	_fog.fog_color = Color(0.23, 0.23, 0.4)
	_fog.light_tint = Color(1.0, 0.85, 0.55, 0.22)
	_fog.player_radius = 0.0
	add_child(_fog)


func fog_level() -> float:
	return _fog.level if _fog else 0.0


func _set_fog(on: bool) -> void:
	_fog.fade_speed = 0.75 if on else 1.6
	_fog.level = 1.0 if on else 0.0


# =====================================================================
# Đèn
# =====================================================================

func lit_count() -> int:
	var n := 0
	for l in _lamps:
		n += int(l.is_on)
	return n


func all_lit() -> bool:
	return lit_count() == _lamps.size()


func lamp_covering(p: Vector3) -> FireflyLamp:
	for l in _lamps:
		if l.covers(p):
			return l
	return null


func lit_at(p: Vector3) -> bool:
	return lamp_covering(p) != null


## Đèn cho bướm tới dập: đang sáng, hết thời gian miễn dập.
func pick_lamp() -> FireflyLamp:
	var c: Array[FireflyLamp] = []
	for l in _lamps:
		if l.is_on and not l.is_lighting() and float(_grace.get(l, 0.0)) <= 0.0:
			c.append(l)
	if c.is_empty():
		return null
	# gần Foxy nhất: bớt quãng chạy qua chạy lại
	c.sort_custom(func(a: FireflyLamp, b: FireflyLamp) -> bool:
		return a.global_position.distance_squared_to(_ppos()) < b.global_position.distance_squared_to(_ppos()))
	return c[0]


func _on_lit(l: FireflyLamp) -> void:
	if not fighting:
		return
	_grace[l] = relight_grace
	for s in shades.duplicate():
		if s.lamp == l:
			shades.erase(s)
			s.burn()
	_light_burst(l)
	if shade_phase:
		_calm = calm_time
		_answer(l)
	if all_lit():
		Sfx.play(&"bell_chime", -2.0, 0.02, 1.2)


## Pha sương: thắp được đèn nào bướm đáp trả ngay
func _answer(l: FireflyLamp) -> void:
	_phantom_t = phantom_every
	if all_lit() or _stealing:
		return
	if lit_count() == fog_lit + 1 and not _stole:
		_volley = [0.9, second_phantom]
	elif lit_count() == fog_lit + 2 and not _stole:
		_stole = true
		_stealing = true
		_volley.clear()
		# chừa đèn vừa thắp và đèn gần Foxy nhất
		var c: Array[FireflyLamp] = []
		for x in _lamps:
			if x.is_on and x != l:
				c.append(x)
		c.sort_custom(func(a: FireflyLamp, b: FireflyLamp) -> bool:
			return a.global_position.distance_squared_to(_ppos()) < b.global_position.distance_squared_to(_ppos()))
		var pick: FireflyLamp = c[mini(1, c.size() - 1)]
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			if fighting and shade_phase:
				boss.fog_snuff(pick))
	else:
		_volley = [1.0]


## Bướm ôm đèn trong sương xong (đèn đã tắt): bóng hiện ra ôm khóa đèn đó, hai sóng từ hai phía
func fog_snuff_done() -> void:
	_stealing = false
	for l in _lamps:
		if not l.is_on and not _has_shade(l):
			_spawn_shade(l)
	_phantom_t = phantom_every
	_volley = [0.8, second_phantom]


# ---------------------------------------------------------------- cái bóng

## Bướm vừa dập đèn `l` (pha thường): bỏ bóng lại đó. Nó chỉ có một cái bóng – bóng cũ ở đèn khác chảy về trước
func shed_shadow(l: FireflyLamp) -> void:
	if not fighting or shade_phase:
		return
	for s in shades:
		if is_instance_valid(s):
			s.recall()
	shades.clear()
	_spawn_shade(l).reforms = false
	_say_later(0.6, "forest.moth_shadow")


## Vệt đen chảy từ bóng về bướm. `hurts` = bóng bị phá: tới nơi thì bướm khựng. Trong sương bướm ẩn → tan lên trời
func ink_home(from: Vector3, hurts: bool) -> void:
	if boss == null:
		return
	if shade_phase:
		MothInk.flow(self, from, from + Vector3(0, 6.5, -3.0), null, 0.7)
		return
	MothInk.flow(self, from, Vector3.UP * 1.6, boss, 0.55, func() -> void:
		if hurts and fighting and not shade_phase:
			boss.shadow_broken()
			_say_later(1.2, "forest.moth_start"))


## Đèn đang che Foxy (null = ngoài tối)
func _siege_lamp() -> FireflyLamp:
	return lamp_covering(_ppos())


func _update_siege(delta: float) -> void:
	var inside := _siege_lamp() != null
	_camp_t = _camp_t + delta if inside else (_camp_t if _out_t < siege_leave else 0.0)
	_out_t = 0.0 if inside else _out_t + delta
	if _camp_t < siege_after or not _siege_allowed():
		_sieger = null
		return
	if _sieger != null and is_instance_valid(_sieger) and _sieger.is_solid():
		return
	_sieger = null
	for s in shades:
		if is_instance_valid(s) and s.is_solid() and (_sieger == null \
				or s.global_position.distance_squared_to(_ppos()) < _sieger.global_position.distance_squared_to(_ppos())):
			_sieger = s


func _siege_allowed() -> bool:
	if shade_phase:
		return not _emerging
	return boss.mode not in [NightMoth.Mode.INTRO, NightMoth.Mode.ROAR, NightMoth.Mode.VANISH, NightMoth.Mode.EXECUTE, NightMoth.Mode.LOOM, NightMoth.Mode.HIDDEN]


## Bóng hỏi: có phải lượt nó đi vây không
func may_siege(who: MothShade) -> bool:
	return _sieger == who


func besieging() -> bool:
	return _sieger != null and is_instance_valid(_sieger) and _sieger.mode in [MothShade.Mode.GO, MothShade.Mode.SIEGE, MothShade.Mode.CHARGE]


## Chỗ đứng của bóng: rìa vùng đèn Foxy đang trú, phía nó đang tới, không ra ngoài sân
func siege_spot(who: MothShade) -> Vector3:
	var l := _siege_lamp()
	if l == null:
		return who.global_position
	var c := l.global_position
	var d := who.global_position - c
	d.y = 0.0
	var inward := global_position - c
	inward.y = 0.0
	d = d.normalized() if d.length() > 0.1 else inward.normalized()
	var r := l.shelter_radius() + 0.9
	# hướng đó mà lọt ra ngoài sân thì xoay dần về phía tâm sân
	for i in 12:
		var p := c + d * r
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() <= radius - 1.0:
			break
		d = d.slerp(inward.normalized(), 0.25).normalized() if absf(d.dot(inward.normalized())) < 0.99 else inward.normalized()
	return Vector3(c.x + d.x * r, global_position.y, c.z + d.z * r)


## Bóng hỏi: bắn được chưa. Nhường bướm: không bắn lúc bướm đang áp sát / gồng / quạt / đang lóa, lúc sóng phấn đang chạy
func may_shoot() -> bool:
	if _camp_t < siege_shot_after or not lit_at(_ppos()) or shade_attacking():
		return false
	if shade_phase:
		return not _stealing and get_tree().get_first_node_in_group("moth_phantom") == null and not _wave_running()
	return boss.mode not in [NightMoth.Mode.APPROACH, NightMoth.Mode.TELEGRAPH, NightMoth.Mode.FAN, NightMoth.Mode.DAZED, NightMoth.Mode.FLINCH] and not _wave_running()


func _wave_running() -> bool:
	return get_tree().get_nodes_in_group("moth_dust").any(func(w: Node) -> bool: return w is MothDustWave and (w as MothDustWave).running())


## Bóng đang gom quả cầu, hoặc quả cầu đang bay
func shade_attacking() -> bool:
	return shades.any(func(s: MothShade) -> bool: return is_instance_valid(s) and s.mode == MothShade.Mode.CHARGE) \
			or get_tree().get_nodes_in_group("moth_dust").any(func(w: Node) -> bool: return w is MothOrb)


## Ánh sáng bùng ra từ ngọn đèn vừa thắp: bướm ở gần lóa mắt
func _light_burst(l: FireflyLamp) -> void:
	var p := l.global_position
	SUPPORT_FX.burst(self, p + Vector3.UP * 1.4, Color(1.0, 0.85, 0.45), 40, 9.0, 0.35)
	SUPPORT_FX.ground_pulse(self, p + Vector3.UP * 0.1, l.clear_radius + 1.5, Color(1.0, 0.85, 0.5))
	Sfx.play_3d(&"checkpoint", p, 2.0, 0.02, 1.25)
	if not shade_phase and Vector2(boss.global_position.x - p.x, boss.global_position.z - p.z).length() < l.clear_radius + 1.5 \
			and boss.mode not in [NightMoth.Mode.HIDDEN, NightMoth.Mode.GONE]:
		boss.daze(boss.flash_daze, false)


## Foxy trúng sóng phấn / quả cầu của bóng (`light`: đòn nhẹ, không đẩy lùi): mất máu, vùng sáng co lại một phần (không làm đứt việc thắp đèn); `smother` > 0 = bịt mắt bấy nhiêu giây
func foxy_struck(from: Vector3, damage: int, part: float, smother: float, light := false) -> void:
	if _player == null or not fighting:
		return
	var h := _player.get_node_or_null("Health")
	if h == null:
		return
	var before := int(h.get("hp"))
	if light:
		h.set("light_next", true)
	var ha := _player.get_node_or_null("HurtArea3D")
	var dir := _player.global_position - from
	dir.y = 0.0
	if ha and ha.has_method("take_damage"):
		ha.call("take_damage", dir.normalized() if dir.length() > 0.01 else Vector3.BACK, float(damage))
	else:
		h.call("damage", damage, from)
	h.set("light_next", false)
	if int(h.get("hp")) >= before:
		return
	var sw := _swarm()
	if sw:
		sw.dim(part, from + Vector3.UP * 1.2)
		if smother > 0.0:
			sw.smother = smother
	var dn := ForestEnemy.DAMAGE_NUMBERS.of(get_tree())
	if dn:
		dn.call("text", _player.global_position + Vector3.UP * 2.6, "Mất ánh sáng!", NightMoth.DUST, 20)


func _snuff_down_to(n: int) -> void:
	var c: Array[FireflyLamp] = []
	for l in _lamps:
		if l.is_on:
			c.append(l)
	# tắt đèn xa Foxy trước – chừa lại ánh sáng gần chỗ người chơi
	c.sort_custom(func(a: FireflyLamp, b: FireflyLamp) -> bool:
		return a.global_position.distance_squared_to(_ppos()) > b.global_position.distance_squared_to(_ppos()))
	while c.size() > n:
		var l: FireflyLamp = c.pop_front()
		l.threat = 0.0
		l.snuff()
		SUPPORT_FX.burst(self, l.global_position + Vector3.UP * 1.3, NightMoth.EYE_COLOR, 20, 4.0, 0.3)


func _ppos() -> Vector3:
	return _player.global_position if _player else global_position


# =====================================================================
# Diễn biến
# =====================================================================

func _physics_process(delta: float) -> void:
	_animate_moon(delta)
	_update_dim(delta)
	if done or boss == null or _dying:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	var h := _player.get_node_or_null("Health")
	if h == null or int(h.get("hp")) <= 0:
		return
	if not fighting:
		var d := _player.global_position - global_position
		if absf(d.y) < 4.0 and Vector2(d.x, d.z).length() < trigger_radius:
			_start(h)
		return
	for l in _grace:
		_grace[l] = maxf(0.0, float(_grace[l]) - delta)
	if turning:
		_update_turn(delta)
		return
	_update_threat()
	_update_dark(delta)
	_update_siege(delta)
	if shade_phase:
		_update_shades(delta)
	elif boss.mode != NightMoth.Mode.INTRO and boss.stage == 0 and all_lit() and boss.mode not in [NightMoth.Mode.DAZED, NightMoth.Mode.RISE, NightMoth.Mode.ROAR, NightMoth.Mode.VANISH]:
		if boss.mode != NightMoth.Mode.COVER:
			moon = minf(1.0, moon + delta / hold_time)
		if moon >= 1.0:
			_moonfall()
	else:
		moon = maxf(0.0, moon - delta * (0.6 if boss.mode != NightMoth.Mode.DAZED else 0.15))


func _start(h: Node) -> void:
	fighting = true
	shade_phase = false
	_emerging = false
	moon = 0.0
	_grace.clear()
	var sw := _swarm()
	if sw:
		sw.obtain()
	for g in _gates:
		g.close()
	if _level:
		_level.set("death_handled_externally", true)
	if not h.is_connected("died", _on_player_died):
		h.connect("died", _on_player_died)
	for l in _lamps:
		l.force_lit()
	if _player.has_method("set_camera_zoom"):
		_player.call("set_camera_zoom", camera_zoom, 1.0)
	fight_started.emit()
	if _seen_intro:
		boss.begin(null)
		return
	_seen_intro = true
	var target := _lamps[0]
	boss.begin(target)
	CameraFocus.show(self, target.global_position + Vector3(0, 0.5, 1.5), 2.6)


func _say_later(sec: float, id: String) -> void:
	if _told.has(id):
		return
	_told[id] = true
	get_tree().create_timer(sec, false).timeout.connect(func() -> void:
		var dm := get_tree().root.get_node_or_null("DialogueManager")
		if dm and fighting:
			dm.call("start", id, true))


## Trăng rọi: bướm lóa mắt rơi xuống
func _moonfall() -> void:
	moon = 1.0
	_flash = 1.0
	boss.daze()
	Sfx.play(&"thunder_awaken", -5.0, 0.02, 1.4)


## Bướm vùng dậy sau khi lóa: gió cánh thổi tắt 2 đèn
func _gust() -> void:
	moon = 0.0
	if fighting and not shade_phase:
		_snuff_down_to(maxi(keep_lit, lit_count() - 2))
		for l in _lamps:
			_grace[l] = maxf(float(_grace.get(l, 0.0)), 3.0)
		# gió thổi tắt đèn cũng là bướm dập: bóng ở lại ngọn gần Foxy nhất
		var near: FireflyLamp = null
		for l in _lamps:
			if not l.is_on and (near == null or l.global_position.distance_squared_to(_ppos()) < near.global_position.distance_squared_to(_ppos())):
				near = l
		if near and not _has_shade(near):
			shed_shadow(near)


# ---------------------------------------------------------------- pha bóng

## CẢNH CHUYỂN PHA (~3 s, lần đánh lại nhanh gấp `TURN_AGAIN` và không lia camera). Mỗi nhịp cho thấy một nguyên nhân → kết quả, không dồn
## hết vào một khung hình như bản cũ (góp ý 12/2026: không rõ đã sang pha mới): sân dừng lại → bướm bay về giữa sân gầm → xé bóng mình ba lần,
## bóng bay tới đèn nào đèn đó tắt, thân bướm bạc dần → vỗ cánh, sương tràn từ nó ra → tan vào sương. Không có chữ (người dùng bỏ câu nhắc).
const TURN := [[0.0, "fly"], [0.65, "roar"], [1.1, "tear"], [1.45, "tear"], [1.8, "tear"], [2.35, "fog"], [2.75, "vanish"], [3.35, "end"]]
const TURN_AGAIN := 1.8
const TURN_CAM := 0.6

func _begin_turn() -> void:
	turning = true
	_turn_t = 0.0
	_turn_i = 0
	_turn_speed = TURN_AGAIN if _turn_seen else 1.0
	_volley.clear()
	_sieger = null
	moon = 0.0
	_clear_dust()
	for s in shades:
		if is_instance_valid(s):
			s.recall()
	shades.clear()
	if _arrow and is_instance_valid(_arrow):
		_arrow.dismiss()
	_arrow = null
	_update_ember(null)
	# đèn còn lại: ngọn đang sáng gần Foxy nhất (không còn ngọn nào thì ngọn gần nhất được sáng lại)
	var by := _lamps.duplicate()
	by.sort_custom(func(a: FireflyLamp, b: FireflyLamp) -> bool:
		if a.is_on != b.is_on:
			return a.is_on
		return a.global_position.distance_squared_to(_ppos()) < b.global_position.distance_squared_to(_ppos()))
	var keep: FireflyLamp = by.pop_front()
	keep.threat = 0.0
	if not keep.is_on:
		keep.force_lit()
	_turn_lamps.assign(by)
	if _player.has_method("trigger_hitstop"):
		_player.call("trigger_hitstop", 0.3, 0.15)
	Sfx.play(&"armor_break", -1.0, 0.02, 0.6)


func _update_turn(delta: float) -> void:
	var sw := _swarm()
	if sw:
		sw.frozen = true
	var h := _player.get_node_or_null("Health")
	if h and h.has_method("grant_quiet_immunity"):
		h.call("grant_quiet_immunity", 0.6)
	# chiêu R đang diễn (camera, cắt cảnh riêng): chờ xong
	var f: Variant = _player.get("fsm")
	if _turn_i == 0 and f != null and f.current_state != null and String(f.current_state.name).to_lower() == "ultimate":
		return
	if _turn_i == 0 and not _turn_seen and _player.has_method("focus_camera_on"):
		_player.call("focus_camera_on", center() + Vector3(0, 0, 0.5), 2.3, Callable(), TURN_CAM)
	_turn_t += delta * _turn_speed
	while _turn_i < TURN.size() and _turn_t >= float(TURN[_turn_i][0]):
		_turn_beat(String(TURN[_turn_i][1]))
		_turn_i += 1


func _turn_beat(what: String) -> void:
	match what:
		"fly":
			boss.turn_fly(0.6 / _turn_speed)
		"roar":
			boss.turn_roar()
		"tear":
			var left := _turn_lamps.size()
			if left == 0:
				return
			boss.turn_tear([1.0, 0.45, 0.16][mini(left, 3) - 1])      # bạc dần: 1/6 → gần nửa → trắng hẳn
			_tear_to(_turn_lamps.pop_front())
		"fog":
			while not _turn_lamps.is_empty():
				_tear_to(_turn_lamps.pop_front())
			boss.turn_fog()
			_fog.spill(boss.global_position, 0.95 / _turn_speed)
			_start_shades()
		"vanish":
			boss.turn_vanish()
		"end":
			_end_turn()


## Một mảnh bóng bay tới đèn: tới nơi thì đèn đó tắt
func _tear_to(l: FireflyLamp) -> void:
	_spawn_shade(l, 0.42 / _turn_speed, func() -> void:
		if l.is_on:
			l.threat = 0.0
			l.snuff()
		SUPPORT_FX.burst(self, l.global_position + Vector3.UP * 1.3, NightMoth.EYE_COLOR, 24, 4.5, 0.3)
		Sfx.play_3d(&"stamina_empty", l.global_position, 3.0, 0.03, 0.7))


func _end_turn() -> void:
	turning = false
	_turn_seen = true
	var sw := _swarm()
	if sw:
		sw.frozen = false


func _start_shades() -> void:
	shade_phase = true
	_emerging = false
	_camp_t = 0.0
	_calm = 1.4   # Foxy điều khiển lại được một chút rồi mới tới sóng đầu
	_phantom_t = phantom_every
	_volley = [1.4]
	_stole = false
	_stealing = false
	moon = 0.0
	_sieger = null


func _has_shade(l: FireflyLamp) -> bool:
	return shades.any(func(s: MothShade) -> bool: return is_instance_valid(s) and s.lamp == l)


func _spawn_shade(l: FireflyLamp, sec := 0.0, on_land := Callable()) -> MothShade:
	var s := SHADE.new() as MothShade
	s.name = "MothShade"
	s.arena = self
	add_child(s, true)
	shades.append(s)
	if sec > 0.0:
		s.rise(l, boss.global_position, sec, 1.7, on_land)
	else:
		s.rise(l, boss.global_position)
	return s


## Foxy cố thắp đèn đang bị bóng ôm: lần đầu Foxy tự nói ra cách làm (bong bóng, không dừng trận)
func shade_refused() -> void:
	if not _told.has("shade"):
		_told["shade"] = true
		get_tree().call_group("hud", "show_hint", "Có bóng ôm chặt đèn rồi… chém nó ra đã!")


func _update_phantom(delta: float) -> void:
	_calm = maxf(0.0, _calm - delta)
	if _stealing:
		return
	if not _volley.is_empty():
		var clear := get_tree().get_nodes_in_group("moth_dust").is_empty()
		if clear:
			_volley[0] -= delta
		if clear and _volley[0] <= 0.0 and not shade_attacking():
			_volley.pop_front()
			_open_phantom()
		return
	_phantom_t -= delta
	if _phantom_t > 0.0 or _calm > 0.0 or shade_attacking():
		return
	_phantom_t = phantom_every
	_open_phantom()


## Bướm hiện ra ở nửa bắc khung hình, luân phiên trái / phải (luôn thấy được), cách Foxy ~10 m
func _open_phantom() -> void:
	_phantom_side = -_phantom_side
	var a := randf_range(0.0, 0.2) * PI
	var p := _ppos() + Vector3(cos(a) * _phantom_side, 0, -sin(a)) * 10.0
	var d := p - global_position
	d.y = 0.0
	p = global_position + d.limit_length(radius + 1.0)
	if Vector2(p.x - _ppos().x, p.z - _ppos().z).length() < 7.5:   # Foxy đứng sát mép phía này: hiện ở phía kia
		_phantom_side = -_phantom_side
		d = _ppos() + Vector3(cos(a) * _phantom_side, 0, -sin(a)) * 10.0 - global_position
		d.y = 0.0
		p = global_position + d.limit_length(radius + 1.0)
	p.y = global_position.y
	var g := PHANTOM.new() as MothPhantom
	g.name = "MothPhantom"
	g.arena = self
	g.position = to_local(p)
	add_child(g)


func _update_shades(delta: float) -> void:
	if all_lit() and not _emerging and not _stealing:   # đang bị ôm thì chưa tính – đèn đó sắp tắt
		_emerging = true
		for s in shades.duplicate():
			s.burn()
		shades.clear()
		_clear_dust()
		_set_fog(false)
		Sfx.play(&"thunder_awaken", -5.0, 0.02, 1.4)
		moon = 0.0
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			if fighting and shade_phase:
				shade_phase = false
				boss.struck_down())
		return
	_update_phantom(delta)


# ---------------------------------------------------------------- hết ánh sáng / mũi tên báo đèn bị ôm

func madness() -> float:
	var sw := _swarm()
	return sw.mind if sw else 1.0


## Còn ánh sáng để thắp lại đèn không
func _can_relight() -> bool:
	var sw := _swarm()
	if sw == null:
		return false
	return _lamps.any(func(l: FireflyLamp) -> bool: return l.is_lighting() or sw.is_lit())


func _update_dark(delta: float) -> void:
	var lit := lit_count()
	if boss.mode in [NightMoth.Mode.EXECUTE, NightMoth.Mode.INTRO]:
		return
	if not shade_phase and not _emerging:
		_set_fog_level(1.0 if lit == 0 else (thin_fog if lit == 1 else 0.0))
	if lit > 0:
		boss.loom_end()
	# tim đập khi chỉ còn 1 đèn, dồn dần khi tắt sạch; lúc đã mất tỉnh táo thì FireflySwarm lo nhịp tim
	if not shade_phase and lit <= 1 and madness() < 0.2:
		_beat_t -= delta
		if _beat_t <= 0.0:
			_beat_t = 1.25 if lit == 1 else 0.75
			Sfx.play(&"heartbeat", -9.0 if lit == 1 else -3.0, 0.02, 0.95 if lit == 1 else 1.05)
	if lit > 0 or shade_phase:
		return
	if boss.mode in [NightMoth.Mode.HOVER, NightMoth.Mode.APPROACH, NightMoth.Mode.RECOVER, NightMoth.Mode.TO_LAMP]:
		boss.loom()
	if _can_relight():
		return
	var sw := _swarm()
	if sw == null or sw.mind >= 1.0:
		boss.execute()


## Cả sân tối / sáng dần theo số đèn
func _update_dim(delta: float) -> void:
	var want := 1.0
	if fighting and not done:
		want = fog_dim if shade_phase else dim_by_lit[clampi(lit_count(), 0, dim_by_lit.size() - 1)]
	var lit := lit_count()
	if fighting and (turning or not shade_phase) and lit != _dim_lit:
		_dim = want * ((0.7 if turning else snuff_dip) if lit < _dim_lit else light_pop)      # lúc chuyển pha chớp nhẹ thôi, kẻo sân đen kịt
	_dim_lit = lit
	if is_equal_approx(_dim, want):
		return
	_dim = move_toward(_dim, want, delta * maxf(0.12, absf(_dim - want) * 2.6))   # nhanh lúc đầu, êm lúc cuối
	if _mood == null and _level:
		_mood = _level.find_child("ForestMood", true, false) as ForestMood
	if _mood:
		_mood.dim = _dim


func _set_fog_level(v: float) -> void:
	if is_equal_approx(_fog.level, v):
		return
	_fog.fade_speed = 0.6 if v > _fog.level else 1.6
	_fog.level = v


func _clear_dust() -> void:
	for w in get_tree().get_nodes_in_group("moth_dust"):
		w.queue_free()


func _update_ember(l: FireflyLamp) -> void:
	if _ember == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = true
		m.albedo_texture = FireflySwarm._dot_tex()
		m.render_priority = 20   # nổi trên các lớp sương
		var q := QuadMesh.new()
		q.size = Vector2(3.4, 3.4)
		_ember = MeshInstance3D.new()
		_ember.name = "RescueEmber"
		_ember.mesh = q
		_ember.material_override = m
		_ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ember.add_to_group("no_highlight")
		_ember.add_to_group("xray_ignore")
		add_child(_ember)
	_ember.visible = l != null
	if l:
		_ember_t += get_physics_process_delta_time()
		_ember.global_position = l.global_position + Vector3.UP * 1.1
		(_ember.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.72, 0.3, 0.55 + 0.4 * sin(_ember_t * 5.0))


func _update_threat() -> void:
	var hot: FireflyLamp = null
	for l in _lamps:
		if l.is_on and l.threat > 0.0 or boss.is_busy_with(l):
			hot = l
	var rescue := hot == null and not shade_phase and lit_count() == 0 and _can_relight()
	if rescue:
		for l in _lamps:
			if l.held_by != null:
				continue
			if hot == null or l.global_position.distance_squared_to(_ppos()) < hot.global_position.distance_squared_to(_ppos()):
				hot = l
	_update_ember(hot if rescue else null)
	if _arrow and is_instance_valid(_arrow) and rescue != _arrow.has_meta("rescue"):
		_arrow.dismiss()
		_arrow = null
	if hot:
		if _arrow == null or not is_instance_valid(_arrow):
			_arrow = GuideArrow.new()
			_arrow.color = Color(1.0, 0.78, 0.35) if rescue else Color(0.82, 0.5, 1.0)
			if rescue:
				_arrow.set_meta("rescue", true)
			add_child(_arrow)
		_arrow.target = hot.global_position + Vector3.UP
	elif _arrow and is_instance_valid(_arrow):
		_arrow.dismiss()
		_arrow = null


func _swarm() -> FireflySwarm:
	return get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm


# =====================================================================
# Thua / thắng
# =====================================================================

## Trận về như lúc chưa vào: bóng tan, bướm rút, đèn sáng lại, cửa mở
func reset_fight() -> void:
	fighting = false
	shade_phase = false
	_emerging = false
	_stealing = false
	_volley.clear()
	moon = 0.0
	_sieger = null
	_camp_t = 0.0
	turning = false
	var sw := _swarm()
	if sw:
		sw.frozen = false
	get_tree().call_group("moth_ink", "queue_free")
	for s in shades:
		if is_instance_valid(s):
			s.queue_free()
	shades.clear()
	_clear_dust()
	_set_fog(false)
	if boss:
		boss.withdraw()
	for l in _lamps:
		l.force_lit()
	# cửa vào mở; cửa ra vẫn đóng tới khi thắng
	for g in _gates:
		if not g.start_closed:
			g.open()
	if _arrow and is_instance_valid(_arrow):
		_arrow.dismiss()
	_arrow = null
	_update_ember(null)
	if _level:
		_level.set("death_handled_externally", false)
	if _player and _player.has_method("set_camera_zoom"):
		_player.call("set_camera_zoom", 1.0, 0.6)


## Level gọi (group "arena") khi Foxy được đưa về checkpoint; công cụ dịch chuyển cũng gọi
func on_player_respawned() -> void:
	if fighting and not _dying:
		reset_fight()


func _on_player_died() -> void:
	if not fighting or _dying:
		return
	_dying = true
	var p := _player
	await get_tree().create_timer(1.9, true, false, true).timeout
	if not is_inside_tree():
		return
	await ScreenFade.fade_out(self, 0.8, "Ánh sáng tắt rồi...")
	if not is_inside_tree() or not is_instance_valid(p):
		return
	reset_fight()
	p.set("velocity", Vector3.ZERO)
	p.global_position = _retry_position()
	p.reset_physics_interpolation()
	if "_air_top_y" in p:
		p.set("_air_top_y", p.global_position.y)
	p.get_node("Health").call("heal_full")
	var sw := _swarm()
	if sw:
		sw.obtain()
	await get_tree().create_timer(0.5, true, false, true).timeout
	_dying = false
	await ScreenFade.fade_in(self, 0.6)


func _retry_position() -> Vector3:
	var v: Variant = _level.get("respawn_position") if _level else null
	# checkpoint gần CỬA VÀO nhất = trạm nghỉ trước sân (đo từ tâm sân thì từ khi dời P6 lại trúng checkpoint phía SAU cổng ra)
	var from := global_position
	for g in _gates:
		if not g.start_closed:
			from = g.global_position
	var best: Node3D = null
	for c in get_tree().get_nodes_in_group("checkpoint"):
		if best == null or (c as Node3D).global_position.distance_to(from) < best.global_position.distance_to(from):
			best = c
	if best and best.has_method("get_respawn_position") and best.global_position.distance_to(from) < 34.0:
		return best.call("get_respawn_position")
	return v if v is Vector3 else global_position + Vector3(20, 1, 0)


## Xem bướm tan xong thì camera lướt tới cổng ra, tới nơi cổng mới mở – người chơi thấy rõ lối đi tiếp
func _open_way() -> void:
	await get_tree().create_timer(2.4, false).timeout
	if not is_inside_tree():
		return
	for g in _gates:
		if not g.start_closed:
			g.open()
			continue
		var out := g
		if _player and _player.has_method("focus_camera_on"):
			# gọi thẳng (không qua CameraFocus): cổng gần Foxy vẫn lia, để lúc nào cũng thấy cổng mở giữa khung hình
			_player.call("focus_camera_on", out.global_position + Vector3(0, 0.5, 0.8), 2.6, out.open)
		else:
			out.open()


func _on_defeated() -> void:
	done = true
	fighting = false
	shade_phase = false
	SaveManager.mark_cleared(self)
	for s in shades:
		s.burn()
	shades.clear()
	_clear_dust()
	_set_fog(false)
	moon = 0.0
	if _arrow and is_instance_valid(_arrow):
		_arrow.dismiss()
	for l in _lamps:
		l.force_lit()
	if _level:
		_level.set("death_handled_externally", false)
	if _player and _player.has_method("set_camera_zoom"):
		_player.call("set_camera_zoom", 1.0, 1.5)
	_open_way.call_deferred()
	get_tree().call_group("hud", "flash_message", "Đã hạ Bướm Đêm!", 4.0)
	var root := get_tree().current_scene if get_tree().current_scene else get_parent()
	GameMaterials.spawn(root, boss.global_position + Vector3.UP * 0.6, GameMaterials.AMBER, reward_amber, true)
	defeated.emit()


# =====================================================================
# Ánh trăng
# =====================================================================

static func moon_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(MOON, 0.0)
	return m


## Cột trăng: ống loe hở, mờ dần lên cao (màu đỉnh) + vầng sáng trên đất
func _build_moon() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for i in n:
		for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var a: float = TAU * (i + float(q[0])) / n
			var r: float = lerpf(5.2, 2.6, float(q[1]))
			st.set_color(Color(1, 1, 1, 0.0 if q[1] == 1 else 1.0))
			st.add_vertex(Vector3(cos(a) * r, 9.0 * float(q[1]), sin(a) * r))
	_beam_mat = moon_material()
	_beam = MeshInstance3D.new()
	_beam.mesh = st.commit()
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false
	add_child(_beam)
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	_pool_mat = moon_material()
	_pool_mat.albedo_texture = FireflySwarm._pool_tex()
	_pool_mat.render_priority = 3
	_pool = MeshInstance3D.new()
	_pool.mesh = pm
	_pool.material_override = _pool_mat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.07
	_pool.visible = false
	add_child(_pool)
	for x in [_beam, _pool]:
		x.add_to_group("no_highlight")
		x.add_to_group("xray_ignore")


## Cột trăng chỉ dùng ở pha 1 (đủ 4 đèn). Sau pha sương và khi thắng thì không soi giữa sân nữa
func _animate_moon(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 0.8)
	var k := maxf(moon, _flash)
	_beam.visible = k > 0.01
	_pool.visible = k > 0.01
	if k <= 0.01:
		return
	_beam_mat.albedo_color = Color(MOON, 0.05 + 0.16 * k + 0.35 * _flash)
	_pool_mat.albedo_color = Color(MOON, 0.10 + 0.32 * k + 0.4 * _flash)
	var s := lerpf(2.0, 7.5, k) + 6.0 * _flash
	_pool.scale = Vector3(s, 1, s)
	_beam.scale = Vector3(0.4 + 0.6 * k, 1, 0.4 + 0.6 * k)
