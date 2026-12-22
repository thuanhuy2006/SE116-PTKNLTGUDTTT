"""Tấm bản đồ cuộn của màn Tổng kết Vô Tận: da mép rách cháy sém, hai trục gỗ, đường chấm và nét mực các vùng đất.
python tools/build_endless_map.py   rồi   godot --headless --path . --import     (cần Chrome, Pillow)
Đường đi vẽ sẵn trong tranh; toạ độ các chặng = NODES trong ui/endless/endless_summary_screen.gd (sửa thì sửa cả hai)."""
import math, os, random, subprocess, tempfile
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")).replace("\\", "/")
OUT = ROOT + "/assets/ui/endless/art/map.webp"
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
W, H = 1500, 690
NODES = [(150, 236), (400, 176), (690, 250), (980, 170), (1290, 236)]


def smooth(p):
    d = f"M{p[0][0]} {p[0][1]}"
    for a, b in zip(p, p[1:]):
        m = (a[0] + b[0]) / 2
        d += f"C{m} {a[1]} {m} {b[1]} {b[0]} {b[1]}"
    return d


def tree(x, y, s):
    return f'<g transform="translate({x},{y}) scale({s})"><path d="M0 0V-16"/><path class="f" d="M0 -60C-22 -34 -20 -18 0 -14C20 -18 22 -34 0 -60Z"/><path d="M-2 -40l-6 8M4 -34l6 8"/></g>'


def mount(x, y, s, lava=False):
    top = '<path d="M-8 -70C-14 -92 6 -88 0 -108M8 -72C16 -84 20 -90 14 -102"/>' if lava else '<path d="M-14 -52L-5 -44L4 -54L14 -46"/>'
    return f'<g transform="translate({x},{y}) scale({s})"><path class="f" d="M-62 0L-10 -72L10 -70L62 0"/>{top}<path d="M18 -48L34 -18M26 -54L46 -18M-26 -30L-34 -14"/></g>'


def pyramid(x, y, s):
    return f'<g transform="translate({x},{y}) scale({s})"><path class="f" d="M-56 0L0 -66L56 0Z"/><path d="M0 -66L18 0M-37 -22H12M-19 -44H7"/><path d="M-84 6q14 -9 28 0t28 0M40 10q14 -9 28 0t28 0"/></g>'


def reeds(x, y, s):
    return f'<g transform="translate({x},{y}) scale({s})"><path d="M-20 0C-22 -20 -30 -30 -34 -44M-8 0C-8 -24 -6 -40 -10 -58M6 0C8 -22 18 -34 20 -50"/><path class="f" d="M-14 -58q4 -18 8 0q-4 12 -8 0M16 -50q5 -17 9 0q-4 12 -9 0"/><path d="M-50 8q12 -8 24 0t24 0t24 0t24 0M-34 20q12 -8 24 0t24 0t24 0"/></g>'


def compass(x, y, r):
    s = "".join(f'<path class="{"d" if i % 2 == 0 else "f"}" d="M0 0L{r*.17*math.cos(a+.785):.1f} {r*.17*math.sin(a+.785):.1f}L{r*(1 if i%2==0 else .62)*math.cos(a):.1f} {r*(1 if i%2==0 else .62)*math.sin(a):.1f}Z"/><path class="f" d="M0 0L{r*.17*math.cos(a-.785):.1f} {r*.17*math.sin(a-.785):.1f}L{r*(1 if i%2==0 else .62)*math.cos(a):.1f} {r*(1 if i%2==0 else .62)*math.sin(a):.1f}Z"/>' for i in range(8) for a in [i * math.pi / 4])
    return f'<g transform="translate({x},{y})"><circle r="{r*.74}"/><circle r="{r*.66}"/>{s}</g>'


