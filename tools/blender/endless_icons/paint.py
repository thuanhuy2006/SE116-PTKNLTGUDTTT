"""Biến ảnh dựng 3D (items.py) thành tranh: nền khói tối, hạt sáng vẽ tay, nét cọ (lọc Kuwahara 8 múi), tương phản gắt.
python paint.py <thư mục ảnh dựng> <thư mục ra> [tên món…]  (cần numpy, scipy, Pillow)"""
import sys,math,random
import numpy as np
from scipy import ndimage as ni
from PIL import Image,ImageDraw
W=512
def noise(seed,oct=6,warp=0):
    R=np.random.default_rng(seed); o=np.zeros((W,W))
    for i in range(oct):
        n=3*2**i; g=R.random((n+3,n+3)); y,x=np.mgrid[0:W,0:W]*(n/W)
        if warp: w=noise(seed+91,3); x=x+(w-.5)*warp*n/3; y=y+(noise(seed+191,3)-.5)*warp*n/3
        o+=ni.map_coordinates(g,[y+1,x+1],order=3,mode='reflect')*.5**i
    o-=o.min(); return o/o.max()
def hx(h): return np.array([int(h[i:i+2],16)/255 for i in (1,3,5)])
def bg(c0,c1,c2,cx,cy,seed,swirl=0,streak=None):
    """c0 góc tối, c1 khói, c2 quầng sáng sau vật tại (cx,cy)"""
    n=noise(seed,6,1.1); y,x=np.mgrid[0:W,0:W]/W; r=np.hypot(x-cx,y-cy)
    if swirl:
        a=np.arctan2(y-cy,x-cx)+swirl*np.log(r+.08); rr=np.log(r+.05); n=ni.map_coordinates(noise(seed+5,6),[np.abs((rr*.3)%2-1)*W*.98,np.abs((a/math.pi)%2-1)*W*.98],order=1,mode='reflect')*.75+n*.25
    if streak is not None:
        t=math.radians(streak); u=x*math.cos(t)+y*math.sin(t); v=-x*math.sin(t)+y*math.cos(t); n=n*.45+ni.map_coordinates(noise(seed+7,5),[np.abs((v*1.9)%2-1)*W*.98,np.abs((u*.35)%2-1)*W*.98],order=1,mode='reflect')*.55
    g=np.exp(-(r/.42)**2)[...,None]; m=np.clip((n-.28)*1.7,0,1)[...,None]
    return hx(c0)*(1-m*.8)+hx(c1)*m*.85+hx(c2)*g*(.25+.95*m)
def lines(segs):
    S=2; im=Image.new('RGB',(W*S,W*S)); d=ImageDraw.Draw(im)
    for a,b,w,c in segs: d.line((a[0]*S,a[1]*S,b[0]*S,b[1]*S),fill=c,width=max(1,round(w*S)))
    return np.asarray(im.resize((W,W),Image.LANCZOS))/255.
def bloom(a,k=1): return a+k*(ni.gaussian_filter(a,(4,4,0))*.9+ni.gaussian_filter(a,(14,14,0))*.9+ni.gaussian_filter(a,(38,38,0))*.5)
def screen(a,b): return 1-(1-np.clip(a,0,1))*(1-np.clip(b,0,1))
def sparks(x,y,n,a0,a1,L,seed,c=((255,244,200),(255,170,60),(220,80,20)),g=90,w=2.2):
    R=random.Random(seed); s=[]
    for _ in range(n):
        a=math.radians(R.uniform(a0,a1)); l=L*R.random()**1.7; k=R.uniform(.05,.14)*L*(1.1-l/L); p=(x+math.cos(a)*l,y-math.sin(a)*l+g*(l/L)**2); q=(x+math.cos(a)*(l+k),y-math.sin(a)*(l+k)+g*((l+k)/L)**2)
        s.append((p,q,w*R.uniform(.5,1.3)*(1.15-l/L),c[0] if l<L*.22 else c[1] if l<L*.65 else c[2]))
    return lines(s)
