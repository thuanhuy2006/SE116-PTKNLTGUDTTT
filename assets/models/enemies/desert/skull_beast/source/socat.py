
C='SOCAT'; scene(); clear(C)
_obj=obj
def obj(n,*a,**k): return _obj('SC_'+n,*a,**k)
mg=bpy.data.materials.get('QSM_Glow')
if mg is None:
    mg=bpy.data.materials.new('QSM_Glow'); mg.use_nodes=True; b=next(x for x in mg.node_tree.nodes if x.type=='BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value=(.02,.01,0,1); b.inputs['Emission Color'].default_value=(1.0,.50,.08,1); b.inputs['Emission Strength'].default_value=1.0
RZ_=lambda a:Matrix.Rotation(a,4,'Z')
BL,BM_,BD=(1.0,.95,.80),(.92,.79,.58),(.58,.41,.26)
HD,HM,HL=(.60,.36,.25),(.76,.48,.32),(.92,.68,.47)
# tiết diện thân theo y: nửa rộng, nửa cao, cao tâm
PY=[-1.35,-.95,-.45,.10,.65,1.15,1.55]; PX=[.52,.82,.95,.86,.74,.58,.30]; PZ=[.52,.80,.90,.80,.70,.56,.30]; PC=[1.22,1.22,1.20,1.13,1.06,.98,.92]
def sec(y): return tuple(float(np.interp(y,PY,q)) for q in(PX,PZ,PC))
def hide(co,n):
    k=noise.noise(co*3.2)*.5+.5; c=mix(HD,HM,.35+.65*k); return mix(c,HL,ss(.0,-.9,n.z)*.75)
def bone(co,n):
    k=noise.noise(co*V((5,5,9)))*.5+.5; return mix(mix(BM_,BL,.35+.65*k),BM_,ss(.1,-.8,n.z)*.8)
# --- thân
bm=bmesh.new()
for y in np.linspace(-1.15,1.35,11):
    a,b_,z=sec(y); ball(bm,(0,y,z),(a*.95,.42,b_*.95))
ball(bm,(0,-1.50,1.24),(.44,.44,.42))
limb(bm,[(0,1.35,.98),(0,1.80,.98),(0,2.20,1.16)],[.24,.15,.10],12)
o=obj('Than',bm,C); fuse(o,.05,8,.5)
# thịt lưng dưới giáp sẫm hẳn: giáp bật ra là thấy ngay một khoảng tối làm nền cho tinh thể
paint(o,lambda co,n:mix(hide(co,n),(.27,.10,.09),.92*ss(.05,.55,n.z)*ss(-1.24,-1.05,co.y)*(1-ss(1.25,1.5,co.y))))
def leg(nm,hip,knee,foot,r,rf):
    s=1 if hip[0]>0 else -1; bm=bmesh.new(); limb(bm,[hip,knee,foot],[r*1.2,r,rf],16); ball(bm,(foot[0],foot[1]-.06,.15),(rf*1.18,rf*1.35,.15)); o=obj(nm,bm,C); fuse(o,.045,6,.5); paint(o,hide)
    # vuốt xương
    bm=bmesh.new()
    for k in(-1,0,1):
        p=V((foot[0]+k*rf*.62,foot[1]-rf*1.15+abs(k)*.05,.15)); cone(bm,p,p+V((k*.05,-.27,-.12)),.085,8,(0,0,.05))
    obj(nm+'Vuot',bm,C,lambda co,n:mix(BL,BM_,ss(foot[1]-rf*1.5,foot[1]-rf*.9,co.y)))
    # ống xương ôm cẳng chân
    bm=bmesh.new(); K=V(knee); F=V(foot); na=22; prof=[(-.17,1.02),(-.15,1.20),(-.09,1.24),(-.03,1.13),(.06,1.12),(.12,1.24),(.18,1.22),(.20,1.03)]; cc=K.lerp(F,.42); rr=(r+rf)*.5
    rows=[[bm.verts.new((cc.x+math.cos(a)*rr*q,cc.y+math.sin(a)*rr*q,cc.z+dz+.05*math.sin(a)*(1 if dz>0 else -.4))) for a in [2*math.pi*k/na for k in range(na)]] for dz,q in prof]
    for u,v in zip(rows,rows[1:]):
        for k in range(na): bm.faces.new([u[k],u[(k+1)%na],v[(k+1)%na],v[k]])
    obj(nm+'Nep',bm,C,lambda co,n:mix(bone(co,n),BD,.55*ss(.045,.0,abs(co.z-cc.z-.015))))
for s in(-1,1):
    leg('ChanTruoc',(s*.66,-.72,1.02),(s*.90,-.86,.62),(s*.92,-.98,.15),.30,.27); leg('ChanSau',(s*.50,.98,.92),(s*.74,1.10,.58),(s*.74,1.02,.15),.25,.22)
# --- giáp lưng: năm dải xương xếp lớp, tách đôi ở sống lưng
YB=[(-1.18,-.62),(-.74,-.18),(-.30,.26),(.14,.68),(.56,1.06),(.94,1.42)]
def plate(s,i):
    y0,y1=YB[i]; bm=bmesh.new(); na,ny=15,7; rows=[]
    for j in range(ny):
        v=j/(ny-1); row=[]
        for k in range(na):
            u=k/(na-1); a=math.radians(3.2+u*(98-6*(i%2))); y=y0+(y1-y0)*v+.09*math.sin(u*math.pi)*(1-v*.4)-.10*u*u
            w,h,z=sec(y); up=.075+.115*v+.03*math.sin(v*math.pi)       # mép sau vểnh lên đè dải kế
            up+=.045*math.sin(u*math.pi*5)**2*(1-v*.7)                     # gờ dọc
            if j in(0,ny-1): y+=.025*noise.noise(V((k*1.7,i*3.1,s*2.0)))
            row.append(bm.verts.new((s*(w+up)*math.sin(a),y,z+(h+up)*math.cos(a))))
        rows.append(row)
    for p,q in zip(rows,rows[1:]):
        for k in range(na-1): bm.faces.new([p[k],p[k+1],q[k+1],q[k]])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=.075)
    def col(co,n):
        w,h,z=sec(co.y); a=math.atan2(abs(co.x)/(w+.1),(co.z-z)/(h+.1)); v=(co.y-y0)/(y1-y0); c=bone(co,n)
        g=abs(((math.degrees(a)-3)/98*5)%1-.5)*2; c=mix(c,BD,.75*(1-ss(.0,.22,g))*(1-ss(.35,.85,v)))          # rãnh dọc
        c=mix(c,(.30,.20,.14),.9*(1-ss(.10,.42,v))); return mix(c,(1.0,.95,.82),.9*ss(.84,1.0,v))
    o=obj('Giap%s%d'%('P' if s>0 else 'T',i),bm,C,col)
    bm=bmesh.new()
    for u_,ln,rr in((.10,.40-.035*abs(i-1)*1.5,.085),(.42,.24,.065),(.74,.17,.05)):
        a=math.radians(3.2+u_*98); y=y0+(y1-y0)*.72; w,h,z=sec(y); p=V((s*(w+.16)*math.sin(a),y,z+(h+.16)*math.cos(a))); dr=V((s*math.sin(a)*.9,.62,math.cos(a))).normalized(); cone(bm,p,p+dr*ln,rr,8,V((0,-.03,.03)))
        n0=0
    bs=obj('Gai%s%d'%('P' if s>0 else 'T',i),bm,C); a_=bs.data; paint(bs,lambda co,n:mix(BD,BL,ss(.10,.42,math.hypot(abs(co.x)/(sec(co.y)[0]+.1),(co.z-sec(co.y)[2])/(sec(co.y)[1]+.1))-1)+.25))
