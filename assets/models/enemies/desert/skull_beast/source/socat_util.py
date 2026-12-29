
def lows(clipn):
    ob=bpy.data.objects['ThuDoiSo']; act=bpy.data.actions['SCA_'+clipn]; ao_=bpy.data.objects['SC_Xuong']; ao_.animation_data.action=act
    if act.slots: ao_.animation_data.action_slot=act.slots[0]
    vg={g.index:g.name for g in ob.vertex_groups}; own=[vg[max(v.groups,key=lambda g:g.weight).group] for v in ob.data.vertices]; out={}
    kk=np.array([0 if n in('Dau','MatP','MatT') else 1 if n.startswith(('Truoc','Sau')) else 2 for n in own])
    for f in range(0,int(act.frame_end)+1,2):
        bpy.context.scene.frame_set(f); m=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); z=np.empty(len(m.vertices)*3,np.float32); m.vertices.foreach_get('co',z); z=z.reshape(-1,3)[:,2]
        out[f]={k:float(z[kk==i].min()) for i,k in enumerate(('dau','chan','than'))}
    ao_.animation_data.action=None; return out
def expa():
    for o in bpy.context.view_layer.objects: o.select_set(False)
    ao=bpy.data.objects['SC_Xuong']; ao.select_set(True); bpy.data.objects['ThuDoiSo'].select_set(True); bpy.context.view_layer.objects.active=ao; bpy.data.objects['ThuDoiSo'].data.validate()
    for t in ao.animation_data.nla_tracks: t.mute=False
    bpy.ops.export_scene.gltf(filepath=os.path.join(d,'thu_doi_so.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_step=1,export_optimize_animation_size=False)
    for t in ao.animation_data.nla_tracks: t.mute=True