def zap(paths,seed,c=(215,235,255),w=3):
    R=random.Random(seed); s=[]
    def go(a,b,w,dep):
        n=10; P=[(a[0]+(b[0]-a[0])*i/n+(R.gauss(0,1)*13 if 0<i<n else 0),a[1]+(b[1]-a[1])*i/n+(R.gauss(0,1)*13 if 0<i<n else 0)) for i in range(n+1)]
        for i in range(n):
            s.append((P[i],P[i+1],w*(1-.6*i/n),c))
            if dep and R.random()<.28: go(P[i],(P[i][0]+R.uniform(-75,75),P[i][1]+R.uniform(-75,75)),w*.45,dep-1)
    for a,b in paths: go(a,b,w,1)
    return lines(s)
def motes(n,seed,c,y0=0,y1=W,r=2.4):
    R=random.Random(seed); im=Image.new('RGB',(W*2,W*2)); d=ImageDraw.Draw(im)
    for _ in range(n):
        x,y,q=R.uniform(0,W)*2,R.uniform(y0,y1)*2,R.uniform(.3,1)**2*r*2; d.ellipse((x-q,y-q*1.4,x+q,y+q*1.4),fill=tuple(int(v*R.uniform(.4,1)) for v in c))
    return np.asarray(im.resize((W,W),Image.LANCZOS))/255.
def kuwa(im,rad=5,q=8):
    """nét cọ: mỗi điểm lấy màu trung bình của múi ít biến động nhất"""
    y,x=np.mgrid[-rad:rad+1,-rad:rad+1]; r=np.hypot(x,y); a=np.arctan2(y,x); num=den=0
    for k in range(8):
        d=np.angle(np.exp(1j*(a-k*math.pi/4))); w=np.exp(-(r/rad)**2*1.6)*np.exp(-(d/.5)**2)*(r<=rad); w[rad,rad]=.6; w/=w.sum()
        m=np.stack([ni.convolve(im[...,i],w,mode='nearest') for i in range(3)],-1); m2=np.stack([ni.convolve(im[...,i]**2,w,mode='nearest') for i in range(3)],-1)
        s=np.sqrt(np.clip(m2-m*m,0,None)).sum(-1,keepdims=True); f=1/(1+(40*s)**q); num=num+m*f; den=den+f
    return num/den
def paint(rgba,back,fx_back=None,fx=None,rim=(1,1,1),out=256,rad=5,gain=1.0,tint=None):
    a=np.asarray(rgba.convert('RGBA'))/255.; al=a[...,3:]; c=a[...,:3]*gain
    if fx_back is not None: back=screen(back,bloom(fx_back))
    sh=ni.gaussian_filter(np.roll(al,(10,-8),(0,1)),(16,16,0)); back=back*(1-.7*sh)
    ed=np.clip(ni.gaussian_filter(al,(2.2,2.2,0))*2,0,1); back=back*(1-.85*ed)      # viền tối tách vật khỏi nền
    im=back*(1-al)+c*al; hot=np.clip(im-.78,0,1)*1.2; im=screen(im,(ni.gaussian_filter(hot,(7,7,0))+ni.gaussian_filter(hot,(24,24,0)))*.9)
    im=kuwa(np.clip(im,0,1),rad)
    if fx is not None: im=screen(im,bloom(fx,.9))
    bl=ni.gaussian_filter(im,(2.5,2.5,0)); im=im+(im-bl)*.8                        # cạnh sắc như nét nhấn
    im=np.clip(im,0,1); im=im*im*(3-2*im)*.55+im*.45; g=im.mean(-1,keepdims=True); im=g+(im-g)*1.04
    y,x=np.mgrid[0:W,0:W]/W-.5; im*=(1-1.0*np.clip(np.hypot(x,y)-.33,0,1)*1.9)[...,None]
    can=noise(77,8)[...,None]; im*=.95+.1*can
    return Image.fromarray((np.clip(im,0,1)*255).astype('uint8')).resize((out,out),Image.LANCZOS)
def swoosh(arcs,c,w=3):
    """nét gió cong: (x0,y0, x1,y1, độ cong)"""
    s=[]
    for x0,y0,x1,y1,k in arcs:
        P=[(x0+(x1-x0)*t-(y1-y0)*k*4*t*(1-t),y0+(y1-y0)*t+(x1-x0)*k*4*t*(1-t)) for t in (i/40 for i in range(41))]
        s+=[(P[i],P[i+1],w*math.sin(math.pi*(i+.5)/40)+.3,c) for i in range(40)]
    return lines(s)
