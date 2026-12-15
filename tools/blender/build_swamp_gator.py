# Swamp boss "Mire Sovereign" (Vua Đầm Lầy) – low-poly bipedal alligator, rigid-skinned, with animation clips.
# v2 (12/2026): thân liền khối (Skin modifier + subdivide), texture vảy bake bằng Cycles, chi tiết cứng (răng, vuốt, gai) gắn xương.
# Chạy: blender -b -P tools/blender/build_swamp_gator.py -- entities/bosses/swamp/Swamp_Gator_Boss.glb
# (hoặc python có module bpy: python build_swamp_gator.py <out.glb>)
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix, Euler

OUT = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.fps = 30

# ---------------------------------------------------------------- materials
def mat(name, col, emit=None, strength=0.0, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    return m

MATS = {
    "Skin": mat("Skin", (0.075, 0.105, 0.08)),
    "SkinDark": mat("SkinDark", (0.03, 0.045, 0.04)),
    "Belly": mat("Belly", (0.36, 0.34, 0.2)),
    "Moss": mat("Moss", (0.09, 0.2, 0.04)),
    "Spike": mat("Spike", (0.11, 0.05, 0.16)),
    "Claw": mat("Claw", (0.7, 0.64, 0.48), rough=0.5),
    "Mouth": mat("Mouth", (0.25, 0.02, 0.04)),
    "Eye": mat("Eye", (0.6, 0.3, 0.02), emit=(1.0, 0.55, 0.05), strength=1.6, rough=0.3),
    "Gland": mat("Gland", (0.75, 0.95, 0.25), emit=(0.65, 0.95, 0.15), strength=2.5, rough=0.3),
    "Crystal": mat("Crystal", (0.7, 0.35, 1.0), emit=(0.6, 0.2, 1.0), strength=2.0, rough=0.2),
}
MAT_ORDER = list(MATS.keys())

# ---------------------------------------------------------------- skeleton (Blender: Z up, front = -Y)
B = {  # name: (head, tail, parent)
    "Root":   ((0, 0.2, 0.0), (0, 0.2, 0.6), None),
    "Pelvis": ((0, 0.25, 1.95), (0, 0.25, 2.3), "Root"),
    "Hips":   ((0, 0.25, 2.15), (0, 0.05, 2.75), "Pelvis"),
    "Spine":  ((0, 0.05, 2.75), (0, -0.35, 3.35), "Hips"),
    "Chest":  ((0, -0.35, 3.35), (0, -0.75, 3.85), "Spine"),
    "Neck":   ((0, -0.75, 3.85), (0, -1.2, 4.05), "Chest"),
    "Head":   ((0, -1.2, 4.05), (0, -2.75, 3.95), "Neck"),
    "Jaw":    ((0, -1.25, 3.88), (0, -2.65, 3.7), "Head"),
    "Tail1":  ((0, 0.45, 2.05), (0, 1.35, 1.55), "Pelvis"),
    "Tail2":  ((0, 1.35, 1.55), (0, 2.3, 1.0), "Tail1"),
    "Tail3":  ((0, 2.3, 1.0), (0, 3.25, 0.6), "Tail2"),
    "Tail4":  ((0, 3.25, 0.6), (0, 4.2, 0.35), "Tail3"),
    "Tail5":  ((0, 4.2, 0.35), (0, 5.1, 0.25), "Tail4"),
}
for s, x in (("L", 1), ("R", -1)):
    B.update({
        f"Shoulder.{s}": ((0.35 * x, -0.5, 3.65), (0.85 * x, -0.55, 3.62), "Chest"),
        f"UpperArm.{s}": ((0.85 * x, -0.55, 3.62), (1.05 * x, -0.75, 2.75), f"Shoulder.{s}"),
        f"Forearm.{s}":  ((1.05 * x, -0.75, 2.75), (1.1 * x, -1.15, 1.95), f"UpperArm.{s}"),
        f"Hand.{s}":     ((1.1 * x, -1.15, 1.95), (1.12 * x, -1.4, 1.45), f"Forearm.{s}"),
        f"Thigh.{s}":    ((0.5 * x, 0.25, 2.1), (0.62 * x, -0.4, 1.25), "Pelvis"),
        f"Shin.{s}":     ((0.62 * x, -0.4, 1.25), (0.6 * x, 0.25, 0.6), f"Thigh.{s}"),
        f"Foot.{s}":     ((0.6 * x, 0.25, 0.6), (0.6 * x, 0.05, 0.12), f"Shin.{s}"),
        f"Toes.{s}":     ((0.6 * x, 0.05, 0.12), (0.6 * x, -0.6, 0.08), f"Foot.{s}"),
    })

arm_data = bpy.data.armatures.new("GatorRig")
rig = bpy.data.objects.new("GatorRig", arm_data)
scn.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for n, (h, t, p) in B.items():
    eb = arm_data.edit_bones.new(n)
    eb.head = Vector(h); eb.tail = Vector(t); eb.roll = 0.0
for n, (h, t, p) in B.items():
    if p:
        arm_data.edit_bones[n].parent = arm_data.edit_bones[p]
        arm_data.edit_bones[n].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")


# ---------------------------------------------------------------- v2 body: one continuous organic mesh (skin modifier)
def skin_graph(name, nodes, edges):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(n[0]) for n in nodes], edges, [])
    o = bpy.data.objects.new(name, me)
    scn.collection.objects.link(o)
    sk = o.modifiers.new("Skin", "SKIN")
    sk.use_smooth_shade = True
    sk.branch_smoothing = 0.6
    sv = me.skin_vertices[0].data
    for i, n in enumerate(nodes):
        sv[i].radius = (n[1], n[2])
        sv[i].use_root = (i == 0)
    return o

nodes = []; edges = []
idx = {}
def N(key, pos, rx, ry=None):
    idx[key] = len(nodes); nodes.append((pos, rx, ry if ry is not None else rx))
