
start()
# ---- đứng thở: dồn trọng tâm qua lại, ngực phồng, đầu ngó chậm có lúc khựng
TI=3.6
def idle(t):
    w=2*pi*t/TI; br=.5-.5*cos(2*w); sh=sin(w); look=curve(t,[(0,0),(.7,0),(1.15,9),(2.0,10),(2.35,-6),(3.1,-7),(3.6,0)]); tw=8*exp(-((t-2.7)/.07)**2)
    bz=LOW+.016*br-.010*abs(sh); bx=.035*sh; rol=-1.6*sh; yaw=1.2*sin(w+.5)
    D={'Than':((.5-.6*br,rol,yaw),(bx,0,bz)),'Vai':(-1.4*br,-.6*sh,look*.12),'Hong':(.8*br,.8*sh,-1.0*sh),'Ham':(3.5*br,0,0),'S':{'Loi0':1+.03*br,'Loi1':1+.03*br,'Loi2':1+.03*br}}
    return D,G(bz,bx,.5-.6*br,yaw,rol,hx=2-2.2*br+3*abs(look)/10+tw,hy=look*.35,hz=look,tx=3*sin(w*1.0-.8),tz=13*sin(w-.6)+4*sin(3*w),br=2.2*br)
clip('Idle',TI,idle,True)
# ---- đi: bốn nhịp, chân sau rồi chân trước cùng bên; thân hạ và nghiêng theo chân đang chịu lực
TM=.9; LEN=.80; DUTY=.60; PH={'SauT':0,'TruocT':.22,'SauP':.5,'TruocP':.72}
def foot_walk(ph,L,H):
    if ph<DUTY: u=ph/DUTY; return (0,-L/2+L*u,0),(10*ss(.80,1,u) if u>.8 else -9*(1-ss(0,.12,u))),0
    u=(ph-DUTY)/(1-DUTY); e=ss(0,1,u); y=L/2-L*e-.05*sin(pi*u); z=H*(sin(pi*u**.78))**1.15; return (0,y,z),10+30*sin(pi*min(1,u*1.5))*(1-u)-19*ss(.45,1,u)*1.0,0
def load(ph): return sin(pi*ph/DUTY)**.8 if ph<DUTY else 0
def move(t):
    u=t/TM; ft={}; ld={}
    for l in LEGS:
        ph=(u+1-PH[l])%1; s=1 if l[-1]=='P' else -1; p,pt,yw=foot_walk(ph,LEN,.19 if l[0]=='T' else .16); ft[l]=((p[0]-s*.10,p[1]+(-.02 if l[0]=='T' else .02),p[2]),pt,s*-4); ld[l]=load(ph)
    lr=(ld['TruocP']+ld['SauP'])-(ld['TruocT']+ld['SauT']); f=ld['TruocP']-ld['TruocT']; h=ld['SauP']-ld['SauT']; w=2*pi*u
    drop=.045*cos(2*w-.35*pi)+.012*cos(4*w+.4); bz=LOW-.035+drop; bx=.055*lr/1.4; pit=1.6*cos(2*w+.9); yaw=3.0*sin(w+.9); rol=2.6*lr/1.4
    D={'Than':((pit,rol,yaw),(bx,0,bz)),'Vai':(1.5*cos(2*w+2.2),3.2*f,-5.5*sin(w-.35)),'Hong':(-1.5*cos(2*w+.2),4.2*h,6.0*sin(w+.55)),'foot':ft,'Ham':(3+2.5*cos(2*w+2.0),0,0)}
    return D,G(bz,bx,pit,yaw,rol,hx=4+2.5*cos(2*w+2.6),hy=-1.5*lr,hz=-3*sin(w+.2),tx=-3,tz=11*sin(w-1.2),br=.8)