# món → (nền: góc tối, khói, quầng sáng, tâm quầng x y, hạt giống, thêm), hiệu ứng trước mặt, độ sáng vật
SET={
 'whetstone':(('#07090f','#2a3140','#c8641e',.5,.35,3,0,-28),lambda:sparks(270,118,150,20,170,250,4)+sparks(270,118,60,-40,30,200,9),1.25),
 'sword_tassel':(('#040a10','#0f3a44','#2aa0a8',.6,.42,8,0,-38),lambda:motes(26,3,(120,230,235),100,512,1.8),1.3),
 'vampiric_blade':(('#0a0306','#3a0a14','#b01a20',.52,.5,12,0,-47),lambda:motes(34,5,(255,60,40),0,512,2.0),1.25),
 'storm_eye':(('#05050f','#2a2a66','#4a64d8',.5,.5,17,2.2),lambda:zap([((40,70),(170,190)),((470,60),(350,190)),((500,390),(370,330)),((70,470),(190,350))],6),1.3),
 'hammer_seismic_anvil':(('#0a0708','#33201c','#d8561a',.5,.72,23),lambda:motes(46,7,(255,160,60),40,512,2.2),1.2),
 'eternal_crown':(('#0a0614','#2c1a4c','#8a4ad0',.5,.42,31),lambda:motes(40,9,(255,210,120),0,420,2.0),1.2),
 'armor_breaker':(('#070a06','#2a3418','#a8c83a',.5,.5,41,0,-45),lambda:sparks(300,215,70,-30,120,230,14,((255,255,210),(220,245,90),(120,160,30)),60),1.25),
 'badge_endurance':(('#040a08','#143426','#3aa068',.5,.45,43),lambda:motes(24,11,(150,255,180),0,512,1.8),1.25),
 'energy_core':(('#0a0414','#34164c','#b03ae0',.5,.5,47,1.4),lambda:motes(40,12,(240,160,255),0,512,2.2),1.2),
 'fan_cyclone_jade':(('#030a08','#0f3a2c','#3ac890',.5,.45,53,2.2),lambda:swoosh(((30,400,250,490,.2),(490,110,330,20,.2),(20,180,90,60,-.2),(500,330,400,460,-.2)),(170,255,215),4),1.25),
 'fan_gale_charm':(('#050a12','#1e3a58','#6ab0d8',.5,.45,59,0,20),lambda:swoosh(((0,210,120,40,-.2),(10,470,190,500,.25),(350,500,505,330,.25),(380,60,510,170,-.2),(330,250,505,230,-.2)),(190,235,255),5),1.25),
 'fire_ring':(('#0c0404','#3c1410','#d8481a',.55,.35,61),lambda:motes(50,13,(255,150,50),0,512,2.2),1.2),
 'frost_shard':(('#030814','#14305c','#4aa0e8',.5,.42,67),lambda:motes(46,15,(210,240,255),0,512,2.4),1.15),
 'gun_powder_pouch':(('#0a0704','#3a2814','#c88a2a',.6,.4,71),lambda:sparks(372,164,110,0,360,110,17,g=40),1.25),
 'gun_ricochet_scope':(('#040a0c','#143a44','#2ab0b8',.4,.58,73,0,40),lambda:motes(20,16,(140,245,255),0,512,1.8),1.3),
 'hammer_heavy_core':(('#08080a','#2a2a30','#8a7440',.5,.5,79),lambda:motes(30,17,(255,210,120),150,512,2.0),1.3),
 'lightning_gauntlet':(('#080512','#2a1a52','#7a4ad8',.5,.42,83),lambda:zap([((150,90),(30,30)),((390,110),(495,50)),((120,170),(20,300)),((410,200),(500,340))],21,(255,245,170)),1.35),
 'swift_feather':(('#030c0c','#0f3c3c','#38b8a0',.55,.45,89,0,-45),lambda:swoosh(((10,470,480,120,.16),(90,500,505,240,.14),(10,330,330,20,.18)),(190,255,235),3),1.2),
 'sword_echo_crest':(('#060614','#1e1e54','#5a50e0',.5,.4,97),lambda:motes(36,19,(190,185,255),0,512,2.0),1.3),
 'phoenix_heart':(('#0c0404','#40160c','#e8701e',.5,.45,101),lambda:motes(54,23,(255,190,80),0,512,2.2),1.2),
 # 8 chỉ số của Foxy (stats.py) – mỗi chỉ số một màu nền riêng
 'stat_max_hp':(('#0c0306','#3a0c14','#d02030',.5,.45,111),lambda:motes(30,41,(255,90,90),0,512,2.0),1.2),
 'stat_atk':(('#0a0604','#3a2010','#d8641e',.5,.45,113,0,-38),lambda:sparks(150,380,50,20,90,200,43),1.2),
 'stat_crit_rate':(('#0a0804','#3a2c10','#e0b030',.5,.45,117),lambda:motes(30,45,(255,220,120),0,512,2.0),1.2),
 'stat_crit_dmg':(('#0c0503','#3c180a','#f06a18',.5,.45,119),lambda:sparks(256,256,120,0,360,200,47,g=30),1.2),
 'stat_lifesteal':(('#0a0206','#360a1a','#c01a3a',.5,.45,123),lambda:motes(34,49,(255,60,60),0,512,2.0),1.2),
 'stat_passive':(('#030814','#102c5c','#3a8ae8',.5,.45,127,1.4),lambda:zap([((130,120),(40,40)),((380,390),(480,470))],51,(200,230,255),2.4),1.2),
 'stat_damage_reduction':(('#06080c','#222a36','#8aa4c0',.5,.45,131),lambda:motes(24,53,(200,225,255),0,512,1.8),1.25),
 'stat_energy_bonus':(('#0a0414','#34164c','#b03ae0',.5,.45,137,1.4),lambda:motes(40,55,(240,160,255),0,512,2.2),1.2)}