def E(a, b): edges.append((idx[a], idx[b]))
N("P", (0, 0.25, 2.05), 0.8, 0.62)
N("H", (0, 0.1, 2.5), 0.82, 0.62)
N("S", (0, -0.15, 2.98), 1.08, 0.78)
N("C", (0, -0.5, 3.48), 1.45, 0.92)
N("C2", (0, -0.62, 3.8), 1.2, 0.76)
N("Nk", (0, -0.98, 3.92), 0.62, 0.56)
N("Hd", (0, -1.38, 4.1), 0.52, 0.45)
N("Sn1", (0, -1.85, 4.03), 0.44, 0.26)
N("Sn2", (0, -2.35, 4.0), 0.36, 0.21)
N("Sn3", (0, -2.62, 4.0), 0.3, 0.19)
for k in ("P","H","S","C","C2","Nk","Hd","Sn1","Sn2","Sn3")[:-1]:
    pass
chain = ["P","H","S","C","C2","Nk","Hd","Sn1","Sn2","Sn3"]
for i in range(len(chain)-1): E(chain[i], chain[i+1])
tail = [("T1",(0,0.65,1.92),0.58,0.5),("T2",(0,1.45,1.45),0.47,0.4),("T3",(0,2.35,0.98),0.36,0.3),
        ("T4",(0,3.28,0.6),0.25,0.21),("T5",(0,4.2,0.36),0.15,0.13),("T6",(0,5.15,0.22),0.05,0.05)]
prev = "P"
for k,p,rx,ry in tail:
    N(k,p,rx,ry); E(prev,k); prev=k
for s_, x in (("L",1),("R",-1)):
    N("Sh"+s_, (1.02*x,-0.55,3.66), 0.66)
    N("Bi"+s_, (1.08*x,-0.66,3.18), 0.5)
    N("El"+s_, (1.05*x,-0.77,2.75), 0.32)
    N("Fa"+s_, (1.1*x,-0.92,2.38), 0.44)
    N("Wr"+s_, (1.1*x,-1.15,1.95), 0.25)
    N("Hn"+s_, (1.12*x,-1.3,1.66), 0.27, 0.22)
    E("C","Sh"+s_); E("Sh"+s_,"Bi"+s_); E("Bi"+s_,"El"+s_); E("El"+s_,"Fa"+s_); E("Fa"+s_,"Wr"+s_); E("Wr"+s_,"Hn"+s_)
    N("Hp"+s_, (0.52*x,0.2,2.05), 0.55)
    N("Th"+s_, (0.62*x,-0.12,1.68), 0.66, 0.58)
    N("Kn"+s_, (0.62*x,-0.4,1.25), 0.36)
    N("Sh2"+s_, (0.61*x,-0.05,0.92), 0.28)
    N("An"+s_, (0.6*x,0.25,0.6), 0.19)
    N("Ba"+s_, (0.6*x,0.08,0.15), 0.2, 0.15)
    N("To"+s_, (0.6*x,-0.5,0.11), 0.22, 0.1)
    E("P","Hp"+s_); E("Hp"+s_,"Th"+s_); E("Th"+s_,"Kn"+s_); E("Kn"+s_,"Sh2"+s_); E("Sh2"+s_,"An"+s_); E("An"+s_,"Ba"+s_); E("Ba"+s_,"To"+s_)
body = skin_graph("GatorBody", nodes, edges)
# lower jaw: separate skin chain
jn = [((0,-1.35,3.82),0.36,0.24), ((0,-1.85,3.7),0.38,0.15), ((0,-2.3,3.68),0.31,0.12), ((0,-2.55,3.69),0.26,0.1)]
jaw_o = skin_graph("GatorJaw", jn, [(0,1),(1,2),(2,3)])

def finalize(o, sub, disp):
    sd = o.modifiers.new("Sub", "SUBSURF"); sd.levels = sub; sd.render_levels = sub
    tex = bpy.data.textures.new(o.name + "_lumps", "VORONOI"); tex.noise_scale = 0.18; tex.distance_metric = "DISTANCE"
    dm = o.modifiers.new("Disp", "DISPLACE"); dm.texture = tex; dm.strength = disp; dm.texture_coords = "OBJECT"
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    o.select_set(False)
finalize(body, 3, 0.03)
finalize(jaw_o, 2, 0.02)
# join jaw into body
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True); jaw_o.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
dec = body.modifiers.new("Dec", "DECIMATE"); dec.ratio = 1.0
nt = len([p for p in body.data.polygons]) * 2
dec.ratio = min(1.0, 16000 / max(nt, 1))
bpy.ops.object.modifier_apply(modifier="Dec")
for p in body.data.polygons: p.use_smooth = True

