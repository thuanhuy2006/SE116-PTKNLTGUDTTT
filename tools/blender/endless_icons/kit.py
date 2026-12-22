"""Đồ nghề dựng icon trang bị / Echo chế độ Vô Tận trong Blender: khối, lưỡi, kim loại cũ, đá nứt, ánh sáng.
Mặt tranh là XZ, máy quay nhìn theo +Y. Dùng bởi items.py và echoes.py; cách chạy: CLAUDE.md, mục Cửa hàng Vô Tận."""
import bpy,math,random
from mathutils import Vector,Matrix,Euler
V=Vector; TAU=math.tau
def lin(h,a=1):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)+(a,)
def reset(res=384,samples=48):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True
    sc.cycles.max_bounces=6; sc.render.film_transparent=True; sc.render.resolution_x=sc.render.resolution_y=res
    sc.view_settings.view_transform='Standard'; sc.view_settings.look='None'
    sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; nt=w.node_tree; n=nt.nodes; n.clear()
    tc=n.new('ShaderNodeTexCoord'); sep=n.new('ShaderNodeSeparateXYZ'); rp=n.new('ShaderNodeValToRGB'); bg=n.new('ShaderNodeBackground'); o=n.new('ShaderNodeOutputWorld')
    mr=n.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-1
    nt.links.new(tc.outputs['Generated'],sep.inputs[0]); nt.links.new(sep.outputs[2],mr.inputs[0]); nt.links.new(mr.outputs[0],rp.inputs[0]); nt.links.new(rp.outputs[0],bg.inputs[0]); nt.links.new(bg.outputs[0],o.inputs[0])
    e=rp.color_ramp.elements; e[0].position=.0; e[0].color=lin('#2a1a3a'); e[1].position=1; e[1].color=lin('#fff0d8')
    for p,c in ((.42,'#4a3550'),(.5,'#c98a5a'),(.56,'#5a7a9a')):
        x=e.new(p); x.color=lin(c)
    bg.inputs[1].default_value=.7
    cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
    cam.data.type='ORTHO'; cam.data.ortho_scale=2.5; cam.location=(0,-8,0); cam.rotation_euler=(math.pi/2,0,0)
    light((-3,-4,4),260,'#fff0d0',2.2); light((3.2,2.5,2.5),420,'#8fd0ff',1.6); light((-3.5,2,-1.5),200,'#ff8a5a',1.6); light((2.5,-5,-2),50,'#ffd9b0',3)
    return sc
def light(p,e,c,s):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.color=lin(c)[:3]; l.size=s
    o=bpy.data.objects.new('l',l); bpy.context.scene.collection.objects.link(o); o.location=p; o.rotation_euler=(-V(p)).to_track_quat('-Z','Y').to_euler(); return o