clip('Move',TM,move,True)
# ---- hít cát: xoạc chân trước, ngửa ngực dồn về sau, giáp phồng dần, miệng hé hút cát vào; nén lại sắp gầm
TT=1.2
def step1(t,t0,to,h=.10):
    u=max(0,min(1,(t-t0)/.18)); return V(to)*ss(0,1,u)+V((0,0,h*sin(pi*u)))
SP={'TruocP':(.13,-.10,0),'TruocT':(-.13,-.04,0),'SauP':(.06,.12,0),'SauT':(-.06,.05,0)}
def tele(t):
    c=ss(.05,.35,t); hit=ss(.20,.92,t); coil=ss(.90,1.12,t); tr=sin(t*52)*ss(.45,.95,t); ft={}
    for l,t0 in(('TruocP',.04),('TruocT',.16),('SauP',.10),('SauT',.26)): ft[l]=(tuple(step1(t,t0,SP[l],.09 if l[0]=='T' else .06)),0,(8 if l[0]=='T' else 5)*(1 if l[-1]=='P' else -1)*c)
    sk=ss(.10,.32,t)*(1-coil); bz=LOW-.07*sk+.05*hit*(1-coil)+.03*coil; by=-.10*sk+.06*hit+.30*coil; pit=4.5*sk-3*hit*(1-coil)-10*coil; rol=.5*tr; bx=.012*tr
    lo=1+.32*hit
    D={'Than':((pit,rol,0),(bx,by,bz)),'Vai':(-5*hit-6*coil,0,0),'Hong':(4*hit-2*coil,0,0),'foot':ft,'Ham':(curve(t,[(.06,0),(.30,36),(.86,33),(1.0,7),(TT,9)])+2.5*tr*(1-coil),0,0),'S':{'MatP':1+.3*c,'MatT':1+.3*c,'Loi0':lo,'Loi1':lo,'Loi2':lo}}
    return D,G(bz,bx,pit,0,rol,hx=curve(t,[(0,2),(.28,-2),(.85,-8),(1.10,-34),(TT,-32)]),hy=1.5*tr,hz=1.0*tr,tx=14*hit+8*coil,tz=7*sin(t*9)*c*(1-hit),op=lambda n,i:(.06+.10*hit)*c+.02*tr*(1 if i%2 else -1)*hit,br=3*hit-2*coil,inert=.6)
clip('Telegraph',TT,tele,pre_fn=idle,pre_T=TI)
# ---- bắn khối cát: quăng đầu tới, há hết hàm nhả khối cát (t = .10), sức giật hất đầu lên, đẩy cả thân trượt lùi; rồi gục đầu thở
TA=1.6; B0=.10
def attack(t):
    k=curve(t,[(0,0),(.10,1.0),(.30,.85),(.62,0)]); rc=curve(t,[(.09,0),(.20,1),(.34,.80),(.75,0)]); st=1-ss(0,.10,t); tr=sin(t*52)*k; tire=ss(.50,.72,t)*(1-ss(1.18,1.5,t)); pant=(.5-.5*cos(2*pi*(t-.5)/.34))*tire
    sl=.26*ss(.10,.30,t); ft={}
    for l in LEGS:
        F=l[0]=='T'; s=1 if l[-1]=='P' else -1; tb={'TruocP':.98,'SauT':1.08,'TruocT':1.20,'SauP':1.30}[l]; u=max(0,min(1,(t-tb)/.18)); e=1-ss(0,1,u)
        q=V(SP[l])*e+V((0,sl*(1 if F else .85)*e,.09*sin(pi*u)+(.10*rc*(1 if s>0 else .6) if F else 0)*(t<.36))); ft[l]=(tuple(q),(-16*rc if F else 7*rc),s*(8 if F else 5)*e)
    bz=LOW+.03*st-.10*k+.05*rc-.035*tire-.02*pant; by=.36*st-.24*k*(1-rc)+sl*(1-ss(1.0,1.45,t))+.10*rc; pit=-13*st+8*k*(1-rc)-7*rc+3*tire; rol=1.0*tr
    c=1.32-.32*ss(.10,.40,t); D={'Than':((pit,rol,0),(.014*tr,by,bz)),'Vai':(-11*st-7*k*(1-rc)-5*rc+4*tire-2*pant,0,.9*tr),'Hong':(2*st+8*k*(1-rc)-5*rc,0,-.6*tr),'foot':ft,'Ham':(curve(t,[(0,9),(.08,50),(.30,40),(.50,12),(TA,0)])+1.5*tr+9*pant,0,0),'S':{'MatP':1.3-.3*ss(.2,.6,t),'MatT':1.3-.3*ss(.2,.6,t),'Loi0':c,'Loi1':c,'Loi2':c}}
    hx=curve(t,[(0,-32),(.09,-4),(.22,-42),(.40,-22),(.70,24),(1.15,20),(TA,2)])
    return D,G(bz,0,pit,0,rol,hx=hx-8*pant,hy=3*tr,hz=2.2*tr,tx=22*st-14*k+20*rc-8*tire,tz=5*sin(t*6)*k,op=lambda n,i:.30*rc*(1+.12*i)+.03*sin(t*43+i*1.9)*k,br=2+3*pant,inert=.7)
