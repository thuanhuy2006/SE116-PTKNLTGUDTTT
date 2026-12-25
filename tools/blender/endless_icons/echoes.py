"""Chân dung 6 Echo chế độ Vô Tận: linh hồn Foxy (đúng model + tư thế trong game) mắt phát sáng, đuôi lửa xòe sau lưng.
Cần .glb tư thế từ tools/build_endless_echo_poses.gd. blender -b -P echoes.py -- <thư mục .glb và ảnh ra> [tên…]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
# tên → góc xoay, dải màu linh hồn (tối → sáng), (x, z) đặt nhân vật, cỡ khung nhìn
SPEC={'echo_sword':(-40,('#02101c','#06627e','#22d6d2','#eaffff'),(.3,-.5),3.8),
 'echo_fan':(-40,('#021408','#0a6a34','#4aec7c','#f2ffe8'),(.35,-.5),3.8),
 'echo_gun':(42,('#030c24','#0c4494','#4ab0ff','#eef8ff'),(.3,-.5),3.8),
 'echo_hammer':(-35,('#1c0402','#8e2406','#ff7a14','#ffeeb8'),(.45,-.35),3.8),
 'echo_guardian':(-18,('#1a0e02','#8a5a08','#ffc62e','#fffbe0'),(.3,-.5),3.8),
 'echo_striker':(0,('#100420','#5a1e9a','#b878ff','#fbf0ff'),(0,-.5),3.8)}
# vũ khí bay lớn trước người: (góc nghiêng, lật trục dài, lật trục ngang, dài, x, z)
HERO={'echo_sword':(24,1,1,3.0,-.12,-.8),'echo_fan':(30,-1,-1,2.1,-.78,-.62),'echo_gun':(16,1,1,2.0,-.34,-.8),'echo_hammer':(26,1,1,2.7,-.05,-.95)}
def hero(ang,fl,fm,L,x,z):
    """xoay vũ khí (mesh W_*) nằm phẳng trước máy quay theo trục chính của khối"""
    import numpy as np
    bpy.context.view_layer.update(); W=[o for o in bpy.data.objects if o.type=='MESH' and ('W_' in o.name or (o.parent and 'W_' in o.parent.name))]
    P=np.array([tuple(o.matrix_world@v.co) for o in W for v in o.data.vertices]); c=(P.min(0)+P.max(0))/2; e=np.linalg.eigh(np.cov((P-P.mean(0)).T))[1]; q=(P-c)@e
    a=V(e[:,2])*fl; b=V(e[:,1])*fm; t=a.cross(b); k=L/(q[:,2].max()-q[:,2].min()); mid=V(c)+sum((V(e[:,i])*((q[:,i].max()+q[:,i].min())/2) for i in range(3)),V((0,0,0)))
    d=V((math.cos(math.radians(ang)),0,math.sin(math.radians(ang)))); u=V((-d.z,0,d.x)); w=d.cross(u)
    M=Matrix((d,u,w)).transposed()@Matrix((a,b,t)); X=Matrix.Translation((x,-2.6,z))@M.to_4x4()@Matrix.Scale(k,4)@Matrix.Translation(-mid)
    for o in W: m=X@o.matrix_world; o.parent=None; o.matrix_world=m
def tint(old,c,e,bright=False):
    """giữ chi tiết ảnh gốc của Foxy nhưng đổi sang dải màu linh hồn + viền sáng"""
    nt=old.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'); L=nt.links.new; i=b.inputs['Base Color']
    bw=nt.nodes.new('ShaderNodeRGBToBW'); r=nt.nodes.new('ShaderNodeValToRGB'); E=r.color_ramp.elements
    if i.links: L(i.links[0].from_socket,bw.inputs[0])
    else: bw.inputs[0].default_value=i.default_value
    E[0].color=lin(c[0]); E[0].position=0; E[1].color=lin(c[3]); E[1].position=.35 if bright else .9; E.new(.015 if bright else .12).color=lin(c[1]); E.new(.1 if bright else .45).color=lin(c[2])
    L(bw.outputs[0],r.inputs[0]); L(r.outputs[0],i)
    for l in list(b.inputs['Metallic'].links): nt.links.remove(l)
    b.inputs['Metallic'].default_value=0; f=nt.nodes.new('ShaderNodeLayerWeight'); f.inputs[0].default_value=.22; p=nt.nodes.new('ShaderNodeMath'); p.operation='MULTIPLY'; p.inputs[1].default_value=e
    L(f.outputs['Facing'],p.inputs[0]); b.inputs['Emission Color'].default_value=lin(c[2]); L(p.outputs[0],b.inputs['Emission Strength'])
def build(D,n):
    yaw,c,(x0,z0),size=SPEC[n]; sc=scene(c[2],k=330,r=650,key='#fff4e4'); light((-1,-6,1),70,'#ffffff',4); sc.camera.data.ortho_scale=size
    bpy.ops.import_scene.gltf(filepath=f'{D}/{n}.glb'); root=bpy.data.objects.new('r',None); sc.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o is not root and o.type in('MESH','EMPTY'): o.parent=root
    root.scale=(1.6,)*3; root.rotation_euler=(math.radians(-4),0,math.radians(-yaw)); root.location=(x0,-.6,z0); done=set()
    for o in bpy.data.objects:
        if o.type!='MESH': continue
        w='W_' in o.name or (o.parent and 'W_' in o.parent.name)
        for s in o.material_slots:
            if s.material.name.startswith('Material_004'): s.material=glow(c[3],6)
            elif s.material.name not in done: tint(s.material,c,.9 if w else 1.2,w); done.add(s.material.name)
    if n in HERO: hero(*HERO[n])
    fur=mat(vcol=True,rough=.5,es=.3,ao=False)
    for i in range(7):
        a=math.radians(-84+28*i); L=2.0-.1*abs(i-3)/3; x=math.sin(a); z=math.cos(a); q=.2*(1 if i%2 else -1)
        tube([(x*L*t+z*q*math.sin(t*4.4),1.0+.1*(i%2),-.4+z*L*t-x*q*math.sin(t*4.4)) for t in (0,.25,.5,.75,1)],tailr(.27),fur,[(0,c[0]),(.5,c[1]),(.82,c[2]),(1,c[3])],flat=.5,groove=.1,ng=6,twist=.5)
    if n=='echo_guardian':           # khiên linh hồn giơ trước người
        e=bpy.data.objects.new('s',None); sc.collection.objects.link(e); B0=set(bpy.data.objects); O=curve2([(-.6,.56),(0,.7),(.6,.56),(.62,.05),(.36,-.44),(0,-.76),(-.36,-.44),(-.62,.05)],10)
        plate(O,worn('#b07a14','#fff0b0','#3a2204',rough=.3,bump=.15),.05,.05); plate([(a*.8,b*.8) for a,b in O],worn('#6a4206','#ffd860','#241402',rough=.4,em='#ffb020',es=.25,bump=.2),.06,.03,y=-.05)
        facet((0,-.2,.05),.2,glow('#fff0a0',2.2),h=1.4); [facet((a*.88,-.12,b*.88),.04,glow('#fff4c0',2)) for a,b in O[::10]]
        for o in [o for o in bpy.data.objects if o not in B0]: o.parent=e
        e.location=(-.72,-1.9,-.95); e.rotation_euler=(0,.08,-.35); e.scale=(1.02,)*3
    if n=='echo_striker':            # tia sét lớn trong tay
        B=[(.22,1.0),(-.5,-.12),(-.08,-.06),(-.3,-1.0),(.5,.26),(.06,.2),(.5,1.0)]
        for m,g,y in ((mat('#ffd21a',0,.4,es=.75,ao=False),0,-2.7),(mat('#3a0e5a',0,.5,es=.3,ao=False),.16,-2.5)):
            o=apply(plate([(x*(.95+g*1.6),z*(.82+g*.8)) for x,z in B],m,.06,.03)); o.location=(-.84,y,-.72); o.rotation_euler=(0,-.1,0)
    shot(f'{D}/{n}.png')
A=sys.argv[sys.argv.index('--')+1:]
for n in A[1:] or SPEC: random.seed(5); build(A[0],n); print('OK',n,flush=True)
