// Bộ giới hạn âm thanh Web Audio + trình phát <video> tăng tốc phần cứng cho cutscene chiêu R.
// Được nhúng cùng gl_lazy.js vào html/head_include của preset "Web" và "Web Mobile" qua tools/web/embed_head.py.
(function () {
	var AN = window.AudioNode;
	if (!AN || AN.prototype.__foxyLim) return;
	var orig = AN.prototype.connect;
	AN.prototype.__foxyLim = true;
	AN.prototype.connect = function (dest) {
		var ctx = this.context;
		if (ctx && dest === ctx.destination) {
			var lim = ctx.__foxyLim;
			if (!lim) {
				lim = ctx.createDynamicsCompressor();
				lim.threshold.value = -2;
				lim.knee.value = 6;
				lim.ratio.value = 12;
				lim.attack.value = 0.002;
				lim.release.value = 0.08;
				ctx.__foxyLim = lim;
				orig.call(lim, ctx.destination);
			}
			if (this !== lim) {
				var args = Array.prototype.slice.call(arguments);
				args[0] = lim;
				return orig.apply(this, args);
			}
		}
		return orig.apply(this, arguments);
	};
})();
// Dùng chung bộ đệm âm thanh: Godot (4.7.2, `Sample._duplicateAudioBuffer`) CHÉP cả bài mỗi lần phát – nhạc 100 s ≈ 37 MB,
// vào sân / gặp Boss là thêm một bản chờ dọn. Web Audio cho nhiều nguồn phát chung một AudioBuffer nên trả luôn bản gốc:
// hàm chép gọi `getChannelData` trên bản gốc (chỗ duy nhất) rồi `createBuffer` cùng cỡ. Chỉ áp cho bộ đệm do `createBuffer`
// tạo và đã đổ đủ tiếng. Nâng phiên bản Godot: chạy lại tests/web_audio_share_test.js. So sánh: `?audiocopy=1`.
(function () {
	var C = window.BaseAudioContext || window.AudioContext, A = window.AudioBuffer;
	if (!C || !A || new URLSearchParams((window.location || {}).search || '').get('audiocopy')) return;
	var create = C.prototype.createBuffer, get = A.prototype.getChannelData, put = A.prototype.copyToChannel;
	var filled = new WeakMap();	// bộ đệm → các kênh đã đổ tiếng (mỗi kênh 1 bit)
	var src = null;	// bản gốc đang được chép
	var none = new Float32Array(0);
	C.prototype.createBuffer = function (channels, length, rate) {
		var from = src;
		src = null;
		if (from && from.numberOfChannels === channels && from.length === length && from.sampleRate === rate) return from;
		var b = create.apply(this, arguments);
		filled.set(b, 0);
		if (from) {
			for (var i = 0; i < Math.min(channels, from.numberOfChannels); i++) put.call(b, get.call(from, i), i, 0);
		}
		return b;
	};
	A.prototype.copyToChannel = function (data, channel) {
		if (!data.length) return;
		put.apply(this, arguments);
		if (filled.has(this)) filled.set(this, filled.get(this) | (1 << channel));
	};
	A.prototype.getChannelData = function (channel) {
		if (filled.get(this) !== (1 << this.numberOfChannels) - 1) return get.call(this, channel);
		src = this;
		return none;
	};
})();
(function () {
	var cache = new Map();
	var video = null;
	var doneCb = null;
	function ensureVideo() {
		if (video) return video;
		video = document.createElement('video');
		video.id = 'foxy-cutscene-video';
		video.playsInline = true;
		video.setAttribute('playsinline', '');
		video.setAttribute('webkit-playsinline', '');
		video.preload = 'auto';
		video.style.cssText = 'position:fixed;inset:0;width:100vw;height:100vh;object-fit:contain;background:#000;z-index:99999;display:none;pointer-events:auto;';
		document.body.appendChild(video);
		return video;
	}
	function stop() {
		doneCb = null;
		if (!video) return;
		video.onended = null;
		video.onerror = null;
		try { video.pause(); } catch (_) { }
		video.style.display = 'none';
	}
	function finish() {
		var cb = doneCb;
		stop();
		if (typeof cb === 'function') cb();
	}
	window.__foxyVideo = {
		has: function (id) { return cache.has(id); },
		stop: stop,
		play: function (id, b64, vol, onDone) {
			stop();
			if (!cache.has(id)) {
				if (!b64) {
					if (typeof onDone === 'function') onDone();
					return;
				}
				var bin = atob(b64);
				var u8 = new Uint8Array(bin.length);
				for (var i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i);
				cache.set(id, URL.createObjectURL(new Blob([u8], { type: 'video/mp4' })));
			}
			var v = ensureVideo();
			doneCb = onDone || null;
			v.src = cache.get(id);
			var nv = Number(vol);
			if (isNaN(nv)) nv = 0.8;
			v.volume = Math.max(0, Math.min(1, nv));
			v.muted = (v.volume <= 0.001);
			v.currentTime = 0;
			v.style.display = 'block';
			v.onended = finish;
			v.onerror = finish;
			var p = v.play();
			if (p && p.catch) {
				p.catch(function () {
					v.muted = true;
					var p2 = v.play();
					if (p2 && p2.catch) p2.catch(finish);
				});
			}
		}
	};
})();