# ---------------------------------------------------------------- body texture: bake procedural scales → image + normal map
bpy.ops.object.select_all(action="DESELECT"); body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.006)
bpy.ops.object.mode_set(mode="OBJECT")
TEX = 2048
img_c = bpy.data.images.new("Gator_BaseColor", TEX, TEX); img_n = bpy.data.images.new("Gator_Normal", TEX, TEX)
img_n.colorspace_settings.name = "Non-Color"
bm_ = bpy.data.materials.new("GatorSkin"); bm_.use_nodes = True
nt_ = bm_.node_tree; nd = nt_.nodes; ln = nt_.links
bsdf = nd["Principled BSDF"]
tc = nd.new("ShaderNodeTexCoord")
geo = nd.new("ShaderNodeNewGeometry")
# scales: voronoi cells (object space, stretched along the body) + finer noise
vor = nd.new("ShaderNodeTexVoronoi"); vor.inputs["Scale"].default_value = 9.0; vor.feature = "DISTANCE_TO_EDGE"
ln.new(tc.outputs["Object"], vor.inputs["Vector"])
edge_r = nd.new("ShaderNodeMapRange"); edge_r.inputs["From Min"].default_value = 0.0; edge_r.inputs["From Max"].default_value = 0.06
ln.new(vor.outputs["Distance"], edge_r.inputs["Value"])
vor2 = nd.new("ShaderNodeTexVoronoi"); vor2.inputs["Scale"].default_value = 3.2
ln.new(tc.outputs["Object"], vor2.inputs["Vector"])
noi = nd.new("ShaderNodeTexNoise"); noi.inputs["Scale"].default_value = 2.5; noi.inputs["Detail"].default_value = 6.0
ln.new(tc.outputs["Object"], noi.inputs["Vector"])
# zones: belly (front-facing on torso/neck/jaw underside), back (upward/backward), moss blotches
sep = nd.new("ShaderNodeSeparateXYZ"); ln.new(geo.outputs["Normal"], sep.inputs["Vector"])
belly0 = nd.new("ShaderNodeMapRange"); belly0.inputs["From Min"].default_value = -0.35; belly0.inputs["From Max"].default_value = -0.75
ln.new(sep.outputs["Y"], belly0.inputs["Value"])
sp = nd.new("ShaderNodeSeparateXYZ"); ln.new(tc.outputs["Object"], sp.inputs["Vector"])
ax = nd.new("ShaderNodeMath"); ax.operation = "ABSOLUTE"; ln.new(sp.outputs["X"], ax.inputs[0])
xm = nd.new("ShaderNodeMapRange"); xm.inputs["From Min"].default_value = 0.62; xm.inputs["From Max"].default_value = 0.4
ln.new(ax.outputs[0], xm.inputs["Value"])
zm = nd.new("ShaderNodeMapRange"); zm.inputs["From Min"].default_value = 1.7; zm.inputs["From Max"].default_value = 2.1
ln.new(sp.outputs["Z"], zm.inputs["Value"])
b1 = nd.new("ShaderNodeMath"); b1.operation = "MULTIPLY"; ln.new(belly0.outputs[0], b1.inputs[0]); ln.new(xm.outputs[0], b1.inputs[1])
belly = nd.new("ShaderNodeMath"); belly.operation = "MULTIPLY"; ln.new(b1.outputs[0], belly.inputs[0]); ln.new(zm.outputs[0], belly.inputs[1])
back = nd.new("ShaderNodeMapRange"); back.inputs["From Min"].default_value = 0.2; back.inputs["From Max"].default_value = 0.8
ln.new(sep.outputs["Z"], back.inputs["Value"])
def rgb(c):
    n = nd.new("ShaderNodeRGB"); n.outputs[0].default_value = (*c, 1); return n
c_skin = rgb((0.055, 0.075, 0.055)); c_dark = rgb((0.018, 0.024, 0.02)); c_belly = rgb((0.22, 0.2, 0.11)); c_moss = rgb((0.06, 0.14, 0.03))
c_edge = rgb((0.025, 0.032, 0.024))
m1 = nd.new("ShaderNodeMix"); m1.data_type = "RGBA"; ln.new(back.outputs[0], m1.inputs[0]); ln.new(c_skin.outputs[0], m1.inputs[6]); ln.new(c_dark.outputs[0], m1.inputs[7])
m2 = nd.new("ShaderNodeMix"); m2.data_type = "RGBA"; ln.new(belly.outputs[0], m2.inputs[0]); ln.new(m1.outputs[2], m2.inputs[6]); ln.new(c_belly.outputs[0], m2.inputs[7])
mossk = nd.new("ShaderNodeMapRange"); mossk.inputs["From Min"].default_value = 0.58; mossk.inputs["From Max"].default_value = 0.66
ln.new(noi.outputs["Fac"], mossk.inputs["Value"])
m3 = nd.new("ShaderNodeMix"); m3.data_type = "RGBA"; ln.new(mossk.outputs[0], m3.inputs[0]); ln.new(m2.outputs[2], m3.inputs[6]); ln.new(c_moss.outputs[0], m3.inputs[7])
# per-scale brightness variation
vv = nd.new("ShaderNodeMapRange"); vv.inputs["To Min"].default_value = 0.75; vv.inputs["To Max"].default_value = 1.25
ln.new(vor2.outputs["Distance"], vv.inputs["Value"])
mul = nd.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1.0
ln.new(m3.outputs[2], mul.inputs[6]); ln.new(vv.outputs[0], mul.inputs[7])
m4 = nd.new("ShaderNodeMix"); m4.data_type = "RGBA"; ln.new(edge_r.outputs[0], m4.inputs[0]); ln.new(c_edge.outputs[0], m4.inputs[6]); ln.new(mul.outputs[2], m4.inputs[7])
ln.new(m4.outputs[2], bsdf.inputs["Base Color"])
bump = nd.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.8; bump.inputs["Distance"].default_value = 0.03
ln.new(edge_r.outputs[0], bump.inputs["Height"]); ln.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
body.data.materials.clear(); body.data.materials.append(bm_)
tn = nd.new("ShaderNodeTexImage"); tn.image = img_c; nd.active = tn
scn.render.engine = "CYCLES"; scn.cycles.samples = 4; scn.cycles.device = "CPU"
scn.render.bake.margin = 6
bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_clear=True)
tn.image = img_n; nd.active = tn
bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", use_clear=True)
for im_, nm in ((img_c, "Gator_BaseColor.png"), (img_n, "Gator_Normal.png")):
    im_.filepath_raw = "//" + nm; im_.file_format = "PNG"
    im_.pack()
# final simple material that glTF understands
fm = bpy.data.materials.new("GatorSkinBaked"); fm.use_nodes = True
fb = fm.node_tree.nodes["Principled BSDF"]; fb.inputs["Roughness"].default_value = 0.62
tci = fm.node_tree.nodes.new("ShaderNodeTexImage"); tci.image = img_c
tni = fm.node_tree.nodes.new("ShaderNodeTexImage"); tni.image = img_n
nm_ = fm.node_tree.nodes.new("ShaderNodeNormalMap")
fm.node_tree.links.new(tci.outputs["Color"], fb.inputs["Base Color"])
fm.node_tree.links.new(tni.outputs["Color"], nm_.inputs["Color"]); fm.node_tree.links.new(nm_.outputs["Normal"], fb.inputs["Normal"])
body.data.materials.clear(); body.data.materials.append(fm)

