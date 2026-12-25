// Lớp đệm web: Godot phát mẫu âm thì CHÉP cả bài (nhạc 100 s ≈ 37 MB) – `web_media.js` phải cho dùng chung bản gốc.
// Chạy: node tests/web_audio_share_test.js      (giả lập Web Audio; `duplicate` / `register` chép nguyên từ index.js Godot 4.7.2)
const fs = require('fs'), path = require('path');
let made = 0, fails = 0;
const check = (ok, msg) => { console.log((ok ? '  PASS  ' : '  FAIL  ') + msg); if (!ok) fails++; };

class AudioBuffer {
	constructor(ch, len, rate) { this.d = Array.from({ length: ch }, () => new Float32Array(len)); this.numberOfChannels = ch; this.length = len; this.sampleRate = rate; }
	getChannelData(i) { return this.d[i]; }
	copyToChannel(src, i, at = 0) { this.d[i].set(src.subarray(0, this.length - at), at); }
}
class BaseAudioContext { createBuffer(c, l, r) { made += c * l * 4; return new AudioBuffer(c, l, r); } }
class AudioNode { connect(d) { return d; } }
globalThis.window = globalThis;
Object.assign(globalThis, { AudioBuffer, BaseAudioContext, AudioNode, AudioContext: BaseAudioContext });
(0, eval)(fs.readFileSync(path.join(__dirname, '../tools/web/web_media.js'), 'utf8'));

const ctx = new BaseAudioContext();
function register(left, right) {
	const b = ctx.createBuffer(2, left.length, 44100);
	b.copyToChannel(new Float32Array(left), 0, 0);
	b.copyToChannel(new Float32Array(right), 1, 0);
	return b;
}
function duplicate(src) {
	const channels = new Array(src.numberOfChannels);
	for (let i = 0; i < src.numberOfChannels; i++) { const channel = new Float32Array(src.getChannelData(i)); channels[i] = channel; }
	const buffer = ctx.createBuffer(2, src.length, src.sampleRate);
	for (let i = 0; i < channels.length; i++) buffer.copyToChannel(channels[i], i, 0);
	return buffer;
}
const real = (b) => b.d.map((x) => Array.from(x).join());

const song = register([.1, .2, .3, .4], [.5, .6, .7, .8]), sfx = register([1, 2], [3, 4]);
const before = real(song), size = made;
const a = duplicate(song), b = duplicate(song), c = duplicate(sfx);
check(made === size, 'phát lại không cấp thêm bộ nhớ (thêm ' + (made - size) + ' byte)');
check(a === song && b === song && c === sfx, 'mỗi lượt phát dùng đúng bản gốc của bài đó');
check(real(song).join('|') === before.join('|') && real(c)[1] === '3,4', 'dữ liệu âm thanh giữ nguyên sau nhiều lượt phát');

const other = register([9, 9, 9, 9], [8, 8, 8, 8]);
check(other !== song && real(other)[0] === '9,9,9,9', 'bài mới cùng độ dài vẫn có bộ đệm riêng');

const mic = new AudioBuffer(2, 4, 44100);           // bộ đệm của ScriptProcessor (tiếng trộn mỗi khung) – không do createBuffer tạo
mic.getChannelData(0)[1] = 7;
check(mic.getChannelData(0).length === 4 && mic.d[0][1] === 7, 'bộ đệm trộn tiếng của trình duyệt đọc / ghi như thường');

const odd = register([1, 2, 3, 4], [5, 6, 7, 8]);   // nếu bản Godot sau đổi cách chép: không được mất tiếng
const ch = [new Float32Array(odd.getChannelData(0)), new Float32Array(odd.getChannelData(1))];
const half = ctx.createBuffer(2, 2, 44100);
half.copyToChannel(ch[0], 0, 0); half.copyToChannel(ch[1], 1, 0);
check(half !== odd && real(half)[0] === '1,2' && real(half)[1] === '5,6', 'tạo bộ đệm khác cỡ thì vẫn chép đủ tiếng');
console.log('KẾT QUẢ: ' + fails + ' FAIL');
process.exit(fails ? 1 : 0);
