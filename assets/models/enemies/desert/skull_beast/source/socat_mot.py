
# Thú đội sọ – chuyển động: chân IK bám đất, sống lưng 3 đốt, đầu / đuôi / giáp mô phỏng lò xo (trễ theo quán tính)
ao=bpy.data.objects['SC_Xuong']; ob=bpy.data.objects['ThuDoiSo']; bpy.context.scene.render.fps=30; FPS=30; SUB=4
sin,cos,pi,exp=math.sin,math.cos,math.pi,math.exp
def E(x=0,y=0,z=0): r=math.radians; return Matrix.Rotation(r(z),3,'Z')@Matrix.Rotation(r(y),3,'Y')@Matrix.Rotation(r(x),3,'X')
REST={b.name:b.bone.matrix_local.copy() for b in ao.pose.bones}; PAR={b.name:(b.parent.name if b.parent else None) for b in ao.pose.bones}
LR={n:(REST[PAR[n]].inverted()@m if PAR[n] else m.copy()) for n,m in REST.items()}; HEAD={n:m.translation.copy() for n,m in REST.items()}
ORDER=[b.name for b in ao.data.bones]
SD=(('P',1),('T',-1)); LEGS=[a+n for a in('Truoc','Sau') for n in 'PT']
_vg={g.index:g.name for g in ob.vertex_groups}; HV=np.array([[*v.co,1] for v in ob.data.vertices if max(v.groups,key=lambda g:g.weight).group in [k for k,x in _vg.items() if x=='Dau']])
HV=HV[(HV[:,1]<-1.6)|(HV[:,2]<1.15)]
JV=np.array([[*v.co,1] for v in ob.data.vertices if _vg[max(v.groups,key=lambda g:g.weight).group]=='Ham'])
TV={b:np.array([[*v.co,1] for v in ob.data.vertices if _vg[max(v.groups,key=lambda g:g.weight).group]==b]) for b in('Duoi2','Duoi3')}
def curve(t,pts):
    if t<=pts[0][0]: return pts[0][1]
    for (a,x),(b,y) in zip(pts,pts[1:]):
        if t<=b: return x+(y-x)*ss(a,b,t)
    return pts[-1][1]
class Spring:
    """lò xo có cản: bám `target` trễ và nảy; f = tần số (Hz), z = độ cản (<1 thì nảy)"""
    def __init__(s,x=0.0,f=3.0,z=.4): s.x=x; s.v=0.0; s.k=(2*pi*f)**2; s.c=2*z*2*pi*f
    def step(s,tg,dt,acc=0.0): s.v+=(s.k*(tg-s.x)-s.c*s.v+acc)*dt; s.x+=s.v*dt; return s.x
