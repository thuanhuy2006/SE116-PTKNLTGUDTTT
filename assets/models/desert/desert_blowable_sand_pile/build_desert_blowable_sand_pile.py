import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

try:
    import bpy
    import bmesh
    from mathutils import Euler, Matrix, Vector
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    import numpy as np
    from PIL import Image
    HAS_PIL = True
except ImportError:
    HAS_PIL = False


def generate_textures() -> None:
    if not HAS_PIL:
        raise RuntimeError("Pillow + numpy required")
    rng = np.random.default_rng(419)

    # 1. tex_sand_dune.png (512x512) - dry matte fine-grain desert sand with wind ripples & mineral specks
    w, h = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    ripples = (
        np.sin(v * 64.0 + np.sin(u * 14.0) * 2.2) * 0.075
        + np.cos(v * 32.0 - u * 10.0) * 0.04
    )
    fine_grain = rng.normal(0.0, 0.045, (h, w)).astype(np.float32)
    coarse_var = (np.sin(u * 9.0) * np.cos(v * 7.0)) * 0.05
    val = np.clip(1.0 + ripples + fine_grain + coarse_var, 0.65, 1.28)

    r = np.clip(226.0 * val, 0, 255)
    g = np.clip(178.0 * val, 0, 255)
    b = np.clip(104.0 * val, 0, 255)
    # Tiny dark quartz/mineral specks scattered like real sand
    specks = rng.random((h, w)) > 0.988
    r[specks] *= 0.72
    g[specks] *= 0.70
    b[specks] *= 0.66
    Image.fromarray(np.stack([r, g, b], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_sand_dune.png")
    )

    # 2. tex_sand_stream.png (256x256) - directional wind-streaked sand dust & gust clouds
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    streak = np.sin(u * 26.0 + np.sin(v * 8.0)) * 0.08 + np.sin(u * 52.0) * 0.04
    dust_grain = rng.normal(0.0, 0.035, (h, w)).astype(np.float32)
    dl = np.clip(1.02 + streak + dust_grain, 0.72, 1.24)
    dr = np.clip(234.0 * dl, 0, 255)
    dg = np.clip(192.0 * dl, 0, 255)
    db = np.clip(126.0 * dl, 0, 255)
    Image.fromarray(np.stack([dr, dg, db], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_sand_stream.png")
    )

    # 3. tex_desert_rock.png (256x256) - matte stratified desert sandstone cobbles
    w, h = 256, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    strata = np.sin(yy * 0.16 + np.sin(xx * 0.08) * 1.8) * 0.09 + rng.normal(0.0, 0.045, (h, w))
    rl = np.clip(0.92 + strata, 0.52, 1.22)
    rr = np.clip(148.0 * rl, 0, 255)
    rg = np.clip(110.0 * rl, 0, 255)
    rb = np.clip(76.0 * rl, 0, 255)
    Image.fromarray(np.stack([rr, rg, rb], axis=-1).astype(np.uint8), "RGB").save(
        os.path.join(HERE, "tex_desert_rock.png")
    )


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_matte_mat(name: str, tex_path: str, roughness: float = 1.0, spec: float = 0.04):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tex_path)
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def bind_to_bone(obj, bone_name: str, arm_obj) -> None:
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add([v.index for v in obj.data.vertices], 1.0, "REPLACE")
    arm_mod = obj.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = arm_obj


def uv_top_continuous(bm, scale: float = 0.48) -> None:
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for lp in f.loops:
            v = lp.vert.co
            lp[uv].uv = (v.x * scale + 0.5, v.y * scale + 0.5)


def build_dune_layered(col, mat_sand, arm_obj):
    """Build organic crescent-ridge dune lofted cleanly onto sinuous spine (zero stair-steps, zero umbrella spokes!)."""
    bm = bmesh.new()
    # Map (u in [-1..1] along spine, v in [0..1] from outer ground skirt u/v to sinuous crest line)
    # Using a capsule/crescent parameterization: spine ends at u=+-0.68, surrounded smoothly at v=0..1!
    n_loop = 36
    n_tiers = 11
    spine_half = 0.56
    rings = []

    def perimeter_point(theta: float, t: float):
        """t=1.0 -> outer scalloped ground perimeter at z=0; t=0.0 -> sinuous crescent crest line."""
        ct, st = math.cos(theta), math.sin(theta)
        # Spine anchor point X along crest [-spine_half .. +spine_half]
        sx = ct * spine_half
        sy = 0.12 - 0.18 * (sx * sx) + 0.06 * math.sin(sx * 2.5)
        # Organic scalloped radial reach from spine outward (st < 0 windward broader, st > 0 leeward steeper)
        lobe = 1.0 + 0.09 * math.sin(theta * 3.0 + 0.7) + 0.05 * math.cos(theta * 5.0 - 0.4)
        rx_out = 0.48 * lobe  # extra reach beyond spine tips -> total width ~ (0.56 + 0.48)*2 = ~2.0m
        ry_out = (0.98 if st < 0.0 else 0.68) * lobe
        x = sx + ct * rx_out * t
        y = sy + st * ry_out * t
        return x, y

    for ti in range(n_tiers):
        t = 1.0 - ti / float(n_tiers - 1)  # 1.0 at ground perimeter -> 0.0 on crest ridge
        if ti == n_tiers - 1:
            break
        ring = []
        for ai in range(n_loop):
            theta = (2.0 * math.pi * ai) / n_loop
            x, y = perimeter_point(theta, t)
            if ti == 0:
                z = 0.0
            else:
                # Smooth natural cross-slope profile + subtle 3D wind ripples perpendicular to wind (+Y)
                s_env = (1.0 - t ** 1.65) ** 1.15
                end_taper = math.sqrt(max(0.08, 1.0 - (x / 1.08) ** 2))
                h = 1.32 * s_env * end_taper
                if math.sin(theta) < 0.0:
                    # 3D wind ripples on windward slope
                    h += 0.025 * math.sin(y * 22.0 + math.sin(x * 4.5) * 1.1) * math.sin(math.pi * t)
                else:
                    # Subtle leeward sand slip chutes
                    h -= 0.020 * abs(math.sin(x * 8.0 + y * 3.5)) * math.sin(math.pi * t)
                z = max(0.0, h)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    # Collapse final ring cleanly onto sinuous 1D crescent ridge spine (upper half n_loop/2+1 points stitched!)
    half = n_loop // 2
    spine_verts = []
    for k in range(half + 1):
        theta = (math.pi * k) / half  # pi..0 -> wait: ai=0..half goes 0..pi
        sx, sy = perimeter_point(theta, 0.0)
        end_taper = math.sqrt(max(0.12, 1.0 - (sx / 1.08) ** 2))
        sz = 1.32 * end_taper
        spine_verts.append(bm.verts.new((sx, sy, sz)))

    for ri in range(len(rings) - 1):
        r_a = rings[ri]
        r_b = rings[ri + 1]
        for ai in range(n_loop):
            aj = (ai + 1) % n_loop
            bm.faces.new([r_a[ai], r_a[aj], r_b[aj], r_b[ai]])

    # Stitch innermost ring (rings[-1]) cleanly onto the sinuous ridge spine (zero pinch, zero single pole!)
    top_r = rings[-1]
    for k in range(half):
        # Upper arc: ai = k -> k+1 matches spine[k] -> spine[k+1]
        bm.faces.new([top_r[k], top_r[k + 1], spine_verts[k + 1], spine_verts[k]])
        # Lower arc: ai = (n_loop - k) -> (n_loop - k - 1) also aligns with spine[k] -> spine[k+1]
        a0 = (n_loop - k) % n_loop
        a1 = n_loop - k - 1
        bm.faces.new([top_r[a1], top_r[a0], spine_verts[k], spine_verts[k + 1]])

    # Close bottom perimeter flat at Z = 0
    bot_c = bm.verts.new((0.0, -0.05, 0.0))
    outer_r = rings[0]
    for ai in range(n_loop):
        aj = (ai + 1) % n_loop
        bm.faces.new([outer_r[aj], outer_r[ai], bot_c])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = False
    uv_top_continuous(bm, 0.46)

    mesh = bpy.data.meshes.new("SandDune_mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SandDune", mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat_sand)

    vg_base = obj.vertex_groups.new(name="Dune_Base")
    vg_mid = obj.vertex_groups.new(name="Dune_Mid")
    vg_crest = obj.vertex_groups.new(name="Dune_Crest")
    for v in mesh.vertices:
        z = v.co.z
        if z < 0.25:
            vg_base.add([v.index], 1.0, "REPLACE")
        elif z < 0.65:
            t = (z - 0.25) / 0.40
            vg_base.add([v.index], 1.0 - t, "REPLACE")
            vg_mid.add([v.index], t, "REPLACE")
        else:
            t = min(1.0, (z - 0.65) / 0.45)
            vg_mid.add([v.index], 1.0 - t, "REPLACE")
            vg_crest.add([v.index], t, "REPLACE")

    arm_mod = obj.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = arm_obj
    return obj


def build_embedded_rocks(col, mat_rock, arm_obj):
    """8 angular sandstone cobbles firmly half-buried along outer scalloped sand skirt."""
    rock_specs = [
        ((-0.94, -0.32, 0.14), (0.36, 0.26, 0.22), (0.2, 0.4, 0.6), 11),
        ((-0.68, -0.74, 0.11), (0.26, 0.20, 0.16), (-0.1, 0.3, 1.4), 12),
        ((0.92, 0.14, 0.14), (0.34, 0.25, 0.20), (0.3, -0.2, 1.1), 13),
        ((0.68, -0.64, 0.11), (0.26, 0.20, 0.16), (0.2, 0.1, 2.3), 14),
        ((-0.10, -0.94, 0.12), (0.32, 0.22, 0.18), (-0.2, 0.2, 0.8), 15),
        ((-0.70, 0.48, 0.12), (0.28, 0.22, 0.18), (0.1, -0.3, 2.0), 16),
        ((0.52, 0.56, 0.11), (0.24, 0.18, 0.15), (-0.2, -0.1, 0.5), 17),
        ((0.10, 0.72, 0.10), (0.22, 0.18, 0.14), (0.15, 0.2, 1.8), 18),
    ]
    for idx, (loc, sc, rot, seed) in enumerate(rock_specs):
        bm = bmesh.new()
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
        for vi, v in enumerate(ret["verts"]):
            j1 = 0.85 + 0.30 * math.sin(v.co.x * 7.0 + seed) * math.cos(v.co.y * 5.0 - seed)
            v.co.x *= sc[0] * j1
            v.co.y *= sc[1] * (0.9 + 0.2 * math.cos(vi + seed))
            v.co.z *= sc[2] * (0.85 + 0.25 * math.sin(vi * 2 + seed))
            # Flatten bottom slightly so rock sits solid in ground
            if v.co.z < -sc[2] * 0.42:
                v.co.z = -sc[2] * 0.42
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = False
        uv_top_continuous(bm, 1.6)
        mesh = bpy.data.meshes.new(f"DesertCobble_{idx}_mesh")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(f"DesertCobble_{idx}", mesh)
        col.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = rot
        obj.data.materials.append(mat_rock)
        bind_to_bone(obj, "Bone_Rocks", arm_obj)


def build_sand_streams(col, mat_stream, arm_obj, stream_configs):
    """Build 10 elongated layered wind-ribbon plumes & billowing dust sheets for cohesive directional gust blow-away."""
    for idx, (bname, head, _, sc, rot_euler) in enumerate(stream_configs):
        bm = bmesh.new()
        # Overlapping flattened & elongated dust puffs forming cohesive wind-swept sand sheets instead of single floating balls
        offsets = [
            ((0.0, 0.0, 0.0), 0.24),
            ((-0.16, 0.14, 0.04), 0.19),
            ((0.16, -0.14, -0.02), 0.18),
            ((0.0, 0.28, 0.05), 0.15),
        ]
        for off, rad in offsets:
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rad, matrix=Matrix.Translation(off))
        for v in bm.verts:
            v.co.x *= sc[0]
            v.co.y *= sc[1]
            v.co.z *= sc[2]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = False
        uv_top_continuous(bm, 1.2)
        mesh = bpy.data.meshes.new(f"SandStream_{idx}_mesh")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(f"SandStream_{idx}", mesh)
        col.objects.link(obj)
        obj.location = head
        obj.rotation_euler = rot_euler
        obj.data.materials.append(mat_stream)
        bind_to_bone(obj, bname, arm_obj)


