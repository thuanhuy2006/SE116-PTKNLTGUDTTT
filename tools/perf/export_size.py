"""Ước tính dung lượng gói xuất (.pck) và tìm file không scene / script nào tham chiếu.

Chạy: python tools/perf/export_size.py .   (xem PROCESS.md – "Công cụ đo")
- Cỡ file có .import = cỡ bản đã import trong .godot/imported (chính là thứ vào .pck).
- "Có tham chiếu" = đi từ project.godot, autoload/, data/, assets/audio/ theo mọi chuỗi res:// và uid:// trong file.
- Đường dẫn ghép chuỗi lúc chạy (format, DirAccess) KHÔNG dò được: trước khi loại file nào khỏi bản xuất, grep tên file
  và chơi thử bản xuất. Thư mục bắt đầu bằng "." (.superpowers…) Godot không xuất – bỏ qua dòng của chúng.
"""
import os, re, collections, sys
os.chdir(sys.argv[1])
EXCL = ('tests/', 'tools/', 'docs/', 'assets/models/puzzles/desert/renders/', 'assets/cuscene/temp_frames/', '.godot/', '.git/')
files = {}
uidmap = {}
for dp, dn, fn in os.walk('.'):
    rel = dp[2:].replace(os.sep, '/') + '/' if dp != '.' else ''
    if rel.startswith(EXCL) or os.path.exists(os.path.join(dp, '.gdignore')):
        dn[:] = []
        continue
    for f in fn:
        p = rel + f
        fp = os.path.join(dp, f)
        if f.endswith('.uid'):
            u = open(fp, encoding='utf-8', errors='ignore').read().strip()
            uidmap[u] = p[:-4]
            continue
        if f.endswith('.import'):
            t = open(fp, encoding='utf-8', errors='ignore').read()
            m = re.search(r'uid="(uid://[a-z0-9]+)"', t)
            if m:
                uidmap[m.group(1)] = p[:-7]
            continue
        files[p] = fp
for p, fp in files.items():
    if p.endswith(('.tscn', '.tres')):
        h = open(fp, encoding='utf-8', errors='ignore').read(400)
        m = re.search(r'uid="(uid://[a-z0-9]+)"', h)
        if m:
            uidmap[m.group(1)] = p


def size(p):
    ip = files[p] + '.import'
    if os.path.exists(ip):
        t = open(ip, encoding='utf-8', errors='ignore').read()
        s = 0
        for d in set(re.findall(r'"res://(\.godot/imported/[^"]+)"', t)):
            if os.path.exists(d):
                s += os.path.getsize(d)
        return s
    return os.path.getsize(files[p])


MEDIA = ('.png', '.jpg', '.jpeg', '.webp', '.ogg', '.wav', '.mp3', '.ogv', '.ttf', '.otf', '.svg', '.exr', '.hdr')


def refs(p):
    fp = files.get(p)
    if fp is None or p.endswith(MEDIA):
        return []
    b = open(fp, 'rb').read()
    out = [x.decode('utf-8', 'ignore') for x in re.findall(rb'res://([^"\'\s\x00)\]]+)', b)]
    out += [uidmap.get(u.decode(), '') for u in re.findall(rb'(uid://[a-z0-9]+)', b)]
    return [o for o in out if o]


# Gốc: project.godot, dữ liệu, nhạc, và MỌI script (script chỉ được gọi qua class_name – vd `DesertAshAdder.PoisonPuddle.new()`
# – không có đường dẫn nào trỏ tới, nhưng thứ nó preload / load vẫn phải giữ) → bảo thủ: thà giữ thừa còn hơn thiếu.
roots = ['project.godot'] + [p for p in files if p.startswith(('data/', 'assets/audio/', 'autoload/')) or p.endswith('.gd')]
seen = set()
stack = list(roots)
while stack:
    p = stack.pop()
    if p in seen:
        continue
    seen.add(p)
    for r in refs(p):
        r = r.split('::')[0]
        if r.endswith('/'):
            stack += [q for q in files if q.startswith(r) and q not in seen]
        elif r in files and r not in seen:
            stack.append(r)
for p in list(seen):
    if p.endswith(('.glb', '.gltf', '.fbx', '.blend')):
        d = os.path.dirname(p) + '/'
        for q in files:
            if q.startswith(d) and q.endswith(('.png', '.jpg', '.jpeg')):
                seen.add(q)
SKIP = ('.md', '.txt', '.py', '.blend', '.blend1', '.gdignore', '.gitignore', '.gitattributes', '.log')
tot_all = tot_used = 0
unused = collections.Counter()
unused_files = []
used_by_ext = collections.Counter()
for p in files:
    if p.endswith(SKIP):
        continue
    s = size(p)
    tot_all += s
    if p in seen:
        tot_used += s
        used_by_ext[os.path.splitext(p)[1].lower()] += s
    else:
        unused['/'.join(p.split('/')[:2])] += s
        unused_files.append((s, p))
print('tong (uoc tinh pck) %.0f MB, co tham chieu %.0f MB, khong tham chieu %.0f MB' % (tot_all / 1e6, tot_used / 1e6, (tot_all - tot_used) / 1e6))
print('-- phan co dung, theo loai')
for k, v in used_by_ext.most_common(10):
    print('  %-8s %.1f MB' % (k, v / 1e6))
print('-- khong tham chieu, theo thu muc')
for k, v in unused.most_common(14):
    print('  %-34s %.1f MB' % (k, v / 1e6))