def solve(pose):
    """pose: {'Root':(x,y,z), 'Than':((góc),(dời)), 'Hong','Vai','Co','Dau','Duoi1..3','Giap..':(góc), 'foot':{chân:(pos, pitch, yaw)}, 'S':{xương:cỡ}} → ma trận từng xương"""
    P={}; S=pose.get('S',{})
    def put(n,R=None,L=None):
        B=REST[n].to_3x3(); m=(P[PAR[n]] if PAR[n] else Matrix())@LR[n]
        if L is not None: m=m@Matrix.Translation(B.inverted()@V(L))
        if R is not None: m=m@(B.inverted()@R@B).to_4x4()
        P[n]=m
    put('Root',None,pose.get('Root',(0,0,0)))
    for n in ORDER:
        if n=='Root' or n[:-1] in('Truoc1','Truoc2','Truoc3','Sau1','Sau2','Sau3'): continue
        q=pose.get(n)
        if q is None: put(n)
        elif isinstance(q[0],tuple): put(n,E(*q[0]),q[1])
        else: put(n,E(*q))
    # đầu không chui xuống nền: ngửa dần cổ tới khi hở đất
    for _ in range(24):
        M=np.array(P['Dau']@REST['Dau'].inverted()); lo=min(float((HV@M.T)[:,2].min()),float((JV@np.array(P['Ham']@REST['Ham'].inverted()).T)[:,2].min()))
        if lo>=.015: break
        q=pose.get('Co',(0,0,0)); q=(q[0]-1.6,q[1],q[2]); pose['Co']=q; put('Co',E(*q)); h=pose.get('Dau',(0,0,0)); h=(h[0]-.8,h[1],h[2]); pose['Dau']=h; put('Dau',E(*h)); put('Ham',E(*pose.get('Ham',(0,0,0)))); put('MatP'); put('MatT')
    # đuôi cũng nằm trên nền chứ không xuyên qua
    for _ in range(40):
        lo=min(float((TV[b]@np.array(P[b]@REST[b].inverted()).T)[:,2].min()) for b in TV)
        if lo>=.01: break
        for b,w in(('Duoi1',1.0),('Duoi2',1.3),('Duoi3',1.3)): q=pose.get(b,(0,0,0)); q=(q[0]+w*1.5,q[1],q[2]); pose[b]=q; put(b,E(*q))
    for lg in LEGS:
        a,n=lg[:-1],lg[-1]; s=1 if n=='P' else -1; b1,b2,b3=a+'1'+n,a+'2'+n,a+'3'+n; par=PAR[b1]
        pos,pitch,yaw=pose['foot'].get(lg,((0,0,0),0,0)); T_=HEAD[b3]+V(pos)
        H=(P[par]@LR[b1]).translation; l1=(HEAD[b2]-HEAD[b1]).length; l2=(HEAD[b3]-HEAD[b2]).length; dv=T_-H; D=dv.length
        if D>(l1+l2)*.998: T_=H+dv*((l1+l2)*.998/D); dv=T_-H; D=dv.length
        u=dv.normalized(); pole=V((s*.75,.55 if a=='Truoc' else -.70,.25)); pole=(pole-u*pole.dot(u)).normalized()
        ca=max(-1,min(1,(l1*l1+D*D-l2*l2)/(2*l1*D))); Kn=H+u*(l1*ca)+pole*(l1*math.sqrt(1-ca*ca))
        Rp=(P[par]@REST[par].inverted()).to_3x3().normalized()
        d0=(Rp@(HEAD[b2]-HEAD[b1])).normalized(); R1=d0.rotation_difference((Kn-H).normalized()).to_matrix()@Rp
        d1=(R1@(HEAD[b3]-HEAD[b2])).normalized(); R2=d1.rotation_difference((T_-Kn).normalized()).to_matrix()@R1
        P[b1]=Matrix.Translation(H)@(R1@REST[b1].to_3x3()).to_4x4(); P[b2]=Matrix.Translation(Kn)@(R2@REST[b2].to_3x3()).to_4x4(); P[b3]=Matrix.Translation(T_)@(E(pitch,0,yaw)@REST[b3].to_3x3()).to_4x4()
    return P,S
LASTQ={}; LO=.60      # tinh thể thu nhỏ dưới giáp, Stun / Faint phóng lên hết cỡ
def key(f,P,S):
    j=f%2
    for n in ORDER:
        b=ao.pose.bones[n]; m=LR[n].inverted()@((P[PAR[n]].inverted() if PAR[n] else Matrix())@P[n]); q=m.to_quaternion()
        if n in LASTQ and LASTQ[n].dot(q)<0: q=-q
        LASTQ[n]=q.copy(); sc=S.get(n,1.0)*(LO if n.startswith('Loi') else 1)*(1+.0015*j); b.rotation_mode='QUATERNION'; b.rotation_quaternion=q; b.location=m.translation+V((0,0,.0005*j)); b.scale=(sc,)*3
        for p in('rotation_quaternion','location','scale'): b.keyframe_insert(p,frame=f)