def animate_blow_away(arm_obj, stream_configs) -> None:
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 36
    bpy.context.scene.render.fps = 24

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    pb = arm_obj.pose.bones

    action = bpy.data.actions.new(name="blow_away")
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = action

    def kf(bone, frame, loc=None, rot=None, scale=None):
        if loc is not None:
            bone.location = Vector(loc)
            bone.keyframe_insert(data_path="location", frame=frame)
        if rot is not None:
            bone.rotation_euler = Euler(rot, "XYZ")
            bone.keyframe_insert(data_path="rotation_euler", frame=frame)
        if scale is not None:
            bone.scale = Vector(scale)
            bone.keyframe_insert(data_path="scale", frame=frame)

    stream_names = [s[0] for s in stream_configs]

    # F1: At rest - dune crisp & tall, dust sheets tucked microscopically inside
    kf(pb["Root"], 1, (0, 0, 0), (0, 0, 0), (1, 1, 1))
    kf(pb["Dune_Base"], 1, (0, 0, 0), (0, 0, 0), (1, 1, 1))
    kf(pb["Dune_Mid"], 1, (0, 0, 0), (0, 0, 0), (1, 1, 1))
    kf(pb["Dune_Crest"], 1, (0, 0, 0), (0, 0, 0), (1, 1, 1))
    kf(pb["Bone_Rocks"], 1, (0, 0, 0), (0, 0, 0), (1, 1, 1))
    for sn in stream_names:
        kf(pb[sn], 1, (0, 0, 0), (0, 0, 0), (0.001, 0.001, 0.001))

    # F6: Wind slams in (+Y direction): Crest bends backward & stretches; lower dust plumes erupt along slope!
    kf(pb["Dune_Base"], 6, (0, 0, 0), (0, 0, 0), (1.06, 0.90, 1.06))
    kf(pb["Dune_Mid"], 6, (0.0, 0.12, 0.0), (0.12, 0.0, 0.0), (1.10, 0.78, 1.10))
    kf(pb["Dune_Crest"], 6, (0.0, 0.28, 0.0), (0.24, 0.0, 0.05), (1.18, 0.62, 1.22))
    kf(pb["Bone_Rocks"], 6, (0.0, 0.02, 0.0), (0.04, 0.04, 0.0), (1, 1, 1))
    for i, sn in enumerate(stream_names):
        drift_x = (i % 3 - 1) * 0.14
        kf(pb[sn], 6, (drift_x, 0.25 + (i % 4) * 0.10, 0.08 + (i % 2) * 0.12), (0.15, 0.1, 0.2), (0.75, 1.15, 0.75))

    # F14: Thick cohesive sandstorm wave! Dune flattens & shears backward (+Y), dense layered sand plumes billow & streak leeward
    kf(pb["Dune_Base"], 14, (0, 0.06, 0), (0.04, 0, 0), (1.28, 0.36, 1.34))
    kf(pb["Dune_Mid"], 14, (0.04, 0.34, 0.0), (0.18, 0.04, -0.06), (1.42, 0.24, 1.52))
    kf(pb["Dune_Crest"], 14, (-0.06, 0.62, 0.0), (0.28, -0.05, 0.10), (1.50, 0.14, 1.65))
    kf(pb["Bone_Rocks"], 14, (0.0, 0.10, -0.01), (0.12, 0.15, 0.08), (0.85, 0.85, 0.85))
    for i, sn in enumerate(stream_names):
        fan_x = (i - 4.5) * 0.17
        rise_z = 0.20 + (i % 4) * 0.16
        push_y = 0.55 + (i % 3) * 0.26
        kf(pb[sn], 14, (fan_x, push_y, rise_z), (0.35 + i * 0.12, 0.35, i * 0.2), (1.55, 2.05, 1.25))

    # F23: Dune swept flat onto ground, stretched sand wave dissipates downwind
    kf(pb["Dune_Base"], 23, (0, 0.18, 0), (0, 0, 0), (1.42, 0.02, 1.50))
    kf(pb["Dune_Mid"], 23, (0.06, 0.65, 0), (0.08, 0, 0), (1.50, 0.015, 1.65))
    kf(pb["Dune_Crest"], 23, (-0.08, 1.05, 0), (0.12, 0, 0), (1.40, 0.01, 1.45))
    kf(pb["Bone_Rocks"], 23, (0.0, 0.25, -0.05), (0.2, 0.2, 0.1), (0.45, 0.45, 0.45))
    for i, sn in enumerate(stream_names):
        fan_x = (i - 4.5) * 0.26
        rise_z = 0.28 + (i % 3) * 0.22
        push_y = 1.25 + (i % 4) * 0.30
        kf(pb[sn], 23, (fan_x, push_y, rise_z), (0.6 + i * 0.2, 0.7, i * 0.4), (0.75, 1.30, 0.55))

    # F36: Completely vanished
    for b in pb:
        kf(b, 36, None, None, (0.0001, 0.0001, 0.0001))

    bpy.ops.object.mode_set(mode="OBJECT")
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = "blow_away"
    strip = track.strips.new("blow_away", 1, action)
    strip.name = "blow_away"
    bpy.context.scene.frame_set(1)