def main():
    R = random.Random(4)
    ink = tree(216, 322, .8) + tree(256, 332, .95) + tree(294, 322, .7) + tree(228, 142, .6) + pyramid(556, 160, .82) + pyramid(846, 304, .55) + reeds(846, 142, .9) + mount(1130, 326, .82) + mount(1206, 336, .6) + mount(1132, 128, .58, True)
    side = 34                                             # trục gỗ hai đầu
    edge = f"M{side} 26"
    for x in range(side, W - side, 26): edge += f"L{x} {26 + R.uniform(-5, 6):.0f}"
    edge += f"L{W-side} 26L{W-side} {H-30}"
    for x in range(W - side, side, -26): edge += f"L{x} {H - 30 + R.uniform(-6, 6):.0f}"
    edge += "Z"
    rod = lambda x: (f'<g transform="translate({x},0)"><rect x="-19" y="12" width="38" height="{H-28}" rx="17" fill="url(#w)" stroke="#34190a" stroke-width="3"/>'
                     + "".join(f'<rect x="-24" y="{y}" width="48" height="16" rx="7" fill="url(#g)" stroke="#4a2606" stroke-width="2.5"/>' for y in (30, H - 62))
                     + f'<circle cy="10" r="10" fill="url(#g)" stroke="#4a2606" stroke-width="2.5"/><circle cy="{H-12}" r="10" fill="url(#g)" stroke="#4a2606" stroke-width="2.5"/></g>')
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}"><defs>
<radialGradient id="p" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="#fbeecb"/><stop offset=".55" stop-color="#f2dcaa"/><stop offset="1" stop-color="#c99a58"/></radialGradient>
<linearGradient id="w"><stop offset="0" stop-color="#4a2410"/><stop offset=".4" stop-color="#b0713a"/><stop offset="1" stop-color="#3a1a0a"/></linearGradient>
<linearGradient id="g"><stop offset="0" stop-color="#a8650f"/><stop offset=".4" stop-color="#fff0a8"/><stop offset="1" stop-color="#8a4a08"/></linearGradient>
<filter id="torn" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="4" seed="3" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="20"/></filter>
<filter id="ink"><feTurbulence type="fractalNoise" baseFrequency=".05" numOctaves="2" seed="8" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="4"/></filter>
<filter id="fib" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".012 .05" numOctaves="5" seed="12"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .26  0 0 0 0 .08  .6 0 0 0 -.27"/><feComposite in2="SourceGraphic" operator="in"/></filter>
<filter id="soft"><feGaussianBlur stdDeviation="16"/></filter><clipPath id="c"><path d="{edge}"/></clipPath></defs>
<g style="filter:drop-shadow(0 10px 12px #000a)"><g filter="url(#torn)"><path d="{edge}" fill="#5a2c0c"/></g><g filter="url(#torn)" transform="translate({W*.004},{H*.006}) scale(.992,.988)"><path d="{edge}" fill="url(#p)"/><path d="{edge}" filter="url(#fib)" fill="#000"/></g></g>
<g clip-path="url(#c)"><path d="{edge}" fill="none" stroke="#8a4a14" stroke-width="34" opacity=".5" filter="url(#soft)"/><path d="M{side+14} 0V{H}M{W-side-14} 0V{H}" stroke="#5a2c0c" stroke-width="40" opacity=".55" filter="url(#soft)"/>
<g opacity=".5"><circle cx="1010" cy="560" r="62" fill="none" stroke="#a8702f" stroke-width="5" opacity=".35"/><circle cx="1016" cy="556" r="57" fill="none" stroke="#a8702f" stroke-width="2" opacity=".35"/></g></g>
<style>.i path,.i circle{{fill:none;stroke:#8a5a2c;stroke-width:4;stroke-linecap:round;stroke-linejoin:round}}.i .f{{fill:#e6c78a}}.i .d{{fill:#8a5a2c}}</style>
<g class="i" filter="url(#ink)">{ink}</g><g class="i" filter="url(#ink)" opacity=".28">{compass(118, 590, 62)}</g>
<path d="{smooth(NODES)}" fill="none" stroke="#fff3cf" stroke-width="15" stroke-linecap="round" stroke-dasharray="1 27"/><path d="{smooth(NODES)}" fill="none" stroke="#b5371f" stroke-width="10" stroke-linecap="round" stroke-dasharray="1 27"/>
<g transform="translate({NODES[0][0]},{NODES[0][1]})"><path d="M0 6V-78" stroke="#5a2c10" stroke-width="8" stroke-linecap="round"/><path d="M3 -78Q30 -90 66 -66Q44 -54 62 -34Q30 -50 3 -34Z" fill="#d0481a" stroke="#5a2c10" stroke-width="4" stroke-linejoin="round"/><ellipse cy="8" rx="20" ry="6" fill="#5a2c10" opacity=".4"/></g>{rod(26)}{rod(W-26)}</svg>'''
    with tempfile.TemporaryDirectory() as t:
        open(t + "/m.html", "w", encoding="utf8").write(f'<body style="margin:0;background:transparent">{svg}')
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={t}/c", "--default-background-color=00000000", f"--window-size={W},{H}", f"--screenshot={t}/m.png", "file:///" + t.replace("\\", "/") + "/m.html"], check=True, capture_output=True, timeout=60)
        im = Image.open(t + "/m.png").convert("RGBA"); im.load()
    im.save(OUT, quality=88, method=6)
    print("OK", im.size, os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
