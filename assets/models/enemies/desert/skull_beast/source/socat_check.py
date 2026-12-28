
def check():
    """đo: cú giật (độ / khung), độ lún nền theo nhóm, độ khớp vòng lặp"""
    dg=bpy.context.evaluated_depsgraph_get(); nm={g.index:g.name for g in ob.vertex_groups}
    dom=[nm[max(v.groups,key=lambda g:g.weight).group] for v in ob.data.vertices]
    grp={'chan':[i for i,n in enumerate(dom) if n[:-1] in('Truoc3','Sau3')],'giap':[i for i,n in enumerate(dom) if n.startswith('Giap')],'dau':[i for i,n in enumerate(dom) if n=='Dau'],'duoi':[i for i,n in enumerate(dom) if n.startswith('Duoi')],'than':[i for i,n in enumerate(dom) if n in('Than','Hong','Vai','Co')]}
    for tr in ao.animation_data.nla_tracks: tr.mute=True
    for nme in('Idle','Move','Telegraph','Attack','Hurt','Stun','Faint'):
        a=bpy.data.actions['SCA_'+nme]; ao.animation_data.action=a
        if a.slots: ao.animation_data.action_slot=a.slots[0]
        N=int(a.frame_end); low={k:(9,0) for k in grp}; Q=[]
        for f in range(N+1):
            bpy.context.scene.frame_set(f); e=ob.evaluated_get(dg); co=np.empty(len(ob.data.vertices)*3,'f'); e.data.vertices.foreach_get('co',co); mw=np.array(ob.matrix_world); z=(co.reshape(-1,3)@mw[2,:3])+mw[2,3]
            for k,ix in grp.items():
                v=float(z[ix].min())
                if v<low[k][0]: low[k]=(v,f)
            Q.append({b.name:(b.matrix.to_quaternion(),b.matrix.translation.copy()) for b in ao.pose.bones})
        J=[]
        for f in range(1,N):
            for n in Q[0]:
                a1=Q[f-1][n][0].rotation_difference(Q[f][n][0]); a2=Q[f][n][0].rotation_difference(Q[f+1][n][0]); g=lambda q:math.degrees(2*math.acos(min(1,abs(q.w))))
                J.append((round(g(a1.rotation_difference(a2)),0),n,f))
        J.sort(reverse=True); seam=max(math.degrees(2*math.acos(min(1,abs(Q[0][n][0].dot(Q[N][n][0]))))) for n in Q[0])
        print(nme,N,'| lun',' '.join('%s %.2f@%d'%(k,*v) for k,v in low.items()),'| giat',J[:4],'| dau-cuoi %.1f'%seam)
    ao.animation_data.action=None
    for b in ao.pose.bones: b.matrix_basis=Matrix()
