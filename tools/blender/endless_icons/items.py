"""Hình của 20 trang bị chế độ Vô Tận, mỗi món một hàm trùng id trong data/endless/items/."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *

def whetstone():        # bánh đá mài quay + lưỡi kiếm đang mài
    scene('#ff9a3c',r=650,k=470); view(-18,10,(0,0,-.02),2.15)
    st=stone(grime=4,bump=.4);
    o=plate([(.72*math.cos(TAU*i/80),.72*math.sin(TAU*i/80)) for i in range(80)],st,.17,.05); o.location.z=-.2; forge(o,.02,.045,.25,2)
    g=worn('#3a3634','#8a827a','#100e0e',metal=0,rough=.85); forge(plate([(.5*math.cos(TAU*i/60),.5*math.sin(TAU*i/60)) for i in range(60)],g,.19,.03),.02,.03,.2,2).location.z=-.2
    ir=iron(); wd=worn('#4a2c18','#b07a48','#140a04',metal=0,rough=.65)
    forge(box((0,-.26,-.2),(.24,.14,.24),ir,(0,.6,0)),.014,.03,.1); tube([(0,-.2,-.2),(0,-.6,-.2)],lambda t:.07,ir)
    for x in (-1,1): forge(box((x*.4,-.3,-.72),(.16,.14,1.1),wd,(0,x*.62,0)),.018,.03,.2,2)
    forge(box((0,-.1,-1.05),(1.9,.9,.2),wd),.022,.03,.25,2)
    b=worn('#9aa6b8','#ffffff','#262c38',rough=.22,bump=.1,vem=True,es=2.5); blade([(1.25,-.15,.98),(.5,-.15,.74),(-.3,-.15,.6),(-.98,-.15,.66)],lambda t:.14*(1-t**6)+.002,lambda t:.14*(1-t**3)+.002,lambda t:.05*(1-t**4)+.002,b,em=lambda t,u:'#ff9a30' if u<-.75 and .35<t<.7 else '#000000')
def sword_tassel():     # chuôi kiếm nguyên vẹn, tua đỏ lớn buộc ở đuôi chuôi
    scene('#39c8d8',r=800,k=430); view(0,0,s=2.0)
    b=worn('#7a5426','#ffd890','#1e0e06',rough=.32); s=worn('#8a98a8','#ffffff','#1a222c',rough=.2,bump=.1); cl=worn('#2a1a30','#8a6a9a','#0a0410',metal=0,rough=.7)
    a=V((-.62,0,.78)).normalized(); n=V((a.z,0,-a.x)); O=V((-.02,0,.16)); at=lambda u,v=0,y=0:O+a*u+n*v+V((0,y,0))
    blade([at(.42),at(.8),at(1.2),at(1.7)],lambda t:.17,lambda t:.17,lambda t:.07,s,hollow=.03)
    forge(tube([at(.5,-.46),at(.38,-.24,-.04),at(.36,0,-.06),at(.38,.24,-.04),at(.5,.46)],lambda t:.065+.05*math.sin(math.pi*t),b),.014,.03,.12); facet(at(.37,0,-.2),.09,mat('#20c8a0',0,.05,coat=1,es=.9,ao=False),h=1.2)
    tube([at(.32),at(-.12)],lambda t:.085,cl,groove=.09,ng=3,twist=9,n=60); forge(ball(at(-.2),.13,b),.013,.03,.1)
    sk=mat(vcol=True,rough=.42,es=.06,ao=False); cc=[(0,'#5a0612'),(.25,'#c81a24'),(.75,'#f84a34'),(1,'#ffb070')]; c=worn('#b01420','#ff8a6a','#2a0208',metal=0,rough=.6,bump=.2)
    k=at(-.2)+V((.16,-.1,-.2)); tube([at(-.2),at(-.3,0,-.1),k],lambda t:.04,c,groove=.2,ng=3,twist=5); forge(ball(k,.12,b,(1,1,.9)),.012,.02,.08)
    R=random.Random(1)
    for i in range(210):
        q=R.random()*TAU; r=math.sqrt(R.random()); x=r*math.cos(q); y=r*math.sin(q); L=R.uniform(.85,1.08)
        tube([k+V((x*.08,y*.08,-.04)),k+V((x*.2+.02,y*.16,-.26)),k+V((x*.3+.1,y*.2,-.26-.3*L)),k+V((x*.38+.3,y*.25,-.26-.58*L))],lambda t:.022*(1-.5*t),sk,cc,seg=6,n=7)
def vampiric_blade():
    scene('#ff2a2a',r=950,k=300,key='#d8e2ff'); view(0,0,s=2.0)
    s=iron(rough=.3,vem=True,es=3.2); dk=worn('#2a2630','#a89ab0','#08060a'); sw=saw(7,.5,4)
    red=lambda t,u:'#ff1a10' if abs(u)<.09 and .06<t<.86 else ('#500404' if abs(u)<.17 and t<.9 else '#000000')
    blade([(-.42,-.1,-.42),(.02,-.1,-.06),(.5,-.1,.36),(.82,-.1,.96)],lambda t:(.2+.1*math.sin(t*3))*(1-t**5)*sw(min(t,.999)),lambda t:(.17+.12*math.sin(t*2.6))*(1-t**4),lambda t:.1*(1-t**3),s,em=red,hollow=.04)
    for sg in (1,-1):       # cánh dơi làm chắn tay
        a=V((-.46,-.14,-.46)); n=V((-.7,0,.7))*sg; f=V((.7,0,.7))
        blade([a-n*.05,a+n*.28+f*.02,a+n*.5+f*.2,a+n*.56+f*.5],lambda t:.15*(1-t)+.004,lambda t:(.12*(1-t)+.003)*saw(3,.6,2)(min(t,.999)),lambda t:.09*(1-t)+.004,dk)
    tube([(-.5,-.1,-.5),(-.98,-.05,-.98)],lambda t:.085,worn('#3a1216','#8a3a3a','#0a0204',metal=0,rough=.65),groove=.2,ng=3,twist=12,n=60)
    forge(ball((-.46,-.16,-.46),.17,dk),.012,.05,.1); ball((-.46,-.3,-.46),.1,mat('#c00814',0,.06,coat=1,es=1.2,ao=False))
    bl=mat('#8a0208',0,.08,coat=1,es=.35,ao=False); R=random.Random(6)
    for i in range(16): t=R.uniform(.1,.95); p=V((-.4+1.2*t,-.25,-.5+1.2*t))+V((.28+R.uniform(0,.16),0,-.28-R.uniform(0,.5))); ball(p,R.uniform(.012,.04),bl,(1,1,R.uniform(1,2)),sub=3)
def storm_eye():
    scene('#6a7cff',r=1000,k=260,key='#cfe0ff'); view(0,0,s=1.9)
    m=iris()
    ball((.02,.1,0),.62,m,sub=5); blade([(.02,-.53,-.4),(.02,-.56,0),(.02,-.53,.4)],lambda t:.085*math.sin(math.pi*t),lambda t:.085*math.sin(math.pi*t),lambda t:.01,mat('#020108',0,.1,ao=False))
    dk=worn('#2c2c44','#a8b4e0','#07070f',rough=.35); sh=stone(grime=3,bump=1)
    R=random.Random(2)
    for i in range(8):      # móng sắt ôm con mắt
        a=TAU*i/8+.2+R.uniform(-.1,.1); c,sn=math.cos(a),math.sin(a); q=.22*(1 if i%2 else .75); T=V((-sn,0,c))
        P=[V((c*1.05,.35,sn*1.05)),V((c*.86,-.2,sn*.86))+T*.1,V((c*.62,-.52,sn*.62))+T*.22,V((c*.36,-.66,sn*.36))+T*.26]
        forge(tube(P,lambda t,q=q:q*(1-t)**.8+.012,dk,flat=.7),.016,.06,.18,2)
def hammer_seismic_anvil():     # đe thợ rèn trọn hình, đứng trên đất nứt
    scene('#ff6a1a',r=800,k=520,key='#dce4ff'); view(-22,13,(.02,0,-.02),2.3)
    ir=worn('#4a4852','#c8ccd8','#0c0c12',rough=.4,bump=.22,crack='#ff5a08',cw=.008,cs=1.25,es=6)
    P=[(-1.06,.42),(-.8,.55),(-.45,.6),(.74,.6),(.76,.3),(.36,.2),(.24,-.04),(.28,-.22),(.56,-.38),(.6,-.6),(-.5,-.6),(-.46,-.38),(-.18,-.22),(-.14,-.04),(-.28,.2),(-.55,.3)]
    forge(plate(P,ir,.28,.05),.02,.03,.3,2)
    top=worn('#8a90a0','#ffffff','#2a2c38',rough=.25,bump=.12); forge(box((.15,0,.63),(1.16,.6,.07),top),.016,.015,.2,1)
    g=worn('#2e2a2c','#8a807a','#0a0808',metal=0,rough=.8,bump=.45,crack='#ff6a10',cw=.02,cs=1.3,es=6); forge(box((.05,.1,-.82),(2.3,1.7,.3),g),.03,.1,.4,1)
    for i,(x,z,r) in enumerate(((-.95,-.35,.09),(1.0,-.2,.11),(.92,.12,.05),(-.88,-.1,.05),(.78,-.48,.07))): rock((x,-.2,z),r,g,i)
def eternal_crown():
    scene('#b9a4ff',r=650,k=560,key='#fff4dc'); view(14,15,(0,0,-.02),1.95)
    g=worn('#b08a34','#fff2b8','#2a1a08',rough=.32,bump=.12); bd=worn('#8a6a2a','#ffe6a0','#1c1006',rough=.4,bump=.3); dk=worn('#332622','#a88a6a','#0a0606')
    n=8; gm=mat('#b01808',0,.06,coat=1,es=.5,ao=False)
    for i in range(n):      # gai vương miện: cao thấp xen kẽ, chân liền nhau
        a=TAU*i/n-math.pi/2; big=i%2==0; h=(1.0 if i==0 else .86) if big else .5; w=.3 if big else .24
        o=blade([(0,0,0),(0,0,h*.5),(0,0,h)],lambda t:w*(1-t)**.85+.006,lambda t:w*(1-t)**.85+.006,lambda t:.09*(1-t)+.012,g if big else bd)
        o.location=(.7*math.cos(a),.62*math.sin(a),-.4); o.rotation_euler=(-.2,0,a+math.pi/2)
        tip=V((.7*math.cos(a),.62*math.sin(a),-.4))+Euler((-.2,0,a+math.pi/2)).to_matrix()@V((0,0,h)); forge(ball(tip,.07 if big else .05,g),.012,.02,.1)
        if big:
            q=V((.7*math.cos(a),.62*math.sin(a),-.4))+Euler((-.2,0,a+math.pi/2)).to_matrix()@V((0,-.1,h*.3)); facet(q,.085,gm,h=1.5,rot=0)
    R=[(.7*math.cos(TAU*i/64),.62*math.sin(TAU*i/64),-.46) for i in range(65)]
    forge(tube(R,lambda t:.15,bd,n=1),.018,.04,.2,2)
    for z in (-.32,-.61): forge(tube([(x*1.06,y*1.06,z) for x,y,_ in R],lambda t:.055,g,n=1),.015,.02,.12,2)
    for i in range(n):
        a=TAU*(i+.5)/n-math.pi/2; facet((.85*math.cos(a),.77*math.sin(a),-.46),.075,gm,h=1.1)
    facet((0,-.8,-.46),.17,mat('#d01020',0,.05,coat=1,es=.7,ao=False),h=1.2)
def armor_breaker():    # khiên tròn bị mũi giáo xuyên thủng, vỡ toác
    scene('#d8ff5a',r=600,k=480); view(0,0,s=2.05); R=random.Random(11)
    pl=worn('#5a626c','#d8e4ee','#14181c',rough=.34,bump=.2); rm=worn('#6a4a24','#e8b870','#1a0c06',rough=.36); n=8; C=V((-.06,.3,-.04)); ang=[TAU*i/n+.2+R.uniform(-.13,.13) for i in range(n)]
    for i in range(n):
        a,b=ang[i],ang[(i+1)%n]+(TAU if i==n-1 else 0); g=.05; m=(a+b)/2; r=R.uniform(.16,.26); arc=lambda q,u,v:[(q*math.cos(u+(v-u)*k/6),q*math.sin(u+(v-u)*k/6)) for k in range(7)]
        push=V((math.cos(m),0,math.sin(m)))*R.uniform(.03,.1); rot=(math.sin(m)*.22,0,-math.cos(m)*.22)
        for o in (forge(plate([(r*math.cos(a+g*3),r*math.sin(a+g*3))]+arc(.68,a+g,b-g)+[(r*1.2*math.cos(b-g*3),r*1.2*math.sin(b-g*3))],pl,.045,.025),.016,.02,.2,1),forge(plate(arc(.82,a+g*.8,b-g*.8)+arc(.66,a+g*.8,b-g*.8)[::-1],rm,.08,.03),.016,.02,.15,1)): o.location=C+push; o.rotation_euler=rot
        ball(C+push+V((.74*math.cos(m),-.13,.74*math.sin(m))),.045,pl,sub=3)
    ball(C+V((0,.25,0)),.42,glow('#c8f03a',1.8),(1,.1,1))
    sh=worn('#4a2c18','#b07a48','#140a04',metal=0,rough=.6); tube([(-1.3,-.2,-1.3),(-.16,-.3,-.16)],lambda t:.065,sh,groove=.06,ng=4,twist=1,n=40)
    st=worn('#a8b0a8','#ffffff','#20241c',rough=.2,bump=.1,vem=True,es=2.2); f=lambda t:(.07+.95*t if t<.2 else .26*(1-(t-.2)/.8)**.85)+.004
    blade([(-.14,-.34,-.14),(.2,-.38,.2),(.55,-.4,.55),(.92,-.38,.92)],f,f,lambda t:.09*(1-t)+.01,st,em=lambda t,u:'#c8ff30' if abs(u)<.1 and .15<t<.8 else '#000000')
    forge(tube([(-.26,-.3,-.26),(-.14,-.34,-.14)],lambda t:.11,rm),.013,.02,.1)
def badge_endurance():
    scene('#8ae0a0',r=700,k=430); view(-22,6,(0,0,-.03),2.0)
    ir=iron(rough=.36); en=worn('#1e5a3a','#7ad89a','#06180e',metal=.2,rough=.45,bump=.35); b=bronze()
    O=curve2([(-.82,.78),(0,.96),(.82,.78),(.84,.1),(.5,-.55),(0,-1.0),(-.5,-.55),(-.84,.1)],10)
    def dome(o,k=.28):
        for v in o.data.vertices: v.co.y+=k*(v.co.x**2+.4*v.co.z**2)
        return o
    dome(forge(plate(O,ir,.07,.07),.018,.035,.22,2)); dome(forge(plate([(x*.83,z*.84) for x,z in O],en,.1,.03,y=-.06),.016,.03,.25,2))
    dome(forge(box((0,-.2,-.02),(.17,.1,1.72),b),.016,.03,.15,2)); dome(forge(box((0,-.2,.2),(1.5,.1,.17),b),.016,.03,.15,2))
    forge(ball((0,-.24,.2),.27,ir,(1,.6,1)),.014,.04,.14); facet((0,-.46,.2),.15,mat('#30d878',0,.06,coat=1,es=.7,ao=False),h=1.3,seg=8)
    for i in range(12):
        x,z=O[int(i*len(O)/12)]; y=-.14+.28*(x*x*.84+.4*z*z*.84); ball((x*.92,y,z*.92),.045,b,sub=3)
    sc=worn('#0a0c0c','#e8fff0','#000000',rough=.3)
    for p in (((-.55,.55),(-.15,.0)),((-.4,.62),(-.02,.1)),((.2,-.2),(.45,-.55))):     # vết chém trên khiên
        (x0,z0),(x1,z1)=p; tube([(x0,-.2+.28*x0*x0,z0),((x0+x1)/2,-.2,(z0+z1)/2),(x1,-.2+.2*x1*x1,z1)],lambda t:.022*math.sin(math.pi*min(max(t,.05),.95)),sc,seg=6)
def energy_core():
    scene('#e05aff',r=900,k=300,key='#d8d0ff'); view(0,0,s=1.95)
    facet((0,0,0),.42,mat('#a030f0',0,.08,coat=1,es=1.1,ao=False),h=1.75,seg=6,flat=.8,rot=.16); facet((0,-.06,0),.2,glow('#ffd8ff',2.2),h=1.9,rot=.16)
    ir=iron(rough=.32); b=worn('#4a3a5a','#c8a8e8','#0e0818',rough=.36)
    for R,r,rot,m in ((.72,.07,(.5,.5,0),ir),(.9,.085,(-.75,-.35,0),b),(.58,.05,(1.1,-.6,0),ir)):
        o=torus((0,0,0),R,r,m); o.rotation_euler=rot; o=forge(o,.016,.03,.14,2)
        M=Euler(rot).to_matrix()
        for k in range(4): a=TAU*k/4+.4; c=M@V((R*math.cos(a),0,R*math.sin(a))); forge(ball(c,r*1.75,m),.014,.04,.1); facet(c+V((0,-r*1.7,0)),.045,glow('#f0a0ff',3),h=1.2)
    R=random.Random(4)
    for i in range(12): a=R.random()*TAU; d=R.uniform(.5,1.05); facet((d*math.cos(a),R.uniform(-.8,-.3),d*math.sin(a)),R.uniform(.02,.05),mat('#c060ff',0,.1,es=1.2,ao=False),h=1.6,rot=R.random()*3)
def fan_cyclone_jade(): # mặt dây chuyền ngọc có lỗ, dây đỏ và tua
    scene('#8affc8',r=750,k=520); view(10,4,(0,0,-.02),2.3)
    j=worn('#2a9a70','#d8ffec','#063a28',metal=0,rough=.14,em='#18a070',es=.22,bump=.1); dj=worn('#8af0c8','#ffffff','#1a7a58',metal=0,rough=.14,em='#50e8a8',es=.35,bump=.05); Z=.08
    forge(tube([(.44*math.cos(TAU*i/72),0,.44*math.sin(TAU*i/72)+Z) for i in range(73)],lambda t:.23,j,n=1,flat=.42,seg=24),.014,.018,.3,2)
    for k in range(3):
        a=TAU*k/3+.5; tube([((.24+.4*t)*math.cos(a+t*2.3),-.12+.03*t*t,(.24+.4*t)*math.sin(a+t*2.3)+Z) for t in [q/8 for q in range(9)]],tailr(.075),dj,flat=.7)
    c=worn('#c01a20','#ff9a7a','#34040a',metal=0,rough=.6,bump=.2); b=worn('#8a6228','#ffe0a0','#201006',rough=.3)
    for s in (-1,1): tube([(s*.03,0,.72),(s*.16,0,.98),(s*.5,.1,1.3)],lambda t:.045,c,groove=.2,ng=3,twist=7)
    forge(ball((0,-.02,.74),.12,b),.012,.03,.08); tube([(0,0,-.56),(0,0,-.7)],lambda t:.045,c); forge(ball((0,-.04,-.72),.1,b),.012,.03,.08)
    R=random.Random(1); sk=mat(vcol=True,rough=.45,es=.06,ao=False)
    for i in range(90): q=R.random()*TAU; r=math.sqrt(R.random()); x=r*math.cos(q); y=r*math.sin(q); tube([(x*.06,y*.06,-.76),(x*.13,y*.13,-.92),(x*.2,y*.18,-1.22)],lambda t:.02,sk,[(0,'#6a0812'),(.5,'#d82428'),(1,'#ff6a48')],seg=6,n=4)
def seg(x,y,ax,ay,bx,by):      # khoảng cách tới một đoạn thẳng
    dx,dy=bx-ax,by-ay; k=max(0,min(1,((x-ax)*dx+(y-ay)*dy)/max(dx*dx+dy*dy,1e-9))); return math.hypot(x-ax-k*dx,y-ay-k*dy)
def fan_gale_charm():
    scene('#9ad8ff',r=700,k=430,key='#fff2d8'); view(0,0,(0,0,-.02),2.15); R=random.Random(5)
    def strip(x0,w,bend,ph,y,ink,dark=1.0):
        NX,NZ=48,150; vs=[];cs=[];fs=[]
        for i in range(NZ):
            t=i/(NZ-1); cx=x0+bend*t*t+.1*math.sin(t*5+ph)*t; cz=.84-1.7*t; tw=.5*math.sin(t*4+ph)
            for q in range(NX):
                u=q/(NX-1)*2-1; e=1-.06*R.random()*(t>.94); vs.append((cx+u*w*math.cos(tw),y+u*w*math.sin(tw)-.16*math.sin(t*6+ph)*t,cz-(.05*R.random() if i==NZ-1 else 0)))
                d=min(seg(u*w,t*1.7,*g) for g in GLY) if ink else 9
                p=lin('#d8b878'); k=dark*(.62 if abs(u)>.93 else 1)*(1-.55*max(0,t-.82)/.18)
                c=lin('#9a1010') if d<.034 or (.76<abs(u)<.82) else p; cs.append((c[0]*k,c[1]*k,c[2]*k,1))
        for i in range(NZ-1):
            for q in range(NX-1): a=i*NX+q; fs.append((a,a+1,a+NX+1,a+NX))
        me=bpy.data.meshes.new('s'); me.from_pydata(vs,[],fs); ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',[x for c in cs for x in c]); return link(me,mat(vcol=True,rough=.8,bump=.25,bscale=9))
    sp=[((.03+.27*q/22)*math.cos(q*.6+1.2),.72+(.03+.27*q/22)*math.sin(q*.6+1.2)) for q in range(23)]      # ấn gió xoáy
    GLY=[sp[q]+sp[q+1] for q in range(22)]+[(-.28,.3,.28,.3),(0,.22,0,.38),(-.3,1.16,.2,1.16),(.2,1.16,.3,1.1),(-.2,1.28,.3,1.28),(-.3,1.4,.12,1.4)]
    strip(-.12,.5,.3,.5,0,True)
    b=worn('#8a6228','#ffe0a0','#201006',rough=.3); c=worn('#1a6a8a','#aaf0ff','#04161e',metal=0,rough=.6); tube([(-.12,-.1,.8),(-.1,-.05,1.0),(.05,0,1.3)],lambda t:.045,c,groove=.2,ng=3,twist=6); forge(ball((-.12,-.12,.8),.12,b),.012,.03,.08); facet((-.12,-.26,.8),.06,glow('#8ae8ff',2.5),h=1.2)
def fire_ring():
    scene('#ff6a1a',r=900,k=380); view(30,16,(0,0,.06),2.0)
    ir=worn('#463c3a','#e0b898','#0c0606',rough=.34,vem=True,es=3.2,bump=.25)
    N=90; pts=[(.66*math.cos(TAU*i/N-math.pi/2),0,.66*math.sin(TAU*i/N-math.pi/2)-.22) for i in range(N+1)]
    forge(tube(pts,lambda t:.15+.07*(1-abs(2*t-1)),ir,n=1,flat=1.35,seg=20),.018,.05,.2,2)
    hot=glow('#ff7a14',3.2)      # rãnh than hồng chạy quanh thân nhẫn
    tube([(x*1.235,-.02,(z+.22)*1.235-.22) for x,_,z in pts[8:40]],lambda t:.028*math.sin(math.pi*min(max(t,.03),.97)),hot,n=1); tube([(x*1.235,-.02,(z+.22)*1.235-.22) for x,_,z in pts[50:82]],lambda t:.028*math.sin(math.pi*min(max(t,.03),.97)),hot,n=1)
    for s in (-1,1):
        for q in (-1,1): forge(tube([(s*.3,q*.16,.42),(s*.36,q*.2,.64),(s*.2,q*.12,.9)],lambda t:.085*(1-t*.7),ir),.014,.03,.1)
    facet((0,0,.66),.3,mat('#f03a08',0,.05,coat=1,es=1.3,ao=False),h=1.15,seg=7,flat=1)
    f=mat(vcol=True,es=1.2,ao=False); R=random.Random(3)
    for i in range(13):
        x=R.uniform(-.34,.34); h=R.uniform(.3,.72); tube([(x*.7,.16,.5),(x*1.2+.06,.2,.5+h*.45),(x+.12,.16,.5+h*.8),(x*.8+.22,.15,.5+h)],tailr(.075),f,[(0,'#5a0c04'),(.35,'#c83a06'),(.75,'#ff8a1a'),(1,'#ffd060')],flat=.6)
def crystal(p,d,r,L,m,seed=0):
    """trụ băng 6 cạnh, đầu vát, có đủ lưới để cạnh bắt sáng"""
    R=random.Random(seed); vs=[];fs=[];cs=[]; k=[R.uniform(.82,1.12) for _ in range(6)]
    for z,q,c in ((0,.8,'#0a2a5a'),(.45,1,'#2a7ac8'),(.76,.95,'#8ad8ff')):
        for i in range(6): a=TAU*i/6; vs.append((r*q*k[i]*math.cos(a),r*q*k[i]*math.sin(a),L*z+(.07*L*math.cos(a+seed) if z>.7 else 0))); cs.append(lin(c))
    vs.append((r*.2*math.cos(seed),r*.2*math.sin(seed),L)); cs.append(lin('#f4ffff'))
    for l in (0,1):
        for i in range(6): j=(i+1)%6; fs.append((l*6+i,l*6+j,l*6+6+j,l*6+6+i))
    for i in range(6): fs.append((12+i,12+(i+1)%6,18))
    me=bpy.data.meshes.new('c'); me.from_pydata(vs,[],fs); ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',[x for c in cs for x in c]); o=link(me,m,smooth=False)
    s=o.modifiers.new('s','SUBSURF'); s.subdivision_type='SIMPLE'; s.levels=s.render_levels=4; o.location=p; o.rotation_euler=V(d).to_track_quat('Z','Y').to_euler(); return o
def frost_shard():
    scene('#6ac8ff',r=1000,k=420,key='#e8f6ff'); view(0,4,s=2.0)
    ic=worn('#9ac8f0','#ffffff','#1a4a8a',metal=0,rough=.08,vcol=True,em='#3a9af0',es=.22,bump=.12,grime=2); R=random.Random(2)
    crystal((-.2,0,-.75),(.38,-.12,1),.34,1.85,ic,1)
    for i,(p,d,r,L) in enumerate((((-.42,-.12,-.75),(-.5,-.3,1),.22,1.15),((.12,-.15,-.75),(.85,-.3,.9),.21,1.1),((-.5,.2,-.7),(-1,.1,.6),.17,.9),((.3,.15,-.75),(1.2,0,.4),.16,.85),((-.15,-.4,-.75),(-.12,-.7,.8),.15,.6),((.1,.3,-.7),(.9,.4,1.5),.18,1.35))): crystal(p,d,r,L,ic,i+3)
    st=worn('#2a3448','#a8c8e8','#080c16',metal=0,rough=.7)
    for i in range(14): a=TAU*i/14; rock((.62*math.cos(a)-.1,-.15+.45*math.sin(a),-.85+R.uniform(-.05,.1)),R.uniform(.14,.26),st,i)
    for i in range(16): a=R.uniform(0,3.14); d=R.uniform(.7,1.1); facet((d*math.cos(a),-.5,d*math.sin(a)-.2),R.uniform(.015,.045),mat('#bfe8ff',0,.1,es=.5,ao=False),h=2,rot=R.random()*3)
def gun_powder_pouch():
    scene('#ffa83a',r=700,k=430); view(8,10,(.02,0,-.04),2.0); R=random.Random(7)
    le=worn('#6a3a1c','#d89858','#1a0a04',metal=0,rough=.55,bump=.4,grime=3); dk=worn('#3a1e10','#a06a38','#100604',metal=0,rough=.6)
    rad=lambda t:.62*(math.sin(math.pi*(.12+.78*t))**.8) if t<.68 else (.19+.0*t if t<.76 else .19+(t-.76)*1.05)
    o=tube([(-.1,0,-.85),(-.08,0,-.4),(-.04,0,.0),(.04,0,.36),(.1,0,.72)],rad,le,n=24,seg=90,groove=.035,ng=15,flat=.85); forge(o,.018,.06,.3,2)
    for k in range(3): o=torus((.035,0,.3+.055*k),.215,.035,worn('#a88a4a','#ffe8a8','#2a1a08',metal=0,rough=.7)); o.rotation_euler=(math.pi/2+.1,0,0)
    forge(box((-.1,-.53,-.32),(.46,.1,.46),dk,(0,.12,0)),.016,.03,.14,2); sk=bronze(); ball((-.1,-.62,-.3),.12,sk,(1,.5,1)); ball((-.1,-.6,-.42),.07,sk,(1,.5,1))
    for s in (-1,1): ball((-.1+s*.045,-.68,-.29),.028,glow('#ff8a1a',3),sub=2)
    fz=worn('#b0a080','#fff4d0','#3a2a18',metal=0,rough=.8); tube([(.1,0,.6),(.18,-.05,.92),(.42,-.15,.98),(.62,-.2,.74)],lambda t:.032,fz,groove=.2,ng=3,twist=8)
    pw=mat('#1c1816',.3,.5)
    for i in range(170): a=R.random()*TAU; d=R.random()**.6*.62; ball((.62+d*.9*math.cos(a),-.5+d*.5*math.sin(a),-.92+max(0,.3-d*.5)*R.random()),R.uniform(.02,.045),pw if i%9 else glow('#ff8a20',3),sub=1)
def gun_ricochet_scope():
    scene('#4ae0e8',r=900,k=430); view(0,0,s=2.0)
    ir=iron(rough=.3,bump=.15); b=worn('#7a5426','#ffd890','#1e0e06',rough=.3,bump=.15); A=V((.95,.75,.8)); B=V((-.48,-.75,-.4)); d=(B-A).normalized(); L=(B-A).length
    at=lambda t:A.lerp(B,t)
    for t0,t1,r,m in ((0,.1,.3,ir),(.1,.36,.2,b),(.36,.42,.27,ir),(.42,.66,.25,ir),(.66,.72,.36,b),(.72,.98,.42,ir),(.96,1.04,.48,b)): forge(tube([at(t0),at((t0+t1)/2),at(t1)],lambda t,r=r:r,m,seg=40,n=8),.016,.018,.2,1)
    k=ball(at(1.045),.41,mat('#0a2a38',0,.03,coat=1,es=.4,em='#0a4a5a',ao=False),(1,1,.16)); k.rotation_euler=d.to_track_quat('Z','Y').to_euler(); q=d.to_track_quat('Z','Y')
    g=glow('#6af8ff',3.0); C=at(1.06)+d*.06
    for r in (.33,.17): tube([C+q@V((r*math.cos(TAU*i/48),r*math.sin(TAU*i/48),0)) for i in range(49)],lambda t:.014,g,n=1,seg=6)
    for a in range(4): v=q@V((math.cos(a*math.pi/2+.3),math.sin(a*math.pi/2+.3),0)); tube([C+v*.1,C+v*.38],lambda t:.013,g,seg=6,n=2)
    ball(C,.03,glow('#ffffff',5),sub=2); c=at(.54)+V((-.12,0,.3)); forge(ball(c,.15,b,(1,1,1)),.014,.02,.1); forge(ball(c+V((-.06,0,.12)),.1,ir),.012,.02,.1)
def hammer_heavy_core():        # quả cân sắt có quai, lõi nóng bên trong
    scene('#ffd06a',r=650,k=520); view(-20,10,(0,0,.06),2.4)
    st=worn('#42444c','#c0c4d0','#0c0c12',rough=.42,bump=.25); b=worn('#6a4a22','#f0c070','#180c04',rough=.36); vs=[(-.82,-.82),(.82,-.82),(.8,-.6),(.56,.28),(.42,.42),(-.42,.42),(-.56,.28),(-.8,-.6)]
    o=apply(plate(vs,st,.5,.06))
    for v in o.data.vertices: k=1-.36*(v.co.z+.82)/1.24; v.co.y*=k*1.25
    forge(o,.022,.035,.3,2); forge(box((0,0,-.8),(1.78,1.34,.2),b),.02,.03,.2,2); forge(box((0,0,.42),(1.0,.78,.14),b),.018,.03,.2,2)
    forge(tube([(-.26,0,.42),(-.36,0,.72),(-.2,0,.98),(.2,0,.98),(.36,0,.72),(.26,0,.42)],lambda t:.1,st),.016,.03,.16,2)
    hot=mat('#ffb020',0,.1,coat=1,es=1.5,ao=False); forge(plate([(.34*math.cos(TAU*i/6+.52),.34*math.sin(TAU*i/6+.52)) for i in range(6)],b,.1,.05,y=-.62),.014,.02,.12); facet((0,-.72,0),.2,hot,h=1.15,seg=6,flat=.6)
    for s in (-1,1): ball((s*.62,-.72,-.55),.07,b,sub=3)
def lightning_gauntlet():
    scene('#a86aff',r=900,k=440); view(0,0,s=2.0)
    ir=worn('#3c3c50','#d0d0f0','#0a0a14',rough=.3,bump=.15); b=worn('#7a5a24','#ffe08a','#1c1004',rough=.32); g=glow('#ffe85a',3.2); R0=set(bpy.data.objects)
    for i,(z,r,m) in enumerate(((-1.15,.5,ir),(-.9,.48,b),(-.72,.42,ir),(-.5,.39,ir),(-.3,.36,b))): forge(tube([(0,0,z-.02),(0,0,z+.1),(0,0,z+.24)],lambda t,r=r:r*(1-.14*t),m,flat=.8,seg=32),.018,.03,.2,1)
    forge(box((0,.02,.18),(.74,.44,.62),ir),.018,.05,.22,4); forge(plate([(-.3,-.12),(.3,-.12),(.36,.2),(0,.34),(-.36,.2)],b,.05,.03,y=-.28),.014,.02,.15)
    for i in range(4):      # bàn tay xòe: bốn ngón bọc giáp từng đốt
        a=(-.3+.2*i)*.95; L=(.62,.74,.7,.54)[i]; x=-.29+.195*i; d=V((math.sin(a),-.16,math.cos(a))); p=V((x,-.02,.42))
        for q in range(3): u=p+d*L*(q/3.0); e=p+d*L*((q+.96)/3.0); forge(tube([u,(u+e)/2,e],lambda t,q=q:.108*(1-.13*q)*(1.06-.16*t),ir,seg=14),.013,.02,.1,1); forge(ball(u+V((0,-.05,0)),.085*(1-.1*q),b,(1,.8,.7)),.012,.02,.08)
        facet(p+d*(L+.1),.05,g,h=1.9)
    for u,e,w in ((V((-.36,-.05,.0)),V((-.62,-.16,.2)),.13),(V((-.62,-.16,.2)),V((-.72,-.2,.46)),.105)): forge(tube([u,(u+e)/2,e],lambda t,w=w:w*(1-.15*t),ir,seg=14),.013,.02,.1,1)
    facet((-.75,-.21,.56),.05,g,h=1.9)
    facet((0,-.4,-.14),.12,mat('#ffd020',0,.05,coat=1,es=1.4,ao=False),h=1.4)
    grp(R0,(0,math.radians(16),0),(-.02,0,-.1),.86)
def grp(before,rot,loc,s):
    e=bpy.data.objects.new('g',None); bpy.context.scene.collection.objects.link(e); bpy.context.view_layer.update()
    for o in [o for o in bpy.data.objects if o not in before and o is not e and o.parent is None]: o.parent=e
    e.rotation_euler=rot; e.location=loc; e.scale=(s,)*3
def feather(P,w,m,cols,n=90,seed=0,dens=1.0,rach=.03):
    """lông vũ: trục + các sợi tơ hai bên, vài chỗ tước ra"""
    R=random.Random(seed); C=spline(P,12); N=len(C); st=[(t,lin(c)) for t,c in cols]; hexa=lambda c:'#'+''.join('%02x'%round(255*(1.055*x**(1/2.4)-.055 if x>.0031308 else 12.92*x)) for x in c[:3])
    tube(P,lambda t:rach*(1-.85*t)+.004,m,[(0,'#f4ead8'),(1,'#ffffff')],n=10,seg=8); gap=[R.uniform(.25,.9) for _ in range(4)]
    for i in range(int(n*dens)):
        t=.13+.87*i/(n*dens-1); k=min(int(t*(N-1)),N-2); p=C[k]; g=(C[k+1]-C[k]).normalized(); s0=V((g.z,0,-g.x)).normalized(); L=w*(math.sin(math.pi*min((t-.08)*1.02,1))**.55)*(1.0-.12*t)+.03
        for s in (-1,1):
            if any(abs(t-q)<.012 for q in gap): continue
            l=L*(1 if s>0 else .72)*R.uniform(.93,1.04); d=(s0*s*.75+g*.75).normalized(); c=hexa(ramp(st,t)); c2=hexa(tuple(min(1,x*1.35+.02) for x in ramp(st,min(t+.12,1))))
            tube([p,p+d*l*.5+g*l*.05+V((0,-.03,0)),p+d*l*.8+g*l*.28+V((0,.02,0))],lambda q:.021*(1-.75*q),m,[(0,c),(1,c2)],seg=6,n=4,flat=.6)
def swift_feather():    # một chiếc lông vũ lớn, phiến lông kín
    scene('#7affd8',r=700,k=520,key='#fffaf0'); view(0,0,s=2.0); m=mat(vcol=True,rough=.55,es=.05,ao=True)
    P=[(-.78,-.1,-.92),(-.42,-.14,-.46),(.1,-.16,.14),(.8,-.1,.9)]; col=[(0,'#1e6a72'),(.3,'#4ac0b0'),(.62,'#c8fff0'),(1,'#ffffff')]
    w=lambda k:lambda t:0.004 if t<.16 else k*math.sin(math.pi*min((t-.14)*1.16,1))**.5
    blade(P,w(.2),w(.36),lambda t:.012,mat(vcol=True,rough=.6),n=14,col=lambda t,u:'#%02x%02x%02x'%tuple(round(a+(b-a)*t) for a,b in zip((24,96,104),(170,236,224))))
    feather(P,.44,m,col,210,5,rach=.045)
    c=worn('#7a3a1c','#e0a060','#1c0a04',metal=0,rough=.6); b=worn('#8a6228','#ffe0a0','#201006',rough=.3)
    for i in range(6): o=torus((-.68+.045*i,-.12,-.79+.058*i),.075,.032,c); o.rotation_euler=(math.radians(70),0,math.radians(-38))
    facet((-.56,-.3,-.62),.08,glow('#5affd0',2.0),h=1.2)
def sword_echo_crest():
    scene('#8a7aff',r=800,k=460,key='#eef0ff'); view(0,0,s=2.0); w=lambda t:.135*(1-t**7)*(1-.18*t); P=[(0,0,-.2),(0,0,.3),(0,0,.8),(0,0,1.28)]
    for i,(a,c,e) in enumerate(((58,'#1a1a6a',.9),(-58,'#1a1a6a',.9),(38,'#3a34b8',1.0),(-38,'#3a34b8',1.0),(19,'#7a70f0',1.0),(-19,'#7a70f0',1.0))):      # kiếm ảnh xòe quạt
        o=blade(P,w,w,lambda t:.05*(1-t**5),mat(c,0,.4,es=e,ao=False)); o.location=(0,.62-.08*i,-.42); o.rotation_euler=(0,math.radians(a),0)
        g=tube([(0,0,-.14),(0,0,1.16)],lambda t:.012,glow('#c8c4ff',1.6),seg=6); g.location=(0,.55-.08*i,-.42); g.rotation_euler=(0,math.radians(a),0)
    s=worn('#8a94a8','#ffffff','#1c2030',rough=.2,bump=.1,vem=True,es=2.5); b=worn('#8a6428','#ffe09a','#1e1006',rough=.3)
    o=blade(P,lambda t:.17*(1-t**7)*(1-.15*t),lambda t:.17*(1-t**7)*(1-.15*t),lambda t:.075*(1-t**5),s,em=lambda t,u:'#8a80ff' if abs(u)<.1 and t<.8 else '#000000',hollow=.03); o.location=(0,-.1,-.4)
    forge(tube([(-.52,-.1,-.38),(-.3,-.14,-.56),(0,-.16,-.58),(.3,-.14,-.56),(.52,-.1,-.38)],lambda t:.06+.05*math.sin(math.pi*t),b),.014,.03,.12); facet((0,-.32,-.57),.115,mat('#7a6aff',0,.05,coat=1,es=1.3,ao=False),h=1.3)
    tube([(0,-.1,-.62),(0,-.1,-1.1)],lambda t:.075,worn('#2a2444','#8a80c0','#08060f',metal=0,rough=.6),groove=.1,ng=3,twist=9,n=60)
def phoenix_heart():
    scene('#ffb03a',r=800,k=420); view(0,0,(0,0,.0),2.0); m=mat(vcol=True,rough=.5,es=.45,ao=True); col=[(0,'#5a0a06'),(.35,'#c42a08'),(.7,'#ff8a1a'),(1,'#ffe080')]
    for s in (-1,1):        # đôi cánh lửa ôm quả tim
        for i in range(6):
            a=math.radians(12+21*i); L=1.12-.09*i; x,z=math.sin(a),math.cos(a); feather([(s*.2,.3+.05*i,-.12-.04*i),(s*(.2+x*L*.45+.05),.26+.05*i,-.1+z*L*.42),(s*(.2+x*L*.85),.28+.05*i,-.05+z*L*.82+.1),(s*(.2+x*L*.95),.3+.05*i,z*L+.12)],.2,m,col,46,i,rach=.022)
    H=curve2([(0,.4),(.2,.58),(.46,.54),(.58,.26),(.44,-.08),(.2,-.38),(0,-.66),(-.2,-.38),(-.44,-.08),(-.58,.26),(-.46,.54),(-.2,.58)],8)
    h=worn('#a01408','#ffb060','#2a0404',metal=0,rough=.14,bump=.1,crack='#ffa020',cw=.016,cs=2.4,es=4); o=forge(plate([(x*.8,z*.8) for x,z in H],h,.06,.19),.018,.05,.3,8); o.location=(0,-.3,-.08)
    b=worn('#5a3a1c','#ffc870','#140804',rough=.36)
    for s in (-1,1): forge(tube([(s*.06,-.5,-.84),(s*.34,-.6,-.52),(s*.58,-.5,-.1),(s*.66,-.3,.22)],lambda t:.085*(1-t)+.012,b),.014,.03,.12)
    forge(ball((0,-.5,-.82),.13,b),.012,.04,.1)
    for a,L in ((-.32,.5),(0,.72),(.32,.5)): tube([(a*.3,.0,.35),(a*.9+.05,.0,.35+L*.5),(a*1.2,0,.35+L)],tailr(.09),mat(vcol=True,es=1.1,ao=False),col,flat=.6)


if __name__=='__main__':        # blender -b -P items.py -- <thư mục ra> [tên món…]
    A=sys.argv[sys.argv.index('--')+1:]
    for n in A[1:]: random.seed(1); globals()[n](); shot(f'{A[0]}/{n}.png'); print('OK',n,flush=True)
