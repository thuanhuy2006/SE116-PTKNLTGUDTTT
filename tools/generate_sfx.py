"""Tổng hợp bộ 53 SFX cho Foxy: Echo of the Wild (thư viện chuẩn Python: wave, math, random).

- Nhóm Vũ khí (Kiếm, Quạt, Súng, Búa + đổi vũ khí): giữ bản mô phỏng chất liệu vật lý mới (v3).
- Toàn bộ nhóm còn lại (Di chuyển, Trạng thái, Ultimate, Quái/Boss, Thế giới, Vật phẩm, UI):
  giữ bản fantasy trầm ấm trước đó (v2).

Chỉ ghi đè các file `sfx_*.wav` trong `assets/audio/`, giữ nguyên nhạc nền.
"""

import math
import os
import random
import struct
import wave
from pathlib import Path

SR = 44100
TWO_PI = 2.0 * math.pi
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "audio"


# --- Khối DSP dùng chung ---

def _n(dur: float) -> int:
	return max(1, int(round(dur * SR)))


def _clamp(x: float) -> float:
	return -1.0 if x < -1.0 else (1.0 if x > 1.0 else x)


def _fade(buf: list[float], fi_s: float = 0.0015, fo_s: float = 0.008) -> list[float]:
	n = len(buf)
	fi = min(n, int(fi_s * SR))
	fo = min(n, int(fo_s * SR))
	out = list(buf)
	for i in range(fi):
		out[i] *= i / fi
	for i in range(fo):
		out[n - 1 - i] *= i / fo
	return out


def _lowpass(src: list[float], cutoff: float) -> list[float]:
	rc = 1.0 / (TWO_PI * max(25.0, cutoff))
	dt = 1.0 / SR
	a = dt / (rc + dt)
	out = [0.0] * len(src)
	y = 0.0
	for i, x in enumerate(src):
		y += a * (x - y)
		out[i] = y
	return out


def _lowpass2(src: list[float], cutoff: float) -> list[float]:
	"""Lọc thông thấp bậc 2 (-12 dB/octave): cắt sạch dải chói 3–8 kHz mà vẫn giữ rõ độ sắc ở dải trung."""
	return _lowpass(_lowpass(src, cutoff), cutoff)


def _highpass(src: list[float], cutoff: float) -> list[float]:
	rc = 1.0 / (TWO_PI * max(15.0, cutoff))
	dt = 1.0 / SR
	a = rc / (rc + dt)
	out = [0.0] * len(src)
	y = px = 0.0
	for i, x in enumerate(src):
		y = a * (y + x - px)
		px = x
		out[i] = y
	return out


def _mix(*tracks: tuple[list[float], float, float]) -> list[float]:
	total = 1
	for s, _, d in tracks:
		total = max(total, int(d * SR) + len(s))
	out = [0.0] * total
	for s, g, d in tracks:
		off = int(d * SR)
		for i, v in enumerate(s):
			out[off + i] += v * g
	return out


def _white(dur: float, rng: random.Random) -> list[float]:
	return [rng.uniform(-1.0, 1.0) for _ in range(_n(dur))]