# 16 Lõi (cores.py): tranh cắt hình thoi, viền theo loại Lõi (đánh = cam, tiền = vàng, đột biến = tím)
CORE={
 'abundant_vitality':(('#0c0306','#40101a','#e03048',.5,.5,211),lambda:motes(34,61,(255,120,120),0,512,2.2),1.2,'c'),
 'berserker':(('#0c0304','#40100e','#e02818',.5,.5,213,0,-30),lambda:motes(40,62,(255,80,40),0,512,2.2),1.25,'c'),
 'chain_crit':(('#0a0604','#3e2410','#f09020',.5,.5,217),lambda:sparks(256,256,110,0,360,200,63,g=20),1.25,'c'),
 'enduring_gladiator':(('#080604','#33241a','#d07a3a',.5,.45,219),lambda:motes(26,64,(255,210,140),0,512,2.0),1.2,'c'),
 'root_aegis':(('#030a04','#143a1c','#48c050',.5,.5,221),lambda:motes(34,65,(170,255,140),0,512,2.2),1.25,'c'),
 'thunder_step':(('#070412','#281a5c','#7a5af0',.5,.5,223,0,8),lambda:zap([((150,230),(60,150)),((140,300),(50,330)),((390,360),(470,300))],66,(255,245,170),2.6),1.25,'c'),
 'weapon_master':(('#0c0503','#40200e','#f07020',.5,.5,227,2.2),lambda:sparks(256,256,60,0,360,220,67,g=0),1.2,'c'),
 'greedy_treasure':(('#0a0703','#3c2c0e','#e8a828',.5,.45,229),lambda:motes(40,68,(255,225,130),0,400,2.4),1.3,'e'),
 'hot_money':(('#0c0402','#46180a','#f07018',.5,.45,231),lambda:motes(50,69,(255,170,70),0,512,2.4),1.15,'e'),
 'interest_king':(('#080803','#2e3412','#b8c030',.5,.45,233),lambda:motes(30,70,(255,235,140),0,512,2.0),1.3,'e'),
 'life_insurance':(('#030a0a','#10403a','#40c8a0',.5,.45,237),lambda:motes(30,71,(170,255,225),0,512,2.0),1.2,'e'),
 'scholar':(('#05060e','#1c2850','#5a80e0',.5,.4,239),lambda:motes(44,72,(255,235,170),0,380,2.2),1.15,'e'),
 'vip_customer':(('#0c0410','#401640','#d850b0',.5,.5,241),lambda:motes(34,73,(255,200,240),0,512,2.2),1.25,'e'),
 'endless_passive':(('#030614','#102860','#3a80f0',.5,.5,243,1.6),lambda:zap([((120,170),(60,90)),((390,340),(460,430))],74,(200,230,255),2.6),1.15,'m'),
 'midas_ascension':(('#0a0604','#40280c','#f0b030',.5,.45,247),lambda:motes(46,75,(255,230,130),0,512,2.4),1.2,'m'),
 'omni_weapon':(('#080410','#301a54','#9a5af0',.5,.5,251,1.2),lambda:motes(36,76,(220,190,255),0,512,2.2),1.2,'m')}