def render_anim_frames(out_dir: str) -> None:
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("AnimWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.66, 0.70, 0.75, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    col = scene.collection
    sun = bpy.data.lights.new("AnimSun", "SUN")
    sun.energy = 3.2
    sun_o = bpy.data.objects.new("AnimSun", sun)
    sun_o.rotation_euler = Euler((math.radians(52), 0.0, math.radians(38)), "XYZ")
    col.objects.link(sun_o)

    cam_d = bpy.data.cameras.new("AnimCam")
    cam_d.lens = 45.0
    cam_o = bpy.data.objects.new("AnimCam", cam_d)
    col.objects.link(cam_o)
    scene.camera = cam_o
    # 3/4 side-leeward view showing both dune collapsing AND sand gusts streaming away!
    loc = Vector((3.0, -2.5, 2.0))
    target = Vector((0.0, 0.35, 0.55))
    cam_o.location = loc
    cam_o.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler("XYZ")

    for fr, fname in [(6, "anim_f06.png"), (14, "anim_f14.png"), (23, "anim_f22.png")]:
        scene.frame_set(fr)
        scene.render.filepath = os.path.join(out_dir, fname)
        bpy.ops.render.render(write_still=True)

    for obj_rm in [sun_o, cam_o]:
        bpy.data.objects.remove(obj_rm, do_unlink=True)
    scene.frame_set(1)


def build_model() -> None:
    tex_dune = os.path.join(HERE, "tex_sand_dune.png")
    tex_stream = os.path.join(HERE, "tex_sand_stream.png")
    tex_rock = os.path.join(HERE, "tex_desert_rock.png")
    if not all(os.path.exists(p) for p in [tex_dune, tex_stream, tex_rock]):
        if HAS_PIL:
            generate_textures()
        else:
            subprocess.check_call(["python", __file__, "--textures"])

    clear_scene()
    col = bpy.context.scene.collection

    mat_sand = make_matte_mat("mat_sand_dune", tex_dune, roughness=1.0, spec=0.04)
    mat_stream = make_matte_mat("mat_sand_stream", tex_stream, roughness=0.95, spec=0.05)
    mat_rock = make_matte_mat("mat_desert_rock", tex_rock, roughness=0.95, spec=0.06)

    arm_data = bpy.data.armatures.new("Armature_SandPile")
    arm_obj = bpy.data.objects.new("SandPile_Rig", arm_data)
    col.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)

    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    b_root = eb.new("Root")
    b_root.head = (0.0, 0.0, 0.0)
    b_root.tail = (0.0, 0.0, 0.25)

    # All 3 dune layer bones originate at Z=0 so vertical scaling (scale Y) collapses smoothly to floor!
    for bname, z1 in [("Dune_Base", 0.45), ("Dune_Mid", 0.90), ("Dune_Crest", 1.32)]:
        bd = eb.new(bname)
        bd.head = (0.0, 0.0, 0.0)
        bd.tail = (0.0, 0.0, z1)
        bd.parent = b_root

    # 10 overlapping sand stream gusts positioned through core & shoulders of dune
    stream_configs = [
        ("Stream_0", (-0.55, -0.15, 0.42), (-0.55, 0.25, 0.52), (0.85, 1.55, 0.65), (0.1, 0.1, 0.2)),
        ("Stream_1", (-0.28, -0.22, 0.65), (-0.28, 0.25, 0.75), (0.95, 1.75, 0.72), (0.05, -0.1, 0.05)),
        ("Stream_2", (0.00, -0.10, 0.85), (0.00, 0.40, 0.95), (1.05, 1.90, 0.78), (0.0, 0.0, 0.0)),
        ("Stream_3", (0.28, -0.20, 0.65), (0.28, 0.25, 0.75), (0.95, 1.75, 0.72), (-0.05, 0.1, -0.05)),
        ("Stream_4", (0.55, -0.12, 0.42), (0.55, 0.28, 0.52), (0.85, 1.55, 0.65), (0.1, -0.1, -0.2)),
        ("Stream_5", (-0.40, 0.15, 0.35), (-0.42, 0.55, 0.48), (0.90, 1.65, 0.60), (-0.08, 0.15, 0.15)),
        ("Stream_6", (-0.12, 0.18, 0.55), (-0.12, 0.62, 0.68), (1.00, 1.85, 0.68), (0.05, 0.08, 0.08)),
        ("Stream_7", (0.15, 0.18, 0.55), (0.15, 0.62, 0.68), (1.00, 1.85, 0.68), (0.05, -0.08, -0.08)),
        ("Stream_8", (0.42, 0.12, 0.35), (0.44, 0.52, 0.48), (0.90, 1.65, 0.60), (-0.08, -0.15, -0.15)),
        ("Stream_9", (0.00, -0.45, 0.32), (0.00, 0.05, 0.45), (1.10, 1.50, 0.58), (0.0, 0.0, 0.0)),
    ]
    for sname, head, tail, _, _ in stream_configs:
        bs = eb.new(sname)
        bs.head = head
        bs.tail = tail
        bs.parent = b_root

    b_rock = eb.new("Bone_Rocks")
    b_rock.head = (0.0, -0.2, 0.10)
    b_rock.tail = (0.0, 0.0, 0.25)
    b_rock.parent = b_root
    bpy.ops.object.mode_set(mode="OBJECT")

    build_dune_layered(col, mat_sand, arm_obj)
    build_sand_streams(col, mat_stream, arm_obj, stream_configs)
    build_embedded_rocks(col, mat_rock, arm_obj)
    animate_blow_away(arm_obj, stream_configs)

    if "--render-anim" in sys.argv:
        idx = sys.argv.index("--render-anim")
        if idx + 1 < len(sys.argv):
            render_anim_frames(sys.argv[idx + 1])

    blend_path = os.path.join(HERE, "desert_blowable_sand_pile.blend")
    glb_path = os.path.join(HERE, "desert_blowable_sand_pile.glb")
    bpy.context.scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_animations=True,
        export_nla_strips=True,
    )
    print("DONE desert_blowable_sand_pile")


if __name__ == "__main__":
    if "--textures" in sys.argv:
        generate_textures()
    elif HAS_BPY:
        build_model()
    else:
        generate_textures()
