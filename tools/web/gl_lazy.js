// Lớp đệm WebGL cho bản web (12/2026) – nhúng vào trang xuất bằng `python tools/web/embed_head.py` (html/head_include).
//
// 1. `getParameter(SCISSOR_TEST)`: emscripten hỏi câu này mỗi khung lúc đưa hình lên màn (blitOffscreenFramebuffer);
//    trình duyệt phải chờ GPU xử lý hết lệnh trước đó mới trả lời (13–35 ms / khung trên máy thử) → `isEnabled` cho
//    cùng giá trị từ bộ nhớ đệm, không phải chờ.
// 2. Biên dịch khi cần: Godot dựng 5 chương trình cho MỖI shader (thường, instancing, 2 bản chỉ độ sâu, 1 bản theo
//    tính năng của màn) dù khung hình chỉ dùng 1–2 → ở đây chỉ ghi nhớ mã nguồn + các lệnh cài đặt, tới lần vẽ đầu
//    tiên mới biên dịch thật. Hai chương trình mã giống hệt nhau (vật liệu chỉ khác kiểu trộn màu) dùng chung 1 bản.
// 3. Bỏ phóng to lớp ĐỘ SÂU: tỉ lệ render 3D < 1 (mức Thấp / Vừa) thì Godot chép ảnh 3D sang khung màn hình bằng 1 lượt
//    vẽ, rồi `blitFramebuffer` thêm độ sâu + stencil có đổi cỡ. Chrome / Edge trên Windows (ANGLE → Direct3D 11) không
//    phóng được stencil trên GPU nên đọc ngược về CPU: ~8 ms GPU + chờ đồng bộ mỗi khung (đo Intel UHD, map Rừng mức
//    Thấp 42 → 73 FPS khi bỏ). Sau bước đó chỉ còn vẽ 2D (không thử độ sâu) → bỏ hẳn. Cùng cỡ thì giữ nguyên.
//    Giữ lại để so sánh: `?depthblit=1`.
// Tắt để so sánh: `?nolazy=1`. Số liệu: `window.__glz`.
(function () {
	var W = window.WebGL2RenderingContext;
	if (!W) return;
	var P = W.prototype, O = {};
	Object.getOwnPropertyNames(P).forEach(function (n) {
		var d = Object.getOwnPropertyDescriptor(P, n);
		if (typeof d.value === 'function') O[n] = d.value;
	});
	P.getParameter = function (p) { return p === 3089 ? this.isEnabled(3089) : O.getParameter.call(this, p); };
	if (!new URLSearchParams(location.search).get('depthblit')) {
		P.blitFramebuffer = function (a, b, c, d, e, f, g, h, mask, filter) {
			if ((mask & 0x500) && (Math.abs(c - a) !== Math.abs(g - e) || Math.abs(d - b) !== Math.abs(h - f))) {
				mask &= ~0x500;	// DEPTH_BUFFER_BIT | STENCIL_BUFFER_BIT
				if (!mask) return;
			}
			O.blitFramebuffer.call(this, a, b, c, d, e, f, g, h, mask, filter);
		};
	}
	if (new URLSearchParams(location.search).get('nolazy')) return;

	var S = window.__glz = { asked: 0, linked: 0, shared: 0, ms: 0, log: [] };
	var cache = new Map();	// mã nguồn → {r: chương trình thật, n: số nơi dùng}
	// Chương trình không còn ai dùng (n = 0) KHÔNG xóa ngay mà giữ lại tối đa IDLE_MAX cái (bỏ cái cũ nhất): vật liệu bị
	// giải phóng rồi tạo lại (hiệu ứng sinh ra rồi mất, shader nạp bằng load()) khỏi phải biên dịch lại – trước đây mỗi lần
	// như vậy khựng 15–120 ms trên điện thoại.
	var idle = new Set(), IDLE_MAX = 400;
	var SRC = new URLSearchParams(location.search).get('glsrc');
	if (SRC) S.src = [];
	var cur = null;	// trạng thái chương trình đang chọn
	function st(p) { return p._z || (p._z = { p: p, sh: [], at: [], tf: null, ok: false, e: null, L: {}, u: new Map(), b: [], bb: {}, A: null }); }
	function Loc(s, name) { this.s = s; this.name = name; this.r = undefined; }

	// Danh sách uniform đọc từ mã nguồn (gồm cả cái nằm trong #if không dùng – lúc biên dịch xong thì vị trí = null, ghi
	// vào đó là lệnh rỗng, đúng như vị trí −1 của GL)
	function actives(s) {
		if (s.A) return s.A;
		var out = [], seen = {}, def = {};
		s.sh.forEach(function (h) {
			var t = (h._src || '').replace(/\/\*[\s\S]*?\*\//g, ' ').replace(/\/\/[^\n]*/g, ''), m;
			var rd = /^[ \t]*#define[ \t]+(\w+)[ \t]+\(?(\d+)u?\)?[ \t]*$/gm;
			while ((m = rd.exec(t))) def[m[1]] = Math.max(def[m[1]] || 0, +m[2]);
			var re = /\buniform\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+(\w+)\s*(?:\[\s*(\w+)\s*\])?\s*(?:=[^;]*)?;/g;
			while ((m = re.exec(t))) {
				if (seen[m[1]]) continue;
				seen[m[1]] = 1;
				var n = m[2] === undefined ? 1 : (/^\d+$/.test(m[2]) ? +m[2] : def[m[2]] || 1);
				out.push({ name: m[2] === undefined ? m[1] : m[1] + '[0]', size: n, type: 0 });
			}
		});
		return (s.A = out);
	}

	function build(gl, s) {
		var key = s.sh.map(function (h) { return h._src; }).join('\u0001') + '\u0001' + s.at.join(';') + '\u0001' + (s.tf ? s.tf[0].join(',') + s.tf[1] : '');
		var e = cache.get(key);
		if (e) {
			S.shared++;
			idle.delete(e);
		} else {
			var t0 = performance.now(), hs = [];
			s.sh.forEach(function (h) {
				var x = O.createShader.call(gl, h._type);
				O.shaderSource.call(gl, x, h._src);
				O.compileShader.call(gl, x);
				O.attachShader.call(gl, s.p, x);
				hs.push(x);
			});
			s.at.forEach(function (a) { O.bindAttribLocation.call(gl, s.p, a[0], a[1]); });
			if (s.tf) O.transformFeedbackVaryings.call(gl, s.p, s.tf[0], s.tf[1]);
			O.linkProgram.call(gl, s.p);
			if (!O.getProgramParameter.call(gl, s.p, 35714) && !gl.isContextLost())
				console.error('gl_lazy: lỗi shader', O.getProgramInfoLog.call(gl, s.p), hs.map(function (x) { return O.getShaderInfoLog.call(gl, x); }).join('\n'));
			hs.forEach(function (x) { O.detachShader.call(gl, s.p, x); O.deleteShader.call(gl, x); });
			e = { r: s.p, n: 0, key: key };
			cache.set(key, e);
			S.linked++;
			var dt = performance.now() - t0;
			S.ms += dt;
			S.log.push([t0 | 0, dt | 0]);
			if (SRC) {	// `?glsrc=1`: ghi tên các biến của shader vừa biên dịch (để biết shader nào) vào __glz.src
				var names = (s.sh.map(function (h) { return h._src; }).join('\n').match(/\b(?:uniform|in)\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+\w+/g) || []);
				S.src.push([t0 | 0, dt | 0, names.slice(-10).map(function (x) { return x.split(/\s+/).pop(); }).join(',')]);
			}
			if (S.log.length > 2000) S.log.shift();
		}
		e.n++;
		s.e = e;
		s.ok = true;
		for (var name in s.bb) bindBlock(gl, s, name, s.bb[name]);
	}
	function bindBlock(gl, s, name, v) {
		var i = O.getUniformBlockIndex.call(gl, s.e.r, name);
		if (i !== 4294967295) O.uniformBlockBinding.call(gl, s.e.r, i, v);
	}
	// Trước lệnh vẽ: chương trình đang chọn chưa có thật → biên dịch, chọn, ghi lại các uniform đã đặt
	function ready(gl) {
		var s = cur;
		if (!s.ok) build(gl, s);
		O.useProgram.call(gl, s.e.r);
		s.u.forEach(function (v, l) { l.r = O.getUniformLocation.call(gl, s.e.r, l.name); O[v[0]].call(gl, l.r, v[1], v[2], v[3], v[4]); });
		s.u.clear();
		s.live = true;
	}

	// `?cold=1`: thêm một dòng ghi chú khác nhau mỗi lần mở trang → trình duyệt không lấy được bản đã biên dịch lần trước
	var salt = new URLSearchParams(location.search).get('cold') ? '\n//' + Date.now() + '\n' : '';
	P.shaderSource = function (h, t) { h._src = t + salt; };
	P.createShader = function (t) { var h = O.createShader.call(this, t); if (h) { h._type = t; h._src = ''; } return h; };
	P.compileShader = function () { };
	P.getShaderParameter = function (h, n) { return n === 35713 ? true : O.getShaderParameter.call(this, h, n); };
	P.getShaderInfoLog = function () { return ''; };
	P.getShaderSource = function (h) { return h._src; };
	P.attachShader = function (p, h) { st(p).sh.push(h); };
	P.detachShader = function () { };
	P.bindAttribLocation = function (p, i, n) { st(p).at.push([i, n]); };
	P.transformFeedbackVaryings = function (p, v, m) { st(p).tf = [Array.prototype.slice.call(v), m]; };
	P.linkProgram = function (p) { st(p); S.asked++; };
	P.getProgramInfoLog = function () { return ''; };
	P.getProgramParameter = function (p, n) {
		if (n === 35714) return true;
		var s = st(p);
		if (n === 35718) return actives(s).length;
		if (!s.ok) build(this, s);
		return O.getProgramParameter.call(this, s.e.r, n);
	};
	P.getActiveUniform = function (p, i) { return actives(st(p))[i]; };
	P.getAttribLocation = function (p, n) { var s = st(p); if (!s.ok) build(this, s); return O.getAttribLocation.call(this, s.e.r, n); };
	P.getUniformLocation = function (p, n) { var s = st(p); return s.L[n] || (s.L[n] = new Loc(s, n)); };
	P.getUniformBlockIndex = function (p, n) { var b = st(p).b, i = b.indexOf(n); return i >= 0 ? i : b.push(n) - 1; };
	P.uniformBlockBinding = function (p, i, v) { var s = st(p), n = s.b[i]; s.bb[n] = v; if (s.ok) bindBlock(this, s, n, v); };
	P.useProgram = function (p) {
		if (!p) { cur = null; return O.useProgram.call(this, null); }
		var s = cur = st(p);
		s.live = s.ok && s.u.size === 0;
		if (s.live) O.useProgram.call(this, s.e.r);
	};
	P.deleteProgram = function (p) {
		if (!p) return;
		var s = st(p), e = s.e;
		if (e && --e.n === 0) {
			idle.add(e);
			if (idle.size > IDLE_MAX) {
				var old = idle.values().next().value;
				idle.delete(old);
				cache.delete(old.key);
				O.deleteProgram.call(this, old.r);
			}
		}
		if ((!e || e.r !== p)) O.deleteProgram.call(this, p);
	};
	Object.keys(O).forEach(function (n) {
		var f = O[n];
		if (/^uniform(Matrix)?\d/.test(n)) {
			P[n] = function (l, a, b, c, d) {
				if (!l) return;
				var s = l.s;
				if (s.live && s === cur) {
					if (l.r === undefined) l.r = O.getUniformLocation.call(this, s.e.r, l.name);
					if (l.r !== null) f.call(this, l.r, a, b, c, d);
					return;
				}
				// chưa vẽ lần nào: giữ giá trị cuối (chép ra – vùng nhớ của game còn đổi)
				if (/^uniformMatrix/.test(n)) {
					b = (c !== undefined) ? b.slice(c, d ? c + d : undefined) : b.slice();
					c = d = undefined;
				} else if (/v$/.test(n)) {
					a = (b !== undefined) ? a.slice(b, c ? b + c : undefined) : a.slice();
					b = c = undefined;
				}
				s.u.set(l, [n, a, b, c, d]);
			};
		} else if (/^draw(Arrays|Elements|RangeElements)/.test(n) || n === 'beginTransformFeedback') {
			P[n] = function (a, b, c, d, e, g) {
				if (cur && !cur.live) ready(this);
				return f.call(this, a, b, c, d, e, g);
			};
		}
	});
	var gp = P.getParameter;
	P.getParameter = function (p) { return p === 35725 ? (cur ? cur.p : null) : gp.call(this, p); };
})();
