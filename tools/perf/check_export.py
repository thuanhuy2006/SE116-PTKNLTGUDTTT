"""Kiểm tra bộ lọc xuất (export_presets.cfg) trước khi xuất bản Web / Windows.

Chạy:  python tools/perf/check_export.py [--preset pc] [--unused N] [--try "mẫu1, mẫu2"]

- Đọc `exclude_filter` của preset, tính file nào sẽ vào gói (Godot: mẫu khớp cả đường dẫn, `*` khớp cả dấu /,
  không phân biệt hoa thường; thư mục bắt đầu bằng "." hoặc có .gdignore không bao giờ được xuất).
- LỖI = file được xuất tham chiếu tới file / class_name bị loại → bản xuất hỏng (vd 12/2026: loại `tools/*` làm
  map Đầm lầy hỏng vì `SwampPlankKit`, `SwampCulvertBuilder`… nằm trong tools/). Thoát mã 1 nếu có lỗi.
- Tham chiếu được dò: chuỗi res:// và uid:// trong mọi file văn bản; tên class_name trong code GDScript (bỏ comment /
  chuỗi); chuỗi thư mục "res://…/" (vd `SwampPlankKit.DIR + "…"`) = giữ cả thư mục (trừ thư mục 1 cấp như
  "res://levels/" – chỉ dùng so tiền tố); chuỗi có %s / %d = mẫu đại diện;
  thư mục truyền cho DirAccess (`@export_dir`) được dò như chuỗi thư mục.
- `--unused N`: liệt kê N file được xuất mà không đi tới được từ project.godot (gợi ý loại thêm). Vẫn phải chạy thử bản
  xuất: đường dẫn ghép lúc chạy theo kiểu khác (nối biến, đọc từ file cấu hình lạ) không dò được.
- `--try`: thêm mẫu loại tạm thời (không sửa file) để thử trước.
- `--godot <exe>` (hoặc biến môi trường GODOT): đọc phụ thuộc của file .scn / .res / .meshlib… nhị phân (nén zstd – Python không đọc
  được) bằng Godot (`tools/perf/dump_deps.gd`). Thiếu thì file nhị phân bị coi là không tham chiếu gì → kết quả "không
  dùng" sai (vd đồ trang trí trong desert_decor.scn) – luôn chạy kèm Godot trước khi loại file.
"""
import os, re, sys, collections, fnmatch

ROOT = '.'
args = sys.argv[1:]
preset_name = 'pc'
unused_n = 0
extra = []
godot = os.environ.get('GODOT', '')
i = 0
while i < len(args):
    a = args[i]
    if a == '--preset':
        preset_name = args[i + 1]; i += 1
    elif a == '--unused':
        unused_n = int(args[i + 1]); i += 1
    elif a == '--list':
        i += 1
    elif a == '--godot':
        godot = args[i + 1]; i += 1
    elif a == '--try':
        extra += [x.strip() for x in args[i + 1].split(',') if x.strip()]; i += 1
    i += 1

# ---- preset
cfg = open('export_presets.cfg', encoding='utf-8').read()
excl = None
for block in re.split(r'\n(?=\[preset\.\d+\]\n)', cfg):
    if re.search(r'^name="%s"' % re.escape(preset_name), block, re.M):
        m = re.search(r'^exclude_filter="([^"]*)"', block, re.M)
        excl = [x.strip() for x in m.group(1).split(',') if x.strip()] if m else []
if excl is None:
    sys.exit('Không thấy preset "%s"' % preset_name)
patterns = [p.lower() for p in excl + extra]


def excluded(p):
    q = p.lower()
    return any(fnmatch.fnmatchcase(q, pat) or fnmatch.fnmatchcase('res://' + q, pat) for pat in patterns)


# ---- liệt kê file dự án
# Không phải tài nguyên Godot (không bao giờ vào gói) – mọi đuôi khác coi như có thể vào gói (.meshlib, .material…)
NON_RES = ('.uid', '.import', '.md', '.txt', '.py', '.pyc', '.blend', '.blend1', '.cfg', '.log', '.mp4', '.mov', '.zip',
           '.psd', '.kra', '.xcf', '.bat', '.sh', '.ps1', '.gitignore', '.gitattributes', '.gdignore', '.spp', '.fbx.meta')