for s in(-1,1):
    for i in range(6): plate(s,i)
# --- lõi hổ phách nằm dọc sống lưng (khe giữa hai nửa giáp rỉ sáng)
# ĐIỂM YẾU: một lõi hổ phách lớn giữa lưng, nằm trong hốc thịt sẫm, vòng nanh xương ôm quanh, vết nứt sáng tỏa ra từ lõi.
# Dựng ở cỡ lúc LỘ ra; lúc khép giáp thu nhỏ bằng xương Loi1 (LO trong socat_mot.py). Màu mỗi mặt cắt nằm ở màu đỉnh.
CY0=.02
def top(x,y):
    w,h,z=sec(y); return z+h*math.sqrt(max(0,1-(x/w)**2))
ZC=top(0,CY0)-.02
def glow_paint(o,fn):
    a_=o.data.color_attributes.new('Col','BYTE_COLOR','CORNER')
    for p in o.data.polygons:
        for li in p.loop_indices: a_.data[li].color_srgb=(*fn(o.data.vertices[o.data.loops[li].vertex_index].co,p.normal,p.index),1)
rg=random.Random(4); bm=bmesh.new(); ball(bm,(0,CY0,ZC),(.47,.47/.8,.40),RZ_(.3),2)
o=obj('Loi',bm,C,None,False); o.data.materials[0]=mg; RN=[rg.random() for _ in o.data.polygons]
def core(co,n,i):
    q=V((co.x/.47,(co.y-CY0)/(.47/.8))).length; lit=.6*max(0,n.dot(V((-.45,.30,.84))))+.4*RN[i]
    c=mix((1.0,.97,.78),(1.0,.74,.20),ss(.10,.62,q)); c=mix(c,(.93,.36,.03),ss(.55,1.0,q)); return tuple(k*(.70+.30*lit) if a else k for a,k in enumerate(c))
