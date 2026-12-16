"""Nhúng tools/web/gl_lazy.js vào `html/head_include` của preset "Web" và "Web Mobile" (export_presets.cfg).

Sửa gl_lazy.js xong chạy lại: python tools/web/embed_head.py   (rồi xuất lại bản web)
Chỉ thay đoạn giữa /*gl_lazy*/ và /*gl_lazy:end*/; mã khác trong head_include giữ nguyên.
`--check`: không ghi, chỉ báo đoạn nhúng có khớp với gl_lazy.js không.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CFG = ROOT / "export_presets.cfg"
BEGIN, END = "/*gl_lazy*/", "/*gl_lazy:end*/"


def _strip_js(path: pathlib.Path) -> str:
    lines = [l.strip() for l in path.read_text(encoding="utf-8").splitlines()]
    return "\n".join(l for l in lines if l and not l.startswith("//"))


def main() -> int:
    body = _strip_js(ROOT / "tools/web/gl_lazy.js") + "\n" + _strip_js(ROOT / "tools/web/web_media.js")
    block = (BEGIN + "\n" + body + "\n" + END).replace("\\", "\\\\").replace('"', '\\"')
    cfg = CFG.read_bytes().decode("utf-8")
    new, n = re.subn(re.escape(BEGIN) + r".*?" + re.escape(END), lambda _m: block, cfg, flags=re.S)
    if n != 2:
        print("LỖI: cần đúng 2 đoạn đánh dấu trong export_presets.cfg, thấy", n)
        return 1
    if "--check" in sys.argv:
        print("OK" if new == cfg else "CŨ: chạy lại python tools/web/embed_head.py")
        return 0 if new == cfg else 1
    CFG.write_bytes(new.encode("utf-8"))
    print("đã nhúng", len(body), "ký tự vào", n, "preset")
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
