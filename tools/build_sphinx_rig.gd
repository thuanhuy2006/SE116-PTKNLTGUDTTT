extends RefCounted
## Hoạt ảnh vồ của Nhân Sư, dựng từ các tư thế chính (`_keys`): thân đi theo khóa, bốn chân giải IK về điểm đặt chân nên bám đất thật,
## cánh và đuôi trễ theo thân, không lọt sàn. Chỉ dùng lúc dựng (`tools/build_sphinx_moves.gd`); trong game phát clip đã nướng sẵn.
## Hệ mô hình: +Z trước, +Y lên, +X bên trái (L). Đơn vị mét của model (chưa phóng 1,55).

const OFF := 1.02      # chân sau rời đất
const LAND := 1.46     # chân trước chạm đất
const END := 3.25

var sk: Skeleton3D
var rest := {}         # tên → Transform3D toàn cục lúc nghỉ
var par := {}
var D := {}            # Δ xoay toàn cục của xương
var P := {}            # vị trí gốc xương
var K := {}            # kênh → [[t, v], …]
var over := {}
var stretch := 0.0     # chân phải với quá tầm nhiều nhất (để kiểm)

func _init(s: Skeleton3D) -> void:
	sk = s
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		rest[n] = sk.get_bone_global_rest(i); rest[n].basis = rest[n].basis.orthonormalized()
		par[n] = sk.get_bone_name(sk.get_bone_parent(i)) if sk.get_bone_parent(i) >= 0 else ""
	_probes()
	_keys()

var probe := {}        # xương → vài đỉnh xa nhất do nó kéo (để không lọt sàn)
func _probes() -> void:
	var mi: MeshInstance3D
	for x in sk.get_parent().find_children("*", "MeshInstance3D", true, false): if x.skin: mi = x
	var best := {}
	for su in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(su); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]; var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var c := bs.size() / vs.size()
		for i in vs.size():
			var j := 0
			for q in c: if ws[i * c + q] > ws[i * c + j]: j = q
			var b := mi.skin.get_bind_bone(bs[i * c + j]); var n := sk.get_bone_name(b) if b >= 0 else String(mi.skin.get_bind_name(bs[i * c + j]))
			if not (n.begins_with("Wing") or n.begins_with("Tail")): continue
			if not best.has(n): best[n] = []
			best[n].append(vs[i])
	for n in best:                              # giữ các đỉnh cực biên theo 14 hướng
		var keep := []
		for d: Vector3 in [Vector3(1,0,0),Vector3(-1,0,0),Vector3(0,1,0),Vector3(0,-1,0),Vector3(0,0,1),Vector3(0,0,-1),Vector3(1,-1,0),Vector3(-1,-1,0),Vector3(0,-1,-1),Vector3(0,-1,1),Vector3(1,-1,-1),Vector3(-1,-1,-1),Vector3(1,1,-1),Vector3(-1,1,-1)]:
			var mx: Vector3 = best[n][0]
			for q: Vector3 in best[n]: if q.dot(d) > mx.dot(d): mx = q
			keep.append(mx)
		probe[n] = keep

func low(n: String) -> float:
	var y := 9.0
	for q: Vector3 in probe.get(n, []): y = minf(y, (P[n] + D[n] * (q - rest[n].origin)).y)
	return y

func k(t: float, d: Dictionary) -> void:
	for c in d:
		if not K.has(c): K[c] = []
		K[c].append([t, float(d[c])])

func v(c: String, t: float) -> float:          # PCHIP: mượt, không vọt lố
	if over.has(c): return over[c]
	if not K.has(c): return 0.0
	var a: Array = K[c]
	if t <= a[0][0]: return a[0][1]
	if t >= a[-1][0]: return a[-1][1]
	var i := 0
	while a[i + 1][0] < t: i += 1
	var h: float = a[i + 1][0] - a[i][0]
	var s := func(j: int) -> float: return (a[j + 1][1] - a[j][1]) / (a[j + 1][0] - a[j][0])
	var m := func(j: int) -> float:
		if j == 0 or j == a.size() - 1: return 0.0
		var s0: float = s.call(j - 1); var s1: float = s.call(j)
		if s0 * s1 <= 0.0: return 0.0
		var h0: float = a[j][0] - a[j - 1][0]; var h1: float = a[j + 1][0] - a[j][0]
		return 3.0 * (h0 + h1) / ((2.0 * h1 + h0) / s0 + (h1 + 2.0 * h0) / s1)
	var u: float = (t - a[i][0]) / h
	return hermite(a[i][1], m.call(i) * h, a[i + 1][1], m.call(i + 1) * h, u)