TEXT_EXT = ('.gd', '.tscn', '.tres', '.json', '.gdshader', '.gdshaderinc', '.godot')
files = {}       # đường dẫn → đường dẫn đĩa (chỉ file có thể vào gói)
uidmap = {}
for dp, dn, fn in os.walk(ROOT):
    rel = '' if dp == ROOT else dp[len(ROOT) + 1:].replace(os.sep, '/') + '/'
    if any(part.startswith('.') for part in rel.split('/') if part) or os.path.exists(os.path.join(dp, '.gdignore')):
        dn[:] = []
        continue
    for f in fn:
        p = rel + f
        fp = os.path.join(dp, f)
        if f.endswith('.uid'):
            uidmap[open(fp, encoding='utf-8', errors='ignore').read().strip()] = p[:-4]
        elif f.endswith('.import'):
            m = re.search(r'uid="(uid://[a-z0-9]+)"', open(fp, encoding='utf-8', errors='ignore').read())
            if m:
                uidmap[m.group(1)] = p[:-7]
            files[p[:-7]] = fp[:-7]
        elif not f.lower().endswith(NON_RES) and not f.startswith('.'):
            files[p] = fp
for p, fp in files.items():
    if p.endswith(('.tscn', '.tres')):
        m = re.search(r'uid="(uid://[a-z0-9]+)"', open(fp, encoding='utf-8', errors='ignore').read(400))
        if m:
            uidmap[m.group(1)] = p
exported = {p for p in files if not excluded(p)}
dirs_of = collections.defaultdict(list)
for p in files:
    d = p.rsplit('/', 1)[0] + '/' if '/' in p else ''
    while True:
        dirs_of[d].append(p)
        if not d:
            break
        d = d[:-1].rsplit('/', 1)[0] + '/' if '/' in d[:-1] else ''


def size(p):
    """Cỡ thứ vào gói: bản đã import trong .godot/imported nếu có."""
    ip = files[p] + '.import'
    if os.path.exists(ip):
        s = 0
        for d in set(re.findall(r'"res://(\.godot/imported/[^"]+)"', open(ip, encoding='utf-8', errors='ignore').read())):
            if os.path.exists(d):
                s += os.path.getsize(d)
        return s
    return os.path.getsize(files[p])


# ---- phụ thuộc file nhị phân (.scn / .res) – nhờ Godot đọc
bin_deps = collections.defaultdict(list)
if godot:
    import subprocess, tempfile
    out = os.path.join(tempfile.gettempdir(), 'foxy_dump_deps.txt')
    subprocess.run([godot, '--headless', '--path', '.', '--script', 'res://tools/perf/dump_deps.gd', '--', out],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=600)
    for line in open(out, encoding='utf-8', errors='ignore'):
        a, _, b = line.rstrip('\n').partition('\t')
        if a.startswith('res://') and b:
            bin_deps[a[6:]].append(b)
    print('(đã đọc phụ thuộc %d file nhị phân bằng Godot)' % len(bin_deps))
else:
    print('CẢNH BÁO: không có --godot / GODOT – phụ thuộc trong file .scn / .res nhị phân không được dò.')

# ---- class_name
class_file = {}
for p in files:
    if p.endswith('.gd'):
        m = re.search(r'^class_name\s+(\w+)', open(files[p], encoding='utf-8', errors='ignore').read(), re.M)
        if m:
            class_file[m.group(1)] = p
class_re = re.compile(r'\b(%s)\b' % '|'.join(sorted(class_file, key=len, reverse=True))) if class_file else None


def gd_code(text, keep_strings=False):
    """Bỏ comment và (nếu không keep_strings) nội dung chuỗi – để dò tên lớp / đường dẫn thật sự dùng trong code."""
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '#':
            j = text.find('\n', i)
            i = n if j < 0 else j
            continue
        if c in '"\'':
            q = text[i:i + 3] if text[i:i + 3] in ('"""', "'''") else c
            j = i + len(q)
            while j < n and text[j:j + len(q)] != q:
                j += 2 if text[j] == '\\' else 1
            out.append(text[i:j + len(q)] if keep_strings else '""')
            i = j + len(q)
            continue
        out.append(c)
        i += 1
    return ''.join(out)


_ref_cache = {}