def mat(col=None,metal=0,rough=.4,em=None,es=0,coat=0,trans=0,sss=0,ao=True,vcol=False,bump=0,bscale=8,emv=False):
    m=bpy.data.materials.new('m'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; L=nt.links.new
    b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough; b.inputs['Coat Weight'].default_value=coat
    b.inputs['Transmission Weight'].default_value=trans; b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(.3,.2,.15)
    if vcol:
        a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'; src=a.outputs[0]
    else:
        a=nt.nodes.new('ShaderNodeRGB'); a.outputs[0].default_value=lin(col); src=a.outputs[0]
    if ao:
        n=nt.nodes.new('ShaderNodeAmbientOcclusion'); n.inputs['Distance'].default_value=.28; n.samples=6
        x=nt.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1
        r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=lin('#4a2436'); r.color_ramp.elements[0].position=.25; r.color_ramp.elements[1].position=.85
        L(n.outputs['AO'],r.inputs[0]); L(src,x.inputs[6]); L(r.outputs[0],x.inputs[7]); L(x.outputs[2],b.inputs['Base Color'])
    else: L(src,b.inputs['Base Color'])
    if es:
        if em: b.inputs['Emission Color'].default_value=lin(em)
        else: L(src,b.inputs['Emission Color'])
        b.inputs['Emission Strength'].default_value=es
    if bump:
        t=nt.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=bscale; bu=nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=bump; bu.inputs['Distance'].default_value=.1
        L(t.outputs[0],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal'])
    return m
gold=lambda:mat('#ffb63a',1,.24,bump=.12,bscale=5)
dgold=lambda:mat('#b8651c',1,.34,bump=.2,bscale=6)
steel=lambda c='#9fb4cc':mat(c,1,.28,bump=.15,bscale=5)
def gem(c,e=1.2): return mat(c,0,.05,coat=1,es=e,ao=False)
def glow(c,e=3): return mat(c,0,.5,es=e,ao=False)
def link(me,m,name='o',smooth=True):
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); me.materials.append(m)
    if smooth: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    return o
def spline(pts,n=24):
    p=[V(q) for q in pts]; p=[p[0]*2-p[1]]+p+[p[-1]*2-p[-2]]; out=[]
    for i in range(1,len(p)-2):
        a,b,c,d=p[i-1:i+3]
        for k in range(n):
            t=k/n; out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return out+[p[-2]]
def ramp(stops,t):
    for (a,ca),(b,cb) in zip(stops,stops[1:]):
        if t<=b: k=(t-a)/max(b-a,1e-6); return tuple(x+(y-x)*k for x,y in zip(ca,cb))
    return stops[-1][1]
def tube(pts,rad,m,cols=None,seg=16,n=16,flat=1,groove=0,ng=5,twist=0):
    """ống dọc đường cong; rad(t), cols [(t,hex)], flat <1 = dẹt theo chiều sâu, groove = rãnh lông"""
    P=spline(pts,n); N=len(P); vs=[];cs=[];fs=[]
    st=[(t,lin(c)) for t,c in cols] if cols else [(0,(1,1,1,1)),(1,(1,1,1,1))]
    up=V((0,1,0))
    for i,p in enumerate(P):
        t=i/(N-1); tg=(P[min(i+1,N-1)]-P[max(i-1,0)]).normalized(); s=tg.cross(up)
        s=s.normalized() if s.length>1e-4 else V((1,0,0)); u=s.cross(tg).normalized(); r=rad(t); c=ramp(st,t)
        for j in range(seg):
            a=TAU*j/seg; g=1+groove*math.cos(ng*a+twist*t*TAU)
            vs.append(p+s*math.cos(a)*r*g+u*math.sin(a)*r*flat*g); cs.append(c)
        if i:
            for j in range(seg):
                k=(j+1)%seg; b=(i-1)*seg; fs.append((b+j,b+k,b+seg+k,b+seg+j))
    fs+= [tuple(range(seg))[::-1],tuple(range((N-1)*seg,N*seg))]
    me=bpy.data.meshes.new('t'); me.from_pydata(vs,[],fs); ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',[x for c in cs for x in c]); me.validate()
    return link(me,m)
def tailr(r,tip=.0): return lambda t:max(r*(math.sin(math.pi*min(t**.62,1))**.75)*(1-.15*t)+.004,tip)
def plate(outline,m,depth=.08,bev=.03,y=0,holes=(),smooth_pts=False,res=3):
    cu=bpy.data.curves.new('p','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=depth; cu.bevel_depth=bev; cu.bevel_resolution=res
    for pts in (outline,)+tuple(holes):
        s=cu.splines.new('POLY'); s.points.add(len(pts)-1); s.use_cyclic_u=True
        for q,(x,z) in zip(s.points,pts): q.co=(x,z,0,1)
    o=bpy.data.objects.new('p',cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(m); o.rotation_euler=(math.pi/2,0,0); o.location.y=y
    return o
def curve2(pts,n=8):      # bo mềm đường viền kín
    p=[V((a,b,0)) for a,b in pts]; N=len(p); out=[]
    for i in range(N):
        a,b,c,d=p[i-1],p[i],p[(i+1)%N],p[(i+2)%N]
        for k in range(n):
            t=k/n; q=.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3); out.append((q.x,q.y))
    return out
def ball(p,r,m,sc=(1,1,1),sub=4,smooth=True):
    import bmesh
    me=bpy.data.meshes.new('b'); b=bmesh.new(); bmesh.ops.create_icosphere(b,subdivisions=sub,radius=r); b.to_mesh(me); b.free()
    o=link(me,m,smooth=smooth); o.location=p; o.scale=sc; return o
def torus(p,R,r,m,rot=(math.pi/2,0,0),a0=0,a1=TAU):
    n=72; pts=[(R*math.cos(a0+(a1-a0)*i/n),0,R*math.sin(a0+(a1-a0)*i/n)) for i in range(n+1)]
    o=tube(pts,lambda t:r,m,n=1); o.location=p; return o
def facet(p,r,m,h=1.5,seg=6,flat=.7,rot=0):     # ngọc hai chóp mặt cắt
    vs=[(0,0,h*r),(0,0,-h*r)]+[(r*math.cos(TAU*i/seg+.3),r*math.sin(TAU*i/seg+.3)*flat,r*.25) for i in range(seg)]+[(r*math.cos(TAU*i/seg+.3),r*math.sin(TAU*i/seg+.3)*flat,-r*.25) for i in range(seg)]
    f=[]
    for i in range(seg):
        j=(i+1)%seg; f+=[(0,2+i,2+j),(2+i,2+seg+i,2+seg+j,2+j),(1,2+seg+j,2+seg+i)]
    me=bpy.data.meshes.new('g'); me.from_pydata(vs,[],f); o=link(me,m,smooth=False); o.location=p; o.rotation_euler=(0,rot,0); return o
def shot(path): bpy.context.scene.render.filepath=path; bpy.ops.render.render(write_still=True)
import bmesh
BRIGHT=None
def bright(lo,hi):
    """ánh sáng tươi, chất liệu sạch (trang bị, chỉ số – vật tách nền); lo, hi = độ loang bẩn tối / sáng nhất"""
    global BRIGHT; BRIGHT=(lo,hi)
def scene(rim,key='#ffe2b8',k=330,r=900,fill='#33406a',res=512):
    """tối, một đèn chính trên trái, đèn viền màu gắt phía sau phải"""
    sc=reset(384,20) if BRIGHT else reset(res,56)
    for o in [o for o in bpy.data.objects if o.type=='LIGHT']: bpy.data.objects.remove(o)
    bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND'); bg.inputs[1].default_value=.16
    if BRIGHT:
        bg.inputs[1].default_value=.75; light((-3,-3.5,3.6),620,'#fff2dc',1.6); light((3.4,2.6,1.0),700,rim,1.2); light((-2.6,2.8,-2.4),300,rim,1.4); light((1.5,-5,-2),190,'#8fa8e0',4); sc.camera.data.ortho_scale=2.0; return sc
    light((-3,-3.5,3.6),k,key,1.1); light((3.4,2.6,1.0),r,rim,1.0); light((-2.6,2.8,-2.4),r*.45,rim,1.2); light((1,-5,-3),40,fill,4)
    sc.camera.data.ortho_scale=2.0; return sc
def view(yaw=0,pitch=0,at=(0,0,0),s=2.0):
    c=bpy.context.scene.camera; y,p=math.radians(yaw),math.radians(pitch); d=V((math.sin(y)*math.cos(p),-math.cos(y)*math.cos(p),math.sin(p)))
    c.location=V(at)+d*8; c.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); c.data.ortho_scale=s*(1.3 if BRIGHT else 1)      # vật tách nền tự cắt sát hình, khung rộng để không mất mép
def worn(base,edge,dark,metal=.9,rough=.42,em=None,es=0,crack=None,cw=.02,cs=3,vem=False,grime=3.0,bump=.2,vcol=False):
    """vật liệu cũ: cạnh mòn sáng, khe tối, loang bẩn, vết xước; crack = màu khe nứt phát sáng"""
    m=bpy.data.materials.new('w'); m.use_nodes=True; nt=m.node_tree; N=nt.nodes.new; L=nt.links.new; b=nt.nodes['Principled BSDF']
    g=N('ShaderNodeNewGeometry'); r=N('ShaderNodeValToRGB'); e=r.color_ramp.elements
    e[0].position=.44; e[0].color=lin(dark); e[1].position=.6; e[1].color=lin(edge); e.new(.495).color=lin(base); L(g.outputs['Pointiness'],r.inputs[0])
    tc=N('ShaderNodeTexCoord'); n=N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=grime; n.inputs['Detail'].default_value=8; L(tc.outputs['Object'],n.inputs[0])
    mr=N('ShaderNodeMapRange'); mr.inputs[1].default_value=.35; mr.inputs[2].default_value=.65; mr.inputs[3].default_value,mr.inputs[4].default_value=BRIGHT or (.35,1.25); bump*=.45 if BRIGHT else 1; L(n.outputs[0],mr.inputs[0])
    x=N('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; L(r.outputs[0],x.inputs[6]); L(mr.outputs[0],x.inputs[7]); col=x.outputs[2]
    if vcol:
        vc=N('ShaderNodeVertexColor'); vc.layer_name='Col'; y=N('ShaderNodeMix'); y.data_type='RGBA'; y.blend_type='MULTIPLY'; y.inputs[0].default_value=1; L(col,y.inputs[6]); L(vc.outputs[0],y.inputs[7]); col=y.outputs[2]
    L(col,b.inputs['Base Color']); b.inputs['Metallic'].default_value=metal
    ro=N('ShaderNodeMapRange'); ro.inputs[3].default_value=rough+.25; ro.inputs[4].default_value=rough-.12; L(n.outputs[0],ro.inputs[0]); L(ro.outputs[0],b.inputs['Roughness'])
    n2=N('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value=grime*4; n2.inputs['Detail'].default_value=6; L(tc.outputs['Object'],n2.inputs[0]); bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=bump; bu.inputs['Distance'].default_value=.05; L(n2.outputs[0],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal'])
    if crack:
        vo=N('ShaderNodeTexVoronoi'); vo.feature='DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value=cs; mx=N('ShaderNodeMix'); mx.data_type='RGBA'; mx.inputs[0].default_value=.12; L(tc.outputs['Object'],mx.inputs[6]); L(n2.outputs[1],mx.inputs[7]); L(mx.outputs[2],vo.inputs['Vector'])
        cr=N('ShaderNodeValToRGB'); q=cr.color_ramp.elements; q[0].position=0; q[0].color=lin('#fff0b0'); q[1].position=cw*2.6; q[1].color=(0,0,0,1); q.new(cw).color=lin(crack); L(vo.outputs[0],cr.inputs[0])
        L(cr.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=es
    elif vem:
        vc=N('ShaderNodeVertexColor'); vc.layer_name='Em'; L(vc.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=es
    elif es: b.inputs['Emission Color'].default_value=lin(em); b.inputs['Emission Strength'].default_value=es
    return m
iron=lambda **k:worn('#4a525e','#c8d4e0','#12141c',**k)
bronze=lambda **k:worn('#6e4a26','#e0b070','#1c0e08',**k)
stone=lambda **k:worn('#5c5a5e','#b8b4ac','#1a181e',metal=0,rough=.75,**k)
def apply(o):
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world)
    ms=list(o.data.materials); bpy.data.objects.remove(o); n=bpy.data.objects.new('a',me); bpy.context.scene.collection.objects.link(n)
    if not me.materials: [me.materials.append(x) for x in ms]
    return n
def forge(o,vox=.018,disp=.03,size=.35,smooth=3):
    """rèn thô: hòa khối + đập méo"""
    o=apply(o); m=o.modifiers.new('r','REMESH'); m.mode='VOXEL'; m.voxel_size=vox; s=o.modifiers.new('s','SMOOTH'); s.iterations=smooth; s.factor=.5
    for sz,st in ((size,disp),(size*.3,disp*.16)):
        t=bpy.data.textures.new('t','CLOUDS'); t.noise_scale=sz; d=o.modifiers.new('d','DISPLACE'); d.texture=t; d.strength=st; d.texture_coords='GLOBAL'
    mt=o.data.materials[0]; o=apply(o); o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons))
    if not o.data.materials: o.data.materials.append(mt)
    return o