print('-- file lon khong tham chieu')
for s, p in sorted(unused_files, reverse=True)[:22]:
    print('  %.1f MB %s' % (s / 1e6, p))


def image_info(p):
    """(rộng, cao) của ảnh png / jpg gốc, (0, 0) nếu không đọc được."""
    import struct
    try:
        with open(files[p], 'rb') as f:
            b = f.read(64 * 1024)
        if b[1:4] == b'PNG':
            return struct.unpack('>II', b[16:24])
        i = 2
        while i < len(b) - 9:
            if b[i] != 0xFF:
                i += 1
                continue
            m = b[i + 1]
            if m in (0xC0, 0xC1, 0xC2):
                h, w = struct.unpack('>HH', b[i + 5:i + 9])
                return w, h
            i += 2 + struct.unpack('>H', b[i + 2:i + 4])[0]
    except OSError:
        pass
    return 0, 0


# --top N: ảnh ĐANG DÙNG lớn nhất kèm cỡ gốc, giới hạn cỡ khi import, kiểu nén
if '--top' in sys.argv:
    n = int(sys.argv[sys.argv.index('--top') + 1])
    MODES = {'0': 'Lossless', '1': 'Lossy', '2': 'VRAM', '3': 'VRAM-raw', '4': 'Basis'}
    rows = []
    for p in seen:
        if p not in files or not p.endswith(('.png', '.jpg', '.jpeg', '.webp')):
            continue
        t = open(files[p] + '.import', encoding='utf-8', errors='ignore').read() if os.path.exists(files[p] + '.import') else ''
        mode = re.search(r'compress/mode=(\d)', t)
        lim = re.search(r'process/size_limit=(\d+)', t)
        w, h = image_info(p)
        rows.append((size(p), p, w, h, MODES.get(mode.group(1), '?') if mode else '?', int(lim.group(1)) if lim else 0))
    print('-- anh dang dung lon nhat (MB da import | goc WxH | gioi han | nen)')
    for s, p, w, h, mo, li in sorted(rows, reverse=True)[:n]:
        print('  %5.2f MB  %5dx%-5d lim=%-4d %-8s %s' % (s / 1e6, w, h, li, mo, p))

# --by-dir: dung lượng phần ĐANG DÙNG theo thư mục (3 cấp) – tìm chỗ nặng
if '--by-dir' in sys.argv:
    by_dir = collections.Counter()
    cnt = collections.Counter()
    for p in seen:
        if p in files and not p.endswith(SKIP):
            k = '/'.join(p.split('/')[:3])
            by_dir[k] += size(p)
            cnt[k] += 1
    print('-- phan dang dung theo thu muc')
    for k, v in by_dir.most_common(30):
        print('  %6.1f MB %4d file  %s' % (v / 1e6, cnt[k], k))

# --dups: ảnh ĐANG DÙNG trùng nội dung (cùng mã băm file gốc) – mỗi bản sao import riêng, vào gói riêng
if '--dups' in sys.argv:
    import hashlib
    groups = collections.defaultdict(list)
    for p in seen:
        if p in files and p.endswith(('.png', '.jpg', '.jpeg', '.webp')):
            groups[hashlib.md5(open(files[p], 'rb').read()).hexdigest()].append(p)
    waste = 0
    rows = []
    for h, ps in groups.items():
        if len(ps) > 1:
            ps.sort(key=len)
            extra = sum(size(q) for q in ps[1:])
            waste += extra
            rows.append((extra, len(ps), ps[0]))
    print('-- anh trung noi dung: %d nhom, du %.1f MB (giu 1 ban moi nhom)' % (len(rows), waste / 1e6))
    by_folder = collections.Counter()
    for extra, n, p in rows:
        by_folder['/'.join(p.split('/')[:3])] += extra
    for k, v in by_folder.most_common(12):
        print('  %6.1f MB  %s' % (v / 1e6, k))

# --excludes: gợi ý mẫu loại khỏi bản xuất – thư mục mà MỌI file bên trong đều không được dùng (lấy cấp cao nhất),
# cộng file lẻ không dùng lớn hơn 64 KB. Mẫu dạng "thư_mục/*" hoặc đường dẫn file, đúng cú pháp exclude_filter.
if '--excludes' in sys.argv:
    in_scope = [p for p in files if not p.endswith(SKIP)]
    dir_all_unused = {}
    for p in in_scope:
        parts = p.split('/')
        for i in range(1, len(parts)):
            d = '/'.join(parts[:i])
            dir_all_unused[d] = dir_all_unused.get(d, True) and (p not in seen)
    dirs = sorted(d for d, ok in dir_all_unused.items() if ok)
    top_dirs = [d for d in dirs if not any(d.startswith(o + '/') for o in dirs if o != d)]
    pats = []
    saved = 0
    for d in top_dirs:
        s = sum(size(p) for p in in_scope if p.startswith(d + '/'))
        if s > 0:
            pats.append((s, d + '/*'))
            saved += s
    for p in in_scope:
        if p in seen or any(p.startswith(d + '/') for d in top_dirs):
            continue
        s = size(p)
        if s >= 64 * 1024:
            pats.append((s, p))
            saved += s
    print('-- goi y exclude: %d mau, tiet kiem ~%.1f MB' % (len(pats), saved / 1e6))
    for s, pat in sorted(pats, reverse=True):
        print('  %6.2f MB  %s' % (s / 1e6, pat))