glow_paint(o,core)
bm=bmesh.new()
for k in range(9):
    a=k*2*math.pi/9+.2; ca,sa=math.cos(a),math.sin(a); R=.66; p=V((ca*R,CY0+sa*R/.8,0)); p.z=top(p.x,p.y)-.10
    q=V((ca*.47,CY0+sa*.47/.8,ZC+.34)); cone(bm,p,q,.115,7,(ca*.10,sa*.12,.05))
obj('VongLoi',bm,C,lambda co,n:mix(BD,BL,ss(ZC-.25,ZC+.18,co.z)))
bm=bmesh.new(); ball(bm,(0,CY0,ZC-.12),(.66,.66/.8,.20)); obj('OLoi',bm,C,lambda co,n:(.10,.03,.03))
# vết nứt: chạy ngoằn ngoèo từ hốc ra, mảnh dần và tối dần
bm=bmesh.new()
for k,(a,L) in enumerate(((.35,.50),(1.05,.62),(1.75,.72),(2.45,.55),(3.30,.48),(3.95,.60),(4.65,.80),(5.45,.62))):
    P=[];r0=.60; n_=5
    for q in range(n_+1):
        r=r0+L*q/n_; b=a+(0 if q==0 else rg.uniform(-.16,.16)); x=math.cos(b)*r*.92; y=CY0+math.sin(b)*r/.8; x=max(-.80,min(.80,x)); y=max(-1.12,min(1.20,y)); P.append((x,y,top(x,y)+.012))
    limb(bm,P,[.050*(1-q/n_)**.7+.006 for q in range(n_+1)],5,2)
    m_=V(P[2]); b=a+rg.choice((-1,1))*.75; e=(m_.x+math.cos(b)*.24,m_.y+math.sin(b)*.26); limb(bm,[tuple(m_),((m_.x+e[0])/2,(m_.y+e[1])/2,top((m_.x+e[0])/2,(m_.y+e[1])/2)+.012),(e[0],e[1],top(max(-.85,min(.85,e[0])),e[1])+.012)],[.028,.018,.005],5,2)