def box(p,sz,m,rot=(0,0,0)):
    me=bpy.data.meshes.new('b'); b=bmesh.new(); bmesh.ops.create_cube(b,size=1); b.to_mesh(me); b.free(); o=link(me,m,smooth=False); o.location=p; o.scale=sz; o.rotation_euler=rot; return o
def blade(pts,wl,wr,th,m,em=None,n=10,hollow=.0,col=None):
    """lưỡi: hai mép rộng khác nhau wl(t), wr(t); em(t,u) → màu phát sáng"""
    P=spline(pts,n*4); N=len(P); U=[-1+i/12 for i in range(25)]; vs=[];fs=[];es=[];cs=[]
    for side in (-1,1):
        base=len(vs)
        for i,p in enumerate(P):
            t=i/(N-1); tg=(P[min(i+1,N-1)]-P[max(i-1,0)]).normalized(); s=V((tg.z,0,-tg.x)).normalized()
            for u in U:
                w=wr(t) if u>0 else wl(t); h=th(t)*(1-abs(u))**.8
                if hollow and abs(u)<.22: h-=hollow*(1-abs(u)/.22)*min(1,(1-t)*4)
                vs.append(p+s*u*w+V((0,side*h,0))); es.append(lin(em(t,u)) if em else (0,0,0,1)); cs.append(lin(col(t,u)) if col else (1,1,1,1))
        for i in range(N-1):
            for j in range(24):
                a=base+i*25+j; f=(a,a+1,a+26,a+25); fs.append(f if side<0 else f[::-1])
    me=bpy.data.meshes.new('b'); me.from_pydata(vs,[],fs)
    for nm,d in (('Em',es),('Col',cs)): a=me.color_attributes.new(nm,'FLOAT_COLOR','POINT'); a.data.foreach_set('color',[x for c in d for x in c])
    o=link(me,m); w=o.modifiers.new('w','WELD'); w.merge_threshold=.002; return o
