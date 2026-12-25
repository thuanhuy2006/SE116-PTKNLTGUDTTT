"""Vẽ 8 biểu tượng chỉ số của Vô Tận (nét mực + tô 3 sắc, SVG → PNG 256): thẻ chỉ số và cột chỉ số Foxy.
python tools/build_endless_stat_icons.py [thư mục ra]   rồi   godot --headless --path . --import     (cần Chrome, Pillow)
Hình phải đọc được ở ~20 px (cột chỉ số). Mỗi chỉ số một nhánh trong painted(); khối tô dùng cel() (bóng tự rơi về phải-dưới).
"""
import math, os, subprocess, sys, tempfile
from PIL import Image
CHROME=os.environ.get("CHROME",r"C:\Program Files\Google\Chrome\Application\chrome.exe")
INK="#3a1c0c"
HEART="M128 228C56 176 22 134 22 88C22 52 50 26 84 26C104 26 120 37 128 54C136 37 152 26 172 26C206 26 234 52 234 88C234 134 200 176 128 228Z"
BOLT="M150 14L54 142H112L92 242L204 98H142L172 14Z"
SHIELD="M128 16C156 34 190 42 226 42C230 122 206 196 128 240C50 196 26 122 30 42C66 42 100 34 128 16Z"
SHIN="M128 48C150 60 174 67 198 69C196 130 178 176 128 208C78 176 60 130 58 69C82 67 106 60 128 48Z"
DROP="M128 104C150 142 168 168 168 200A40 40 0 0 1 88 200C88 168 106 142 128 104Z"
FL="M34 78C28 122 38 166 62 202C80 170 92 124 90 70Z"; FR="M222 78C228 122 218 166 194 202C176 170 164 124 166 70Z"
GUM="M12 92C24 40 72 12 128 12C184 12 232 40 244 92C236 104 222 104 214 94C204 76 184 74 170 86C156 70 100 70 86 86C72 74 52 76 42 94C34 104 20 104 12 92Z"
GEM="M128 12L206 78L186 190L128 244L70 190L50 78Z"
def star(cx,cy,R,r,n,a=0,j=()):
    p=[]
    for i in range(2*n):
        q=(R*(j[i//2%len(j)] if j else 1)) if i%2==0 else r; t=math.radians(a-90+i*180/n); p.append(f"{cx+q*math.cos(t):.1f} {cy+q*math.sin(t):.1f}")
    return "M"+"L".join(p)+"Z"
BURST=star(128,128,122,66,9,8,(1,.8,.96,.78,1,.84,.94)); B2=star(128,128,84,46,9,8,(1,.8,.96,.78,1,.84,.94))
SPARK="M128 74C133 112 144 123 182 128C144 133 133 144 128 182C123 144 112 133 74 128C112 123 123 112 128 74Z"
BLADE="M128 -40C146 -20 156 0 156 22L152 158H104L100 22C100 0 110 -20 128 -40Z"; GUARD="M56 146C80 162 176 162 200 146C206 172 190 190 166 188H90C66 190 50 172 56 146Z"; GRIP="M113 186H143V236H113Z"
def ARC(a0,a1,R): 
    P=lambda a:(128+R*math.cos(math.radians(a)),128+R*math.sin(math.radians(a))); x,y=P(a0); u,v=P(a1); return f"M{x:.1f} {y:.1f}A{R} {R} 0 {int(a1-a0>180)} 1 {u:.1f} {v:.1f}"
def HEAD(a,R,s):
    t=math.radians(a); x,y=128+R*math.cos(t),128+R*math.sin(t); d=t+math.pi/2; f=lambda k,w:(x+k*math.cos(d)+w*math.cos(t),y+k*math.sin(d)+w*math.sin(t))
    return "M"+"L".join("%.1f %.1f"%f(*q) for q in((s*1.2,0),(-s*.35,s),(-s*.35,-s)))+"Z"
NT=[0]
def cel(d,lo,mid,hi=None,dx=-13,dy=-11,w=11,extra=""):
    """khối tô 3 sắc: bóng ở mép phải-dưới, viền mực"""
    NT[0]+=1; i=f"k{NT[0]}"
    s=f'<clipPath id="{i}"><path d="{d}"/></clipPath><path d="{d}" fill="{lo}"/><g clip-path="url(#{i})"><path d="{d}" fill="{mid}" transform="translate({dx} {dy})"/>{extra}</g>'
    return s+f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round"/>'
def st(d,c,w,o=1,cap="round"): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="{cap}" stroke-linejoin="round" opacity="{o}"/>'
def fi(d,c,o=1): return f'<path d="{d}" fill="{c}" opacity="{o}"/>'
def painted(n):
    if n=="max_hp": return cel(HEART,"#9c1626","#e23a3c",extra=fi("M22 88C22 52 50 26 84 26C104 26 120 37 128 54C110 46 70 50 58 90C52 112 60 132 72 150C40 130 22 112 22 88Z","#f8705c"))+fi("M128 214C170 184 206 150 216 108C206 160 172 190 128 214Z","#c4283a")+st("M56 84C58 66 68 56 82 53","#ffe3cf",13)+st("M55 106L56 108","#ffe3cf",13)
    if n=="atk":
        b=cel(BLADE,"#8aa3b5","#8aa3b5",w=11,extra=fi("M128 -40H90V158H128Z","#eef6f8")+fi("M128 -40L140 -20L146 158H128Z","#b4cad6")+fi("M123 10L128 -6L133 10V158H123Z","#5f7c92"))
        return f'<g transform="rotate(45 128 128) translate(0 22)">{b}{cel(GRIP,"#5a2f17","#8a4f26",dx=-9,dy=0)}{st("M116 206L140 198M116 222L140 214",INK,5)}{cel("M128 230A18 18 0 1 1 127.9 230Z","#b56a12","#f2b637",dx=-7,dy=-7)}{cel(GUARD,"#b56a12","#f2b637",dx=0,dy=-10)}</g>'
    if n=="crit_rate":
        r="M128 34A94 94 0 1 1 127.9 34Z"; tick="M116 4H140V52H116Z M116 204H140V252H116Z M4 116H52V140H4Z M204 116H252V140H204Z"
        return f'{st(r,INK,38)}{fi(tick,INK)}{st(tick,INK,12)}{st(r,"#c02a22",18)}{st(ARC(150,330,94),"#ef5a3c",18)}{fi(tick,"#ef5a3c")}'+cel(SPARK,"#e08a10","#ffd23e",dx=-6,dy=-6,w=10)
    if n=="crit_dmg": return cel(BURST,"#b32614","#ee4f22",dx=-9,dy=-9)+fi(B2,"#ffb527")+fi(star(128,128,56,30,9,8,(1,.8,.96)),"#fff3b8")+f'<g transform="rotate(38 128 128)">{fi("M128 0C146 74 146 182 128 256C110 182 110 74 128 0Z",INK)}{fi("M128 22C138 84 138 172 128 234C118 172 118 84 128 22Z","#ffffff")}</g>'
    if n=="lifesteal": return cel(FL,"#d8bd90","#fff6e0",dx=-8,dy=-4,w=10)+cel(FR,"#d8bd90","#fff6e0",dx=-8,dy=-4,w=10)+cel(GUM,"#8a1426","#cf2b3a",dx=0,dy=-14,w=10)+st("M42 62C62 40 92 30 122 30","#f7826f",10)+cel(DROP,"#9c1626","#ec3340",dx=-9,dy=-7,w=10)+st("M106 198C106 210 112 217 120 221","#ffd9cc",9)
    if n=="passive":
        a="".join(st(ARC(x,x+118,98),INK,37,cap="butt")+f'<path d="{HEAD(x+118,98,30)}" fill="{INK}" stroke="{INK}" stroke-width="14" stroke-linejoin="round"/>' for x in(-62,118)); c="".join(st(ARC(x+4,x+120,98),k,17,cap="butt")+fi(HEAD(x+118,98,30),k) for x,k in((-62,"#1f86bd"),(118,"#48bfe6")))
        return a+c+f'<g transform="translate(128 128) scale(.72) translate(-130 -128)">{cel(BOLT,"#e88b0e","#ffd640",dx=-12,dy=-6,w=15)}{st("M142 40L84 122","#fff6c4",9)}</g>'
    if n=="damage_reduction": return cel(SHIELD,"#8d9dab","#dfe8ea",dx=-9,dy=-9)+cel(SHIN,"#17508f","#17508f",w=8,extra=fi("M128 30V220H40V30Z","#3f8fd8"))+st("M128 52V204M64 112H192",INK,20)+st("M128 52V204M64 112H192","#f2b637",10)+cel("M128 88A24 24 0 1 1 127.9 88Z","#b56a12","#ffd560",dx=-7,dy=-7,w=8)
    if n=="energy_bonus": return cel(GEM,"#0f7fb0","#0f7fb0",extra=fi("M50 78L128 12L128 92Z","#a9f0ff")+fi("M128 12L206 78L128 92Z","#4fcaf0")+fi("M50 78L128 92L70 190Z","#3cb8e6")+fi("M128 92L206 78L186 190Z","#0c6a9c")+fi("M70 190L128 92L128 244Z","#1f9bd0"))+st("M50 78L128 92L206 78M128 92V244",INK,5)+st("M196 176V240M164 208H228",INK,38)+st("M196 176V240M164 208H228","#ffd23e",19)+st("M190 178V202H166","#fff3b0",6)
NAMES=["max_hp","atk","crit_rate","crit_dmg","lifesteal","passive","damage_reduction","energy_bonus"]


def main(out):
    P = 640
    body = "".join(f'<svg x="{i*P}" width="{P}" height="{P}" viewBox="-4 -4 264 264"><g transform="translate(128 128) scale(.9) translate(-128 -128)" filter="url(#ink)">{painted(n)}</g></svg>' for i, n in enumerate(NAMES))
    # lọc "ink": nét hơi run như vẽ tay
    html = (f'<body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="{P*8}" height="{P}"><defs><filter id="ink" x="-10%" y="-10%" width="120%" height="120%">'
            f'<feTurbulence type="fractalNoise" baseFrequency=".022" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="3.5"/></filter></defs>{body}</svg>')
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        open(f"{t}/s.html", "w", encoding="utf8").write(html)
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={t}/c", "--default-background-color=00000000",
                        f"--window-size={P*8},{P}", f"--screenshot={t}/s.png", "file:///" + t.replace("\\", "/") + "/s.html"], check=True, capture_output=True, timeout=60)
        im = Image.open(f"{t}/s.png").convert("RGBa")
        for i, n in enumerate(NAMES):
            im.crop((i*P, 0, i*P + P, P)).resize((256, 256), Image.LANCZOS).convert("RGBA").save(f"{out}/stat_{n}.png", optimize=True)
        im.close()
    print("OK", len(NAMES), out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets/ui/endless/icons/stats"))
