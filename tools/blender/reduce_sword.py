"""Giảm tam giác kiếm legendsword.glb (12/2026): file gốc có ~5,5 lớp mặt TRÙNG NHAU chồng lên nhau (19.546 tam giác, chỉ
3.558 là thật) nên Godot không tự sinh được LOD. Bỏ lớp trùng (giữ lớp vẽ sau cùng = lớp đang nhìn thấy), gộp đỉnh, giảm
theo tỉ lệ → JSON cho tools/build_light_meshes.gd.
Chạy: blender -b --factory-startup -P tools/blender/reduce_sword.py -- <legendsword.glb> <đầu ra không đuôi> 1.0 0.15
"""
import bpy,sys,json
src,out=sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ms=[o for o in bpy.data.objects if o.type=='MESH']
print('meshes',[(o.name,len(o.data.vertices),len(o.data.polygons),tuple(o.scale)) for o in ms])
import bmesh
bm=bmesh.new(); bm.from_mesh(ms[0].data); seen={}
for f in bm.faces: seen.setdefault(frozenset(tuple(round(c,3) for c in v.co) for v in f.verts),[]).append(f)
bmesh.ops.delete(bm,geom=[f for l in seen.values() for f in l[:-1]],context='FACES')
bm.to_mesh(ms[0].data); print('mesh bỏ lớp trùng',len(ms[0].data.polygons))
for i,ratio in enumerate([float(x) for x in sys.argv[sys.argv.index('--')+3:]]):
    o=ms[0].copy(); o.data=ms[0].data.copy(); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o
    for x in bpy.data.objects: x.select_set(x is o)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=0.00002); bpy.ops.object.mode_set(mode='OBJECT')
    for q in o.data.polygons: q.use_smooth=False
    print('sau gộp đỉnh',len(o.data.vertices),len(o.data.polygons))
    d=o.modifiers.new('d','DECIMATE'); d.ratio=ratio
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    me.calc_loop_triangles(); uv=me.uv_layers.active.data
    V=[];N=[];U=[]
    for t in me.loop_triangles:
        for l in reversed(t.loops):   # Godot: mặt trước theo chiều kim đồng hồ
            v=me.vertices[me.loops[l].vertex_index].co; n=t.normal
            V+= [round(v.x,5),round(v.z,5),round(-v.y,5)]; N+=[round(n.x,4),round(n.z,4),round(-n.y,4)]; U+=[round(uv[l].uv.x,5),round(1-uv[l].uv.y,5)]
    json.dump({'v':V,'n':N,'u':U},open(out+'_%d.json'%i,'w')); print('ratio',ratio,'tris',len(me.loop_triangles))
