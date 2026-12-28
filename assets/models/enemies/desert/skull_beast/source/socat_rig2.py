
scene(); clear('SC_RIG')
for a in [a for a in bpy.data.actions if a.name.startswith('SCA_')]: bpy.data.actions.remove(a)
for nm in('Body','EyeGlow','CoreGlow'):
    if bpy.data.materials.get('SC_'+nm) is None:
        m=(mat('Body') if nm=='Body' else bpy.data.materials['QSM_Glow']).copy(); m.name='SC_'+nm
P_={'Than':.30,'ChanTruoc':.28,'ChanSau':.26,'Vuot':.34,'Nep':.42,'Giap':.27,'Gai':.21,'So':.36,'Rang':.24,'Sung':.40,'Loi':1,'Nut':1,'VongLoi':.6,'OLoi':.14,'Chuy':.30,'HamRang':.6,'HamLuoi':.30,'Ham':.40,'Hong':.30,'MatSang':1}
CY=[-.90*.80,-.46*.80,-.02*.80,.41*.80,.81*.80,1.18*.80]
B={'Root':((0,0,0),None),'Than':((0,.15,1.10),'Root'),'Hong':((0,.45,1.08),'Than'),'Vai':((0,-.18,1.16),'Than'),'Co':((0,-.78,1.25),'Vai'),'Dau':((0,-1.10,1.38),'Co'),
 'Duoi1':((0,1.00,1.04),'Hong'),'Duoi2':((0,1.28,1.03),'Duoi1'),'Duoi3':((0,1.55,1.06),'Duoi2'),'Loi0':((0,-.55,1.95),'Vai'),'Loi1':((0,.12,1.90),'Than'),'Loi2':((0,.65,1.75),'Hong'),'Ham':((0,-1.73,1.10),'Dau'),'MatP':((0.423,-2.037,1.465),'Dau'),'MatT':((-0.423,-2.037,1.465),'Dau')}
SEG=['Vai','Vai','Than','Than','Hong','Hong']
for s,n in((1,'P'),(-1,'T')):
    B['Truoc1'+n]=((s*.68,-.58,1.08),'Vai'); B['Truoc2'+n]=((s*.94,-.69,.66),'Truoc1'+n); B['Truoc3'+n]=((s*.96,-.77,.25),'Truoc2'+n)
    B['Sau1'+n]=((s*.52,.78,.98),'Hong'); B['Sau2'+n]=((s*.77,.88,.61),'Sau1'+n); B['Sau3'+n]=((s*.77,.82,.24),'Sau2'+n)
    for i in range(6): B['Giap%s%d'%(n,i)]=((s*1.0,CY[i],1.12),SEG[i])
arm=bpy.data.armatures.new('SC_Xuong'); ao=bpy.data.objects.new('SC_Xuong',arm); coll('SC_RIG').objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
for n,(h,p) in B.items():
    e=arm.edit_bones.new(n); e.head=h; e.tail=V(h)+V((0,0,.22)); e.roll=0
    if p: e.parent=arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')
parts=[]
def spine(c):
    y=c.y; h=ss(-1.02,-1.24,y); co=ss(-.70,-1.0,y)-h; v=ss(-.02,-.42,y)-h-co; t3=ss(1.42,1.62,y); t2=ss(1.16,1.38,y)-t3; t1=ss(.90,1.10,y)-t2-t3; hg=ss(.22,.62,y)-t1-t2-t3
    return {'Dau':h,'Co':co,'Vai':v,'Duoi3':t3,'Duoi2':t2,'Duoi1':t1,'Hong':hg,'Than':max(0,1-h-co-v-t1-t2-t3-hg)}
for o in list(coll('SOCAT').objects):
    n=o.name.split('.')[0][3:]; q=o.copy(); q.data=o.data.copy(); coll('SC_RIG').objects.link(q); q.name='SCR_'+n
    key='Vuot' if n.endswith('Vuot') else 'Nep' if n.endswith('Nep') else next(k for k in('VongLoi','Nut','OLoi','HamRang','HamLuoi','Ham','Hong','Giap','Gai','ChanTruoc','ChanSau','Than','So','Rang','Sung','Loi','Chuy','MatSang') if n.startswith(k))
    if key=='Nep':      # NEP_TO: nới ống xương để da không lọt ra
        cc=sum((v.co for v in q.data.vertices),V())/len(q.data.vertices)
        for v in q.data.vertices: v.co.x=cc.x+(v.co.x-cc.x)*1.10; v.co.y=cc.y+(v.co.y-cc.y)*1.10
    if P_[key]<1:
        m=q.modifiers.new('d','DECIMATE'); m.ratio=P_[key]; bpy.context.view_layer.objects.active=q; bpy.ops.object.modifier_apply(modifier='d')
    sd='P' if sum(v.co.x for v in q.data.vertices)>0 else 'T'; vs=q.data.vertices
    if n.startswith(('Giap','Gai')): W=lambda c,b='Giap'+n[-2:]:{b:1}
    elif n.startswith('Ham'): W=lambda c:{'Ham':1}
    elif n in('So','Rang','Sung','Hong'): W=lambda c:{'Dau':1}
    elif n=='MatSang': W=lambda c:{'MatP' if c.x>0 else 'MatT':1}
    elif n in('Loi','VongLoi'): W=lambda c:{'Loi1':1}
    elif n in('OLoi','Nut'): W=spine
    elif n=='Chuy': W=lambda c:{'Duoi3':1}
    elif n.startswith(('ChanTruoc','ChanSau')):
        a='Truoc' if n.startswith('ChanTruoc') else 'Sau'; kz=B[a+'2'+sd][0][2]
        if key=='Vuot': W=lambda c,a=a,sd=sd:{a+'3'+sd:1}
        elif key=='Nep': W=lambda c,a=a,sd=sd:{a+'2'+sd:1}
        else:
            def W(c,a=a,sd=sd,kz=kz):
                u=ss(kz-.10,kz+.12,c.z); f=ss(.33,.20,c.z); return {a+'1'+sd:u,a+'3'+sd:f,a+'2'+sd:max(0,1-u-f)}
    elif n=='Than': W=spine
    else: W=lambda c:{'Than':1}
    for v in vs:
        for b,w in W(v.co).items():
            if w>.001: (q.vertex_groups.get(b) or q.vertex_groups.new(name=b)).add([v.index],w,'REPLACE')
    q.data.materials[0]=bpy.data.materials['SC_'+('EyeGlow' if n=='MatSang' else 'CoreGlow' if n in('Loi','Nut') else 'Body')]
    if q.data.color_attributes.get('Col') is None:
        a=q.data.color_attributes.new('Col','BYTE_COLOR','CORNER'); a.data.foreach_set('color_srgb',[1.0]*(4*len(a.data)))
    q.data.color_attributes.active_color=q.data.color_attributes['Col']; q.data.color_attributes.render_color_index=q.data.color_attributes.active_color_index; parts.append(q)
for o in bpy.context.view_layer.objects: o.select_set(False)
for q in parts: q.select_set(True)
body=next(q for q in parts if q.name.startswith('SCR_Than')); bpy.context.view_layer.objects.active=body; bpy.ops.object.join(); body.name='ThuDoiSo'
body.parent=ao; m=body.modifiers.new('xuong','ARMATURE'); m.object=ao
body.data.calc_loop_triangles(); print('TAM GIAC',len(body.data.loop_triangles),'xuong',len(B),[m.name for m in body.data.materials])