clip('Attack',TA,attack,pre_fn=tele,pre_T=TT)
# ---- trúng đòn lúc còn giáp
def hurt(t):
    k=exp(-t*9)*sin(t*24); j=ss(0,.05,t)*exp(-t*7); bz=LOW-.07*j; D={'Than':((-3.5*k,3.4*k,2.5*k),(.05*j,.10*j,bz)),'Vai':(-5*k,3*k,4*k),'Hong':(3*k,0,-2*k),'Ham':(20*j,0,0),'foot':{'TruocP':((0,.05*ss(.05,.2,t)*(1-ss(.3,.5,t)),.06*sin(pi*min(1,t/.2)) if t<.2 else 0),0,0)}}
    return D,G(bz,.05*j,-3.5*k,2.5*k,3.4*k,hx=-30*j,hy=14*k,hz=20*j,tx=18*j,tz=-20*k,op=lambda n,i:.17*j)
clip('Hurt',.55,hurt,pre_fn=idle,pre_T=TI)
# ---- choáng 4,5 s (đoạn nằm bẹp dài thêm STAY giây; lõi đập hai nhịp như tim): chân sụm từng cái, giáp bật tung, thử gượng dậy không nổi, cuối cùng chống dậy và lắc sọ
STAY=1.3
def beat(t):
    p=(t%.86)/.86; return exp(-((p-.10)/.065)**2)+.62*exp(-((p-.33)/.075)**2)