static func hermite(p0: float, m0: float, p1: float, m1: float, u: float) -> float:
	var u2 := u * u; var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * p1 + (u3 - u2) * m1

static func rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
static func ry(a: float) -> Basis: return Basis(Vector3.UP, a)
static func rz(a: float) -> Basis: return Basis(Vector3.BACK, a)

func fk(n: String, d := Basis.IDENTITY) -> void:       # Δ con = Δ cha · d (trục của thân lúc nghỉ)
	var q: String = par[n]
	D[n] = (D[q] if q != "" else Basis.IDENTITY) * d
	P[n] = P[q] + D[q] * (rest[n].origin - rest[q].origin) if q != "" else rest[n].origin

func frame(dir: Vector3, nrm: Vector3) -> Basis:
	var x := dir.normalized(); var z := (nrm - x * nrm.dot(x)).normalized()
	return Basis(x, z.cross(x), z)

## a → b → c: đầu c tới `to`, khớp b gập về phía `pole`
func ik(a: String, b: String, c: String, to: Vector3, pole: Vector3) -> Vector3:
	var ra: Vector3 = rest[a].origin; var rb: Vector3 = rest[b].origin; var rc: Vector3 = rest[c].origin
	var l1 := ra.distance_to(rb); var l2 := rb.distance_to(rc)
	var s: Vector3 = P[a]; var w := to - s; var L := w.length()
	var mx := (l1 + l2) * 0.992
	if L > mx: stretch = maxf(stretch, L - mx); to = s + w / L * mx; L = mx
	L = maxf(L, absf(l1 - l2) + 0.02)
	var x := w.normalized(); var y := (pole - x * pole.dot(x)).normalized()
	var ca := clampf((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1)
	var kn := s + (x * ca + y * sqrt(1 - ca * ca)) * l1
	var n0 := (rb - ra).cross(rc - ra)
	var n1 := (kn - s).cross(to - s)
	D[a] = frame(kn - s, n1) * frame(rb - ra, n0).inverse()
	P[b] = kn
	D[b] = frame(to - kn, n1) * frame(rc - rb, n0).inverse()
	P[c] = to
	return to

func legs(t: float) -> void:
	for q in [["L", "l", 1.0], ["R", "r", -1.0]]:
		var s: String = q[0]; var c: String = q[1]
		# ---- trước: xương bả trượt theo chân, khuỷu gập ra sau
		var tgt_g: Vector3 = rest["FrontPaw." + s].origin + Vector3(q[2] * v("fx", t) + v("f%sx" % c, t), v("f%sy" % c, t), v("f%sz" % c, t))
		var sh := "FrontShoulder." + s; var up := "FrontUpperLeg." + s; var lo := "FrontLowerLeg." + s; var pw := "FrontPaw." + s
		var air := v("fa%s" % c, t)
		var at: Vector3 = Vector3(q[2] * 0.02, v("gay", t), v("gaz", t)) + rest[pw].origin - rest[sh].origin
		fk(sh); var tgt_a: Vector3 = P[sh] + D["Chest"] * at
		var to := tgt_g.lerp(tgt_a, air)
		var rel: Vector3 = (D["Chest"] as Basis).inverse() * (to - P[sh])
		var r0: Vector3 = rest[pw].origin - rest[sh].origin
		var swing := atan2(rel.z, -rel.y) - atan2(r0.z, -r0.y)
		fk(sh, rx(-clampf(swing * 0.55, -0.9, 1.0) ))
		P[up] = P[sh] + D[sh] * (rest[up].origin - rest[sh].origin)
		ik(up, lo, pw, to, D["Chest"] * Vector3(q[2] * v("elb", t), 0.15, -1.0))
		var fp := v("fp%s" % c, t)
		D[pw] = (D["Root"] as Basis).slerp(D[lo], air * 0.6) * rx(fp)
		P["FrontToe." + s] = P[pw] + D[pw] * (rest["FrontToe." + s].origin - rest[pw].origin)
		D["FrontToe." + s] = (D["Root"] as Basis).slerp(D[pw], clampf(air + absf(fp), 0, 1))
		# ---- sau: cổ chân nằm xuống khi chân bị nén, duỗi thẳng khi đạp
		var hu := "BackUpperLeg." + s; var hl := "BackLowerLeg." + s; var hk := "BackAnkle." + s; var hp := "BackPaw." + s
		fk(hu)
		var bair := v("ba%s" % c, t)
		var bg: Vector3 = rest[hp].origin + Vector3(q[2] * v("bx", t) + v("b%sx" % c, t), v("b%sy" % c, t), v("b%sz" % c, t))
		var ba: Vector3 = P[hu] + D["Hips"] * (rest[hp].origin - rest[hu].origin + Vector3(0, v("hay", t), v("haz", t)))
		var bt := bg.lerp(ba, bair)
		var full: Vector3 = rest[hp].origin - rest[hu].origin
		var c0 := clampf((bt - P[hu]).length() / full.length(), 0.3, 1.25)
		var m := rx((1.0 - c0) * 1.35 + v("bm", t))                   # < 1: bị nén → gót hạ
		if bair > 0.0: m = m.slerp((D["Hips"] as Basis) * rx(v("bma", t)), bair)
		var hock: Vector3 = bt - m * (rest[hp].origin - rest[hk].origin)
		ik(hu, hl, hk, hock, D["Hips"] * Vector3(q[2] * 0.25, 0.1, 1.0))
		var real: Vector3 = P[hk]
		D[hk] = frame(bt - real, Vector3.RIGHT) * frame(rest[hp].origin - rest[hk].origin, Vector3.RIGHT).inverse()
		P[hp] = real + D[hk] * (rest[hp].origin - rest[hk].origin)
		D[hp] = (D["Root"] as Basis).slerp(D[hk], bair * 0.8) * rx(v("bp%s" % c, t))

func solve(t: float) -> void:
	D.clear(); P.clear()
	fk("Root")
	fk("Hips", ry(v("hw", t)) * rx(v("hp", t)) * rz(v("hr", t)))
	P["Hips"] += Vector3(v("hx", t), v("hy", t), v("hz", t))
	fk("Spine", ry(v("sw", t)) * rx(v("sp", t)) * rz(v("sr", t)))
	fk("Chest", ry(v("cw", t)) * rx(v("cp", t)) * rz(v("cr", t)))
	var h := t - 0.03                                        # cổ, đầu trễ hơn ngực một chút
	fk("Neck_01", ry(v("nw", h) * 0.5) * rx(v("n1", h)))
	fk("Neck_02", ry(v("nw", h) * 0.5) * rx(v("n2", h)))
	fk("Head")
	D["Head"] = ry(v("lw", h)) * rx(v("look", h)) * rz(v("lr", h))      # đầu giữ hướng nhìn riêng, không lắc theo thân
	legs(t)
	for q in [["L", 1.0], ["R", -1.0]]:
		var lift := 0.0; var hi := 1.3
		_wing(t, q[0], q[1], 0.0)
		if _wing_low(q[0]) < 0.02:                    # mũi cánh tựa lên sàn: nâng cánh vừa đủ
			for it in 9:
				var mid := (lift + hi) * 0.5
				_wing(t, q[0], q[1], mid)
				if _wing_low(q[0]) < 0.02: lift = mid
				else: hi = mid
			_wing(t, q[0], q[1], hi)
	for i in 5:
		var n := "Tail_0%d" % (i + 1); var lag := t - 0.05 * i
		var b := ry(v("tw", lag) * (0.5 + 0.18 * i)) * rx(v("tp", lag) * (1.0 if i < 2 else 0.7))
		fk(n, b)
		if low(n) < 0.02:                             # đuôi nằm dài trên sàn
			var lo := 0.0; var up := 1.9
			for it in 9:
				var mid := (lo + up) * 0.5
				fk(n, b); D[n] = Basis(D["Root"] * Vector3.RIGHT, mid) * D[n]
				if low(n) < 0.02: lo = mid
				else: up = mid
			fk(n, b); D[n] = Basis(D["Root"] * Vector3.RIGHT, up) * D[n]

func _wing_low(s: String) -> float:
	var y := 9.0
	for n in ["Wing_Root.", "Wing_Upper.", "Wing_Fore.", "Wing_Tip.", "Wing_Feather_Outer.", "Wing_Feather_Mid.", "Wing_Feather_Inner."]: y = minf(y, low(n + s))
	return y

func _wing(t: float, s: String, m: float, lift: float) -> void:
	fk("Wing_Root." + s, rz(-m * (v("wr", t) - lift * 0.5)) * ry(m * v("ws", t)) * rx(v("wp", t)))
	fk("Wing_Upper." + s, rz(-m * (v("wu", t - 0.03) - lift * 0.2)) * ry(m * v("wus", t - 0.03)))
	fk("Wing_Fore." + s, rz(-m * (v("wf", t - 0.05) - lift * 0.5)) * ry(m * v("wfs", t - 0.05)))
	fk("Wing_Tip." + s, rz(-m * (v("wt", t - 0.08) - lift * 0.4)) * ry(m * v("wts", t - 0.08)))
	fk("Wing_Feather_Outer." + s, rz(-m * v("wt", t - 0.12) * 0.4))
	fk("Wing_Feather_Mid." + s, rz(-m * v("wf", t - 0.10) * 0.3))
	fk("Wing_Feather_Inner." + s, rz(-m * v("wf", t - 0.10) * 0.2))

func pose(t: float) -> void:
	solve(t)
	for n: String in D:
		var g := Transform3D(D[n] * rest[n].basis, P[n])
		var i := sk.find_bone(n)
		var q: String = par[n]
		var l: Transform3D = g if q == "" else Transform3D(D[q] * rest[q].basis, P[q]).affine_inverse() * g
		sk.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())
		sk.set_bone_pose_position(i, l.origin)