def refs(p):
    """[(đường dẫn đích, lý do)] mà file p cần."""
    if p in _ref_cache:
        return _ref_cache[p]
    out = []
    t = None
    # video chiêu R: .tres chỉ giữ đường dẫn .ogv, bản web phát `<tên>_web.mp4` nên cố ý không gói .ogv
    if p.startswith('assets/cuscene/') and p.endswith('.tres') and os.path.exists(p[:-5] + '_web.mp4') \
            and preset_name in ('pc', 'mobile'):
        _ref_cache[p] = []
        return []
    if p.endswith(TEXT_EXT) and not p.endswith('.import'):
        t = open(files[p], encoding='utf-8', errors='ignore').read()
    elif p in bin_deps:
        t = '\n'.join(bin_deps[p])
    if t is not None:
        if p.endswith('.gd'):
            t_raw, t = t, gd_code(t, keep_strings=True)    # đường dẫn chỉ nhắc trong comment không tính
        for s in re.findall(r'res://([^"\'\n\t)\]]*)', t):  # tên file có thể có dấu cách
            s = s.split('::')[0]
            if not s:
                continue
            if '%' in s:                                   # "…%s…" → mẫu
                pat = re.sub(r'%[0-9.]*[sdif]', '*', s).lower()
                out += [(q, 'mẫu ' + s) for q in files if fnmatch.fnmatchcase(q.lower(), pat)]
            elif s.endswith('/') or (s + '/') in dirs_of:  # thư mục (DIR + tên, DirAccess)
                d = s if s.endswith('/') else s + '/'
                if d.count('/') < 2:                       # "res://levels/" = so tiền tố đường dẫn, không nạp cả thư mục
                    continue
                # chỉ các đuôi file mà script có nhắc ("….glb", ["tscn", "glb"]…); không nhắc đuôi nào thì lấy hết
                exts = set(re.findall(r'\.([A-Za-z0-9]{2,5})["\']', t)) | set(re.findall(r'["\'](tscn|scn|glb|gltf|tres|res|png|jpg|ogg|wav|mp3|json)["\']', t))
                out += [(q, 'thư mục ' + d) for q in dirs_of.get(d, [])
                        if not exts or q.rsplit('.', 1)[-1].lower() in {e.lower() for e in exts}]
            elif s in files:
                out.append((s, s))
        for u in re.findall(r'uid://[a-z0-9]+', t):
            if u in uidmap and uidmap[u] in files:
                out.append((uidmap[u], u))
        if p.endswith('.gd') and class_re:
            for c in set(class_re.findall(gd_code(t))):  # t đã bỏ comment
                if class_file[c] != p:
                    out.append((class_file[c], 'class ' + c))
    _ref_cache[p] = out
    return out


# ---- lỗi: file xuất → file bị loại
errors = collections.defaultdict(set)
for p in exported:
    for q, why in refs(p):
        if q not in exported:
            errors[q].add((p, why))
if errors:
    print('LỖI: %d file bị loại khỏi preset "%s" nhưng file được xuất vẫn cần:' % (len(errors), preset_name))
    for q in sorted(errors):
        src = sorted(errors[q])
        print('  %s  <- %s (%s)%s' % (q, src[0][0], src[0][1], '  +%d' % (len(src) - 1) if len(src) > 1 else ''))
else:
    print('OK: preset "%s" – không file xuất nào tham chiếu tới file bị loại.' % preset_name)

# ---- đi từ project.godot
if unused_n:
    seen = set()
    stack = ['project.godot']
    while stack:
        p = stack.pop()
        if p in seen or p not in files:
            continue
        seen.add(p)
        stack += [q for q, _ in refs(p) if q not in seen]
    # không có Godot: chưa biết .glb dùng ảnh nào → coi mọi ảnh cạnh .glb đang dùng là dùng
    if not bin_deps:
        for p in list(seen):
            if p.endswith(('.glb', '.gltf', '.fbx', '.blend')):
                d = p.rsplit('/', 1)[0] + '/'
                seen.update(q for q in dirs_of.get(d, []) if q.endswith(('.png', '.jpg', '.jpeg')))
    un = [(size(p), p) for p in exported if p not in seen and not p.endswith(('.cfg', '.godot'))]
    tot = sum(s for s, _ in un)
    by = collections.Counter()
    for s, p in un:
        by['/'.join(p.split('/')[:3])] += s
    print('-- được xuất nhưng không đi tới từ project.godot: %d file, %.1f MB' % (len(un), tot / 1e6))
    for k, v in by.most_common(unused_n):
        print('  %6.2f MB  %s' % (v / 1e6, k))
    if '--suggest' in args:                                # mẫu loại gợi ý: thư mục mà mọi file xuất đều không dùng + file lẻ ≥ 64 KB
        unset = {p for _, p in un}
        full = []
        for d, ps in dirs_of.items():
            if d and all(q in unset for q in ps if q in exported) and any(q in exported for q in ps):
                full.append(d)
        full = [d for d in full if not any(d != o and d.startswith(o) for o in full)]
        sug = [(sum(size(q) for q in dirs_of[d] if q in exported), d + '*') for d in full]
        sug += [(s, p) for s, p in un if s >= 64 * 1024 and not any(p.startswith(d) for d in full)]
        print('-- gợi ý mẫu loại (%d mẫu, %.1f MB):' % (len(sug), sum(x for x, _ in sug) / 1e6))
        print(', '.join(p for _, p in sorted(sug, key=lambda x: x[1])))
        for sz, p in sorted(sug, reverse=True):
            print('    %6.2f MB  %s' % (sz / 1e6, p))
    if '--list' in args:                                   # --list <tiền tố>: từng file
        pre = args[args.index('--list') + 1]
        for s, p in sorted(un, reverse=True):
            if p.startswith(pre):
                print('    %6.2f MB  %s' % (s / 1e6, p))
sys.exit(1 if errors else 0)