def stun(tt):
    t=tt if tt<2.05 else max(2.05,tt-STAY)
    k={'SauT':ss(.03,.20,t),'TruocP':ss(.08,.26,t),'TruocT':ss(.15,.34,t),'SauP':ss(.17,.36,t)}; up_f=ss(2.50,2.80,t); up_h=ss(2.66,2.96,t)
    dn=curve(t,[(0,0),(.05,-.10),(.30,1.05),(.38,.93),(.48,1)]); tr=curve(t,[(1.30,0),(1.62,1),(1.74,.85),(1.92,-.10),(2.02,0)]); lz=ss(.45,.8,t)*(1-up_f); w=2*pi*tt/1.75; br=(.5-.5*cos(2*pi*tt/.95))*lz
    zf=dn*(1-up_f)-.30*tr; zh=dn*(1-up_h)-.10*tr; bz=LOW*(1-.6*dn*(1-up_h))+(-.355)*(zf+zh)*.5+.013*br; pit=9*(zf-zh)+2.0*sin(w*.5)*lz; rol=curve(t,[(0,0),(.16,7),(.32,-4),(.5,2.5),(1.3,2.5),(1.7,-3),(1.95,4),(2.4,2.5),(2.8,-1.5),(3.05,0)])+1.6*sin(w)*lz; bx=curve(t,[(0,0),(.12,.10),(.34,-.03),(.5,.02),(2.6,.02),(2.9,0)])+.02*sin(w)*lz; yaw=curve(t,[(0,0),(.14,-6),(.4,3),(.6,2),(2.6,2),(3.0,0)])
    ft={}
    for l in LEGS:
        s=1 if l[-1]=='P' else -1; F=l[0]=='T'; tb=(2.46 if s>0 else 2.60) if F else (2.66 if s<0 else 2.78); bk=ss(tb,tb+.20,t); q=k[l]*(1-bk); lift=.11*sin(pi*max(0,min(1,(t-tb)/.20)))+.05*sin(pi*max(0,min(1,k[l])))*(t<.5)
        tw=.02*sin(t*31)*exp(-((t-1.5)/.12)**2); y=(-.17 if F else .24)*(1.15 if s>0 else .85); ft[l]=((s*(.42 if F else .38)*q,y*q+tw,lift),(4 if F else -4)*q,s*(-26 if F else 20)*q)
    shake=ss(2.80,2.88,t)*(1-ss(3.02,3.18,t))*sin((t-2.80)*2*pi*5.2)
    D={'Than':((pit,rol,yaw),(bx,.03*dn*(1-up_h),bz)),'Vai':(3*zf-5*tr+1.2*br,rol*.5,2.5*sin(w*.7)*lz+shake*4),'Hong':(-3*zh,-rol*.5+3*(k['SauT']-k['SauP']),-2*sin(w*.7)*lz),'foot':ft}
    wr=ss(2.30,2.42,t)*(1-ss(2.72,2.80,t)); o=lambda n,i: (1.24+.06*((i*5+(n=='T')*2)%3-1)+wr*.10*sin(t*58+i*2.1))*ss(.02+.018*i,.07+.018*i,t)*(1-ss(2.72+.045*i,2.84+.045*i,t))
    e=max(.01,1-ss(.02,.12,t)+ss(2.70,2.85,t)-.8*exp(-((t-2.95)/.03)**2)); op=curve(t,[(.03,0),(.15,1.30),(.24,.94),(.32,1)])*(1-ss(2.74,2.96,t)); c=1+.68*op*(1+.30*beat(tt)*(1-wr)+.16*wr*sin(tt*2*pi*7)); D['Ham']=(13*lz+22*exp(-((t-.12)/.10)**2)+5*br,0,0); D['S']={'Loi0':c,'Loi1':c+.03*sin(t*6),'Loi2':c,'MatP':e,'MatT':e}
    gx=curve(t,[(0,0),(.07,-34),(.30,22),(1.30,20),(1.60,-10),(1.95,26),(2.45,20),(2.75,-6),(3.2,1)])
    return D,G(bz,bx,pit,yaw,rol,hx=gx+4*sin(w*.9)*lz,hy=curve(t,[(0,0),(.12,16),(.45,-15),(1.3,-13),(1.6,4),(2.0,-16),(2.5,-10),(2.8,0)])+13*sin(w+.8)*lz+shake*13,hz=curve(t,[(0,0),(.12,-16),(.45,12),(1.4,10),(2.0,14),(2.6,0)])+20*cos(w)*lz+shake*15,tx=curve(t,[(0,0),(.1,26),(.4,-16),(2.5,-14),(2.9,2)]),tz=9*sin(w*.6)*lz+16*exp(-((t-.15)/.1)**2),op=o,br=4.5*br)
