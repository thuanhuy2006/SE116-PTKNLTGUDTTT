"""Đổi glb xuất từ Blender cho khung quái của game: tên xương đầu, tên vật liệu mắt, độ nhám chung để EnemyBody gộp thân thành 1 lần vẽ.
python ra_godot.py <thu_doi_so.glb> <skull_beast.glb>"""
import json, struct, sys
b=open(sys.argv[1],'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); rest=b[20+n:]
assert len(j['meshes'])==1, 'lẫn vật khác: %s'%[m['name'] for m in j['meshes']]
for nd in j['nodes']:
    if nd.get('name')=='Dau': nd['name']='Head'
E={'SC_CoreGlow':('FacetGlow',1.15),'SC_EyeGlow':('EyeGlow',2.4),'SC_Body':('Body',0)}
for m in j['materials']:
    m['name'],g=E[m['name']]; m['pbrMetallicRoughness']['roughnessFactor']=.78
    if m['name']=='FacetGlow': m['emissiveFactor']=[1,1,1]      # màu nằm hết ở màu đỉnh
    if g: m.setdefault('extensions',{})['KHR_materials_emissive_strength']={'emissiveStrength':g}
j['extensionsUsed']=sorted(set(j.get('extensionsUsed',[]))|{'KHR_materials_emissive_strength'})
t=json.dumps(j,separators=(',',':')).encode(); t+=b' '*(-len(t)%4)
open(sys.argv[2],'wb').write(struct.pack('<4sII',b'glTF',2,20+len(t)+len(rest))+struct.pack('<II',len(t),0x4E4F534A)+t+rest)