def _pink_raw(dur: float, rng: random.Random, scale: float) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	b0 = b1 = b2 = b3 = b4 = b5 = b6 = 0.0
	for i in range(n):
		w = rng.uniform(-1.0, 1.0)
		b0 = 0.99886 * b0 + w * 0.0555179
		b1 = 0.99332 * b1 + w * 0.0750759
		b2 = 0.96900 * b2 + w * 0.1538520
		b3 = 0.86650 * b3 + w * 0.3104856
		b4 = 0.55000 * b4 + w * 0.5329522
		b5 = -0.7616 * b5 - w * 0.0168980
		out[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * scale
		b6 = w * 0.115926
	return out


def _brown_raw(dur: float, rng: random.Random, step: float, scale: float) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	y = 0.0
	for i in range(n):
		y = (y + step * rng.uniform(-1.0, 1.0)) * 0.985
		out[i] = y * scale
	return out


# ==============================================================================
# PHẦN A: ENGINE DSP V3 (CHỈ DÙNG CHO 4 VŨ KHÍ + ĐỔI VŨ KHÍ)
# ==============================================================================

def _pink(dur: float, rng: random.Random) -> list[float]:
	return _pink_raw(dur, rng, 0.17)


def _brown(dur: float, rng: random.Random) -> list[float]:
	return _brown_raw(dur, rng, 0.045, 3.6)


def _saturate(buf: list[float], drive: float = 1.0) -> list[float]:
	if drive <= 1.0:
		return buf
	inv = 1.0 / math.tanh(drive)
	return [math.tanh(x * drive) * inv for x in buf]


def _finish(buf: list[float], peak_target: float = 0.88, drive: float = 1.0, lpf_hz: float = 0.0, hpf_hz: float = 24.0) -> list[float]:
	x = _highpass(buf, hpf_hz) if hpf_hz > 0.0 else list(buf)
	if drive > 1.0:
		x = _saturate(x, drive)
	# Lọc bậc 2 SAU saturation để dọn sạch mọi hài âm gắt sinh ra khi tăng lực
	if lpf_hz > 0.0:
		x = _lowpass2(x, lpf_hz)
	peak = max((abs(v) for v in x), default=0.0)
	if peak < 1e-9:
		return x
	g = peak_target / peak
	return _fade([v * g for v in x])


def _svf(src: list[float], freq_fn, q: float = 1.0, mode: str = "bp") -> list[float]:
	n = len(src)
	out = [0.0] * n
	low = band = 0.0
	damp = 1.0 / max(q, 0.5)
	inv_n = 1.0 / max(n - 1, 1)
	for i, x in enumerate(src):
		freq = max(30.0, min(SR * 0.42, freq_fn(i * inv_n)))
		f = min(0.86, 2.0 * math.sin(math.pi * freq / SR))
		low += f * band
		high = x - low - damp * band
		band += f * high
		out[i] = low if mode == "lp" else (high if mode == "hp" else band)
	return out


def _mul_env(src: list[float], atk_s: float, dec: float) -> list[float]:
	n = len(src)
	dur = n / SR
	out = [0.0] * n
	for i, v in enumerate(src):
		t = i / SR
		if atk_s > 0.0 and t < atk_s:
			e = t / atk_s
		else:
			rem = (t - atk_s) / max(dur - atk_s, 1e-6)
			e = math.exp(-dec * rem) * max(0.0, 1.0 - rem * rem * 0.12)
		out[i] = v * e
	return out


def _sub_drop(dur: float, f0: float, f1: float, dec: float = 6.0, curve: float = 0.4, harmonic: float = 0.25) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	ph = 0.0
	inv_n = 1.0 / max(n - 1, 1)
	for i in range(n):
		u = (i * inv_n) ** curve
		ph += TWO_PI * (f0 + (f1 - f0) * u) / SR
		out[i] = (math.sin(ph) + harmonic * math.sin(ph * 2.0)) * math.exp(-dec * (i * inv_n))
	return _fade(out, 0.001, 0.008)


def _modes(dur: float, partials: list[tuple[float, float, float]], atk: float = 0.001, rng: random.Random | None = None) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	for freq, amp, dec in partials:
		w = TWO_PI * freq / SR
		ph = rng.uniform(0.0, TWO_PI) if rng else 0.0
		for i in range(n):
			t = i / SR
			a = (t / atk if (atk > 0.0 and t < atk) else 1.0) * math.exp(-dec * t)
			out[i] += math.sin(w * i + ph) * amp * a
	return out


def _steel_bar(dur: float, f0: float, dec_base: float, rng: random.Random) -> list[float]:
	# Giảm nhẹ hài âm bậc 5.4x (rất dễ chói tai) nhưng giữ trọn cặp mode thép 1x và 2.756x
	ratios = [(1.0, 0.58, 1.0), (1.006, 0.36, 1.15), (2.756, 0.28, 1.9), (2.771, 0.16, 2.2), (5.404, 0.06, 3.8)]
	partials = [(f0 * r, amp, dec_base * d) for r, amp, d in ratios if f0 * r < 4600.0]
	return _modes(dur, partials, atk=0.002, rng=rng)


def _crystal_bell(freq: float, dur: float, shimmer: float = 0.35) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	for i in range(n):
		t = i / SR
		env1 = min(1.0, t / 0.004) * math.exp(-3.4 * t)
		env2 = min(1.0, t / 0.002) * math.exp(-8.5 * t)
		fm = math.sin(TWO_PI * freq * 3.0 * t) * shimmer * env2
		body = math.sin(TWO_PI * freq * t + fm) * 0.65 + math.sin(TWO_PI * (freq * 1.0025) * t) * 0.25
		overtone = math.sin(TWO_PI * freq * 2.0 * t) * 0.22 * env2 + math.sin(TWO_PI * freq * 3.98 * t) * 0.10 * math.exp(-14.0 * t)
		out[i] = body * env1 + overtone
	return out


def _hall_reverb(buf: list[float], wet: float = 0.26, tail_s: float = 0.48) -> list[float]:
	taps = [
		(0.018, 0.52), (0.031, 0.46), (0.047, 0.41), (0.068, 0.36),
		(0.093, 0.31), (0.124, 0.26), (0.161, 0.21), (0.203, 0.17),
		(0.251, 0.13), (0.307, 0.10), (0.369, 0.07), (0.433, 0.04),
	]
	extra = _n(tail_s)
	n = len(buf)
	wet_b = [0.0] * (n + extra)
	for idx, (d_s, g) in enumerate(taps):
		d = int(d_s * SR)
		sign = 1.0 if idx % 2 == 0 else -1.0
		for i in range(n):
			if i + d < len(wet_b):
				wet_b[i + d] += buf[i] * g * sign
	wet_b = _lowpass(wet_b, 2600.0)
	out = buf + [0.0] * extra
	for i in range(len(out)):
		out[i] += wet_b[i] * wet
	return out


def _pebble_scatter(rng: random.Random, count: int, start_s: float, span_s: float, base_hz: float = 420.0) -> list[tuple[list[float], float, float]]:
	out = []
	for k in range(count):
		t0 = start_s + (k / max(count, 1)) * span_s * rng.uniform(0.65, 1.15)
		f = base_hz * rng.uniform(0.65, 1.85)
		g = rng.uniform(0.20, 0.48) * (1.0 - 0.55 * (k / max(count, 1)))
		chip = _modes(0.042, [(f, 0.85, 85), (f * 1.68, 0.35, 130)], 0.0008, rng)
		out.append((chip, g, t0))
	return out


def _sword_arc_whoosh(dur: float, f_low: float, f_peak: float, peak_u: float, rng: random.Random) -> list[float]:
	def curve(u: float) -> float:
		if u < peak_u:
			k = u / max(peak_u, 0.05)
			return f_low + (f_peak - f_low) * (k * k)
		k = (u - peak_u) / max(1.0 - peak_u, 0.05)
		return f_peak - (f_peak - f_low * 0.75) * (k ** 0.7)

	# Ưu tiên nhiễu hồng để lưỡi kiếm xé gió sắc mà êm tai (bỏ độ xì rít của nhiễu trắng)
	src = [a * 0.22 + b * 0.78 for a, b in zip(_white(dur, rng), _pink(dur, rng))]
	w = _svf(src, curve, q=1.65, mode="bp")
	n = len(w)
	out = [0.0] * n
	for i in range(n):
		u = i / max(n - 1, 1)
		env = math.exp(-((u - peak_u) / 0.26) ** 2) * (1.0 - 0.5 * max(0.0, u - 0.7) / 0.3)
		out[i] = w[i] * env
	return out


def _fan_flutter_gust(dur: float, f_lo: float, f_hi: float, flutter_hz: float, rng: random.Random) -> list[float]:
	src = _pink(dur, rng)
	flt = _svf(src, lambda u: f_lo + (f_hi - f_lo) * math.sin(math.pi * (u ** 0.7)), q=1.35, mode="bp")
	n = len(flt)
	out = [0.0] * n
	for i in range(n):
		t = i / SR
		u = i / max(n - 1, 1)
		flutter = 0.72 + 0.28 * math.sin(TWO_PI * flutter_hz * t)
		env = math.sin(math.pi * (u ** 0.65)) * math.exp(-1.6 * u)
		out[i] = flt[i] * flutter * env
	return out


# ==============================================================================
# PHẦN B: ENGINE DSP V2 (CHO TOÀN BỘ NHÓM KHÔNG PHẢI VŨ KHÍ)
# ==============================================================================

def _pink_noise(dur: float, rng: random.Random) -> list[float]:
	return _pink_raw(dur, rng, 0.16)


def _brown_noise(dur: float, rng: random.Random) -> list[float]:
	return _brown_raw(dur, rng, 0.04, 3.8)


def _warm_drive(buf: list[float], drive: float = 1.6) -> list[float]:
	if drive <= 0.05:
		return buf
	inv = 1.0 / math.tanh(drive)
	out = [0.0] * len(buf)
	for i, x in enumerate(buf):
		v = x * drive
		out[i] = (math.tanh(v + 0.08 * v * v) - 0.06 * math.tanh(v * 0.25)) * inv
	return out


def _warm_master(buf: list[float], peak_target: float = 0.88, lpf_hz: float = 6200.0, drive: float = 1.25) -> list[float]:
	x = _highpass(buf, 26.0)
	if drive > 1.0:
		x = _warm_drive(x, drive)
	if lpf_hz < 18000.0:
		x = _lowpass2(x, lpf_hz)
	peak = max((abs(v) for v in x), default=0.0)
	if peak < 1e-9:
		return x
	g = peak_target / peak
	return _fade([v * g for v in x], 0.002, 0.010)


def _env_ar(t: float, dur: float, atk: float, exp_decay: float = 4.0) -> float:
	if t < 0.0 or t > dur:
		return 0.0
	if atk > 0.0 and t < atk:
		return t / atk
	rem = (t - atk) / max(dur - atk, 1e-6)
	return math.exp(-exp_decay * rem) * (1.0 - rem * rem * 0.2)


def _svf_sweep(src: list[float], f_start: float, f_end: float, q: float = 0.9, mode: str = "bp", curve: float = 1.0) -> list[float]:
	n = len(src)
	out = [0.0] * n
	low = band = 0.0
	damp = 1.0 / max(q, 0.55)
	for i, x in enumerate(src):
		u = (i / max(n - 1, 1)) ** curve
		freq = max(35.0, min(SR * 0.35, f_start + (f_end - f_start) * u))
		f = min(0.82, 2.0 * math.sin(math.pi * freq / SR))
		low += f * band
		high = x - low - damp * band
		band += f * high
		out[i] = low if mode == "lp" else (high if mode == "hp" else band)
	return out


def _punch_sub(dur: float, f0: float, f1: float, decay: float = 6.5, curve: float = 0.45, grit: float = 0.25) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	phase = 0.0
	for i in range(n):
		t = i / SR
		u = (i / max(n - 1, 1)) ** curve
		freq = f0 + (f1 - f0) * u
		phase += TWO_PI * freq / SR
		s = math.sin(phase) + grit * math.sin(phase * 2.0) + (grit * 0.4) * math.sin(phase * 3.0)
		out[i] = s * _env_ar(t, dur, 0.002, decay)
	return out


def _shaped_noise(src: list[float], f0: float, f1: float, atk: float, decay: float, q: float = 0.9, mode: str = "bp", curve: float = 0.8) -> list[float]:
	dur = len(src) / SR
	flt = _svf_sweep(src, f0, f1, q=q, mode=mode, curve=curve)
	return [v * _env_ar(i / SR, dur, atk, decay) for i, v in enumerate(flt)]


def _ks_pluck(freq: float, dur: float, rng: random.Random, brightness: float = 0.48, damp: float = 0.996) -> list[float]:
	n = _n(dur)
	period = max(4, int(round(SR / max(40.0, freq))))
	# Khởi tạo vòng dây theo phổ dây gảy thật (hài âm bậc k giảm theo 1/k^2, cộng chút nhiễu mềm)
	# giúp nốt gốc luôn ấm và rõ, không bị nhiễu ngẫu nhiên bật lên ở 2.5-4 kHz gây chói.
	noise_w = [rng.uniform(-1.0, 1.0) for _ in range(period)]
	for _ in range(6):
		noise_w = [0.25 * noise_w[(i - 1) % period] + 0.5 * noise_w[i] + 0.25 * noise_w[(i + 1) % period] for i in range(period)]
	ring = [0.0] * period
	for i in range(period):
		th = TWO_PI * i / period
		s = (
			math.sin(th)
			+ (0.35 + 0.25 * brightness) * math.sin(2.0 * th + 0.4)
			+ (0.12 + 0.14 * brightness) * math.sin(3.0 * th + 0.9)
			+ (0.04 + 0.06 * brightness) * math.sin(4.0 * th + 1.5)
			+ 0.12 * noise_w[i]
		)
		ring[i] = s
	out = [0.0] * n
	idx = 0
	for i in range(n):
		nxt = (idx + 1) % period
		val = damp * 0.5 * (ring[idx] + ring[nxt])
		ring[idx] = val
		out[i] = val
		idx = nxt
	return _fade(out, 0.004, 0.025)


def _modal_body(dur: float, partials: list[tuple[float, float, float]], atk: float = 0.002, jitter: float = 0.0, rng: random.Random | None = None) -> list[float]:
	n = _n(dur)
	out = [0.0] * n
	for freq, amp, dec in partials:
		f_eff = freq * (1.0 + rng.uniform(-jitter, jitter)) if (rng and jitter > 0.0) else freq
		w = TWO_PI * f_eff / SR
		ph = rng.uniform(0.0, TWO_PI) if rng else 0.0
		for i in range(n):
			t = i / SR
			env = (t / atk if (atk > 0.0 and t < atk) else 1.0) * math.exp(-dec * t)
			out[i] += math.sin(w * i + ph) * amp * env
	return out


def _fantasy_reverb(buf: list[float], wet: float = 0.30, decay: float = 0.48, tail_s: float = 0.55) -> list[float]:
	extra = _n(tail_s)
	x = buf + [0.0] * extra
	n = len(x)
	comb_sum = [0.0] * n
	for d in (1277, 1559, 1823, 2111):
		ring = [0.0] * d
		lp = 0.0
		idx = 0
		for i in range(n):
			delayed = ring[idx]
			lp = 0.55 * delayed + 0.45 * lp
			ring[idx] = x[i] + lp * decay
			comb_sum[i] += delayed * 0.28
			idx = (idx + 1) % d
	y = comb_sum
	for d in (241, 389):
		ring = [0.0] * d
		nxt = [0.0] * n
		idx = 0
		for i in range(n):
			buf_out = ring[idx]
			inp = y[i]
			ring[idx] = inp + buf_out * 0.45
			nxt[i] = buf_out - inp * 0.45
			idx = (idx + 1) % d
		y = nxt
	return [x[i] + y[i] * wet for i in range(n)]


# ==============================================================================
# 1. DI CHUYỂN & TRẠNG THÁI NHÂN VẬT (V2 — trừ weapon_switch giữ V3)
# ==============================================================================

def gen_footstep_grass(rng: random.Random) -> list[float]:
	thump = _punch_sub(0.08, 92.0, 44.0, decay=9.0, grit=0.15)
	soil = _shaped_noise(_brown_noise(0.11, rng), 520.0, 190.0, 0.008, 6.5, q=0.8, mode="lp")
	leaf = _shaped_noise(_pink_noise(0.10, rng), 1500.0, 750.0, 0.015, 7.0, q=0.9, mode="bp")
	return _warm_master(_mix((thump, 0.75, 0.0), (soil, 0.85, 0.0), (leaf, 0.28, 0.01)), 0.50, 3200.0, 1.1)


def gen_footstep_stone(rng: random.Random) -> list[float]:
	thump = _punch_sub(0.065, 130.0, 56.0, decay=10.0, grit=0.2)
	stone = _modal_body(0.07, [(295, 0.7, 52), (610, 0.45, 72), (1120, 0.25, 95)], 0.001, 0.03, rng)
	grit = _shaped_noise(_pink_noise(0.065, rng), 1350.0, 480.0, 0.002, 8.5, q=0.9, mode="bp")
	return _warm_master(_mix((thump, 0.8, 0.0), (stone, 0.75, 0.0), (grit, 0.45, 0.0)), 0.54, 3800.0, 1.15)


def gen_footstep_water(rng: random.Random) -> list[float]:
	wade = _shaped_noise(_pink_noise(0.20, rng), 380.0, 1250.0, 0.014, 4.8, q=0.85, mode="bp", curve=0.7)
	low = _shaped_noise(_brown_noise(0.16, rng), 420.0, 160.0, 0.008, 5.5, q=0.8, mode="lp")
	drop = _punch_sub(0.055, 280.0, 520.0, decay=8.5, curve=0.7, grit=0.0)
	return _warm_master(_mix((wade, 0.9, 0.0), (low, 0.65, 0.0), (drop, 0.22, 0.04)), 0.56, 3600.0, 1.1)


def gen_jump(rng: random.Random) -> list[float]:
	push = _punch_sub(0.09, 118.0, 54.0, decay=8.5, grit=0.2)
	cloth = _shaped_noise(_pink_noise(0.16, rng), 320.0, 1150.0, 0.015, 5.2, q=0.85, mode="bp", curve=0.6)
	air = _shaped_noise(_brown_noise(0.15, rng), 480.0, 220.0, 0.01, 5.5, q=0.75, mode="lp")
	return _warm_master(_mix((push, 0.85, 0.0), (cloth, 0.75, 0.01), (air, 0.5, 0.0)), 0.66, 3600.0, 1.2)


def gen_land(rng: random.Random) -> list[float]:
	thud = _punch_sub(0.14, 115.0, 38.0, decay=7.0, grit=0.3)
	earth = _shaped_noise(_brown_noise(0.15, rng), 650.0, 150.0, 0.003, 6.0, q=0.8, mode="lp")
	grit = _shaped_noise(_pink_noise(0.11, rng), 1100.0, 380.0, 0.005, 7.5, q=0.9, mode="bp")
	return _warm_master(_mix((thud, 1.0, 0.0), (earth, 0.85, 0.0), (grit, 0.38, 0.008)), 0.76, 3800.0, 1.35)


def gen_dash(rng: random.Random) -> list[float]:
	kick = _punch_sub(0.12, 145.0, 48.0, decay=7.5, grit=0.3)
	whoosh_low = _shaped_noise(_brown_noise(0.25, rng), 260.0, 880.0, 0.018, 4.2, q=0.95, mode="bp", curve=0.55)
	whoosh_air = _shaped_noise(_pink_noise(0.26, rng), 1550.0, 420.0, 0.022, 4.4, q=1.0, mode="bp", curve=1.1)
	snap = _shaped_noise(_pink_noise(0.06, rng), 2200.0, 900.0, 0.003, 10.0, q=1.0, mode="bp")
	return _warm_master(_mix((kick, 0.8, 0.0), (whoosh_low, 0.95, 0.0), (whoosh_air, 0.78, 0.018), (snap, 0.45, 0.005)), 0.80, 4600.0, 1.35)


def gen_stamina_empty(rng: random.Random) -> list[float]:
	t1 = _modal_body(0.075, [(185, 0.8, 42), (370, 0.3, 60)], 0.003)
	t2 = _modal_body(0.09, [(148, 0.85, 36), (296, 0.25, 55)], 0.003)
	puff = _shaped_noise(_brown_noise(0.12, rng), 320.0, 140.0, 0.01, 6.0, q=0.8, mode="lp")
	return _warm_master(_mix((t1, 0.75, 0.0), (t2, 0.8, 0.08), (puff, 0.45, 0.0)), 0.56, 2200.0, 1.15)


def gen_weapon_switch(rng: random.Random) -> list[float]:
	# Rút vũ khí êm tai: da miết + khóa kim loại trầm ấm + lưỡi thép ngân dịu
	leather = _mul_env(_svf(_pink(0.11, rng), lambda u: 780.0 + 1150.0 * u, q=1.3, mode="bp"), 0.008, 7.5)
	latch = _modes(0.08, [(820, 0.6, 48), (1560, 0.35, 72)], 0.001, rng)
	ring = _steel_bar(0.16, 760.0, 24.0, rng)
	return _finish(_mix((leather, 0.85, 0.0), (latch, 0.65, 0.015), (ring, 0.38, 0.025)), 0.68, lpf_hz=3600.0, hpf_hz=120.0)


def gen_player_hurt(rng: random.Random) -> list[float]:
	sub = _punch_sub(0.20, 155.0, 40.0, decay=6.0, curve=0.45, grit=0.4)
	body = _shaped_noise(_brown_noise(0.18, rng), 720.0, 160.0, 0.002, 5.8, q=0.85, mode="lp")
	slap = _shaped_noise(_pink_noise(0.09, rng), 1800.0, 520.0, 0.001, 9.5, q=0.95, mode="bp")
	groan = _modal_body(0.16, [(165, 0.5, 16), (255, 0.35, 20)], 0.006)
	return _warm_master(_mix((sub, 1.0, 0.0), (body, 0.9, 0.0), (slap, 0.65, 0.0), (groan, 0.35, 0.01)), 0.86, 4000.0, 1.65)


def gen_player_fall_damage(rng: random.Random) -> list[float]:
	sub = _punch_sub(0.28, 138.0, 32.0, decay=4.8, curve=0.45, grit=0.45)
	crunch = _shaped_noise(_brown_noise(0.26, rng), 880.0, 130.0, 0.002, 5.0, q=0.8, mode="lp")
	gravel = _shaped_noise(_pink_noise(0.20, rng), 1600.0, 420.0, 0.003, 6.5, q=0.9, mode="bp")
	return _warm_master(_mix((sub, 1.0, 0.0), (crunch, 0.95, 0.0), (gravel, 0.6, 0.005)), 0.88, 3800.0, 1.75)


def gen_player_death(rng: random.Random) -> list[float]:
	fall = _punch_sub(0.36, 118.0, 28.0, decay=3.8, grit=0.35)
	dust = _shaped_noise(_brown_noise(0.38, rng), 520.0, 110.0, 0.008, 4.0, q=0.8, mode="lp")
	h1 = _ks_pluck(293.66, 0.85, rng, brightness=0.32, damp=0.996)
	h2 = _ks_pluck(220.00, 0.85, rng, brightness=0.28, damp=0.996)
	h3 = _ks_pluck(174.61, 1.05, rng, brightness=0.25, damp=0.997)
	raw = _mix((fall, 0.95, 0.0), (dust, 0.65, 0.0), (h1, 0.6, 0.08), (h2, 0.6, 0.28), (h3, 0.7, 0.50))
	return _warm_master(_fantasy_reverb(raw, 0.36, 0.52, 0.55), 0.84, 3400.0, 1.3)


# ==============================================================================
# 2. VŨ KHÍ KIẾM (V3)
# ==============================================================================

def gen_sword_slash_1(rng: random.Random) -> list[float]:
	whip = _sword_arc_whoosh(0.19, 420.0, 2250.0, 0.36, rng)
	steel = _steel_bar(0.22, 820.0, 22.0, rng)
	air_edge = _mul_env(_svf(_pink(0.14, rng), lambda u: 2800.0 - 1600.0 * u, q=1.2, mode="bp"), 0.012, 7.5)
	return _finish(_mix((whip, 1.15, 0.0), (steel, 0.52, 0.022), (air_edge, 0.35, 0.018)), 0.86, drive=1.35, lpf_hz=4400.0, hpf_hz=140.0)


def gen_sword_slash_2(rng: random.Random) -> list[float]:
	whip = _sword_arc_whoosh(0.18, 490.0, 2600.0, 0.42, rng)
	steel = _steel_bar(0.22, 940.0, 24.0, rng)
	air_edge = _mul_env(_svf(_pink(0.13, rng), lambda u: 3100.0 - 1500.0 * u, q=1.3, mode="bp"), 0.010, 8.0)
	return _finish(_mix((whip, 1.15, 0.0), (steel, 0.54, 0.02), (air_edge, 0.36, 0.016)), 0.86, drive=1.35, lpf_hz=4600.0, hpf_hz=150.0)


def gen_sword_slash_3(rng: random.Random) -> list[float]:
	whip1 = _sword_arc_whoosh(0.20, 380.0, 2100.0, 0.35, rng)
	whip2 = _sword_arc_whoosh(0.28, 340.0, 2750.0, 0.30, rng)
	steel = _steel_bar(0.36, 760.0, 14.0, rng)
	cleave = _sub_drop(0.14, 195.0, 62.0, dec=7.8, harmonic=0.25)
	return _finish(_mix((whip1, 0.75, 0.0), (whip2, 1.15, 0.055), (steel, 0.68, 0.06), (cleave, 0.58, 0.072)), 0.88, drive=1.45, lpf_hz=4600.0, hpf_hz=60.0)


def gen_sword_charge_ready(rng: random.Random) -> list[float]:
	draw = _mul_env(_svf(_pink(0.22, rng), lambda u: 1200.0 + 2200.0 * u, q=1.8, mode="bp"), 0.015, 5.5)
	steel = _steel_bar(0.58, 860.0, 7.5, rng)
	glint = _crystal_bell(987.77, 0.45, shimmer=0.18)
	raw = _mix((draw, 0.65, 0.0), (steel, 0.82, 0.01), (glint, 0.38, 0.025))
	return _finish(_hall_reverb(raw, 0.25, 0.32), 0.80, lpf_hz=4200.0, hpf_hz=180.0)


def gen_sword_getsuga(rng: random.Random) -> list[float]:
	shing = _steel_bar(0.35, 840.0, 13.0, rng)
	whip = _sword_arc_whoosh(0.36, 440.0, 3100.0, 0.24, rng)
	trail = _mul_env(_svf(_pink(0.55, rng), lambda u: 2400.0 * ((1.0 - u * 0.82) ** 1.3), q=1.5, mode="bp"), 0.02, 3.2)
	kick = _sub_drop(0.20, 210.0, 58.0, dec=6.5, harmonic=0.35)
	raw = _mix((whip, 1.0, 0.0), (shing, 0.68, 0.0), (trail, 0.85, 0.04), (kick, 0.72, 0.01))
	return _finish(_hall_reverb(raw, 0.22, 0.28), 0.88, drive=1.35, lpf_hz=4800.0, hpf_hz=50.0)


def gen_sword_storm_loop(rng: random.Random) -> list[float]:
	tracks = []
	for k in range(5):
		w = _sword_arc_whoosh(0.20, 520.0, 2500.0 + (k % 2) * 450.0, 0.45, rng)
		s = _steel_bar(0.18, 840.0 + (k % 3) * 120.0, 24.0, rng)
		tracks.append((w, 0.85, k * 0.16))
		tracks.append((s, 0.32, k * 0.16 + 0.03))
	return _finish(_mix(*tracks), 0.76, drive=1.15, lpf_hz=4400.0, hpf_hz=150.0)


def gen_sword_storm_explode(rng: random.Random) -> list[float]:
	tracks = []
	for k in range(5):
		d = k * 0.048
		stab = _steel_bar(0.18, 760.0 + k * 90.0, 18.0, rng)
		thud = _sub_drop(0.07, 220.0, 75.0, dec=11.0, harmonic=0.2)
		tracks.extend([(stab, 0.55, d), (thud, 0.6, d)])
	t_exp = 0.28
	crack = _mul_env(_svf(_pink(0.16, rng), lambda u: 3400.0 - 2400.0 * u, q=1.1, mode="bp"), 0.001, 7.0)
	sub = _sub_drop(0.55, 195.0, 32.0, dec=3.8, harmonic=0.45)
	steel_burst = _steel_bar(0.75, 680.0, 6.2, rng)
	tracks.extend([(crack, 0.95, t_exp), (sub, 1.1, t_exp), (steel_burst, 0.72, t_exp)])
	return _finish(_hall_reverb(_mix(*tracks), 0.28, 0.38), 0.90, drive=1.45, lpf_hz=4600.0)


# ==============================================================================
# 3. VŨ KHÍ QUẠT GIÓ (V3)
# ==============================================================================

def gen_fan_swing(rng: random.Random) -> list[float]:
	rib1 = _modes(0.035, [(680, 0.75, 85), (1480, 0.5, 115), (2720, 0.22, 150)], 0.0005, rng)
	rib2 = _modes(0.032, [(820, 0.6, 95), (1760, 0.4, 130)], 0.0005, rng)
	silk_snap = _mul_env(_svf(_pink(0.05, rng), lambda u: 2800.0 - 1200.0 * u, q=1.1, mode="bp"), 0.001, 10.0)
	gust = _fan_flutter_gust(0.26, 340.0, 1550.0, 24.0, rng)
	return _finish(_mix((rib1, 0.36, 0.0), (rib2, 0.28, 0.011), (silk_snap, 0.48, 0.012), (gust, 1.65, 0.012)), 0.82, drive=1.4, lpf_hz=6800.0, hpf_hz=140.0)


def gen_fan_wind_wave(rng: random.Random) -> list[float]:
	snap = _modes(0.04, [(620, 0.7, 75), (1380, 0.45, 105)], 0.0005, rng)
	gust1 = _fan_flutter_gust(0.56, 240.0, 1250.0, 19.0, rng)
	gust2 = _fan_flutter_gust(0.60, 560.0, 2200.0, 27.0, rng)
	whistle = _mul_env(_svf(_pink(0.50, rng), lambda u: 840.0 + 360.0 * math.sin(math.pi * u), q=4.5, mode="bp"), 0.04, 2.8)
	raw = _mix((snap, 0.32, 0.0), (gust1, 1.65, 0.008), (gust2, 1.15, 0.025), (whistle, 0.48, 0.035))
	return _finish(_hall_reverb(raw, 0.24, 0.30), 0.84, drive=1.45, lpf_hz=6600.0, hpf_hz=100.0)


def gen_fan_tornado(rng: random.Random) -> list[float]:
	dur = 1.15
	n = _n(dur)
	pink = _pink(dur, rng)
	white = _white(dur, rng)
	out = [0.0] * n
	l1 = b1 = l2 = b2 = 0.0
	for i in range(n):
		t = i / SR
		u = i / max(n - 1, 1)
		spin = 0.5 + 0.5 * math.sin(TWO_PI * 3.4 * t)
		env = min(1.0, t / 0.14) * math.exp(-1.4 * max(0.0, u - 0.12))
		f1 = min(0.8, 2.0 * math.sin(math.pi * (300.0 + 950.0 * spin) / SR))
		l1 += f1 * b1
		b1 += f1 * (pink[i] - l1 - 0.58 * b1)
		f2 = min(0.8, 2.0 * math.sin(math.pi * (780.0 + 520.0 * spin) / SR))
		l2 += f2 * b2
		b2 += f2 * (white[i] * 0.28 - l2 - 0.22 * b2)
		out[i] = (b1 * 0.95 + b2 * 0.45) * (0.65 + 0.35 * spin) * env
	return _finish(out, 0.84, lpf_hz=6800.0, hpf_hz=95.0)


# ==============================================================================
# 4. VŨ KHÍ SÚNG (V3)
# ==============================================================================

def gen_gun_shot(rng: random.Random) -> list[float]:
	crack = _mul_env(_white(0.020, rng), 0.0003, 18.0)
	punch = _sub_drop(0.085, 290.0, 62.0, dec=10.5, curve=0.38, harmonic=0.45)
	mech = _modes(0.055, [(1350, 0.50, 65), (2350, 0.28, 95)], 0.0005, rng)
	tail = _mul_env(_svf(_pink(0.18, rng), lambda u: 2100.0 - 1450.0 * u, q=0.9, mode="bp"), 0.002, 6.2)
	echo = _mul_env(_svf(_pink(0.12, rng), lambda _: 980.0, q=1.0, mode="bp"), 0.004, 7.0)
	return _finish(_mix((crack, 0.95, 0.0), (punch, 1.05, 0.0), (mech, 0.40, 0.003), (tail, 0.72, 0.005), (echo, 0.25, 0.055)), 0.90, drive=1.5, lpf_hz=5800.0)


def gen_gun_reload(rng: random.Random) -> list[float]:
	eject = _modes(0.05, [(1450, 0.60, 75), (2650, 0.30, 110)], 0.0005, rng)
	slide1 = _mul_env(_svf(_pink(0.09, rng), lambda u: 1600.0 + 1100.0 * u, q=1.8, mode="bp"), 0.008, 7.5)
	insert_clack = _mix(
		(_modes(0.06, [(920, 0.75, 55), (1880, 0.42, 85)], 0.0005, rng), 0.9, 0.0),
		(_sub_drop(0.04, 240.0, 95.0, dec=14.0), 0.65, 0.0),
	)
	rack_back = _mul_env(_svf(_pink(0.065, rng), lambda u: 1900.0 + 1300.0 * u, q=1.8, mode="bp"), 0.004, 8.5)
	rack_lock = _modes(0.085, [(1180, 0.78, 42), (2260, 0.42, 68)], 0.0005, rng)
	return _finish(
		_mix((eject, 0.68, 0.01), (slide1, 0.45, 0.05), (insert_clack, 0.95, 0.23), (rack_back, 0.62, 0.46), (rack_lock, 0.95, 0.54)),
		0.78, drive=1.15, lpf_hz=4800.0, hpf_hz=120.0,
	)


def gen_gun_enhance_toggle(rng: random.Random) -> list[float]:
	click = _modes(0.05, [(1350, 0.65, 65), (2450, 0.32, 95)], 0.0005, rng)
	n = _n(0.32)
	coil = [0.0] * n
	ph = 0.0
	for i in range(n):
		u = i / max(n - 1, 1)
		f = 240.0 + 720.0 * (u ** 1.3)
		ph += TWO_PI * f / SR
		env = min(1.0, (i / SR) / 0.02) * math.exp(-3.5 * u)
		coil[i] = (math.sin(ph) * 0.65 + math.sin(ph * 2.0) * 0.28 + math.sin(ph * 3.0) * 0.10) * env
	spark = _mul_env(_svf(_pink(0.14, rng), lambda u: 2200.0 + 1600.0 * u, q=1.5, mode="bp"), 0.005, 7.5)
	return _finish(_mix((click, 0.8, 0.0), (coil, 0.85, 0.02), (spark, 0.42, 0.03)), 0.80, drive=1.18, lpf_hz=4800.0)


def gen_gun_cannonball(rng: random.Random) -> list[float]:
	tube = _modes(0.24, [(142, 0.9, 10.5), (284, 0.65, 14.0), (432, 0.4, 18.0)], 0.001, rng)
	crack = _mul_env(_pink(0.03, rng), 0.0005, 14.0)
	sub = _sub_drop(0.32, 230.0, 38.0, dec=5.2, harmonic=0.5)
	blast = _mul_env(_svf(_brown(0.36, rng), lambda u: 1400.0 - 1180.0 * u, q=0.9, mode="lp"), 0.002, 4.5)
	return _finish(_mix((crack, 0.9, 0.0), (tube, 0.95, 0.0), (sub, 1.05, 0.0), (blast, 0.9, 0.005)), 0.90, drive=1.55, lpf_hz=4400.0)


def gen_gun_kameha_charge(rng: random.Random) -> list[float]:
	dur = 0.95
	n = _n(dur)
	turbine = [0.0] * n
	ph1 = ph2 = 0.0
	for i in range(n):
		t = i / SR
		u = i / max(n - 1, 1)
		f = 120.0 + 580.0 * (u ** 1.65)
		ph1 += TWO_PI * f / SR
		ph2 += TWO_PI * (f * 1.502) / SR
		am = 0.75 + 0.25 * math.sin(TWO_PI * (10.0 + 18.0 * u) * t)
		env = min(1.0, t / 0.10) * (0.30 + 0.70 * (u ** 1.1))
		turbine[i] = (math.sin(ph1) * 0.68 + math.sin(ph2) * 0.32) * am * env
	sparks = []
	for k in range(10):
		t0 = 0.14 + k * 0.075 + rng.uniform(-0.015, 0.015)
		sp = _mul_env(_svf(_pink(0.025, rng), lambda _: rng.uniform(1800.0, 3200.0), q=1.8, mode="bp"), 0.0008, 14.0)
		sparks.append((sp, 0.22 + 0.03 * k, max(0.0, t0)))
	return _finish(_mix((turbine, 0.95, 0.0), *sparks), 0.82, drive=1.25, lpf_hz=4200.0)


def gen_gun_kameha_beam(rng: random.Random) -> list[float]:
	dur = 1.18
	n = _n(dur)
	snap = _mul_env(_pink(0.035, rng), 0.0005, 13.0)
	boom = _sub_drop(0.45, 250.0, 36.0, dec=3.8, harmonic=0.55)
	core = [0.0] * n
	for i in range(n):
		t = i / SR
		u = i / max(n - 1, 1)
		env = min(1.0, t / 0.012) * math.exp(-1.9 * u)
		vib = 1.0 + 0.018 * math.sin(TWO_PI * 24.0 * t)
		s = (
			math.sin(TWO_PI * 95.0 * vib * t) * 0.48
			+ math.sin(TWO_PI * 190.0 * vib * t) * 0.35
			+ math.sin(TWO_PI * 380.0 * vib * t) * 0.22
			+ math.sin(TWO_PI * 760.0 * vib * t) * 0.10
		)
		core[i] = s * env
	plasma = _mul_env(_svf(_pink(dur, rng), lambda u: 2800.0 - 1800.0 * u, q=1.1, mode="bp"), 0.008, 2.1)
	raw = _mix((snap, 0.95, 0.0), (boom, 1.15, 0.0), (core, 0.92, 0.006), (plasma, 0.82, 0.006))
	return _finish(_hall_reverb(raw, 0.22, 0.35), 0.90, drive=1.55, lpf_hz=4800.0)


# ==============================================================================
# 5. VŨ KHÍ BÚA (V3)
# ==============================================================================

def gen_hammer_swing(rng: random.Random) -> list[float]:
	def arc(u: float) -> float:
		return 110.0 + 360.0 * math.sin(math.pi * (u ** 0.85))

	heavy_air = _svf(_brown(0.38, rng), arc, q=1.1, mode="bp")
	n = len(heavy_air)
	heavy_air = [heavy_air[i] * math.sin(math.pi * (i / max(n - 1, 1))) for i in range(n)]
	gust = _mul_env(_svf(_pink(0.36, rng), lambda u: 260.0 + 480.0 * math.sin(math.pi * u), q=0.9, mode="bp"), 0.08, 2.8)
	creak = _modes(0.22, [(118, 0.35, 10), (242, 0.2, 14)], 0.04, rng)
	return _finish(_mix((heavy_air, 1.1, 0.0), (gust, 0.55, 0.02), (creak, 0.35, 0.0)), 0.84, drive=1.35, lpf_hz=2600.0)


def gen_hammer_slam(rng: random.Random) -> list[float]:
	crack = _mul_env(_svf(_pink(0.048, rng), lambda u: 2400.0 - 1600.0 * u, q=0.9, mode="bp"), 0.0008, 10.5)
	anvil = _modes(0.24, [(210, 0.72, 14), (430, 0.45, 22), (740, 0.22, 32)], 0.001, rng)
	sub = _sub_drop(0.42, 165.0, 26.0, dec=4.0, curve=0.45, harmonic=0.55)
	rumble = _mul_env(_svf(_brown(0.46, rng), lambda u: 880.0 - 740.0 * u, q=0.8, mode="lp"), 0.003, 3.8)
	pebbles = _pebble_scatter(rng, 10, 0.045, 0.34, base_hz=440.0)
	return _finish(_mix((crack, 0.9, 0.0), (anvil, 0.7, 0.0), (sub, 1.2, 0.0), (rumble, 0.95, 0.005), *pebbles), 0.92, drive=1.65, lpf_hz=3600.0)


def gen_hammer_charge_tier(rng: random.Random) -> list[float]:
	strike = _mul_env(_svf(_pink(0.025, rng), lambda _: 1800.0, q=1.0, mode="bp"), 0.0005, 16.0)
	anvil = _steel_bar(0.68, 330.0, 5.5, rng)
	sub = _sub_drop(0.24, 155.0, 65.0, dec=6.5, harmonic=0.35)
	raw = _mix((strike, 0.7, 0.0), (anvil, 0.92, 0.0), (sub, 0.88, 0.0))
	return _finish(_hall_reverb(raw, 0.28, 0.36), 0.86, drive=1.25, lpf_hz=3400.0)


def gen_hammer_knockup_slam(rng: random.Random) -> list[float]:
	plunge = _mul_env(_svf(_pink(0.11, rng), lambda u: 1150.0 - 780.0 * u, q=1.1, mode="bp"), 0.01, 2.5)
	t0 = 0.085
	crack = _mul_env(_svf(_pink(0.045, rng), lambda u: 2500.0 - 1600.0 * u, q=0.9, mode="bp"), 0.0008, 11.0)
	anvil = _modes(0.32, [(185, 0.75, 11), (385, 0.48, 17), (680, 0.24, 26)], 0.001, rng)
	sub = _sub_drop(0.75, 185.0, 22.0, dec=2.7, curve=0.45, harmonic=0.65)
	quake = _mul_env(_svf(_brown(0.85, rng), lambda u: 1050.0 - 940.0 * u, q=0.8, mode="lp"), 0.004, 2.6)
	pebbles = _pebble_scatter(rng, 16, t0 + 0.05, 0.65, base_hz=390.0)
	raw = _mix((plunge, 0.55, 0.0), (crack, 1.0, t0), (anvil, 0.72, t0), (sub, 1.25, t0 + 0.006), (quake, 1.05, t0 + 0.008), *pebbles)
	return _finish(_hall_reverb(raw, 0.26, 0.42), 0.94, drive=1.7, lpf_hz=3600.0)


def gen_hammer_shockwave(rng: random.Random) -> list[float]:
	split = _mul_env(_svf(_pink(0.04, rng), lambda u: 2300.0 - 1500.0 * u, q=0.95, mode="bp"), 0.0008, 11.0)
	sub = _sub_drop(0.24, 155.0, 32.0, dec=5.5, harmonic=0.55)
	pebbles = _pebble_scatter(rng, 6, 0.025, 0.20, base_hz=460.0)
	return _finish(_mix((split, 0.85, 0.0), (sub, 1.15, 0.0), *pebbles), 0.88, drive=1.55, lpf_hz=3600.0)


# ==============================================================================
# 6. ULTIMATE (V2)
# ==============================================================================

def gen_ult_cannon_fire(rng: random.Random) -> list[float]:
	sub = _punch_sub(0.34, 168.0, 28.0, decay=4.5, curve=0.45, grit=0.55)
	boom = _shaped_noise(_brown_noise(0.42, rng), 1150.0, 120.0, 0.002, 3.8, q=0.8, mode="lp")
	snap = _shaped_noise(_pink_noise(0.08, rng), 2400.0, 620.0, 0.001, 9.5, q=0.9, mode="bp")
	return _warm_master(_mix((sub, 1.1, 0.0), (boom, 1.0, 0.0), (snap, 0.72, 0.0)), 0.88, 4400.0, 1.75)


def gen_ult_big_explosion(rng: random.Random) -> list[float]:
	snap = _shaped_noise(_pink_noise(0.12, rng), 2600.0, 520.0, 0.001, 7.5, q=0.9, mode="bp")
	sub = _punch_sub(0.95, 165.0, 22.0, decay=2.4, curve=0.45, grit=0.65)
	roar = _shaped_noise(_brown_noise(1.05, rng), 1450.0, 105.0, 0.005, 2.3, q=0.8, mode="lp")
	debris = _shaped_noise(_pink_noise(0.65, rng), 1800.0, 280.0, 0.03, 3.4, q=0.85, mode="bp")
	raw = _mix((snap, 0.9, 0.0), (sub, 1.25, 0.008), (roar, 1.1, 0.01), (debris, 0.65, 0.04))
	return _warm_master(_fantasy_reverb(raw, 0.30, 0.52, 0.48), 0.92, 4600.0, 1.85)


# ==============================================================================
# 7. PHẢN HỒI ĐÁNH TRÚNG, QUÁI & BOSS (V2)
# ==============================================================================

def gen_hit_enemy(rng: random.Random) -> list[float]:
	sub = _punch_sub(0.14, 195.0, 48.0, decay=7.8, curve=0.45, grit=0.55)
	meat = _shaped_noise(_brown_noise(0.13, rng), 1150.0, 220.0, 0.001, 7.2, q=0.85, mode="lp")
	bite = _shaped_noise(_pink_noise(0.045, rng), 2700.0, 820.0, 0.001, 12.0, q=1.0, mode="bp")
	return _warm_master(_mix((sub, 1.15, 0.0), (meat, 1.0, 0.0), (bite, 0.8, 0.0)), 0.88, 5200.0, 1.8)


def gen_hit_armor(rng: random.Random) -> list[float]:
	thud = _punch_sub(0.10, 190.0, 72.0, decay=9.0, grit=0.3)
	clank = _modal_body(0.20, [(390, 0.75, 20), (675, 0.52, 26), (1080, 0.30, 36)], 0.001, 0.02, rng)
	scrape = _shaped_noise(_pink_noise(0.06, rng), 1550.0, 680.0, 0.001, 10.5, q=1.0, mode="bp")
	return _warm_master(_mix((thud, 0.85, 0.0), (clank, 0.92, 0.0), (scrape, 0.38, 0.0)), 0.84, 2800.0, 1.35)


def gen_armor_break(rng: random.Random) -> list[float]:
	# Bão hòa riêng lớp trầm + vỡ đá trước, rồi mới ghép mảnh vỡ sạch để không bị méo gắt
	impact = _warm_drive(
		_mix(
			(_punch_sub(0.28, 170.0, 38.0, decay=5.0, curve=0.45, grit=0.45), 1.05, 0.0),
			(_shaped_noise(_brown_noise(0.30, rng), 1350.0, 220.0, 0.002, 4.8, q=0.85, mode="lp"), 0.95, 0.0),
		),
		1.5,
	)
	shards = [
		(_modal_body(0.16, [(390 + k * 95, 0.52, 25), (710 + k * 115, 0.28, 34)], 0.002), 0.48, k * 0.032)
		for k in range(4)
	]
	return _warm_master(_mix((impact, 1.0, 0.0), *shards), 0.86, 2800.0, 1.0)


def gen_enemy_alert(rng: random.Random) -> list[float]:
	# Báo đòn rõ ràng nhưng trầm ấm, êm tai (không bíp cao gắt)
	p1 = _ks_pluck(329.63, 0.16, rng, 0.28, 0.992)
	p2 = _ks_pluck(493.88, 0.24, rng, 0.28, 0.994)
	raw = _mix((p1, 0.85, 0.0), (p2, 0.95, 0.048))
	return _warm_master(_fantasy_reverb(raw, 0.18, 0.32, 0.16), 0.72, 2200.0, 1.05)


def gen_enemy_purify(rng: random.Random) -> list[float]:
	# Hợp âm thanh tẩy mượt dịu (giảm độ sáng dây & lọc bậc 2 để không cộng dồn dải cao)
	notes = [(261.63, 0.0), (329.63, 0.06), (392.0, 0.12), (493.88, 0.18), (587.33, 0.24)]
	tracks = [(_ks_pluck(f, 0.65, rng, 0.24, 0.996), 0.62, d) for f, d in notes]
	breath = _shaped_noise(_pink_noise(0.45, rng), 650.0, 1450.0, 0.05, 3.8, q=0.9, mode="bp")
	tracks.append((breath, 0.24, 0.05))
	return _warm_master(_fantasy_reverb(_mix(*tracks), 0.34, 0.48, 0.44), 0.76, 2400.0, 1.05)


def gen_enemy_spit(rng: random.Random) -> list[float]:
	wet = _shaped_noise(_pink_noise(0.18, rng), 320.0, 1180.0, 0.01, 5.5, q=1.2, mode="bp", curve=0.6)
	gulp = _punch_sub(0.12, 220.0, 380.0, decay=7.5, curve=0.5, grit=0.2)
	return _warm_master(_mix((wet, 0.9, 0.0), (gulp, 0.65, 0.0)), 0.76, 3600.0, 1.35)


def gen_boss_roar(rng: random.Random) -> list[float]:
	dur = 1.25
	n = _n(dur)
	brown = _brown_noise(dur, rng)
	out = [0.0] * n
	ph1 = ph2 = 0.0
	for i in range(n):
		t = i / SR
		u = i / max(n - 1, 1)
		f0 = 96.0 - 46.0 * (u ** 0.7) + 6.5 * math.sin(TWO_PI * 16.0 * t)
		ph1 += TWO_PI * f0 / SR
		ph2 += TWO_PI * (f0 * 1.49) / SR
		vocal = math.sin(ph1 + 2.1 * math.sin(ph1 * 0.5)) + 0.55 * math.sin(ph2)
		env = _env_ar(t, dur, 0.11, 1.75)
		out[i] = (vocal * 0.75 + brown[i] * 0.65) * env
	out = _svf_sweep(out, 520.0, 190.0, q=1.1, mode="lp")
	breath = _shaped_noise(_pink_noise(dur, rng), 780.0, 240.0, 0.10, 1.9, q=0.9, mode="bp")
	raw = _mix((out, 1.05, 0.0), (breath, 0.65, 0.0))
	return _warm_master(_fantasy_reverb(raw, 0.36, 0.55, 0.50), 0.90, 3400.0, 1.75)


# ==============================================================================
# 8. THẾ GIỚI, GIẢI ĐỐ, VẬT PHẨM & UI (V2)
# ==============================================================================

def gen_object_cut(rng: random.Random) -> list[float]:
	slice_s = _shaped_noise(_pink_noise(0.14, rng), 1900.0, 520.0, 0.004, 6.5, q=1.1, mode="bp")
	wood = _modal_body(0.11, [(235, 0.75, 34), (495, 0.5, 48), (940, 0.25, 68)], 0.001)
	thump = _punch_sub(0.09, 140.0, 55.0, decay=9.0, grit=0.3)
	return _warm_master(_mix((slice_s, 0.8, 0.0), (wood, 0.85, 0.012), (thump, 0.75, 0.008)), 0.80, 4200.0, 1.4)


def gen_water_splash(rng: random.Random) -> list[float]:
	plunge = _punch_sub(0.18, 175.0, 58.0, decay=5.8, grit=0.2)
	body = _shaped_noise(_brown_noise(0.46, rng), 620.0, 180.0, 0.015, 3.6, q=0.8, mode="lp")
	spray = _shaped_noise(_pink_noise(0.48, rng), 850.0, 2100.0, 0.018, 3.8, q=0.9, mode="bp", curve=0.5)
	return _warm_master(_mix((plunge, 0.8, 0.0), (body, 0.9, 0.008), (spray, 0.85, 0.012)), 0.82, 4200.0, 1.3)


def gen_plank_creak_break(rng: random.Random) -> list[float]:
	creak = _modal_body(0.24, [(145, 0.55, 8), (228, 0.45, 10), (365, 0.3, 14)], 0.025)
	snap_lo = _punch_sub(0.12, 165.0, 48.0, decay=8.0, grit=0.45)
	crack = _shaped_noise(_brown_noise(0.16, rng), 1350.0, 260.0, 0.001, 6.8, q=0.9, mode="lp")
	splinter = _modal_body(0.14, [(280, 0.65, 28), (590, 0.45, 40)], 0.001)
	return _warm_master(_mix((creak, 0.55, 0.0), (snap_lo, 0.95, 0.19), (crack, 0.95, 0.19), (splinter, 0.75, 0.195)), 0.84, 4200.0, 1.55)


def gen_lever_gate(rng: random.Random) -> list[float]:
	grind = _shaped_noise(_brown_noise(0.58, rng), 340.0, 110.0, 0.05, 2.2, q=0.9, mode="lp")
	scrape = _shaped_noise(_pink_noise(0.54, rng), 620.0, 240.0, 0.06, 2.5, q=1.0, mode="bp")
	lock_sub = _punch_sub(0.20, 135.0, 38.0, decay=6.0, grit=0.4)
	lock_stone = _modal_body(0.18, [(185, 0.7, 18), (390, 0.4, 26)], 0.002)
	return _warm_master(_mix((grind, 1.0, 0.0), (scrape, 0.55, 0.02), (lock_sub, 1.0, 0.42), (lock_stone, 0.7, 0.42)), 0.84, 3400.0, 1.5)


def gen_day_night_switch(rng: random.Random) -> list[float]:
	gong = _modal_body(1.05, [(146.83, 0.7, 2.4), (220.0, 0.55, 3.0), (293.66, 0.45, 3.6), (440.0, 0.3, 4.5)], 0.015)
	harp = _ks_pluck(587.33, 0.85, rng, 0.38, 0.997)
	wind = _shaped_noise(_pink_noise(0.75, rng), 320.0, 1450.0, 0.10, 2.5, q=1.0, mode="bp", curve=0.7)
	raw = _mix((gong, 0.95, 0.0), (harp, 0.45, 0.08), (wind, 0.55, 0.0))
	return _warm_master(_fantasy_reverb(raw, 0.40, 0.56, 0.55), 0.84, 3600.0, 1.25)


def gen_checkpoint(rng: random.Random) -> list[float]:
	ignite = _shaped_noise(_brown_noise(0.36, rng), 320.0, 1150.0, 0.025, 3.8, q=0.9, mode="bp")
	sub = _punch_sub(0.22, 110.0, 52.0, decay=5.5, grit=0.2)
	notes = [(196.0, 0.02), (246.94, 0.08), (293.66, 0.14), (369.99, 0.20), (440.0, 0.26)]
	tracks = [(ignite, 0.7, 0.0), (sub, 0.6, 0.0)]
	for f, d in notes:
		tracks.append((_ks_pluck(f, 0.78, rng, 0.42, 0.996), 0.62, d))
	return _warm_master(_fantasy_reverb(_mix(*tracks), 0.38, 0.54, 0.52), 0.82, 3800.0, 1.2)


def gen_chest_open(rng: random.Random) -> list[float]:
	latch = _modal_body(0.08, [(540, 0.65, 38), (1120, 0.35, 55)], 0.001)
	wood = _shaped_noise(_brown_noise(0.20, rng), 480.0, 220.0, 0.015, 4.5, q=0.9, mode="bp")
	notes = [(293.66, 0.14), (369.99, 0.22), (440.0, 0.30), (587.33, 0.40)]
	tracks = [(latch, 0.75, 0.0), (wood, 0.55, 0.03)]
	for f, d in notes:
		tracks.append((_ks_pluck(f, 0.68, rng, 0.46, 0.996), 0.68, d))
	return _warm_master(_fantasy_reverb(_mix(*tracks), 0.34, 0.50, 0.45), 0.82, 4200.0, 1.2)


def gen_pickup_material(rng: random.Random) -> list[float]:
	p1 = _ks_pluck(440.0, 0.28, rng, 0.46, 0.995)
	p2 = _ks_pluck(659.25, 0.36, rng, 0.48, 0.995)
	raw = _mix((p1, 0.8, 0.0), (p2, 0.9, 0.065))
	return _warm_master(_fantasy_reverb(raw, 0.26, 0.42, 0.25), 0.72, 4200.0, 1.15)


def gen_pickup_heal(rng: random.Random) -> list[float]:
	notes = [(261.63, 0.0), (329.63, 0.065), (392.0, 0.13), (523.25, 0.20)]
	tracks = [(_ks_pluck(f, 0.52, rng, 0.40, 0.996), 0.65, d) for f, d in notes]
	return _warm_master(_fantasy_reverb(_mix(*tracks), 0.34, 0.48, 0.36), 0.76, 3800.0, 1.15)


def gen_weapon_unlock(rng: random.Random) -> list[float]:
	bass = _modal_body(0.95, [(146.83, 0.65, 2.8), (220.0, 0.4, 3.6)], 0.02)
	notes = [(293.66, 0.0), (369.99, 0.11), (440.0, 0.22), (587.33, 0.34), (739.99, 0.34)]
	tracks = [(bass, 0.7, 0.0)]
	for f, d in notes:
		tracks.append((_ks_pluck(f, 0.90 if d >= 0.32 else 0.48, rng, 0.45, 0.997), 0.68, d))
	return _warm_master(_fantasy_reverb(_mix(*tracks), 0.40, 0.56, 0.55), 0.84, 4200.0, 1.2)


def gen_ui_click(rng: random.Random) -> list[float]:
	wood = _modal_body(0.055, [(320, 0.75, 58), (680, 0.35, 82)], 0.001)
	thump = _punch_sub(0.04, 155.0, 75.0, decay=14.0, grit=0.15)
	return _warm_master(_mix((wood, 0.8, 0.0), (thump, 0.6, 0.0)), 0.56, 2600.0, 1.15)


def gen_ui_hover(rng: random.Random) -> list[float]:
	tick = _modal_body(0.032, [(480, 0.7, 95), (960, 0.25, 130)], 0.001)
	return _warm_master(tick, 0.36, 2400.0, 1.05)


CATALOG = [
	# 1. Di chuyển & Trạng thái Nhân vật (V2; riêng weapon_switch là V3)
	("sfx_footstep_grass.wav", gen_footstep_grass),
	("sfx_footstep_stone.wav", gen_footstep_stone),
	("sfx_footstep_water.wav", gen_footstep_water),
	("sfx_jump.wav", gen_jump),
	("sfx_land.wav", gen_land),
	("sfx_dash.wav", gen_dash),
	("sfx_stamina_empty.wav", gen_stamina_empty),
	("sfx_weapon_switch.wav", gen_weapon_switch),
	("sfx_player_hurt.wav", gen_player_hurt),
	("sfx_player_fall_damage.wav", gen_player_fall_damage),
	("sfx_player_death.wav", gen_player_death),
	# 2. Vũ khí Kiếm (V3)
	("sfx_sword_slash_1.wav", gen_sword_slash_1),
	("sfx_sword_slash_2.wav", gen_sword_slash_2),
	("sfx_sword_slash_3.wav", gen_sword_slash_3),
	("sfx_sword_charge_ready.wav", gen_sword_charge_ready),
	("sfx_sword_getsuga.wav", gen_sword_getsuga),
	("sfx_sword_storm_loop.wav", gen_sword_storm_loop),
	("sfx_sword_storm_explode.wav", gen_sword_storm_explode),
	# 3. Vũ khí Quạt Gió (V3)
	("sfx_fan_swing.wav", gen_fan_swing),
	("sfx_fan_wind_wave.wav", gen_fan_wind_wave),
	("sfx_fan_tornado.wav", gen_fan_tornado),
	# 4. Vũ khí Súng (V3)
	("sfx_gun_shot.wav", gen_gun_shot),
	("sfx_gun_reload.wav", gen_gun_reload),
	("sfx_gun_enhance_toggle.wav", gen_gun_enhance_toggle),
	("sfx_gun_cannonball.wav", gen_gun_cannonball),
	("sfx_gun_kameha_charge.wav", gen_gun_kameha_charge),
	("sfx_gun_kameha_beam.wav", gen_gun_kameha_beam),
	# 5. Vũ khí Búa (V3)
	("sfx_hammer_swing.wav", gen_hammer_swing),
	("sfx_hammer_slam.wav", gen_hammer_slam),
	("sfx_hammer_charge_tier.wav", gen_hammer_charge_tier),
	("sfx_hammer_knockup_slam.wav", gen_hammer_knockup_slam),
	("sfx_hammer_shockwave.wav", gen_hammer_shockwave),
	# 6. Ultimate (V2)
	("sfx_ult_cannon_fire.wav", gen_ult_cannon_fire),
	("sfx_ult_big_explosion.wav", gen_ult_big_explosion),
	# 7. Combat Feedback, Quái & Boss (V2)
	("sfx_hit_enemy.wav", gen_hit_enemy),
	("sfx_hit_armor.wav", gen_hit_armor),
	("sfx_armor_break.wav", gen_armor_break),
	("sfx_enemy_alert.wav", gen_enemy_alert),
	("sfx_enemy_purify.wav", gen_enemy_purify),
	("sfx_enemy_spit.wav", gen_enemy_spit),
	("sfx_boss_roar.wav", gen_boss_roar),
	# 8. Thế giới, Giải đố, Vật phẩm & UI (V2)
	("sfx_object_cut.wav", gen_object_cut),
	("sfx_water_splash.wav", gen_water_splash),
	("sfx_plank_creak_break.wav", gen_plank_creak_break),
	("sfx_lever_gate.wav", gen_lever_gate),
	("sfx_day_night_switch.wav", gen_day_night_switch),
	("sfx_checkpoint.wav", gen_checkpoint),
	("sfx_chest_open.wav", gen_chest_open),
	("sfx_pickup_material.wav", gen_pickup_material),
	("sfx_pickup_heal.wav", gen_pickup_heal),
	("sfx_weapon_unlock.wav", gen_weapon_unlock),
	("sfx_ui_click.wav", gen_ui_click),
	("sfx_ui_hover.wav", gen_ui_hover),
]


def _write_wav(path: Path, samples: list[float]) -> None:
	pcm = struct.pack("<" + "h" * len(samples), *(int(round(_clamp(s) * 32767.0)) for s in samples))
	with wave.open(str(path), "wb") as wf:
		wf.setnchannels(1)
		wf.setsampwidth(2)
		wf.setframerate(SR)
		wf.writeframes(pcm)


def _verify_wav(path: Path) -> tuple[float, float, float, float]:
	assert path.is_file(), f"Thiếu file: {path}"
	with wave.open(str(path), "rb") as wf:
		assert wf.getnchannels() == 1 and wf.getsampwidth() == 2 and wf.getframerate() == SR
		n_frames = wf.getnframes()
		assert n_frames > 0
		raw = wf.readframes(n_frames)
	ints = struct.unpack("<" + "h" * n_frames, raw)
	floats = [v / 32768.0 for v in ints]
	rms = math.sqrt(sum(x * x for x in floats) / n_frames)
	assert rms > 0.005, f"Âm lượng quá nhỏ ({rms:.5f}): {path.name}"
	# Đo trực tiếp năng lượng dải chói > 2.8 kHz (tỉ lệ RMS cao / tổng RMS)
	hi = _highpass(_highpass(floats, 2800.0), 2800.0)
	hi_rms = math.sqrt(sum(x * x for x in hi) / n_frames)
	hi_pct = (hi_rms / max(rms, 1e-9)) * 100.0
	assert hi_pct < 26.0, f"Dải chói > 2.8 kHz quá cao ({hi_pct:.1f}%): {path.name}"
	zcr = sum(1 for i in range(1, n_frames) if (ints[i - 1] < 0) != (ints[i] < 0))
	est_hz = (zcr * SR) / (2.0 * max(n_frames - 1, 1))
	return n_frames / SR, rms, est_hz, hi_pct


def main() -> None:
	os.makedirs(OUT_DIR, exist_ok=True)
	total_bytes = 0
	stats: dict[str, tuple[float, float, float, float]] = {}
	for idx, (filename, builder) in enumerate(CATALOG):
		rng = random.Random(20261130 + idx * 7919)
		samples = builder(rng)
		assert all(math.isfinite(x) for x in samples), f"NaN/Inf trong {filename}"
		out_path = OUT_DIR / filename
		_write_wav(out_path, samples)
		dur, rms, est_hz, hi_pct = _verify_wav(out_path)
		stats[filename] = (dur, rms, est_hz, hi_pct)
		size = out_path.stat().st_size
		total_bytes += size
		print(f"[OK] {filename:<30s} {dur:5.2f}s  RMS={rms:.3f}  ~{est_hz:4.0f}Hz  hi={hi_pct:4.1f}%  {size // 1024:3d} KB")

	assert stats["sfx_sword_slash_1.wav"][2] > stats["sfx_hammer_swing.wav"][2] * 2.0
	assert stats["sfx_hammer_slam.wav"][1] > stats["sfx_fan_swing.wav"][1] * 1.4
	print(f"\nHoàn tất: {len(CATALOG)} file SFX -> {OUT_DIR} ({total_bytes / 1024:.1f} KB) [All <26% harshness >2.8kHz]")


if __name__ == "__main__":
	main()
