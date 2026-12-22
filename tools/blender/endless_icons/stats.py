"""Hình của 8 chỉ số Foxy trong Cửa hàng Vô Tận (cùng kiểu tranh với trang bị), mỗi chỉ số một hàm trùng tên ảnh
trong assets/ui/endless/icons/stats/. Hình to, một khối rõ để vẫn đọc được ở cỡ ~20 px.
blender -b -P stats.py -- <thư mục ra> [tên…]  rồi  python paint.py <thư mục ra> assets/ui/endless/icons/stats [tên…]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
bright(1.15,1.4)

HEART=[(0,.42),(.2,.62),(.48,.6),(.66,.34),(.6,.0),(.36,-.32),(0,-.68),(-.36,-.32),(-.6,.0),(-.66,.34),(-.48,.6),(-.2,.62)]

def stat_max_hp():          # trái tim hồng ngọc, viền vàng
    scene('#ff3a3a',r=900,k=420); view(0,0,s=1.95)
    H=curve2(HEART,8)
    gd=worn('#8a6420','#ffe39a','#241404',rough=.3)
    forge(plate([(x*1.12,z*1.12) for x,z in H],gd,.1,.06),.016,.02,.3,4).location=(0,.08,0)
    rb=worn('#b0101e','#ff8a8a','#2a0206',metal=0,rough=.12,bump=.05)
    o=forge(plate(H,rb,.16,.2),.016,.03,.3,8); o.location=(0,-.08,0)
    ball((-.28,-.34,.3),.1,mat('#ffd8d8',0,.05,es=1.4,ao=False),(1,.4,.7))

def stat_atk():             # một thanh kiếm to chém chéo
    scene('#ff8a2a',r=900,k=440); view(0,0,s=2.05)
    s=worn('#9aa6b8','#ffffff','#20262f',rough=.2,bump=.08,vem=True,es=2)
    a=V((.62,0,.78)).normalized(); n=V((-a.z,0,a.x)); O=V((-.5,0,-.62)); at=lambda u,v=0:O+a*u+n*v
    blade([at(.34),at(.8),at(1.3),at(1.86)],lambda t:.2*(1-t**7)+.004,lambda t:.2*(1-t**7)+.004,lambda t:.07*(1-t**3)+.004,s,
          em=lambda t,u:'#ffb060' if abs(u)>.86 and t>.15 else '#000000',hollow=.03)
    g=worn('#6e4a1c','#ffd890','#1c0c04',rough=.3)
    forge(tube([at(.32,-.44),at(.3,-.2),at(.3,0),at(.3,.2),at(.32,.44)],lambda t:.07+.04*math.sin(math.pi*t),g),.014,.03,.12)
    tube([at(.26),at(-.12)],lambda t:.08,worn('#3a1a10','#9a5a3a','#0a0402',metal=0,rough=.7),groove=.1,ng=3,twist=8,n=50)
    forge(ball(at(-.2),.12,g),.012,.03,.1)

def stat_crit_rate():       # hồng tâm vàng – đỏ, mũi tên cắm giữa
    scene('#ffcc3a',r=1000,k=520,key='#fff2d0'); view(0,0,s=2.0)
    gd=worn('#d8a030','#fff6c8','#4a2a06',rough=.22,bump=.06); rd=worn('#a01818','#ff7a6a','#2a0404',metal=.2,rough=.35)
    for r,m,y in ((.88,gd,.06),(.68,rd,.02),(.48,gd,-.02),(.28,rd,-.06)):
        forge(plate([(r*math.cos(TAU*i/72),r*math.sin(TAU*i/72)) for i in range(72)],m,.06,.03),.016,.01,.3,2).location=(0,y,0)
    ball((0,-.12,0),.12,mat('#fff0a0',0,.1,es=3,ao=False),(1,.5,1))
    sh=worn('#6a4420','#e0b070','#1a0a04',metal=0,rough=.5)
    a=V((.7,-.3,.62)).normalized(); o=V((0,-.14,0))
    tube([o,o+a*1.15],lambda t:.045,sh)
    t=o+a*1.08
    for k in (-1,1):
        q=V((-a.z,0,a.x))*k
        blade([t-a*.34,t-a*.14+q*.02,t+a*.04],lambda u:.13*math.sin(math.pi*u)+.004,lambda u:.004,lambda u:.012,mat('#f4ece0',0,.5),n=4)

def stat_crit_dmg():        # phiến đá vỡ toác, khe nứt rực cam, mảnh văng
    scene('#ff6a1a',r=950,k=380); view(0,0,s=2.05)
    st=worn('#4a4448','#b8aca4','#140e10',metal=0,rough=.7,bump=.5,crack='#ff7a10',cw=.024,cs=1.6,es=8)
    P=[(.84*math.cos(TAU*i/9+.2)*(1+.12*math.sin(i*2.3)),.84*math.sin(TAU*i/9+.2)*(1+.12*math.cos(i*1.7))) for i in range(9)]
    forge(plate(P,st,.22,.05),.02,.06,.3,2)
    core=mat('#ffd060',0,.4,es=9,ao=False); ball((0,-.2,0),.16,core,(1,.4,1))
    g=worn('#3a3438','#a8a098','#0c0a0c',metal=0,rough=.7,crack='#ff8a1a',cw=.05,cs=2,es=6)
    for i,(x,z,r) in enumerate(((.86,.62,.13),(-.9,.5,.1),(.95,-.5,.09),(-.78,-.7,.12),(.2,.95,.08),(-.3,-.98,.08))): rock((x,-.25,z),r,g,i)

def stat_lifesteal():       # giọt máu lớn, miệng ma cà rồng hai nanh
    scene('#ff5a6a',r=700,k=420); view(0,0,s=2.0)
    P=curve2([(0,.98),(.2,.56),(.5,.16),(.62,-.22),(.5,-.62),(.22,-.86),(0,-.9),(-.22,-.86),(-.5,-.62),(-.62,-.22),(-.5,.16),(-.2,.56)],8)
    forge(plate(P,mat('#d8102a',0,.08,coat=1,es=.25,ao=False),.14,.16),.016,.01,.3,6)
    forge(plate(curve2([(-.42,-.1),(0,-.2),(.42,-.1),(.3,-.42),(0,-.54),(-.3,-.42)],6),mat('#4a0410',0,.5,ao=False),.03,.02,y=-.32),.012,.004,.2,2)
    w=worn('#fff4e0','#ffffff','#c0a888',metal=0,rough=.25,bump=.03)
    for x in (-.2,.2): forge(plate([(x-.1,-.13),(x+.1,-.13),(x+.02,-.5),(x-.02,-.5)],w,.03,.025,y=-.38),.01,.004,.1,2)
    ball((-.3,-.34,.1),.08,mat('#ffffff',0,.1,es=1.6,ao=False),(.8,.4,1.6))

def stat_passive():         # tia sét xanh rực
    scene('#3a9aff',r=1000,k=380,key='#e0f0ff'); view(0,0,s=2.0)
    B=[(.2,.94),(-.52,-.06),(-.06,-.06),(-.28,-.94),(.54,.16),(.08,.16),(.4,.94)]
    m=worn('#2a7aff','#e8f6ff','#082460',metal=.2,rough=.18,em='#5ab0ff',es=1.6)
    forge(plate(B,m,.16,.06),.016,.015,.3,3)
    forge(plate([(x*.55+.02,z*.55) for x,z in B],mat('#e8f6ff',0,.3,es=4,ao=False),.04,.02),.014,.005,.3,2).location=(0,-.12,0)

def stat_damage_reduction():    # khiên bạc, lòng xanh thép, viền đinh tán
    scene('#9ac8ff',r=1000,k=560,key='#ffffff'); view(0,0,s=2.0)
    P=[(-.7,.78),(.7,.78),(.74,.2),(.6,-.3),(.32,-.68),(0,-.9),(-.32,-.68),(-.6,-.3),(-.74,.2)]
    ir=worn('#a8b0bc','#ffffff','#2a3038',rough=.22,bump=.08)
    forge(plate(P,ir,.16,.08),.018,.015,.3,3)
    bl=worn('#2a4a70','#8ab0d8','#0a1424',rough=.35)
    forge(plate([(x*.74,z*.74) for x,z in P],bl,.06,.04),.016,.012,.3,2).location=(0,-.17,-.02)
    forge(ball((0,-.26,0),.22,ir,(1,.55,1)),.014,.015,.15)
    for x,z in ((-.6,.66),(.6,.66),(-.62,.06),(.62,.06),(-.3,-.56),(.3,-.56)): ball((x,-.1,z),.05,ir,(1,.6,1))

def stat_energy_bonus():    # cụm pha lê tím mọc từ đá
    scene('#c05aff',r=1000,k=320,key='#f4e0ff'); view(0,0,s=2.0)
    g=mat('#9a3ae0',0,.05,coat=1,es=1.3,ao=False); g2=mat('#c87aff',0,.05,coat=1,es=1.6,ao=False)
    facet((0,0,.1),.4,g,h=2.3,seg=6,flat=.75)
    facet((-.44,.1,-.3),.24,g2,h=2.0,seg=6,flat=.75,rot=.5)
    facet((.44,.1,-.34),.22,g2,h=2.0,seg=6,flat=.75,rot=-.45)
    st=worn('#3a2e40','#9a88a8','#0e0a12',metal=0,rough=.75,bump=.4)
    for i,(x,z,r) in enumerate(((-.5,-.72,.28),(0,-.8,.32),(.5,-.74,.26),(-.2,-.68,.2),(.25,-.66,.2))): rock((x,.15,z),r,st,i+3)


if __name__=='__main__':
    A=sys.argv[sys.argv.index('--')+1:]
    names=A[1:] or [n for n in list(globals()) if n.startswith('stat_')]
    for n in names: random.seed(1); globals()[n](); shot(f'{A[0]}/{n}.png'); print('OK',n,flush=True)