def saw(n,d,seed=0):
    R=random.Random(seed); k=[R.uniform(.4,1) for _ in range(n+2)]
    return lambda t:1-d*k[int(t*n)]*(1-(t*n)%1)
def rock(p,r,m,seed=0):
    R=random.Random(seed); o=ball(p,r,m,(R.uniform(.7,1.2),R.uniform(.7,1.1),R.uniform(.6,1)),sub=2,smooth=False)
    for v in o.data.vertices: v.co*=R.uniform(.78,1.12)
    o.rotation_euler=(R.random()*6,R.random()*6,R.random()*6); return o
def bolt(a,b,m,r=.02,j=.12,n=9,seed=0):
    R=random.Random(seed); a,b=V(a),V(b); q=[a.lerp(b,i/n)+V((R.uniform(-j,j),0,R.uniform(-j,j)))*(0 if i in(0,n) else 1) for i in range(n+1)]
    tube(q,lambda t:r*(1-.8*t)+.003,m,n=1,seg=6); return q
def iris():
    """con mắt bão: sáng giữa, xanh → tím ra ngoài"""
    m=bpy.data.materials.new('iris'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; L=nt.links.new
    tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.75,0,1.75)
    ln=nt.nodes.new('ShaderNodeVectorMath'); ln.operation='LENGTH'; rp=nt.nodes.new('ShaderNodeValToRGB'); no=nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=6; ad=nt.nodes.new('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; ad.inputs[1].default_value=.25
    L(tc.outputs['Object'],mp.inputs[0]); L(mp.outputs[0],ln.inputs[0]); L(mp.outputs[0],no.inputs[0]); L(no.outputs[0],ad.inputs[0]); L(ln.outputs['Value'],ad.inputs[2]); L(ad.outputs[0],rp.inputs[0])
    e=rp.color_ramp.elements; e[0].color=lin('#fffbd0'); e[0].position=.15; e[1].color=lin('#180a3a'); e[1].position=1
    for p,c in ((.35,'#7ff6ff'),(.6,'#1a8cf0'),(.8,'#3a1a90')): e.new(p).color=lin(c)
    L(rp.outputs[0],b.inputs['Base Color']); L(rp.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=.55; b.inputs['Roughness'].default_value=.06; b.inputs['Coat Weight'].default_value=1
    return m
def grp(before,rot,loc,s):
    e=bpy.data.objects.new('g',None); bpy.context.scene.collection.objects.link(e); bpy.context.view_layer.update()
    for o in [o for o in bpy.data.objects if o not in before and o is not e and o.parent is None]: o.parent=e
    e.rotation_euler=rot; e.location=loc; e.scale=(s,)*3