MAT_ORDER = ["Claw", "Horn", "Spike", "Mouth", "Eye", "Gland", "Crystal", "SkinDark"]
# ---------------------------------------------------------------- hard details (rigid to bones): teeth, claws, horns, spikes, eyes, gland, crystals
bm = bmesh.new()
deform = bm.verts.layers.deform.verify()
GROUPS = list(B.keys())
def _finish(geom_verts, bone, mname, m):
    gi = GROUPS.index(bone)
    for v in geom_verts:
        v.co = m @ v.co
        v[deform][gi] = 1.0
    mi = MAT_ORDER.index(mname)
    for f in {f for v in geom_verts for f in v.link_faces}:
        f.material_index = mi
def M(loc, scale=(1, 1, 1), rot=(0, 0, 0)):
    return Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1))
def ico(bone, mname, loc, scale, rot=(0, 0, 0), sub=2):
    r = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0); _finish(r["verts"], bone, mname, M(loc, scale, rot))
def box(bone, mname, loc, scale, rot=(0, 0, 0)):
    r = bmesh.ops.create_cube(bm, size=1.0); _finish(r["verts"], bone, mname, M(loc, scale, rot))
def cone(bone, mname, loc, r1, r2, depth, rot=(0, 0, 0), seg=8):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=depth); _finish(r["verts"], bone, mname, M(loc, (1, 1, 1), rot))
def spike(bone, loc, h, r, tilt=(0, 0, 0), mname="Spike", seg=6):
    rot = Euler([math.radians(a) for a in tilt]).to_matrix()
    c = Vector(loc) + rot @ Vector((0, 0, h * 0.5))
    cone(bone, mname, c, r, 0.0, h, tilt, seg)
# mouth interior
box("Head", "Mouth", (0, -1.95, 3.88), (0.5, 1.15, 0.05))
box("Jaw", "Mouth", (0, -1.95, 3.77), (0.46, 1.1, 0.04), (-5, 0, 0))
# teeth – jagged, uneven
import random
random.seed(7)
for i in range(9):
    y = -1.42 - i * 0.135
    for x in (-0.3, 0.3):
        spike("Head", (x * (1 - i * 0.03), y, 3.92), random.uniform(0.14, 0.26), 0.045, (180 + random.uniform(-12, 12), 0, 0), "Claw")
for i in range(8):
    y = -1.5 - i * 0.135
    for x in (-0.27, 0.27):
        spike("Jaw", (x * (1 - i * 0.03), y, 3.76 - i * 0.01), random.uniform(0.12, 0.22), 0.04, (random.uniform(-12, 12), 0, 0), "Claw")
for x in (-1, 1):
    ico("Head", "Eye", (x * 0.33, -1.6, 4.32), (0.085, 0.07, 0.07))
    ico("Head", "SkinDark", (x * 0.33, -1.55, 4.42), (0.17, 0.2, 0.07))                         # heavy brow
    spike("Head", (x * 0.24, -1.12, 4.42), 0.75, 0.13, (-60, x * 35, 0), "Horn")
    spike("Head", (x * 0.4, -1.22, 4.3), 0.45, 0.09, (-75, x * 70, 0), "Horn")
    ico("Head", "SkinDark", (x * 0.12, -2.62, 4.17), (0.05, 0.05, 0.04))                        # nostrils
ico("Neck", "Gland", (0, -1.25, 3.66), (0.2, 0.17, 0.16))
# dorsal spikes – big row from the skull down the tail
row = [("Head", (0, -1.05, 4.5), 0.45), ("Neck", (0, -0.75, 4.35), 0.6), ("Chest", (0, -0.45, 4.2), 0.95), ("Chest", (0, -0.12, 4.02), 1.05),
       ("Spine", (0, 0.18, 3.55), 0.95), ("Spine", (0, 0.4, 3.18), 0.85), ("Hips", (0, 0.58, 2.8), 0.75), ("Pelvis", (0, 0.72, 2.45), 0.65),
       ("Tail1", (0, 1.0, 2.25), 0.6), ("Tail1", (0, 1.35, 2.0), 0.55), ("Tail2", (0, 1.8, 1.72), 0.5), ("Tail2", (0, 2.25, 1.4), 0.45),
       ("Tail3", (0, 2.7, 1.12), 0.4), ("Tail3", (0, 3.15, 0.9), 0.34), ("Tail4", (0, 3.6, 0.72), 0.28), ("Tail4", (0, 4.05, 0.55), 0.22),
       ("Tail5", (0, 4.5, 0.42), 0.16)]
for bone, p, h in row:
    spike(bone, p, h, 0.08 + h * 0.18, (38, 0, 0))
    for x in (-1, 1):   # smaller side rows on torso / tail
        if bone in ("Chest", "Spine", "Hips", "Tail1", "Tail2"):
            spike(bone, (x * (0.32 + h * 0.15), p[1] + 0.05, p[2] - 0.22), h * 0.45, 0.05 + h * 0.08, (35, x * 35, 0))
for bone, p in (("Chest", (0.32, -0.2, 4.05)), ("Spine", (-0.3, 0.3, 3.4)), ("Chest", (-0.4, -0.5, 4.0)), ("Hips", (0.28, 0.55, 2.85))):
    spike(bone, p, 0.42, 0.1, (25, 0, 30 if p[0] > 0 else -30), "Crystal", 5)
# claws + forearm/shoulder spikes
for s_, x in (("L", 1), ("R", -1)):
    for k, off in enumerate((-0.15, 0.0, 0.15)):
        spike(f"Hand.{s_}", (1.12 * x + off, -1.42, 1.62), 0.6, 0.075, (150, off * 110 * x, 0), "Claw")
    spike(f"Hand.{s_}", (1.12 * x - 0.2 * x, -1.25, 1.75), 0.35, 0.06, (120, 0, -x * 60), "Claw")
    for z in (2.55, 2.3, 2.08):
        spike(f"Forearm.{s_}", (1.32 * x, -0.82 - (2.55 - z) * 0.4, z), 0.38, 0.07, (40, x * 75, 0))
    spike(f"Shoulder.{s_}", (1.05 * x, -0.4, 3.95), 0.5, 0.11, (20, x * 50, 0))
    for off in (-0.15, 0.0, 0.15):
        spike(f"Toes.{s_}", (0.6 * x + off, -0.68, 0.11), 0.32, 0.06, (100, 0, 0), "Claw")
    spike(f"Foot.{s_}", (0.6 * x, 0.32, 0.45), 0.3, 0.06, (130, 0, 0), "Claw")
