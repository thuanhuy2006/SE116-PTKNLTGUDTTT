"""Liệt kê file trong gói .pck đã xuất (Godot 4) và cộng dung lượng theo thư mục nguồn.

Chạy: python tools/perf/pck_list.py <gói.pck> [--top N] [--depth D]
Xuất gói để đo (không cần export template): godot --headless --path . --export-pack "Web" <gói.pck>
File đã import nằm trong gói dưới .godot/imported/<tên gốc>-<băm>.<đuôi> → gộp về tên ảnh / model gốc nhờ file
.import cạnh file gốc (dest_files) nên số theo thư mục nguồn khớp với cây project.
"""
import collections
import os
import re
import struct
import sys

PACK_REL_FILEBASE = 1 << 1
PACK_DIR_ENCRYPTED = 1 << 0


def read_pck(path):
    with open(path, 'rb') as f:
        data = f.read()
    if data[:4] != b'GDPC':
        raise SystemExit('không phải gói .pck của Godot')
    off = 4
    fmt, major, minor, patch = struct.unpack_from('<IIII', data, off)
    off += 16
    flags = 0
    file_base = 0
    if fmt >= 2:
        flags, file_base = struct.unpack_from('<IQ', data, off)
        off += 12
    if fmt >= 3:
        (dir_offset,) = struct.unpack_from('<Q', data, off)
        off = dir_offset
    else:
        off += 16 * 4
    if flags & PACK_DIR_ENCRYPTED:
        raise SystemExit('thư mục gói bị mã hóa')
    (count,) = struct.unpack_from('<I', data, off)
    off += 4
    entries = []
    for _ in range(count):
        (plen,) = struct.unpack_from('<I', data, off)
        off += 4
        name = data[off:off + plen].rstrip(b'\x00').decode('utf-8', 'replace')
        off += plen
        ofs, size = struct.unpack_from('<QQ', data, off)
        off += 16 + 16  # offset, size, md5
        if fmt >= 2:
            off += 4  # flags
        entries.append((name, size))
    return (fmt, major, minor, patch), entries


def source_map(project):
    """.godot/imported/x → file gốc, đọc từ mọi file .import."""
    m = {}
    for dp, dn, fn in os.walk(project):
        if '.godot' in dp.split(os.sep) or os.sep + '.git' in dp:
            continue
        for f in fn:
            if f.endswith('.import'):
                src = os.path.relpath(os.path.join(dp, f[:-7]), project).replace(os.sep, '/')
                t = open(os.path.join(dp, f), encoding='utf-8', errors='ignore').read()
                for d in re.findall(r'"res://(\.godot/imported/[^"]+)"', t):
                    m[d] = src
    return m


def main():
    pck = sys.argv[1]
    top = int(sys.argv[sys.argv.index('--top') + 1]) if '--top' in sys.argv else 25
    depth = int(sys.argv[sys.argv.index('--depth') + 1]) if '--depth' in sys.argv else 3
    ver, entries = read_pck(pck)
    smap = source_map('.')
    total = sum(s for _, s in entries)
    print('gói %s: Godot %d.%d.%d, %d file, %.1f MB' % (os.path.basename(pck), ver[1], ver[2], ver[3], len(entries), total / 1e6))
    by_src = collections.Counter()
    for name, size in entries:
        rel = name[len('res://'):] if name.startswith('res://') else name
        rel = smap.get(rel, rel)
        by_src[rel] += size
    by_dir = collections.Counter()
    by_ext = collections.Counter()
    for rel, size in by_src.items():
        by_dir['/'.join(rel.split('/')[:depth])] += size
        by_ext[os.path.splitext(rel)[1].lower()] += size
    print('-- theo loại file gốc')
    for k, v in by_ext.most_common(12):
        print('  %-8s %7.1f MB' % (k, v / 1e6))
    print('-- theo thư mục (%d cấp)' % depth)
    for k, v in by_dir.most_common(top):
        print('  %7.1f MB  %s' % (v / 1e6, k))
    print('-- file gốc lớn nhất')
    for k, v in by_src.most_common(top):
        print('  %7.2f MB  %s' % (v / 1e6, k))


if __name__ == '__main__':
    main()