o=obj('Nut',bm,C,None,False); o.data.materials[0]=mg
glow_paint(o,lambda co,n,i:mix((1.0,.72,.22),(.62,.14,.02),ss(.60,1.25,V((co.x,(co.y-CY0)*.8)).length)))
# --- sọ sừng úp ngoài mặt
bm=bmesh.new()
ball(bm,(0,-1.74,1.46),(.52,.46,.42),sub=4); limb(bm,[(0,-1.95,1.44),(0,-2.35,1.22),(0,-2.72,.98)],[.37,.29,.235],18)
ball(bm,(0,-2.74,.97),(.27,.17,.17))
for s in(-1,1): ball(bm,(s*.40,-1.98,1.20),(.15,.30,.15)); ball(bm,(s*.33,-2.06,1.66),(.22,.17,.10),Matrix.Rotation(s*.5,4,'Y')); ball(bm,(s*.44,-1.72,1.60),(.17,.17,.17))
o=obj('So',bm,C); fuse(o,.032,5,.45)
# khoét hốc mắt, hốc mũi thật
bm=bmesh.new()
for s in(-1,1): ball(bm,(s*.375,-2.16,1.43),(.155,.20,.150),Matrix.Rotation(s*.35,4,'Z')); ball(bm,(s*.095,-2.86,1.06),(.055,.13,.105),Matrix.Rotation(s*-.3,4,'Y'))
cut=obj('Cat',bm,C); bpy.context.view_layer.objects.active=o; m=o.modifiers.new('b','BOOLEAN'); m.object=cut; m.operation='DIFFERENCE'; m.solver='EXACT'; bpy.ops.object.modifier_apply(modifier='b'); bpy.data.objects.remove(cut,do_unlink=True)
def skullcol(co,n):
    c=bone(co,n)
    for s in(-1,1):
        q=V(((co.x-s*.375)/.155,(co.y+2.16)/.20,(co.z-1.43)/.150)).length; c=mix((.09,.05,.05),mix(BD,c,ss(1.05,1.5,q)),ss(.98,1.08,q))
        q=V(((co.x-s*.095)/.055,(co.y+2.86)/.13,(co.z-1.06)/.105)).length; c=mix((.10,.06,.05),c,ss(1.05,1.35,q))
    return c
paint(o,skullcol)
for p in o.data.polygons: p.use_smooth=True
# răng cắm vào mép hàm: dò đúng mặt dưới sọ
from mathutils.bvhtree import BVHTree
bv=BVHTree.FromPolygons([v.co for v in o.data.vertices],[tuple(q.vertices) for q in o.data.polygons]); bm=bmesh.new()
spots=[(s*x,y,ln) for s in(-1,1) for x,y,ln in((.235,-2.22,.12),(.228,-2.34,.13),(.215,-2.46,.14),(.205,-2.58,.15),(.195,-2.71,.20),(.075,-2.83,.12))]
for x,y,ln in spots:
    h=bv.ray_cast(V((x*.86,y,.3)),V((0,0,1)))
    if h[0]: q=h[0]+V((0,0,.05)); cone(bm,q,q+V((x*.12,-.02,-ln-.05)),.048,7)
obj('Rang',bm,C,lambda co,n:mix(BM_,(1.0,.96,.85),.7))
bm=bmesh.new()
for s in(-1,1): ball(bm,(s*.365,-2.17,1.425),(.062,.062,.068),sub=2)
obj('MatSang',bm,C,None).data.materials[0]=mg
# hàm dưới: hai nhánh xương chụm ở cằm, nằm lọt trong hàng răng trên; lòng miệng sẫm
bm=bmesh.new()
for s in(-1,1): limb(bm,[(s*.34,-1.90,1.12),(s*.25,-2.20,.93),(s*.17,-2.48,.78),(s*.05,-2.70,.70)],[.11,.105,.085,.075],10); ball(bm,(s*.35,-1.90,1.14),(.09,.13,.13))
ball(bm,(0,-2.70,.70),(.13,.10,.075)); o=obj('Ham',bm,C); fuse(o,.032,4,.45); paint(o,bone)
bm=bmesh.new()
for s in(-1,1):
    for x,y,z,ln in((.21,-2.30,.90,.11),(.175,-2.44,.83,.12),(.14,-2.58,.77,.16),(.05,-2.74,.73,.12)): cone(bm,(s*x,y,z),(s*x*.96,y-.02,z+ln),.042,7)