DET_MATS = {"Claw": mat("Claw2", (0.34, 0.3, 0.2), rough=0.45), "Horn": mat("Horn", (0.16, 0.12, 0.1), rough=0.5),
            "Spike": mat("Spike2", (0.09, 0.04, 0.13), rough=0.45), "Mouth": MATS["Mouth"], "Eye": MATS["Eye"],
            "Gland": MATS["Gland"], "Crystal": MATS["Crystal"], "SkinDark": mat("SkinDark2", (0.02, 0.03, 0.022))}
MAT_ORDER[:] = list(DET_MATS.keys())

dme = bpy.data.meshes.new("GatorDetailMesh")
bm.to_mesh(dme); bm.free()
for k in MAT_ORDER: dme.materials.append(DET_MATS[k])
for p in dme.polygons: p.use_smooth = False
det = bpy.data.objects.new("GatorDetails", dme); scn.collection.objects.link(det)
for g in GROUPS: det.vertex_groups.new(name=g)
det.parent = rig
dm2 = det.modifiers.new("Armature", "ARMATURE"); dm2.object = rig
# body: automatic weights
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
# jaw region → 100% Jaw bone (auto weights blur it with Head)
jg = body.vertex_groups.get("Jaw"); hg = body.vertex_groups.get("Head")
for v in body.data.vertices:
    co = v.co
    if co.y < -1.3 and co.z < 3.84 and co.z > 3.45:
        for g in body.vertex_groups:
            g.remove([v.index])
        jg.add([v.index], 1.0, "REPLACE")
print("body tris:", sum(len(p.vertices) - 2 for p in body.data.polygons), "detail tris:", sum(len(p.vertices) - 2 for p in dme.polygons))
# ---------------------------------------------------------------- animations
pb = rig.pose.bones
for b in pb:
    b.rotation_mode = "XYZ"

def key(frame, poses, root_loc=None):
    """poses: {bone: (rx, ry, rz) degrees}; bones not listed → rest"""
    for b in pb:
        r = poses.get(b.name, (0, 0, 0))
        b.rotation_euler = Euler([math.radians(a) for a in r])
        b.keyframe_insert("rotation_euler", frame=frame)
    rl = root_loc or (0, 0, 0)
    pb["Root"].location = Vector(rl)
    pb["Root"].keyframe_insert("location", frame=frame)

def action(name, frames, loop=False):
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    rig.animation_data.action = act
    for f, poses, *rl in frames:
        key(f, poses, rl[0] if rl else None)
    if loop:
        pass
    trk = rig.animation_data.nla_tracks.new()
    trk.name = name
    st = trk.strips.new(name, int(frames[0][0]), act)
    trk.mute = True
    rig.animation_data.action = None
    return act

def mirror(p):
    """build L/R entries: p = {bone: rot} where bone ends with .S → both sides (z/y flipped for R)"""
    out = {}
    for k, v in p.items():
        if k.endswith(".S"):
            base = k[:-2]
            out[base + ".L"] = v
            out[base + ".R"] = (v[0], -v[1], -v[2])
        else:
            out[k] = v
    return out

HUNCH = {"Hips": (8, 0, 0), "Spine": (6, 0, 0), "Neck": (-10, 0, 0), "Head": (-6, 0, 0),
         "Thigh.S": (-12, 0, 0), "Shin.S": (14, 0, 0), "Foot.S": (-4, 0, 0),
         "UpperArm.S": (-10, 0, 8), "Forearm.S": (-18, 0, 0), "Tail1": (6, 0, 0), "Tail2": (4, 0, 0)}

def P(*dicts, **kw):
    d = {}
    for x in dicts:
        for k, v in mirror(x).items():
            if k in d:
                d[k] = tuple(a + b for a, b in zip(d[k], v))
            else:
                d[k] = v
    return d

base = P(HUNCH)
S = math.sin
C = math.cos

def R(fwd=0.0, up=0.0, x=0.0):
    """Root location in Root-bone space: (x, up, forward) – Root bone points up, its local Z is the model's front."""
    return (x, up, fwd)

def add(*ds):
    out = {}
    for d in ds:
        for k, v in d.items():
            out[k] = tuple(a + b for a, b in zip(out.get(k, (0, 0, 0)), v))
    return out

breathe = P(HUNCH, {"Chest": (-3, 0, 0), "Neck": (-3, 0, 0), "Jaw": (6, 0, 0), "Tail3": (0, 0, 8), "Tail4": (0, 0, 10)})
action("Idle", [(1, base), (30, breathe), (60, P(HUNCH, {"Tail3": (0, 0, -8), "Tail4": (0, 0, -10)})), (90, base)], loop=True)

