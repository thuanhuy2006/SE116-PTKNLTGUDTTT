"""Hình của 16 Lõi chế độ Vô Tận (cùng kiểu tranh với trang bị), mỗi Lõi một hàm trùng id trong data/endless/augments/.
Vật nằm gọn trong vòng tròn bán kính ~0,75 vì tranh bị cắt thành hình thoi.
blender -b -P cores.py -- <thư mục ra> [tên…]  rồi  python paint.py <thư mục ra> assets/ui/endless/icons/augments [tên…]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *

HEART=[(0,.42),(.2,.62),(.48,.6),(.66,.34),(.6,.0),(.36,-.32),(0,-.68),(-.36,-.32),(-.6,.0),(-.66,.34),(-.48,.6),(-.2,.62)]
GD=lambda:worn('#d29a2a','#fff2b0','#4a2806',rough=.22,bump=.06)
WD=lambda:worn('#5a3418','#c08a50','#1a0c04',metal=0,rough=.6,bump=.3)
def heart(p,s,m,d=.16):
    o=forge(plate([(x*s,z*s) for x,z in curve2(HEART,8)],m,d*s,.2*s),.018*max(s,.5),.02,.3,6); o.location=p; return o
def coin(p,r,m,rot=(0,0,0),th=.05):
    o=forge(plate([(r*math.cos(TAU*i/40),r*math.sin(TAU*i/40)) for i in range(40)],m,th,.025),.018,.008,.2,1); o.location=p; o.rotation_euler=rot
    q=torus((0,0,0),r*.76,.022,m); q.parent=o; q.location=(0,-th-.03,0); return o
def ring(p,R,r,m):
    """vòng nằm ngang"""
    o=torus(p,R,r,m); o.rotation_euler=(math.pi/2,0,0); return forge(o,.014,.01,.1)
def flat_coin(x,z,r,m,y=0):
    """đồng tiền nằm ngang, nhìn cạnh"""
    tube([(x,y,z-.045),(x,y,z),(x,y,z+.045)],lambda t:r*(1-.1*abs(2*t-1)**4),m,seg=36,n=4)
def flames(x0,x1,z,h,n,seed,y=.2,r=.13):
    f=mat(vcol=True,es=1.5,ao=False); R=random.Random(seed)
    for i in range(n):
        x=x0+(x1-x0)*(i+.5)/n; q=h*R.uniform(.6,1.1); w=R.uniform(-.12,.12)
        tube([(x,y,z),(x+w,y+.03,z+q*.4),(x-w*.6,y,z+q*.75),(x+w*.5,y,z+q)],tailr(r),f,[(0,'#7a1004'),(.35,'#e0480a'),(.72,'#ff9a20'),(1,'#ffe080')],flat=.6)

def abundant_vitality():    # bình thuốc tròn, nước đỏ sáng, trái tim nổi bên trong
    scene('#ff4a4a',r=900,k=420); view(0,6,s=1.95)
    lq=mat('#d00a1c',0,.05,coat=1,es=.55,ao=False); ball((0,0,-.22),.56,lq,(1,.9,1),sub=5)
    heart((0,-.5,-.2),.42,mat('#ff9a9a',0,.1,coat=1,es=1.5,ao=False))
    g=GD(); tube([(0,0,.24),(0,0,.4),(0,0,.56)],lambda t:.2-.03*math.sin(math.pi*t),mat('#ffb0a8',0,.08,coat=1,es=.2,ao=False))
    for z in (.3,.56): ring((0,0,z),.23,.055,g)
    forge(tube([(0,0,.55),(0,0,.7),(0,0,.82)],lambda t:.16+.03*t,WD()),.014,.03,.1)
    for s in (-1,1): forge(tube([(s*.5,-.2,-.62),(s*.66,-.12,-.2),(s*.44,-.12,.18),(s*.2,-.1,.32)],lambda t:.05,g),.014,.015,.1)
    forge(tube([(-.5,-.2,-.62),(-.25,-.34,-.76),(.25,-.34,-.76),(.5,-.2,-.62)],lambda t:.075,g),.014,.015,.1)
    ball((-.24,-.46,.1),.07,mat('#ffffff',0,.1,es=2.5,ao=False),(1,.4,1.5))

def berserker():            # rìu hai lưỡi rực máu
    scene('#ff3020',r=950,k=400,key='#dfe6ff'); view(0,0,s=2.0); R0=set(bpy.data.objects)
    s=worn('#5a606c','#f0f4ff','#101218',rough=.26,bump=.14,vem=True,es=3)
    for k in (-1,1):
        P=[(k*.1,.3),(k*.26,.36),(k*.5,.66),(k*.62,.7),(k*.76,.36),(k*.78,.1),(k*.7,-.2),(k*.56,-.42),(k*.44,-.32),(k*.26,.02),(k*.1,.06)]
        o=forge(plate(P,iron(rough=.28),.05,.05),.016,.03,.2,2); o.location.z=.12
        tube([(k*.66,-.02,.78),(k*.82,-.02,.36),(k*.75,-.02,-.02),(k*.6,-.02,-.26)],lambda t:.045*math.sin(math.pi*min(max(t,.04),.96)),glow('#ff2a10',4))
    tube([(0,0,.62),(0,0,-.96)],lambda t:.07,worn('#3a1a12','#9a5a40','#0a0402',metal=0,rough=.7),groove=.12,ng=3,twist=9,n=60)
    b=bronze(); forge(box((0,0,.3),(.26,.24,.4),b),.016,.02,.1); facet((0,-.2,.3),.12,mat('#ff1a10',0,.05,coat=1,es=1.8,ao=False),h=1.3); blade([(0,0,.52),(0,0,.7),(0,0,.96)],lambda t:.09*(1-t)+.004,lambda t:.09*(1-t)+.004,lambda t:.05,iron()); forge(ball((0,0,-.92),.11,b),.012,.03,.1)
    grp(R0,(0,math.radians(24),0),(.02,0,-.02),.9)

def chain_crit():           # ba mắt xích, mắt giữa vỡ tung thành sao
    scene('#ffb030',r=900,k=420); view(0,0,s=2.0); R0=set(bpy.data.objects)
    ir=worn('#6a6470','#fff0d8','#16121a',rough=.26,bump=.12)
    def link_(x,m,flat):
        N=48; pts=[]
        for i in range(N+1):
            a=TAU*i/N; pts.append((x+.34*math.copysign(abs(math.cos(a))**.75,math.cos(a)),(.0 if flat else .19*math.sin(a)),(.23*math.sin(a) if flat else .0)))
        forge(tube(pts,lambda t:.078,m,n=1),.014,.02,.1,1)
    link_(-.74,ir,True); link_(-.3,ir,False); link_(.3,ir,False); link_(.74,ir,True)
    st=[(.52*(1 if i%2==0 else .4)*(1.25 if i%4==0 else 1)*math.sin(TAU*i/16),.52*(1 if i%2==0 else .4)*(1.25 if i%4==0 else 1)*math.cos(TAU*i/16)) for i in range(16)]
    o=plate(st,glow('#ff9a10',2.6),.03,.02,y=-.3); o=plate([(x*.55,z*.55) for x,z in st],glow('#fff2b0',5),.03,.02,y=-.4)
    grp(R0,(0,math.radians(-32),0),(0,0,0),.98)

def endless_passive():      # dấu vô cực bằng năng lượng xanh, hai vòng kim loại ôm
    scene('#3a9aff',r=1000,k=380,key='#e0f0ff'); view(0,8,s=2.0)
    N=96; pts=[]
    for i in range(N+1):
        a=TAU*i/N; q=1+math.sin(a)**2; pts.append((.92*math.cos(a)/q,.14*math.sin(a),.92*1.15*math.sin(a)*math.cos(a)/q))
    tube(pts,lambda t:.105,mat('#1a7aff',0,.06,coat=1,es=1.9,ao=False),n=1); tube([(x,y-.09,z) for x,y,z in pts],lambda t:.035,glow('#e8fbff',5),n=1)
    b=worn('#3c4460','#d8e4ff','#0a0e1c',rough=.25,bump=.12)
    for i in (6,42,54,90):
        p=V(pts[i]); d=(V(pts[(i+2)%N])-V(pts[i-2])).normalized(); forge(tube([p-d*.09,p,p+d*.09],lambda t:.165,b),.014,.02,.1)
    facet((0,-.28,0),.17,mat('#aef0ff',0,.05,coat=1,es=2.4,ao=False),h=1.4)

def enduring_gladiator():   # mũ giác đấu, mào đỏ
    scene('#ff9a4a',r=800,k=480); view(-26,4,(0,0,.02),2.0)
    b=worn('#9a6a24','#ffe6a0','#241204',rough=.26,bump=.14); dk=mat('#050304',0,.8,ao=False)
    forge(ball((0,.05,.08),.5,b,(.9,1,1)),.018,.02,.2); forge(tube([(0,.05,.0),(0,.05,-.3),(0,.05,-.56)],lambda t:.47+.05*t,b,seg=32),.018,.02,.2)
    ball((0,-.12,-.1),.41,dk,(.8,1,.62))
    for s in (-1,1): forge(plate([(s*.07,.08),(s*.44,.14),(s*.46,-.5),(s*.26,-.62),(s*.09,-.4)],b,.03,.03,y=-.5),.014,.02,.15)
    for x in (-1,1): o=box((x*.23,-.56,.0),(.23,.05,.09),dk,(0,x*-.22,0)); ball((x*.21,-.6,.0),.035,glow('#ffb040',4),(1.4,.4,.7))
    ring((0,.02,.12),.52,.055,b)
    forge(blade([(0,-.54,.16),(0,-.58,-.1),(0,-.56,-.34)],lambda t:.06,lambda t:.06,lambda t:.05,b),.014,.01,.1)
    r=mat(vcol=True,rough=.6,es=.12,ao=True); R=random.Random(4)
    for i in range(46):
        a=math.radians(-66+176*i/45); c=V((0,.05-math.cos(a+math.pi/2)*0,.08)); d=V((0,-math.sin(-a+.2)*1.0,math.cos(-a+.2))); p=c+d*.5
        for x in (-.05,.05): tube([p+V((x,0,0)),p+d*.2+V((x*1.3,.03,0)),p+d*(.4+R.uniform(-.04,.04))+V((x*1.6,.1,0))],lambda t:.045*(1-.4*t),r,[(0,'#6a0610'),(.6,'#e02020'),(1,'#ff7a50')],seg=6,n=4)

def greedy_treasure():      # rương mở, vàng tràn
    scene('#ffc040',r=700,k=520); view(-20,14,(0,0,-.02),2.05)
    w=WD(); g=GD(); forge(box((0,0,-.42),(1.2,.8,.58),w),.02,.02,.3,1)
    for x in (-.52,0,.52): forge(box((x,0,-.42),(.12,.86,.64),g),.016,.012,.2,1)
    forge(box((0,-.02,-.16),(1.28,.86,.1),g),.016,.012,.2,1); forge(box((0,-.44,-.28),(.24,.08,.28),g),.014,.015,.1); ball((0,-.5,-.28),.05,mat('#100804',0,.6))
    lid=set(bpy.data.objects)
    P=[(-.4,0),(-.36,.2),(-.2,.34),(0,.38),(.2,.34),(.36,.2),(.4,0)]
    for x,m,d in ((0,w,.58),(-.52,g,.07),(0,g,.07),(.52,g,.07)):
        o=forge(plate(P+[(p[0]*.8,p[1]*.8) for p in P[::-1]],m,d,.02),.02,.015,.2,1); o.rotation_euler=(0,0,math.pi/2); o.location=(x,0,0)
    grp(lid,(math.radians(-62),0,0),(0,.52,.06),1)
    R=random.Random(5); cg=worn('#f0b428','#fffad0','#6a3a08',rough=.18,bump=.04)
    ball((0,0,-.14),.5,cg,(1.05,.66,.5))
    for i in range(26): a=R.random()*TAU; q=R.random()**.5; coin((q*.5*math.cos(a),q*.32*math.sin(a)-.05,.13-.22*q*q+R.uniform(0,.06)),.14,cg,(R.uniform(.5,1.5),R.uniform(-.5,.5),R.uniform(0,3)),.02)
    facet((-.2,-.26,.18),.12,mat('#e01028',0,.05,coat=1,es=.9,ao=False),h=1.2,rot=.5); facet((.26,-.22,.16),.11,mat('#18c080',0,.05,coat=1,es=.9,ao=False),h=1.3,rot=-.4)

def hot_money():            # đồng vàng lớn bốc cháy
    scene('#ff6a1a',r=950,k=460); view(-16,4,(0,0,.1),2.1)
    g=worn('#e0a024','#fff6c0','#5a2a04',rough=.2,bump=.05); coin((0,0,-.18),.62,g,th=.08)
    B=[(.1,.36),(-.2,-.02),(.0,-.02),(-.1,-.36),(.22,.08),(.02,.08),(.2,.36)]; o=plate([(x*1.1,z*1.0) for x,z in B],glow('#fff0a0',2.2),.04,.02,y=-.16); o.location.z=-.18
    flames(-.7,.7,-.55,1.5,11,3,.26); flames(-.62,.62,-.86,.5,9,9,-.24,.06)

def interest_king():        # ba chồng tiền cao dần, vương miện trên đỉnh
    scene('#ffd050',r=750,k=520); view(-14,16,(0,0,-.02),2.1); g=worn('#e8ac28','#fffad0','#5a3206',rough=.2,bump=.04); R=random.Random(2)
    for x,n,r in ((-.56,3,.27),(-.02,6,.28),(.56,9,.28)):
        for i in range(n): flat_coin(x+R.uniform(-.025,.025),-.72+i*.105,r,g,R.uniform(-.03,.03))
    c=GD(); z0=-.72+9*.105+.04; q=[]
    for i in range(6):
        a=TAU*i/6-math.pi/2; p=V((.56+.2*math.cos(a),.18*math.sin(a),z0)); o=blade([(0,0,0),(0,0,.14),(0,0,.28)],lambda t:.1*(1-t)+.004,lambda t:.1*(1-t)+.004,lambda t:.03,c); o.location=p; o.rotation_euler=(-.15,0,a+math.pi/2); ball(p+V((.04*math.cos(a),.03*math.sin(a),.29)),.04,mat('#ff2a2a',0,.05,coat=1,es=.9,ao=False),sub=3)
    forge(tube([(.56+.21*math.cos(TAU*i/40),.19*math.sin(TAU*i/40),z0+.02) for i in range(41)],lambda t:.05,c,n=1),.012,.01,.1)
    up=glow('#8aff5a',2.2); tube([(-.8,-.45,-.3),(-.3,-.45,.02),(.12,-.45,.52)],lambda t:.04,up); o=plate([(-.17,-.1),(.17,-.1),(0,.2)],up,.03,.02,y=-.45); o.location=(.17,0,.6); o.rotation_euler=(math.pi/2,math.radians(38),0)

def life_insurance():       # chiếc ô che trái tim
    scene('#6ae0c0',r=850,k=480,key='#fff0e0'); view(0,-6,(0,0,.02),2.0)
    cl=[worn('#1a8a78','#9affe8','#04241e',metal=0,rough=.4),worn('#f0e2c0','#ffffff','#6a5434',metal=0,rough=.5)]; n=8
    for i in range(n):
        vs=[];fs=[]; a0,a1=TAU*i/n,TAU*(i+1)/n
        for u in range(13):
            t=u/12*math.radians(82)
            for v in range(9):
                a=a0+(a1-a0)*v/8; sag=.05*math.sin(math.pi*v/8)*(u/12)**2; r=.86*math.sin(t); vs.append((r*math.cos(a)*(1-sag),r*math.sin(a)*(1-sag),.62*math.cos(t)+.16+sag*1.6))
        for u in range(12):
            for v in range(8): k=u*9+v; fs.append((k,k+1,k+10,k+9))
        me=bpy.data.meshes.new('u'); me.from_pydata(vs,[],fs); o=link(me,cl[i%2]); m=o.modifiers.new('s','SOLIDIFY'); m.thickness=.03
    g=GD(); tube([(0,0,.76),(0,0,.98)],lambda t:.05*(1-t)+.01,g); tube([(0,.2,.7),(0,.2,-.6),(.06,.2,-.8),(.2,.2,-.84),(.28,.2,-.7)],lambda t:.035,g)
    heart((0,-.3,-.26),.62,mat('#e8142c',0,.1,coat=1,es=.6,ao=False)); ball((-.17,-.56,-.08),.05,mat('#ffffff',0,.1,es=2,ao=False),(1,.4,1.4))

def midas_ascension():      # bàn tay hóa vàng giơ lên, đầu ngón phát sáng
    scene('#ffd040',r=1000,k=460); view(-10,0,(0,0,-.02),2.0); g=worn('#e0a020','#fff8c8','#5a2e04',rough=.16,bump=.05); R0=set(bpy.data.objects)
    parts=[box((0,0,-.12),(.62,.3,.56),g)]; forge(parts[0],.02,.03,.25,7); forge(tube([(0,.0,-.3),(0,.02,-.6),(0,.02,-1.0)],lambda t:.25-.03*math.sin(math.pi*t),g,flat=.8),.018,.02,.2)
    for i,(x,a,L) in enumerate(((-.25,-.22,.52),(-.085,-.06,.64),(.085,.08,.6),(.25,.24,.46))):
        d=V((math.sin(a),-.12,math.cos(a))); p=V((x,0,.1)); forge(tube([p,p+d*L*.5+V((0,-.03,0)),p+d*L],lambda t:.098*(1-.2*t),g),.014,.012,.1,3); ball(p+d*L,.082,g)
    forge(tube([(.24,-.04,-.22),(.46,-.12,-.06),(.56,-.16,.16)],lambda t:.11*(1-.2*t),g),.014,.012,.1,3); ball((.56,-.16,.17),.092,g)
    w=worn('#7a1420','#ff8a70','#200406',metal=0,rough=.5); forge(tube([(0,.02,-.62),(0,.02,-.98)],lambda t:.32+.05*t,w,seg=28,groove=.06,ng=8),.018,.02,.2); ring((0,.02,-.62),.31,.05,g)
    st=[(.2*(1 if i%2==0 else .3)*math.sin(TAU*i/8),.2*(1 if i%2==0 else .3)*math.cos(TAU*i/8)) for i in range(8)]
    for x,z,s in ((-.1,.92,1.1),(.5,.66,.7),(-.6,.5,.6)): o=plate([(a*s,b*s) for a,b in st],glow('#fffbd0',5),.01,.01,y=-.4); o.location.x=x; o.location.z=z

def omni_weapon():          # quạt xòe sau lưng, kiếm và búa bắt chéo
    scene('#c08aff',r=900,k=460); view(0,0,(0,0,0),2.05)
    pp=worn('#b03a4a','#ffd0c0','#2a060c',metal=0,rough=.5); g=GD(); n=11
    for i in range(n):
        a=math.radians(-70+140*i/(n-1)); d=V((math.sin(a),0,math.cos(a))); o=blade([(0,0,0),(0,0,.45),(0,0,.92)],lambda t:.012+.11*t,lambda t:.012+.11*t,lambda t:.012,pp if i%2 else worn('#f0dcb0','#ffffff','#5a4020',metal=0,rough=.5)); o.location=(0,.3+.01*(i%2),-.12); o.rotation_euler=(0,a,0)
    R0=set(bpy.data.objects); s=worn('#a0acc0','#ffffff','#20262f',rough=.18,bump=.08); blade([(0,0,-.42),(0,0,.2),(0,0,.98)],lambda t:.11*(1-t**7)+.004,lambda t:.11*(1-t**7)+.004,lambda t:.05,s,hollow=.02); forge(tube([(-.3,0,-.42),(0,0,-.46),(.3,0,-.42)],lambda t:.06,g),.014,.015,.1); tube([(0,0,-.46),(0,0,-.84)],lambda t:.055,worn('#2a1a3a','#9a7ac0','#08040c',metal=0,rough=.7),groove=.1,ng=3,twist=6); forge(ball((0,0,-.88),.09,g),.012,.02,.1); grp(R0,(0,math.radians(-42),0),(0,-.12,-.05),.98)
    R0=set(bpy.data.objects); tube([(0,0,-.94),(0,0,.6)],lambda t:.05,WD()); st=worn('#6a6c78','#e8ecff','#14151c',rough=.3,bump=.2); forge(box((0,0,.62),(.72,.34,.38),st),.018,.02,.2,2)
    for x in (-.3,.3): forge(box((x,0,.62),(.09,.4,.44),g),.014,.012,.1,1)
    grp(R0,(0,math.radians(42),0),(0,-.34,-.05),.98)

def root_aegis():           # khiên rễ cây bện, lõi xanh
    scene('#8aff6a',r=800,k=460); view(0,0,s=2.0); w=worn('#5a3c20','#c89a60','#140c04',metal=0,rough=.7,bump=.5); R=random.Random(8)
    P=[(-.6,.56),(0,.7),(.6,.56),(.64,.05),(.4,-.46),(0,-.8),(-.4,-.46),(-.64,.05)]; O=curve2(P,8)
    forge(plate([(x*.9,z*.9) for x,z in O],worn('#3a2614','#8a6236','#0c0602',metal=0,rough=.8,bump=.6),.06,.03),.02,.05,.2,1)
    for k in range(3):
        L=len(O); pts=[(O[i%L][0]*(1+.06*math.sin(i*.55+k*2.1)),-.08+.09*math.cos(i*.55+k*2.1),O[i%L][1]*(1+.06*math.sin(i*.55+k*2.1))) for i in range(L+1)]; forge(tube(pts,lambda t:.075,w,n=1),.016,.03,.1,1)
    for i in range(9):
        a=TAU*i/9+.2; q=V((math.cos(a),0,math.sin(a))); t=V((-q.z,0,q.x)); forge(tube([q*.62+V((0,-.1,-.02)),q*.44+t*R.uniform(-.16,.16)+V((0,-.2,-.02)),q*.2+t*.1+V((0,-.24,-.02))],lambda t:.07*(1-.5*t),w),.014,.03,.08)
    facet((0,-.3,-.02),.24,mat('#4aff6a',0,.05,coat=1,es=1.6,ao=False),h=1.35)
    lf=worn('#3a9a2a','#c8ff80','#0a2806',metal=0,rough=.5)
    for x,z,a,s in ((-.56,.62,-.7,.3),(-.34,.72,-.2,.26),(.58,.6,.8,.3),(.62,-.3,2.0,.24),(-.6,-.34,-2.0,.24)): o=blade([(0,0,0),(0,-.04,s*.5),(0,0,s)],lambda t:s*.4*math.sin(math.pi*t**.8)+.003,lambda t:s*.4*math.sin(math.pi*t**.8)+.003,lambda t:.015,lf); o.location=(x,-.2,z); o.rotation_euler=(0,a,0)

def scholar():              # sách mở tỏa sáng, sao bay lên
    scene('#ffd880',r=700,k=520); view(0,26,(0,0,-.08),2.1); c=worn('#1e3e8a','#a0c0ff','#060e24',metal=0,rough=.45); pg=worn('#f0e2bc','#ffffff','#8a6a3a',metal=0,rough=.7,bump=.04); g=GD()
    for s in (-1,1):
        def sheet(h,m,w,d,z,th):
            vs=[];fs=[]
            for i in range(17):
                t=i/16; x=s*w*t; y=h*math.sin(math.pi*min(t*1.25,1))**.8*(1-.35*t)+z+.1*t
                for q in (-d,d): vs.append((x,q,y))
            for i in range(16): k=i*2; fs.append((k,k+1,k+3,k+2))
            me=bpy.data.meshes.new('p'); me.from_pydata(vs,[],fs); o=link(me,m); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=th
        sheet(.05,c,.98,.66,-.5,.06)
        for k in range(5): sheet(.1+.035*k,pg,.92-.012*k,.6,-.43+.02*k,.02)
        for k in range(5): box((s*(.24+.0*k),-.42+.17*k,-.18+.0*k),(.0,.0,.0),c)
        for x in (.92,): forge(box((s*x,-.6,-.4),(.16,.12,.06),g),.012,.01,.1,1)
    st=[(.34*(1 if i%2==0 else .45)*math.sin(TAU*i/10),.34*(1 if i%2==0 else .45)*math.cos(TAU*i/10)) for i in range(10)]; o=plate(st,mat('#ffc020',.2,.2,es=1.8,ao=False),.06,.04,y=-.1); o.location.z=.44
    R=random.Random(3)
    for i in range(12): facet((R.uniform(-.6,.6),R.uniform(-.2,.2),R.uniform(-.05,.8)),R.uniform(.02,.045),glow('#fff0b0',4),h=1.6)

def thunder_step():         # chiếc ủng có cánh sét
    scene('#a080ff',r=950,k=460,key='#f0ecff'); view(0,0,(.02,0,0),2.05); lt=worn('#3a3460','#b8aaff','#0c0a1c',metal=0,rough=.42); g=GD()
    B=[(-.36,.66),(.16,.66),(.14,.2),(.2,-.06),(.56,-.2),(.72,-.4),(.7,-.56),(-.38,-.56),(-.4,-.2),(-.34,.2)]; forge(plate(curve2(B,6),lt,.14,.1),.018,.02,.3,4)
    forge(plate([(-.46,-.56),(.78,-.56),(.78,-.7),(.3,-.7),(.22,-.64),(-.14,-.64),(-.2,-.74),(-.46,-.74)],g,.2,.03),.016,.012,.2,1); forge(box((-.1,0,.68),(.68,.5,.16),g),.016,.015,.2,3)
    for z in (.36,.08): forge(box((-.1,-.2,z),(.56,.12,.1),g),.014,.01,.1,2)
    facet((-.1,-.32,.22),.09,mat('#fff060',0,.05,coat=1,es=2,ao=False),h=1.2)
    y=mat('#ffe030',0,.3,es=2.0,ao=False)
    for i,(z,L,a) in enumerate(((.42,.62,32),(.2,.56,14),(-.02,.44,-4))):
        t=math.radians(a); d=V((-math.cos(t),0,math.sin(t))); n=V((d.z,0,-d.x)); p=V((-.3,-.24,z)); Q=[p+n*.1,p+d*L*.5+n*.13,p+d*L*.42+n*.03,p+d*L-n*.0,p+d*L*.5-n*.09,p+d*L*.56-n*.0,p-n*.08]; plate([(q.x,q.z) for q in Q],y,.03,.02,y=-.26)

def vip_customer():         # hai vé vàng xòe, ngôi sao nổi
    scene('#ffb0e0',r=800,k=520); view(0,0,s=2.05); g=worn('#e0a428','#fff6c0','#5a3004',rough=.2,bump=.06); p=worn('#8a1a5a','#ffa0d8','#28041a',metal=.2,rough=.35)
    def ticket(m,rm):
        O=[]
        for (cx,cz),(a0,a1) in zip(((-.78,.42),(.78,.42),(.78,-.42),(-.78,-.42)),((-90,0),(180,270),(90,180),(0,90))): O+=[(cx+.13*math.cos(math.radians(a0+(a1-a0)*i/8)),cz+.13*math.sin(math.radians(a0+(a1-a0)*i/8))) for i in range(9)]
        a=forge(plate(O,m,.03,.03),.016,.01,.3,1); b=forge(plate([(x*.84,z*.76) for x,z in O],rm,.02,.015,y=-.05),.014,.008,.3,1); return a
    R0=set(bpy.data.objects); ticket(p,g); grp(R0,(0,math.radians(24),0),(.04,.16,.1),.96)
    R0=set(bpy.data.objects); ticket(g,p); st=[(.3*(1 if i%2==0 else .45)*math.sin(TAU*i/10),.3*(1 if i%2==0 else .45)*math.cos(TAU*i/10)) for i in range(10)]; forge(plate(st,g,.06,.03,y=-.12),.012,.008,.2,1)
    for x in (-.5,.5): facet((x,-.14,0),.07,mat('#ffe8f8',0,.05,coat=1,es=1.2,ao=False),h=1.3)
    grp(R0,(0,math.radians(-14),0),(0,-.1,-.08),1.02)

def weapon_master():        # kiếm giữa hai mũi tên xoay vòng
    scene('#ff7a3a',r=950,k=440); view(0,0,s=2.0)
    ar=mat('#ff8a1a',0,.2,es=1.7,ao=False); hot=glow('#fff0b8',4)
    for k in (0,1):
        a0,a1=math.radians(-62+180*k),math.radians(62+180*k); P=[(.74*math.cos(a0+(a1-a0)*i/40),.1,.74*math.sin(a0+(a1-a0)*i/40)) for i in range(41)]
        tube(P,lambda t:.025+.075*t,ar,n=1); tube([(x,y-.09,z) for x,y,z in P],lambda t:.008+.022*t,hot,n=1)
        t=V((-math.sin(a1),0,math.cos(a1))); n=V((math.cos(a1),0,math.sin(a1))); e=V((.74*math.cos(a1),0,.74*math.sin(a1))); plate([((e+q).x,(e+q).z) for q in (n*.23-t*.04,t*.34,-n*.23-t*.04)],ar,.06,.03,y=.08)
    R0=set(bpy.data.objects); s=worn('#a0acc0','#ffffff','#20262f',rough=.18,bump=.08); g=GD(); blade([(0,0,-.3),(0,0,.2),(0,0,.86)],lambda t:.13*(1-t**7)+.004,lambda t:.13*(1-t**7)+.004,lambda t:.06,s,hollow=.02); forge(tube([(-.32,0,-.26),(0,0,-.32),(.32,0,-.26)],lambda t:.07,g),.014,.015,.1); tube([(0,0,-.32),(0,0,-.68)],lambda t:.065,worn('#5a1a10','#d07a5a','#120402',metal=0,rough=.7),groove=.1,ng=3,twist=6); forge(ball((0,0,-.74),.1,g),.012,.02,.1); grp(R0,(0,math.radians(32),0),(0,-.24,0),.98)

def lantern():              # đèn lồng gỗ – đồng treo hai bên bảng tên (card_art.py cắt nền)
    scene('#ff9a3a',r=600,k=420); view(-14,3,(0,0,0),2.3); b=worn('#7a4a1c','#ffd890','#1e0e04',rough=.3); w=WD()
    ball((0,0,-.12),.36,glow('#ffb040',2.4),(1,1,1.25)); ball((0,0,-.12),.2,glow('#fff4c0',5),(1,1,1.5))
    for i in range(6):
        a=TAU*i/6+.3; c,s=math.cos(a),math.sin(a); forge(tube([(c*.36,s*.36,.42),(c*.5,s*.5,-.1),(c*.36,s*.36,-.62)],lambda t:.042,w),.014,.012,.1)
    for z,r,t in ((.44,.4,.075),(-.64,.4,.075),(-.1,.5,.035)): ring((0,0,z),r,t,b)
    forge(tube([(0,0,.46),(0,0,.6),(0,0,.78)],lambda t:.44*(1-t)**.8+.05,b,seg=28),.016,.015,.2); forge(tube([(0,0,-.66),(0,0,-.74),(0,0,-.86)],lambda t:.32*(1-t)+.04,b,seg=28),.016,.015,.2)
    ring_=torus((0,0,.9),.11,.03,b)
    f=mat('#d02a1a',0,.6); [tube([(x,0,-.84),(x*1.4,0,-.98),(x*1.7,0,-1.12)],lambda t:.022,f,seg=6,n=4) for x in (-.06,-.03,0,.03,.06)]

if __name__=='__main__':
    A=sys.argv[sys.argv.index('--')+1:]
    for n in A[1:]:
        random.seed(1); globals()[n](); sc=bpy.context.scene
        sc.cycles.samples,sc.render.resolution_x,sc.render.resolution_y=(8,256,256) if os.environ.get('PREVIEW') else (20,384,384)      # PREVIEW=1: xem thử nhanh; tranh ra chỉ 256 px nên 384 là đủ
        shot(f'{A[0]}/{n}.png'); print('OK',n,flush=True)