obj('HamRang',bm,C,lambda co,n:mix(BM_,(1.0,.96,.85),.7))
bm=bmesh.new(); ball(bm,(0,-2.24,.93),(.21,.42,.07),Matrix.Rotation(.42,4,'X')); obj('HamLuoi',bm,C,lambda co,n:mix((.20,.07,.07),(.42,.14,.12),ss(-.1,.8,n.z)))
bm=bmesh.new(); ball(bm,(0,-2.10,1.10),(.26,.42,.13),Matrix.Rotation(.42,4,'X')); obj('Hong',bm,C,lambda co,n:(.10,.04,.04))
# sừng cuộn có khấc
for s in(-1,1):
    P=[(.40,-1.66,1.70),(.70,-1.44,1.98),(1.08,-1.40,2.02),(1.36,-1.62,1.80),(1.38,-1.96,1.50),(1.20,-2.22,1.38),(1.00,-2.34,1.46)]; R_=[.20,.19,.17,.145,.11,.07,.018]
    pts=[];rad=[]; N_=40; T_=np.linspace(0,len(P)-1,N_+1); PA=np.array(P)
    def cr(t):
        i=min(int(t),len(P)-2); f=t-i; a,b_,c_,e=[PA[min(max(i+q,0),len(P)-1)] for q in(-1,0,1,2)]; return .5*(2*b_+(c_-a)*f+(2*a-5*b_+4*c_-e)*f*f+(3*b_-a-3*c_+e)*f**3)
    for q,t in enumerate(T_): p=cr(t); pts.append((s*p[0],p[1],p[2])); rad.append(float(np.interp(t,range(len(P)),R_))*(1.09 if q%2==0 else .93))
    bm=bmesh.new(); limb(bm,pts,rad,14,1); hv=[(v.co.copy()) for v in bm.verts]; PT=[V(p) for p in pts]
    def hc(co,n):
        q=min(range(len(PT)),key=lambda i:(PT[i]-co).length); t=q/N_; c=mix((.90,.64,.40),(.46,.29,.20),ss(.40,1.0,t)); return mix(c,(.52,.33,.21),.0 if q%2==0 else .8)
    obj('Sung',bm,C,hc)
# chùy đuôi
bm=bmesh.new(); ball(bm,(0,2.32,1.24),(.22,.24,.20),sub=3); 
for a in range(6): A_=a*math.pi/3; p=V((math.cos(A_)*.17,2.34,1.24+math.sin(A_)*.15)); cone(bm,p,p+V((math.cos(A_)*.24,.09,math.sin(A_)*.22)),.07,7)
cone(bm,(0,2.45,1.27),(0,2.78,1.38),.08,7); obj('Chuy',bm,C,bone)

# tỉ lệ kiểu nhân vật game: thân ngắn chắc, đầu to
HEAD=('SC_Ham','SC_HamRang','SC_HamLuoi','SC_Hong','SC_So','SC_Rang','SC_MatSang','SC_Sung','SC_MatThat','SC_MuiThat','SC_MatTron')
for o in coll(C).objects:
    n=o.name.split('.')[0]; m=Matrix.Diagonal((1.04,.80,1.06,1))
    if n in HEAD: m=Matrix.Translation((0,.24,.02))@Matrix.Translation((0,-1.5,1.3))@Matrix.Scale(1.16,4)@Matrix.Translation((0,1.5,-1.3))
    o.data.transform(m)