def tail_wave(ph, amp, lift=0.0):
    d = {}
    for i, n in enumerate(["Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]):
        d[n] = (lift, 0, -amp * (0.55 + 0.25 * i) * S(ph - 0.55 * (i + 1)))
    return d

def gait(ph, stride, knee, lean, bob, arm, twist):
    """one bipedal gait sample at phase ph (L leg forward at sin(ph)=1)"""
    d = {"Hips": (lean + 3 * C(2 * ph), 0, twist * S(ph)), "Spine": (lean * 0.35, 0, -twist * 0.5 * S(ph)),
         "Chest": (2 * C(2 * ph), 0, -twist * 0.8 * S(ph)),
         "Neck": (-lean * 0.9 - 4 * C(2 * ph), 0, twist * 0.6 * S(ph)), "Head": (-lean * 0.35 + 3 * C(2 * ph), 0, 0),
         "Jaw": (8 + 5 * max(0.0, S(2 * ph)), 0, 0)}
    for side, off in (("L", 0.0), ("R", math.pi)):
        q = ph + off
        th = -10 - stride * S(q)
        kn = 18 + knee * max(0.0, C(q)) ** 1.3 + 8 * max(0.0, -S(q))
        d["Thigh." + side] = (th, 0, 0)
        d["Shin." + side] = (kn, 0, 0)
        d["Foot." + side] = (-(th + kn) * 0.55, 0, 0)
        d["Toes." + side] = (12 * max(0.0, -C(q)), 0, 0)
        # arms swing opposite to the same-side leg, elbow bends on the back-swing
        sgn = 1 if side == "L" else -1
        d["UpperArm." + side] = (arm * S(q) - 12, 0, -10 * sgn)
        d["Forearm." + side] = (-30 - 22 * max(0.0, S(q)), 0, 0)
        d["Hand." + side] = (10 * S(q), 0, 0)
    d.update(add(d, tail_wave(ph, 14, -6)))
    return d

def cycle(name, frames, fn, root_fn):
    ks = []
    for f in range(0, frames + 1, 2):
        ph = 2 * math.pi * f / frames
        ks.append((f + 1, fn(ph), root_fn(ph)))
    action(name, ks, loop=True)

# Run – heavy sprint: deep lean, long stride, pelvis drops on each footfall, chest counter-twist, tail whips behind
cycle("Run", 20, lambda ph: gait(ph, 52, 68, 22, 0.14, 42, 10), lambda ph: R(0.0, 0.14 * C(2 * ph) - 0.08))
# Walk (stalking between attacks) – upright, head low and steady, slow heavy steps
cycle("Walk", 36, lambda ph: add(gait(ph, 22, 30, 14, 0.05, 16, 6), {"Neck": (-6, 0, 0), "Head": (6, 0, 0)}),
      lambda ph: R(0.0, 0.05 * C(2 * ph)))

def lunge(arm):  # arm = "R" (strike with right claw) or "L"
    o = "L" if arm == "R" else "R"
    sg = 1 if arm == "R" else -1   # mirror sign for z / y rotations
    def sd(d):   # side-dependent dict: values given for a right-arm strike
        out = {}
        for k, v in d.items():
            k2 = k.replace("#A", arm).replace("#O", o)
            out[k2] = (v[0], v[1] * sg, v[2] * sg)
        return out
    cock = P(HUNCH, sd({"Hips": (12, 0, 6), "Chest": (-4, 0, 14), "UpperArm.#A": (35, 0, 35), "Forearm.#A": (-55, 0, 0),
                        "Thigh.#O": (-18, 0, 0), "Shin.#O": (20, 0, 0), "Neck": (-14, 0, -6), "Tail1": (-6, 0, -6)}))
    crouch = P(HUNCH, sd({"Hips": (16, 0, 10), "Spine": (4, 0, 6), "Chest": (-2, 0, 22), "Thigh.L": (-38, 0, 0),
                          "Thigh.R": (-38, 0, 0), "Shin.L": (52, 0, 0), "Shin.R": (52, 0, 0), "Foot.L": (-12, 0, 0),
                          "Foot.R": (-12, 0, 0), "UpperArm.#A": (55, 0, 48), "Forearm.#A": (-75, 0, 0), "Hand.#A": (-20, 0, 0),
                          "UpperArm.#O": (-25, 0, 0), "Neck": (-28, 0, -8), "Head": (-6, 0, 0), "Jaw": (14, 0, 0),
                          "Tail1": (-16, 0, -8), "Tail2": (-10, 0, -10), "Tail3": (-6, 0, -10)}))
    launch = P(HUNCH, sd({"Hips": (24, 0, 4), "Spine": (5, 0, 0), "Chest": (6, 0, 10), "Thigh.#O": (-62, 0, 0),
                          "Shin.#O": (35, 0, 0), "Thigh.#A": (28, 0, 0), "Shin.#A": (12, 0, 0), "Foot.#A": (25, 0, 0),
                          "UpperArm.#A": (-30, 0, 70), "Forearm.#A": (-35, 0, 0), "UpperArm.#O": (25, 0, 0),
                          "Neck": (-22, 0, -4), "Jaw": (26, 0, 0), "Tail1": (-10, 0, 4), "Tail2": (-6, 0, 8)}))
    strike = P(HUNCH, sd({"Hips": (22, 0, -6), "Spine": (4, 0, -14), "Chest": (8, 0, -26), "Thigh.#O": (-55, 0, 0),
                          "Shin.#O": (42, 0, 0), "Thigh.#A": (30, 0, 0), "Shin.#A": (20, 0, 0), "Foot.#A": (20, 0, 0),
                          "UpperArm.#A": (-95, 0, 18), "Forearm.#A": (-12, 0, 0), "Hand.#A": (28, 0, 0),
                          "UpperArm.#O": (30, 0, -10), "Neck": (-16, 0, 10), "Jaw": (34, 0, 0),
                          "Tail1": (-4, 0, 14), "Tail2": (0, 0, 18), "Tail3": (0, 0, 16)}))
    follow = P(HUNCH, sd({"Hips": (16, 0, -12), "Spine": (3, 0, -18), "Chest": (6, 0, -34), "Thigh.#O": (-45, 0, 0),
                          "Shin.#O": (50, 0, 0), "Thigh.#A": (10, 0, 0), "Shin.#A": (30, 0, 0),
                          "UpperArm.#A": (-70, 0, -30), "Forearm.#A": (-30, 0, 0), "Hand.#A": (10, 0, 0),
                          "UpperArm.#O": (20, 0, -10), "Neck": (-20, 0, 14), "Jaw": (20, 0, 0),
                          "Tail1": (0, 0, 20), "Tail2": (0, 0, 26), "Tail3": (0, 0, 24), "Tail4": (0, 0, 18)}))
    settle = P(HUNCH, sd({"Hips": (8, 0, -4), "Thigh.#O": (-25, 0, 0), "Shin.#O": (30, 0, 0), "UpperArm.#A": (-25, 0, -5),
                          "Forearm.#A": (-35, 0, 0), "Neck": (-14, 0, 4), "Tail2": (0, 0, 10), "Tail3": (0, 0, 8)}))
    return [(1, base, R()), (7, cock, R(-0.1, -0.05)), (15, crouch, R(-0.3, -0.32)), (18, launch, R(0.15, -0.05)),
            (21, strike, R(0.35, -0.15)), (25, follow, R(0.35, -0.22)), (33, settle, R(0.2, -0.1)), (42, base, R())]

# Lunge: cock 1–7, crouch 7–15 (tell), launch 15–18, strike frame 21, follow-through 25, settle 33, recover 42
action("Lunge", lunge("R"))
action("LungeL", lunge("L"))

# Pounce: crouch 0–18, leap 18–28 (arms forward), land 28–34 (pinning pose) – horizontal travel is done in code
pre = P(HUNCH, {"Hips": (30, 0, 0), "Thigh.S": (-50, 0, 0), "Shin.S": (60, 0, 0), "Foot.S": (-10, 0, 0),
                "UpperArm.S": (-20, 0, -25), "Neck": (-30, 0, 0), "Tail1": (-15, 0, 0), "Tail2": (-8, 0, 0)})
air = P({"Hips": (45, 0, 0), "Spine": (10, 0, 0), "Neck": (-30, 0, 0), "UpperArm.S": (-120, 0, 15),
         "Forearm.S": (-20, 0, 0), "Thigh.S": (40, 0, 0), "Shin.S": (40, 0, 0), "Jaw": (25, 0, 0), "Tail1": (-20, 0, 0),
         "Tail2": (-10, 0, 0), "Tail3": (8, 0, 0)})
pin = P({"Hips": (42, 0, 0), "Spine": (15, 0, 0), "Chest": (10, 0, 0), "Neck": (-20, 0, 0), "UpperArm.S": (-70, 0, 10),
         "Forearm.S": (-40, 0, 0), "Thigh.S": (-40, 0, 0), "Shin.S": (60, 0, 0), "Jaw": (10, 0, 0)})
action("Pounce", [(1, base, R()), (10, P(pre, {"Hips": (-8, 0, 0)}), R(0, -0.25)), (18, pre, R(0, -0.5)),
                  (23, air, R(0.2, 0.25)), (28, air, R(0.3, 0.1)), (31, P(pin, {"Spine": (6, 0, 0)}), R(0.5, -0.85)),
                  (36, pin, R(0.5, -0.6)), (44, pin, R(0.5, -0.6))])

bite = P({"Hips": (42, 0, 0), "Spine": (15, 0, 0), "Chest": (14, 0, 0), "Neck": (-5, 0, 0), "Head": (10, 0, 0),
          "UpperArm.S": (-72, 0, 10), "Forearm.S": (-40, 0, 0), "Thigh.S": (-40, 0, 0), "Shin.S": (60, 0, 0), "Jaw": (30, 0, 0)})
action("Grab", [(1, pin, R(0.5, -0.6)), (10, bite, R(0.55, -0.7)), (16, pin, R(0.5, -0.6)), (30, bite, R(0.55, -0.7)),
                (36, pin, R(0.5, -0.6))], loop=True)

stuck = P({"Hips": (60, 0, 0), "Spine": (20, 0, 0), "Chest": (15, 0, 0), "Neck": (15, 0, 0), "Head": (20, 0, 0),
           "UpperArm.S": (-40, 0, 20), "Forearm.S": (-30, 0, 0), "Thigh.S": (-45, 0, 0), "Shin.S": (65, 0, 0),
           "Tail1": (-10, 0, 0), "Tail2": (-10, 0, 0)})
stuck2 = P(stuck, {"Head": (0, 0, 8), "Tail3": (0, 0, 15), "UpperArm.L": (-10, 0, 0)})
action("Stuck", [(1, stuck, R(0.4, -0.8)), (12, stuck2, R(0.4, -0.8)), (24, stuck, R(0.4, -0.8))], loop=True)

roar = P({"Spine": (-4, 0, 0), "Chest": (-8, 0, 0), "Neck": (-8, 0, 0), "Head": (-8, 0, 0),
          "Jaw": (45, 0, 0), "UpperArm.S": (-25, 0, -65), "Forearm.S": (-35, 0, 0), "Thigh.S": (-15, 0, 0), "Shin.S": (15, 0, 0),
          "Tail1": (-15, 0, 0), "Tail2": (-10, 0, 0)})
wind = P(HUNCH, {"Hips": (20, 0, 0), "Neck": (-30, 0, 0), "Head": (-10, 0, 0), "UpperArm.S": (-10, 0, 10), "Jaw": (8, 0, 0)})
action("Roar", [(1, base), (8, wind, R(0, -0.15)), (14, roar), (40, P(roar, {"Head": (0, 0, 6)})), (48, roar), (60, base)])

rear = P(HUNCH, {"Neck": (-40, 0, 0), "Head": (-25, 0, 0), "Jaw": (30, 0, 0), "Chest": (-10, 0, 0)})
thrust = P(HUNCH, {"Neck": (10, 0, 0), "Head": (5, 0, 0), "Jaw": (40, 0, 0), "Chest": (8, 0, 0)})
action("Spit", [(1, base), (12, rear), (16, thrust), (24, thrust), (30, base)])

# Swim (loop): body flat just under the surface, head and spikes above, tail sculling
swimb = {"Hips": (72, 0, 0), "Spine": (8, 0, 0), "Neck": (-62, 0, 0), "Head": (-14, 0, 0),
         "UpperArm.S": (45, 0, 18), "Forearm.S": (-30, 0, 0), "Thigh.S": (72, 0, 0), "Shin.S": (30, 0, 0)}
def swim_pose(ph):
    return add(P(swimb), tail_wave(ph, 22), {"Hips": (0, 0, 5 * S(ph)), "Neck": (0, 0, -4 * S(ph)),
               "UpperArm.L": (10 * S(ph), 0, 0), "UpperArm.R": (-10 * S(ph), 0, 0)})
cycle("Swim", 40, swim_pose, lambda ph: R(0.0, -1.55 + 0.05 * S(2 * ph)))

# Climb onto the raft (2 s): starts under water behind the raft edge, bursts up, claws slam on the deck,
# hauls the chest up, brings one knee onto the deck, then steps up and shakes off the water.
sub = P({"Hips": (70, 0, 0), "Neck": (-50, 0, 0), "UpperArm.S": (-150, 0, 12), "Forearm.S": (-15, 0, 0),
         "Thigh.S": (50, 0, 0), "Shin.S": (40, 0, 0), "Jaw": (10, 0, 0)})
burst = P({"Hips": (45, 0, 0), "Spine": (-6, 0, 0), "Neck": (-35, 0, 0), "Jaw": (30, 0, 0), "UpperArm.S": (-140, 0, 22),
           "Forearm.S": (-20, 0, 0), "Thigh.S": (20, 0, 0), "Shin.S": (30, 0, 0), "Tail1": (-20, 0, 0)})
slam = P({"Hips": (55, 0, 0), "Spine": (18, 0, 0), "Neck": (-30, 0, 0), "Jaw": (18, 0, 0), "UpperArm.S": (-78, 0, 18),
          "Forearm.S": (-18, 0, 0), "Hand.S": (25, 0, 0), "Thigh.S": (30, 0, 0), "Shin.S": (40, 0, 0)})
haul = P({"Hips": (62, 0, 0), "Spine": (20, 0, 0), "Chest": (8, 0, 0), "Neck": (-35, 0, 0), "UpperArm.S": (-35, 0, 15),
          "Forearm.S": (-90, 0, 0), "Hand.S": (30, 0, 0), "Thigh.L": (-75, 0, 0), "Shin.L": (85, 0, 0),
          "Thigh.R": (25, 0, 0), "Shin.R": (30, 0, 0)})
knee = P({"Hips": (45, 0, 0), "Spine": (12, 0, 0), "Neck": (-28, 0, 0), "UpperArm.S": (5, 0, 12), "Forearm.S": (-40, 0, 0),
          "Thigh.L": (-60, 0, 0), "Shin.L": (100, 0, 0), "Foot.L": (-30, 0, 0), "Thigh.R": (-10, 0, 0), "Shin.R": (60, 0, 0)})
step = P(HUNCH, {"Hips": (28, 0, 0), "Thigh.R": (-55, 0, 0), "Shin.R": (55, 0, 0), "Thigh.L": (-15, 0, 0),
                 "Shin.L": (35, 0, 0), "UpperArm.S": (-20, 0, 8), "Neck": (-18, 0, 0)})
shake1 = P(HUNCH, {"Neck": (-14, 0, 18), "Head": (0, 0, 14), "Chest": (0, 0, -6), "Tail3": (0, 0, -16), "Jaw": (12, 0, 0)})
shake2 = P(HUNCH, {"Neck": (-14, 0, -18), "Head": (0, 0, -14), "Chest": (0, 0, 6), "Tail3": (0, 0, 16), "Jaw": (12, 0, 0)})
action("Climb", [(1, sub, R(-1.9, -3.4)), (8, burst, R(-1.6, -1.3)), (13, slam, R(-1.35, -1.05)),
                 (17, slam, R(-1.3, -1.15)), (25, haul, R(-0.95, -0.45)), (32, knee, R(-0.55, -0.05)),
                 (40, step, R(-0.15, 0.05)), (46, base, R()), (50, shake1, R()), (54, shake2, R()),
                 (58, shake1, R()), (64, base, R())])

# Dive: crouch, spring forward and up, arch over head-first into the water (forward travel done by the clip)
dpre = P(HUNCH, {"Hips": (35, 0, 0), "Thigh.S": (-45, 0, 0), "Shin.S": (60, 0, 0), "UpperArm.S": (20, 0, -10), "Neck": (-30, 0, 0)})
dair = P({"Hips": (80, 0, 0), "Spine": (10, 0, 0), "Neck": (-20, 0, 0), "UpperArm.S": (-160, 0, 8), "Forearm.S": (-5, 0, 0),
          "Thigh.S": (50, 0, 0), "Shin.S": (10, 0, 0), "Tail1": (-15, 0, 0), "Tail2": (-10, 0, 0)})
dsub = P(dair, {"Hips": (40, 0, 0), "Neck": (10, 0, 0)})
action("Dive", [(1, base, R()), (8, dpre, R(-0.2, -0.4)), (15, dair, R(1.2, 0.7)), (22, dsub, R(2.6, -1.0)),
                (30, dsub, R(3.6, -3.6))])

hit = P(HUNCH, {"Spine": (-12, 0, 0), "Chest": (-10, 0, 0), "Neck": (-15, 0, 0), "Jaw": (20, 0, 0), "Tail2": (0, 0, 10)})
action("Hit", [(1, base), (4, hit, R(-0.15, 0)), (14, base)])
death = P({"Hips": (-20, 0, 0), "Spine": (-15, 0, 0), "Neck": (-30, 0, 0), "Jaw": (35, 0, 0), "UpperArm.S": (-20, 0, 50),
           "Thigh.S": (-60, 0, 0), "Shin.S": (90, 0, 0)})
fallen = P({"Root": (-80, 0, 0), "Neck": (-10, 0, 0), "Jaw": (25, 0, 0), "UpperArm.S": (-10, 0, 80), "Thigh.S": (-20, 0, 0)})
action("Death", [(1, base), (12, death, R(0, -0.3)), (30, fallen, R(-1.0, 0.5)), (48, fallen, R(-1.0, 0.5))])

# unmute so exporter sees all NLA actions
for t in rig.animation_data.nla_tracks:
    t.mute = False

bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS",
                          export_apply=False, export_yup=True)
print("exported", OUT)