clip('Stun',3.2+STAY,stun,pre_fn=idle,pre_T=TI)
# ---- chết: loạng choạng, ngẩng lên gầm, một chân trước sụm, vai đập xuống trước rồi tới hông, sọ rơi sau cùng, thở hắt
TF=2.4
def faint(t):
    roar=curve(t,[(.06,0),(.36,1),(.60,1.04),(.78,0)]); a=curve(t,[(.62,0),(.86,1.05),(.94,.95),(1.02,1)]); b=curve(t,[(.80,0),(1.06,1.05),(1.15,.95),(1.24,1)]); tm=sin(t*46)*ss(.2,.35,t)*(1-ss(.6,.72,t)); ex=ss(1.45,1.75,t)*(1-ss(1.75,2.2,t)); lim=ss(1.3,1.9,t)
    k={'TruocT':ss(.60,.80,t),'TruocP':ss(.72,.94,t),'SauP':ss(.80,1.02,t),'SauT':ss(.88,1.10,t)}
    bz=LOW*(1-.6*b)+.07*roar-.36*(a+b)*.5+.02*ex-.012*lim; pit=-13*roar+10*(a-b); rol=curve(t,[(0,0),(.18,3),(.42,-3),(.66,2),(.88,-13),(1.12,-7),(1.24,-9),(1.7,-10)]); bx=curve(t,[(0,0),(.18,.05),(.42,-.04),(.9,-.12),(1.2,-.09)]); by=curve(t,[(0,0),(.3,.13),(.6,.13),(.95,-.05)]); yaw=curve(t,[(0,0),(.3,-3),(.9,6),(1.2,4)])
    D={'Than':((pit,rol,yaw),(bx,by,bz)),'Vai':(-9*roar+4*a+tm*1.2-3*ex,rol*.3,5*a),'Hong':(5*roar-4*b,-rol*.35,-5*b)}; ft={}
    sb=lambda t0:max(0,min(1,(t-t0)/.17))
    for l in LEGS:
        s=1 if l[-1]=='P' else -1; F=l[0]=='T'; q=k[l]; back=.13*ss(0,1,sb(.08 if l in('SauP','TruocT') else .24)); lift=.08*sin(pi*sb(.08 if l in('SauP','TruocT') else .24)); tw=.05*exp(-((t-1.62)/.05)**2)*(l=='SauT')+.03*exp(-((t-1.80)/.05)**2)*(l=='SauT')
        x=(.36 if F else .32)*(1.12 if s>0 else .80); y=(-.24 if s<0 else -.02) if F else (.32 if s>0 else .16); ft[l]=((s*x*q,back*(1-q)+y*q-tw,lift*(1-q)+tw*.7),(9*q if F else -14*q)-tw*160,s*(-28 if F else 22)*q)
    D['foot']=ft; D['Ham']=(36*max(0,roar)+tm*3+14*ss(1.0,1.3,t)+5*ex,0,0); o=lambda n,i: .16*roar+(1.02+.06*((i*5+(n=='T')*2)%3))*ss(.84+.03*i,1.0+.03*i,t)
    fk=1 if t<1.15 else (.72+.28*sin(t*39)*(1-lim)); c=max(.01,(1+.62*max(roar*.6,ss(.84,.95,t)))*(1-ss(1.15,1.95,t))*fk); e=max(.01,(1+.5*roar)*(1-ss(1.0,1.28,t))*(1 if t<.9 else .6+.4*sin(t*60))); D['S']={'Loi0':c,'Loi1':c,'Loi2':c,'MatP':e,'MatT':e}
    hx=curve(t,[(0,0),(.10,12),(.36,-46),(.60,-48),(.84,-4),(1.20,28),(2.4,28)])
    return D,G(bz,bx,pit,yaw,rol,hx=hx+tm*4,hy=curve(t,[(.6,0),(1.0,14),(1.35,-24),(2.4,-25)])+tm*3,hz=curve(t,[(0,0),(.4,7),(.7,-5),(1.25,17),(2.4,18)])+tm*5,tx=curve(t,[(0,0),(.35,22),(.7,18),(1.2,-20),(2.4,-22)]),tz=curve(t,[(0,0),(.4,12),(.9,-14),(1.4,12)]),op=o,br=3*ex)
clip('Faint',TF,faint,pre_fn=idle,pre_T=TI)
ao.animation_data.action=None
for b in ao.pose.bones: b.matrix_basis=Matrix()
