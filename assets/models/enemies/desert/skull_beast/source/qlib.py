
import bpy, bmesh, math, random
from mathutils import Vector as V, Matrix, noise
def mix(a,b,t):
    t=max(0.0,min(1.0,t)); return tuple(a[i]+(b[i]-a[i])*t for i in range(3))
def ss(a,b,x):
    t=max(0.0,min(1.0,(x-a)/(b-a))); return t*t*(3-2*t)
def scene():
    sc=bpy.data.scenes.get('QuaiSaMac')
    if sc is None:
        sc=bpy.data.scenes.new('QuaiSaMac'); sc.render.engine='BLENDER_EEVEE'; sc.view_settings.view_transform='Standard'
        w=bpy.data.worlds.new('QSM_World'); sc.world=w; w.use_nodes=True
        bg=next(n for n in w.node_tree.nodes if n.type=='BACKGROUND'); bg.inputs[0].default_value=(.50,.56,.66,1); bg.inputs[1].default_value=.55
        for nm,e,rot,c in (('QSM_Sun',3.2,(.75,.15,.6),(1,.90,.74)),('QSM_Rim',1.4,(1.0,0,-2.4),(.62,.78,1))):
            l=bpy.data.lights.new(nm,'SUN'); l.energy=e; l.color=c; l.angle=.08; o=bpy.data.objects.new(nm,l); o.rotation_euler=rot; sc.collection.objects.link(o)
        me=bpy.data.meshes.new('QSM_San'); me.from_pydata([(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[],[(0,1,2,3)]); o=bpy.data.objects.new('QSM_San',me); sc.collection.objects.link(o)
        m=bpy.data.materials.new('QSM_San'); m.use_nodes=True; b=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value=(.42,.29,.17,1); b.inputs['Roughness'].default_value=1; me.materials.append(m)
    bpy.context.window.scene=sc; return sc
def mat(kind):
    n='QSM_'+kind; m=bpy.data.materials.get(n)
    if m: return m
    m=bpy.data.materials.new(n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    if kind=='Body':
        b.inputs['Roughness'].default_value=.72; a=m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'; m.node_tree.links.new(a.outputs['Color'],b.inputs['Base Color'])
    elif kind=='Eye':
        b.inputs['Roughness'].default_value=.12; a=m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'; m.node_tree.links.new(a.outputs['Color'],b.inputs['Base Color'])
    return m
def coll(name):
    c=bpy.data.collections.get(name)
    if c is None: c=bpy.data.collections.new(name); scene().collection.children.link(c)
    return c
def clear(name):
    for o in list(coll(name).objects): bpy.data.objects.remove(o,do_unlink=True)
def obj(name,bm,c,fn=None,smooth=True,kind='Body'):
    me=bpy.data.meshes.new(name); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); coll(c).objects.link(o); me.materials.append(mat(kind))
    for p in me.polygons: p.use_smooth=smooth
    if fn: paint(o,fn)
    return o
def paint(o,fn):
    me=o.data; a=me.color_attributes.get('Col') or me.color_attributes.new('Col','BYTE_COLOR','CORNER')
    cs=[fn(v.co,v.normal) for v in me.vertices]
    for l in me.loops: a.data[l.index].color_srgb=(*cs[l.vertex_index],1)
def ball(bm,p,s,m=None,sub=3):
    r=bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1.0); q=Matrix.Translation(V(p))@(m or Matrix())@Matrix.Diagonal((*s,1))
    for v in r['verts']: v.co=q@v.co
    return r['verts']
def limb(bm,pts,rad,seg=12,n=5):
    """ống mượt qua các điểm (Catmull-Rom), đầu tròn"""
    P=[V(p) for p in pts]; Q=[]; Rr=[]
    for i in range(len(P)-1):
        a=P[max(i-1,0)]; b=P[i]; c=P[i+1]; d=P[min(i+2,len(P)-1)]
        for k in range(n):
            t=k/n; Q.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)); tt=t*t*(3-2*t); Rr.append(rad[i]+(rad[i+1]-rad[i])*tt)
    Q.append(P[-1]); Rr.append(rad[-1]); up=V((0,0,1)); prev=None; rings=[]
    for i,p in enumerate(Q):
        t=(Q[min(i+1,len(Q)-1)]-Q[max(i-1,0)]).normalized(); s=(prev-t*prev.dot(t)) if prev else t.cross(up)
        if s.length<.05: s=t.cross(V((1,0,0)))
        s.normalize(); prev=s; u=s.cross(t)
        rings.append([bm.verts.new(p+(s*math.cos(a)+u*math.sin(a))*Rr[i]) for a in [2*math.pi*k/seg for k in range(seg)]])
    for a,b in zip(rings,rings[1:]):
        for k in range(seg): bm.faces.new([a[k],a[(k+1)%seg],b[(k+1)%seg],b[k]])
    for r,s in((rings[0],-1),(rings[-1],1)):
        i=0 if s<0 else -1; t=(Q[1]-Q[0]) if s<0 else (Q[-1]-Q[-2]); c=bm.verts.new(Q[i]+t.normalized()*s*Rr[i]*.45)
        for k in range(seg): bm.faces.new([r[k],r[(k+1)%seg],c])
def fuse(o,vox,smooth=6,ratio=1.0):
    """hòa các khối thành một thân liền, mịn"""
    bpy.context.view_layer.objects.active=o
    for ob in bpy.context.view_layer.objects: ob.select_set(ob==o)
    m=o.modifiers.new('r','REMESH'); m.mode='VOXEL'; m.voxel_size=vox; m.use_smooth_shade=True
    m=o.modifiers.new('s','SMOOTH'); m.factor=.6; m.iterations=smooth
    if ratio<1: m=o.modifiers.new('d','DECIMATE'); m.ratio=ratio
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
def cone(bm,p,q,r,seg=7,bend=None):
    p,q=V(p),V(q); mid=(p+q)/2+V(bend or (0,0,0)); limb(bm,[p,mid,q],[r,r*.62,r*.06],seg,3)
