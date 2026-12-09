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


roots = ['project.godot'] + [p for p in files if p.startswith(('data/', 'assets/audio/', 'autoload/'))]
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