func _keys() -> void:
	# ------------------------------------------------ 1. hạ người rình
	k(0.00, {hy=0, hz=0, hx=0, hp=0, hw=0, hr=0, sp=0, cp=0, cr=0, n1=0, n2=0, look=0, lw=0, lr=0, fa_=0, fx=0, flz=0, frz=0, fly=0, fry=0, bx=0, elb=0.1,
		fal=0, far=0, bal=0, bar=0, blz=0, brz=0, bly=0, bry=0, blx=0, brx=0, bm=0, fpl=0, fpr=0, bpl=0, bpr=0, tp=0, tw=0, nw=0, sw=0, cw=0})
	k(0.10, {hy=-0.03, cp=0.06, n1=0.10, look=0.02, hz=-0.01})
	# mỗi chân trước nhấc lên đặt lại, rộng hơn một chút
	k(0.08, {fly=0, flz=0}); k(0.16, {fly=0.09, flz=0.06}); k(0.24, {fly=0, flz=0.12})
	k(0.20, {fry=0, frz=0}); k(0.28, {fry=0.09, frz=0.05}); k(0.36, {fry=0, frz=0.10})
	k(0.36, {hy=-0.21, hz=-0.14, hp=0.07, sp=0.13, cp=0.10, n1=0.62, n2=0.30, look=0.10, fx=0.05, bx=0.03, elb=0.55, tp=-0.28})
	# ------------------------------------------------ 2. lắc mông, chân sau giậm đổi
	k(0.40, {hx=0, hw=0, hr=0, sw=0, tw=0, bly=0, bry=0})
	k(0.48, {hx=0.07, hw=0.10, hr=-0.07, sw=-0.10, tw=0.35, bry=0.07})
	k(0.56, {hx=-0.07, hw=-0.10, hr=0.07, sw=0.10, tw=-0.40, bry=0, bly=0.07})
	k(0.64, {hx=0.06, hw=0.09, hr=-0.06, sw=-0.09, tw=0.38, bly=0, bry=0.06})
	k(0.72, {hx=-0.03, hw=-0.04, hr=0.02, sw=0.04, tw=-0.2, bry=0})
	k(0.70, {hy=-0.22, hz=-0.15, hp=0.07, sp=0.13, cp=0.10, n1=0.64, n2=0.30, look=0.10, tp=-0.28})
	# ------------------------------------------------ 3. nén hết cỡ rồi đạp
	k(0.84, {hx=0, hw=0, hr=0, sw=0, tw=0, hy=-0.25, hz=-0.27, hp=0.02, sp=0.17, cp=0.12, n1=0.74, n2=0.22, look=0.06, tp=-0.1, elb=0.6})
	k(0.84, {fly=0, flz=0.12, fry=0, frz=0.10, fal=0, far=0, gay=0.45, gaz=0.10, fpl=0, fpr=0})
	k(0.93, {hy=-0.16, hz=-0.06, hp=-0.16, sp=-0.06, cp=-0.16, n1=0.25, n2=0.0, look=-0.10, fly=0.10, flz=0.16, fry=0.10, frz=0.16, fal=0.35, far=0.25, fpl=0.5, fpr=0.5, elb=0.3})
	k(0.93, {blz=0, brz=0, bly=0, bry=0, bm=0, bpl=0, bpr=0, bal=0, bar=0, hay=0, haz=0, bma=0})
	k(OFF, {hy=0.14, hz=0.22, hp=-0.38, sp=-0.16, cp=-0.10, n1=0.42, n2=0.20, look=0.0, fal=1, far=1, gay=0.34, gaz=0.42, fpl=0.7, fpr=0.7})
	k(OFF, {bly=0.10, bry=0.10, blz=0.05, brz=0.05, bm=0.35, bpl=0.75, bpr=0.75, bal=0, bar=0, tp=0.15})
	# ------------------------------------------------ 4. bay: duỗi dài → cong lưng, thu chân sau → vươn chân trước đón đất
	k(1.10, {hy=0.50, hz=0.12, hp=-0.26, sp=-0.10, cp=-0.05, n1=0.50, n2=0.22, look=0.05, gay=0.36, gaz=0.72, fpl=0.35, fpr=0.35, bal=1, bar=1, hay=0.06, haz=-0.28, bma=0.5, bpl=0.5, bpr=0.5, tp=0.2})
	k(1.22, {hy=0.78, hz=0.04, hp=0.02, sp=0.10, cp=0.10, n1=0.40, n2=0.15, look=0.14, gay=0.28, gaz=0.70, fpl=0.1, fpr=0.1, hay=0.30, haz=0.12, bma=0.1, bpl=0.3, bpr=0.3, tp=-0.1})
	k(1.36, {hy=0.62, hz=0, hp=0.36, sp=0.08, cp=0.02, n1=0.05, n2=-0.1, look=0.22, fal=1, far=1, gay=0.10, gaz=0.46, fpl=-0.15, fpr=-0.1, hay=0.34, haz=0.40, bma=-0.3, bpl=0, bpr=0, tp=-0.35})
	# ------------------------------------------------ 5. chân trước chạm, ngực đập xuống, chân sau sập theo
	k(LAND, {hy=0.40, hz=-0.02, hp=0.46, sp=0.02, cp=-0.06, n1=0.0, n2=-0.1, look=0.15, fal=0, far=0, fly=0, fry=0.02, flz=0.34, frz=0.26, fpl=0, fpr=0, fx=0.05, elb=0.3, bal=1, bar=1, hay=0.34, haz=0.46, bma=-0.4})
	k(1.56, {hy=-0.10, hz=0.02, hp=0.22, sp=0.10, cp=0.06, n1=0.35, n2=0.2, look=0.40, fry=0, elb=0.7, bal=0.15, bar=0.0, bly=0.04, bry=0, blz=0.40, brz=0.30, tp=0.2, bm=0})
	k(1.64, {hy=-0.26, hz=0.06, hp=0.06, sp=0.15, cp=0.12, n1=0.72, n2=0.35, look=0.55, bal=0, bly=0, tp=0.35})
	k(1.80, {hy=-0.20, hz=0.03, hp=0.06, sp=0.12, cp=0.08, n1=0.50, n2=0.25, look=0.35, tp=0.1})
	# ------------------------------------------------ 6. đuối: sụm ngực, gục đầu, cánh rũ → lắc đầu → thở dốc
	k(2.02, {hy=-0.25, hz=0.02, hp=0.05, sp=0.15, cp=0.14, n1=0.80, n2=0.42, look=0.72, lw=0, lr=0, nw=0, tp=0.25, cr=0.05})
	for i in 5: k(2.10 + i * 0.075, {lw=[0.5, -0.5, 0.42, -0.34, 0.15][i], lr=[-0.3, 0.3, -0.26, 0.2, -0.05][i], nw=[0.22, -0.22, 0.18, -0.12, 0.05][i], tw=[-0.1, 0.12, -0.1, 0.06, 0][i], cr=[0.06, -0.05, 0.05, -0.03, 0.02][i]})
	k(2.08, {n1=0.70, look=0.55}); k(2.40, {n1=0.66, n2=0.36, look=0.5, hy=-0.24, cp=0.12})
	k(2.47, {lw=0, lr=0, nw=0, cr=0.03})
	k(2.52, {hy=-0.19, cp=0.06, sp=0.12, n1=0.58, look=0.40}); k(2.64, {hy=-0.25, cp=0.13, sp=0.15, n1=0.68, look=0.52}); k(2.76, {hy=-0.19, cp=0.06, sp=0.12, n1=0.56, n2=0.32, look=0.36, cr=0, hp=0.05, hz=0.02, elb=0.6, fx=0.05, tp=0.15})
	# ------------------------------------------------ 7. gượng dậy: chống chân trước, bước chân sau về, thu cánh
	k(2.94, {hy=-0.16, cp=-0.12, sp=-0.02, hp=-0.02, n1=0.10, n2=0.05, look=0.05, elb=0.25})
	k(2.80, {bly=0, blz=0.40}); k(2.90, {bly=0.12, blz=0.18}); k(2.99, {bly=0, blz=0})
	k(2.94, {bry=0, brz=0.30}); k(3.03, {bry=0.11, brz=0.13}); k(3.12, {bry=0, brz=0})
	k(2.96, {fly=0, flz=0.34}); k(3.05, {fly=0.10, flz=0.14}); k(3.14, {fly=0, flz=0})
	k(3.06, {fry=0, frz=0.26}); k(3.15, {fry=0.10, frz=0.12}); k(3.24, {fry=0, frz=0})
	k(END, {hy=0, hz=0, hp=0, sp=0, cp=0, n1=0, n2=0, look=0, elb=0.1, fx=0, bx=0, tp=0, tw=0, cr=0})
	# cánh: [giây, hạ xuống (+), xòe ra hai bên (−), khớp giữa, khớp ngoài, đầu cánh]
	for q in [[0.0, 0, 0, 0, 0, 0], [0.2, -0.1, -0.1, 0.05, 0.05, 0.05], [0.4, -0.28, -0.42, 0, -0.05, 0], [0.7, -0.3, -0.45, 0, -0.05, 0], [0.86, -0.62, -0.62, -0.1, -0.34, -0.35], [1.0, 0.1, -0.9, 0.1, -0.25, -0.1], [1.08, 0.72, -0.75, 0.2, 0.05, 0.2], [1.2, 0.45, -0.1, 0.1, 0.2, 0.15], [1.3, -0.05, -0.45, 0, -0.1, 0], [1.43, -0.4, -0.85, -0.05, -0.4, -0.34], [1.54, -0.1, -0.8, 0.05, -0.4, -0.35], [1.64, 0.34, -0.62, 0.05, -0.35, -0.35], [1.76, 0.2, -0.66, 0, -0.38, -0.38], [2.0, 0.36, -0.6, 0.05, -0.36, -0.38], [2.4, 0.35, -0.6, 0.05, -0.36, -0.38], [2.52, 0.27, -0.58, 0.02, -0.36, -0.38], [2.64, 0.37, -0.61, 0.05, -0.36, -0.38], [2.76, 0.26, -0.56, 0.02, -0.34, -0.34], [2.94, 0.05, -0.35, 0, -0.12, -0.08], [3.25, 0, 0, 0, 0, 0]]:
		k(q[0], {wr=q[1], ws=q[2], wu=q[3], wf=q[4], wt=q[5]})
	for c in K: K[c].sort_custom(func(x, y): return x[0] < y[0])