RIM={'c':('#7a2a10','#ff9a50','#ffe0b0'),'e':('#7a5208','#ffd040','#fff6c8'),'m':('#46187a','#b878ff','#f0e0ff')}
def diamond(src,n,out=256):
    """tranh hình thoi bo góc, viền vát hai lớp + ngọc ở bốn đỉnh"""
    b,fx,g,k=CORE[n]; o=Image.open(f'{src}/{n}.png').convert('RGBA').resize((W,W)); v=Image.new('RGBA',(W,W),(0,0,0,0)); q=round(W*.74); v.paste(o.resize((q,q),Image.LANCZOS),((W-q)//2,)*2)
    im=np.asarray(paint(v,bg(*b),fx=fx(),gain=g,out=W,rad=4).convert('RGB'))/255.; y,x=np.mgrid[0:W,0:W]-W/2+.5; r=26.; h=W*.47-r*1.42
    d=(np.maximum(np.abs(x)+np.abs(y)-h*1.0,0)/math.sqrt(2)); u=np.abs(x)+np.abs(y); e=np.where(u<h,(u-h)/math.sqrt(2),np.hypot(np.maximum(np.abs((x+y))-h,0),np.maximum(np.abs(x-y)-h,0))/math.sqrt(2))-r
    a=lambda t:np.clip(.5-(e+t)/1.4,0,1)[...,None]; c0,c1,c2=(hx(c) for c in RIM[k]); lt=np.clip(.55-(x+y*1.6)/W*1.1,0,1)[...,None]
    c=c0*a(0); c=c*(1-a(4))+(c1*(1-lt)*.75+c2*lt)*a(4); c=c*(1-a(17))+c0*.55*a(17); c=c*(1-a(22))+im*a(22); sh=np.exp(-np.maximum(-e-22,0)/16)[...,None]*a(22); c=c*(1-.55*sh)
    out_=np.dstack([np.clip(c/np.maximum(a(0),1e-3),0,1),a(0)]); I=Image.fromarray((out_*255).astype('uint8')); D=ImageDraw.Draw(I)
    for dx,dy in ((0,-1),(1,0),(0,1),(-1,0)):
        cx,cy=W/2+dx*(W*.47-24),W/2+dy*(W*.47-24)
        for s,cc in ((15,RIM[k][0]),(11,RIM[k][2])): D.polygon([(cx,cy-s),(cx+s,cy),(cx,cy+s),(cx-s,cy)],fill=cc)
    return I.resize((out,out),Image.LANCZOS)
def make(src,n,out=256):
    b,fx,g=SET[n]; return paint(Image.open(f'{src}/{n}.png'),bg(*b),fx=fx(),gain=g,out=out)
def rounded(im,r=.12,pad=.06):
    """bo góc + chừa mép để khung ô đồ còn lộ ra"""
    s=im.width; m=Image.new('L',(s*4,s*4),0); ImageDraw.Draw(m).rounded_rectangle((0,0,s*4-1,s*4-1),r*s*4,fill=255); im=im.convert('RGBA'); im.putalpha(m.resize((s,s),Image.LANCZOS))
    q=round(s*pad); o=Image.new('RGBA',(s+2*q,)*2,(0,0,0,0)); o.paste(im,(q,q)); return o.resize((s,s),Image.LANCZOS)
# Echo → (nền), hiệu ứng, màu vòng ấn
ECHO={
 'echo_sword':(('#020a10','#0c4a5a','#28c0c8',.5,.45,5,1.2),lambda:swoosh(((20,400,330,470,.25),(60,150,20,330,.2)),(200,255,250),5),'#5ff5ea'),
 'echo_fan':(('#020c06','#0e4a28','#3ad070',.5,.45,6,2.4),lambda:swoosh(((10,300,200,480,.25),(0,200,130,60,-.25),(300,480,500,330,.25)),(210,255,220),5),'#73ff8a'),
 'echo_gun':(('#02060f','#10356a','#3a8ae8',.5,.45,7,1.0),lambda:sparks(70,322,46,120,240,150,8,((255,255,255),(150,210,255),(60,120,230)),20),'#7ac4ff'),
 'echo_hammer':(('#0c0302','#4a1a0a','#e8641a',.5,.45,8,1.2),lambda:motes(50,31,(255,170,70),0,512,2.6),'#ffa04a'),
 'echo_guardian':(('#0c0802','#4a340c','#e0a828',.5,.45,9,.8),lambda:motes(36,33,(255,225,130),0,512,2.4),'#ffd95a'),
 'echo_striker':(('#08030f','#34165e','#9a50f0',.5,.45,10,1.2),lambda:zap([((146,412),(50,250)),((146,412),(90,490)),((146,412),(30,380)),((366,412),(462,250)),((366,412),(422,490)),((366,412),(482,380)),((256,50),(140,60)),((256,50),(380,60))],12,(240,225,255),3.4),'#cf96ff')}
def medal(src,n,out=256):
    """tranh tròn trong vòng ấn sáng màu Echo"""
    b,fx,c=ECHO[n]; im=paint(Image.open(f'{src}/{n}.png'),bg(*b),fx=fx(),gain=1.12,out=W).convert('RGB'); S=3; C=tuple(int(v*255) for v in hx(c)); r=W*.455
    m=Image.new('L',(W*S,W*S),0); ImageDraw.Draw(m).ellipse([(W/2-r)*S]*2+[(W/2+r)*S]*2,fill=255); m=m.resize((W,W),Image.LANCZOS); a=np.asarray(m)/255.
    k=Image.new('L',(W*S,W*S),0); d=ImageDraw.Draw(k)
    for q,w in ((r,11),(r-19,3)): d.ellipse([(W/2-q)*S]*2+[(W/2+q)*S]*2,outline=255,width=w*S)
    for i in range(8):
        t=math.pi*i/4+math.pi/8; x,y=(W/2+(r-5)*math.cos(t))*S,(W/2+(r-5)*math.sin(t))*S; d.polygon([(x+13*S*math.cos(t),y+13*S*math.sin(t)),(x-8*S*math.sin(t),y+8*S*math.cos(t)),(x-13*S*math.cos(t),y-13*S*math.sin(t)),(x+8*S*math.sin(t),y-8*S*math.cos(t))],fill=255)
    k=np.asarray(k.resize((W,W),Image.LANCZOS))/255.; g=np.clip(ni.gaussian_filter(k,9)*1.5+ni.gaussian_filter(k,3)*.6,0,1)
    rgb=np.asarray(im)/255.*a[...,None]; y,x=np.mgrid[0:W,0:W]/W-.5; rgb*=(1-.75*np.clip((np.hypot(x,y)-.33)/.12,0,1))[...,None]
    col=np.array(C)/255.; rgb=screen(rgb,g[...,None]*col*.9); rgb=rgb*(1-k[...,None])+(col*.55+.45)*k[...,None]; al=np.maximum(np.maximum(a,k),g*.85)
    return Image.fromarray((np.dstack([np.clip(np.where(al[...,None]>0,rgb/np.maximum(np.maximum(a,k)[...,None],np.maximum(g[...,None]*.85,1e-3)),0),0,1),al])*255).astype('uint8')).resize((out,out),Image.LANCZOS)
if __name__=='__main__':
    for n in sys.argv[3:] or list(SET)+list(ECHO)+list(CORE):
        (diamond(sys.argv[1],n) if n in CORE else medal(sys.argv[1],n) if n in ECHO else rounded(make(sys.argv[1],n))).save(f'{sys.argv[2]}/{n}.png',optimize=True); print('OK',n,flush=True)