class Body:
    """phần đung đưa theo quán tính"""
    def __init__(s):
        s.co=[Spring(f=2.4,z=.42),Spring(f=2.2,z=.40),Spring(f=2.0,z=.42)]; s.da=[Spring(f=3.0,z=.36),Spring(f=2.6,z=.36),Spring(f=2.6,z=.36)]
        s.tl=[[Spring(f=2.6-.45*k,z=.26) for _ in range(2)] for k in range(3)]; s.gp={(n,i):Spring(f=5.2+.45*((i*7+(n=='T')*3)%4),z=.20) for n,_ in SD for i in range(6)}; s.prev=None
    def step(s,g,dt):
        """g: tín hiệu dẫn: hx/hy/hz góc đầu muốn có, tx/tz góc đuôi, op độ mở giáp, bz cao độ thân, bx lệch ngang, pit/yaw/rol thân"""
        cur=np.array([g['bz'],g['bx'],g['pit'],g['yaw'],g['rol']]); vel=(cur-s.prev[0])/dt if s.prev else cur*0; acc=(vel-s.prev[1])/dt if s.prev else cur*0; acc=np.clip(acc,-60,60)*(1 if s.prev else 0); s.prev=(cur,vel)
        G=g.get('inert',1.0)
        s.co[0].step(g['hx']*.5-g['pit']*.35,dt,-acc[0]*55*G); s.co[1].step(g['hy']*.45,dt,-acc[1]*22*G); s.co[2].step(g['hz']*.5-g['yaw']*.4,dt,-acc[1]*22*G)
        s.da[0].step(g['hx']*.5+s.co[0].v*.02,dt,-acc[0]*45*G); s.da[1].step(g['hy']*.55-s.co[1].v*.02,dt); s.da[2].step(g['hz']*.5+s.co[2].v*.03,dt)
        px,pz=g['tx'],g['tz']
        for k in range(3): x=s.tl[k][0].step(px,dt,-acc[0]*(60+30*k)*G); z=s.tl[k][1].step(pz-g['yaw']*.6,dt,acc[1]*(45+30*k)*G); px,pz=x*1.02,z*1.08
        for (n,i),sp in s.gp.items():
            sd=1 if n=='P' else -1; o=g['op'](n,i) if callable(g['op']) else g['op']; sp.step(o*(62-5*abs(i-1))+g.get('br',0)*(1+.15*i),dt,(-acc[0]*85-sd*acc[4]*1.2)*G*(1+.10*i))
            if o<.2 and sp.x<-1.2: sp.x=-1.2; sp.v=abs(sp.v)*.35     # giáp khép chạm lưng thì nảy ra
    def pose(s,D):
        D['Co']=tuple(q.x for q in s.co); D['Dau']=tuple(q.x for q in s.da)
        for k in range(3): D['Duoi%d'%(k+1)]=(s.tl[k][0].x,0,s.tl[k][1].x)
        for (n,i),sp in s.gp.items():
            sd=1 if n=='P' else -1; k=max(0,min(1.3,sp.x/60)); D['Giap%s%d'%(n,i)]=(0,sd*sp.x,sd*(-10+5*i)*k)
def clip(name,T,fn,loop=False,warm=75,pre_fn=None,pre_T=0):
    """fn(t) → (D tư thế: Than/Hong/Vai/foot/S, g tín hiệu dẫn). loop: chạy trước vài vòng cho lò xo ổn định"""
    a=bpy.data.actions.new('SCA_'+name); ao.animation_data.action=a; LASTQ.clear(); n=round(T*FPS); bd=Body(); dt=1/FPS/SUB
    pre=4*n if loop else warm
    for f in range(-pre,n+1):
        for k in range(SUB):
            t=(f*SUB+k)/(FPS*SUB); D,g=pre_fn((pre_T+t)%TI if pre_T==TI else max(0,pre_T+t)) if (t<0 and pre_fn) else fn((t%T) if loop else max(0,t)); bd.step(g,dt)
        if f>=0:
            D,g=fn(((f%n)/FPS) if loop else f/FPS); bd.pose(D); D.setdefault('foot',{}); key(f,*solve(D))
    a.use_fake_user=True; a.use_frame_range=True; a.frame_start=0; a.frame_end=n
    if a.slots: ao.animation_data.action_slot=a.slots[0]
    tr=ao.animation_data.nla_tracks.new(); tr.name=name; st=tr.strips.new(name,0,a); st.name=name; tr.mute=True
    if a.slots: st.action_slot=a.slots[0]
def G(bz=0,bx=0,pit=0,yaw=0,rol=0,hx=0,hy=0,hz=0,tx=0,tz=0,op=0,br=0,inert=1.0): return dict(bz=bz,bx=bx,pit=pit,yaw=yaw,rol=rol,hx=hx,hy=hy,hz=hz,tx=tx,tz=tz,op=op,br=br,inert=inert)
LOW=-.075      # đứng hơi chùng gối cho có sức nặng
def start():
    for a in [a for a in bpy.data.actions if a.name.startswith('SCA_')]: bpy.data.actions.remove(a)
    if ao.animation_data: ao.animation_data_clear()
    ao.animation_data_create()
