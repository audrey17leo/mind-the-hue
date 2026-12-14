"""UCL Portico (Wilkins Building) for Mind the Hue, built in Blender and exported to glTF.

Front faces -Y in Blender (+Z in Godot). Units are metres; the Paint Mage is 1 m tall.
Every named object is one paintable part with its own non-overlapping UVs.

python3 build_portico.py out.glb texdir
"""
import bpy, bmesh, sys, math, os
from mathutils import Vector, Matrix

out, texdir = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

# ---------------------------------------------------------------- materials
TEX = {"Stone": ("stone_speckle_a.png", (1.0, 0.98, 0.95), 0.2),
       "StoneWing": ("stone_speckle_b.png", (1.0, 0.98, 0.96), 0.17),
       "Blocks": ("blocks_sand.png", (1.0, 1.0, 1.0), 0.4),
       "Paving": ("blocks_sand.png", (0.86, 0.86, 0.84), 0.34),
       "Grass": ("wash_green.png", (1.0, 1.0, 1.0), 0.2),
       "Leaves": ("wash_green.png", (0.9, 0.95, 0.85), 0.5),
       "Lead": ("stone_speckle_b.png", (0.72, 0.76, 0.8), 0.3),
       "Glass": (None, (0.16, 0.19, 0.24), 0),
       "Iron": (None, (0.12, 0.12, 0.13), 0),
       "Bark": ("stone_speckle_b.png", (0.55, 0.42, 0.32), 1.0),
       "Banner": ("stone_speckle_a.png", (1.0, 1.0, 1.0), 0.1),
       "Feather": ("stone_speckle_b.png", (0.66, 0.64, 0.7), 1.5),
       "StoneBlock": ("stone_atlas.png", (1.0, 1.0, 1.0), -1.0),
       "Grout": ("stone_speckle_b.png", (0.62, 0.58, 0.53), 0.3)}
MATS = {}
for name, (fn, col, scale) in TEX.items():
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.9
    bsdf.inputs["Base Color"].default_value = (*col, 1)
    if fn:
        img = bpy.data.images.load(os.path.join(texdir, fn), check_existing=True)
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
        if scale < 0:                                    # stones: each block picks its painting through the second UV set
            uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.uv_map = "StoneUV"; nt.links.new(uvn.outputs["UV"], tn.inputs["Vector"])
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[7].default_value = (*col, 1)
        nt.links.new(tn.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    m["tri_scale"] = scale
    MATS[name] = m

# ---------------------------------------------------------------- mesh helpers
def new_bm(): return bmesh.new()

def add_box(bm, size, loc, mat=0, rot_z=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=vs)
    if rot_z: bmesh.ops.rotate(bm, cent=Vector(), matrix=Matrix.Rotation(rot_z, 3, "Z"), verts=vs)
    bmesh.ops.translate(bm, vec=Vector(loc), verts=vs)
    for f in {f for v in vs for f in v.link_faces}: f.material_index = mat
    return vs

def add_cyl(bm, r1, r2, h, loc, segs=16, mat=0, flutes=0, flute_depth=0.06):
    r = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs if not flutes else flutes * 2,
                              radius1=r1, radius2=r2, depth=h)
    vs = r["verts"]
    if flutes:
        # every other rim vertex pulled in makes the fluting
        for v in vs:
            ang = math.atan2(v.co.y, v.co.x)
            k = round((ang % (2 * math.pi)) / (math.pi / flutes))
            rad = math.hypot(v.co.x, v.co.y)
            if rad > 1e-4 and k % 2 == 1:
                v.co.x *= 1 - flute_depth; v.co.y *= 1 - flute_depth
    bmesh.ops.translate(bm, vec=Vector(loc) + Vector((0, 0, h / 2)), verts=vs)
    for f in {f for v in vs for f in v.link_faces}: f.material_index = mat
    return vs

def add_sphere(bm, r, loc, mat=0, sub=1, squash=1.0):
    res = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    vs = res["verts"]
    for v in vs: v.co.z *= squash
    bmesh.ops.translate(bm, vec=Vector(loc), verts=vs)
    for f in {f for v in vs for f in v.link_faces}: f.material_index = mat
    return vs

def add_prism(bm, width, height, depth, loc, mat=0):
    """Triangular gable: base along X, apex up, extruded along Y."""
    hw = width / 2; hd = depth / 2; x, y, z = loc
    a = [bm.verts.new((x - hw, y - hd, z)), bm.verts.new((x + hw, y - hd, z)), bm.verts.new((x, y - hd, z + height))]
    b = [bm.verts.new((x - hw, y + hd, z)), bm.verts.new((x + hw, y + hd, z)), bm.verts.new((x, y + hd, z + height))]
    fs = [bm.faces.new((a[0], a[1], a[2])), bm.faces.new((b[2], b[1], b[0])),
          bm.faces.new((a[0], b[0], b[1], a[1])), bm.faces.new((a[1], b[1], b[2], a[2])), bm.faces.new((a[2], b[2], b[0], a[0]))]
    for f in fs: f.material_index = mat
    return a + b

def add_beam(bm, p0, p1, w, h, mat=0):
    """Box from p0 to p1 (in the XZ plane), w deep along Y and h thick."""
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; L = d.length
    vs = add_box(bm, (L, w, h), (0, 0, 0), mat)
    ang = math.atan2(d.z, d.x)
    bmesh.ops.rotate(bm, cent=Vector(), matrix=Matrix.Rotation(-ang, 3, "Y"), verts=vs)
    bmesh.ops.translate(bm, vec=(p0 + p1) / 2, verts=vs)
    return vs

def finish(bm, name, mats, coll=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(MATS[m])
    ob = bpy.data.objects.new(name, me); scn.collection.objects.link(ob)
    # origin at the object's bottom centre, so triplanar textures sit the same way on every part
    cs = [v.co for v in me.vertices]
    c = Vector(((min(v.x for v in cs) + max(v.x for v in cs)) / 2, (min(v.y for v in cs) + max(v.y for v in cs)) / 2, min(v.z for v in cs)))
    me.transform(Matrix.Translation(-c)); ob.location = c
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True)
    if len(me.uv_layers): me.uv_layers.active_index = 0; me.uv_layers[0].active_render = True
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.015, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in me.polygons: p.use_smooth = False
    return ob


import random, json
STONE_RECTS = json.load(open(os.path.join(texdir, "..", "stones", "stone_rects.json"))) if os.path.exists(os.path.join(texdir, "..", "stones", "stone_rects.json")) else json.load(open(os.path.join(texdir, "stone_rects.json")))
RNG = random.Random(7)

def stone_bm():
    bm = bmesh.new()
    bm.loops.layers.uv.new("PaintUV"); bm.loops.layers.uv.new("StoneUV")
    return bm

def add_stone(bm, x0, x1, y0, y1, z0, z1, front_full=False):
    """One painted stone block (no bottom face). Its top shows one whole painted rectangle."""
    uv1 = bm.loops.layers.uv["StoneUV"]
    u0, v0, u1, v1 = STONE_RECTS[RNG.randrange(len(STONE_RECTS))]
    if RNG.random() < 0.5: u0, u1 = u1, u0
    if RNG.random() < 0.5: v0, v1 = v1, v0
    j = lambda: RNG.uniform(-0.004, 0.004)                    # hand-laid unevenness
    b = [bm.verts.new((x, y, z0)) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    t = [bm.verts.new((x, y, z1 + j())) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    faces = [((t[0], t[1], t[2], t[3]), "top"), ((b[0], b[1], t[1], t[0]), "front"), ((b[2], b[3], t[3], t[2]), "back"),
             ((b[1], b[2], t[2], t[1]), "side"), ((b[3], b[0], t[0], t[3]), "side")]
    for vs, kind in faces:
        f = bm.faces.new(vs); f.material_index = 0
        for l in f.loops:
            p = l.vert.co
            if kind == "top" or (kind == "front" and front_full):
                s_ = (p.x - x0) / (x1 - x0); t_ = (p.y - y0) / (y1 - y0) if kind == "top" else (p.z - z0) / (z1 - z0)
                l[uv1].uv = (u0 + (u1 - u0) * s_, v0 + (v1 - v0) * t_)
            else:                                              # sides: a thin band from the stone's own painting
                s_ = (p.x - x0) / (x1 - x0) if kind in ("front", "back") else (p.y - y0) / (y1 - y0)
                t_ = (p.z - z0) / max(z1 - z0, 1e-4)
                l[uv1].uv = (u0 + (u1 - u0) * s_, v0 + (v1 - v0) * 0.25 * t_)

def lay(bm, x0, x1, y0, y1, z0, z1, length=(0.9, 1.45), depth=(0.55, 0.72), gap=0.035, skip=None, front_full=False, rows=None):
    """Stones in staggered rows across a rectangle; rows run along X."""
    y = y0
    while y < y1 - 0.05:
        d = rows if rows else RNG.uniform(*depth)
        ya, yb = y + gap / 2, min(y + d, y1) - gap / 2
        x = x0 - RNG.uniform(0, length[1])                    # stagger the joints row to row
        while x < x1:
            L = RNG.uniform(*length)
            xa, xb = max(x, x0) + gap / 2, min(x + L, x1) - gap / 2
            cx, cy = (xa + xb) / 2, (ya + yb) / 2
            if xb - xa > 0.18 and yb - ya > 0.12 and not (skip and skip(cx, cy)):
                add_stone(bm, xa, xb, ya, yb, z0, z1 + RNG.uniform(-0.004, 0.004), front_full)
            x += L
        y += d

def finish_stones(bm, name, mats):
    ob = finish(bm, name, mats)
    return ob

# ---------------------------------------------------------------- dimensions
H0 = 2.1                    # portico floor height (top of the steps)
NCOL, SP = 10, 1.62         # ten columns across
COLX = [(i - (NCOL - 1) / 2) * SP for i in range(NCOL)]
HALF = COLX[-1] + 0.6       # half width of the portico
HC = 7.2                    # column height, base to abacus
ENT = 1.35                  # entablature height
ZE = H0 + HC                # bottom of entablature
ZC = ZE + ENT               # top of cornice
FRONT = 0.0                 # column centre line
BACK = 4.8                  # back wall of the portico
PED_H = 2.7
BODY_Y = (BACK, 14.0)       # main block behind the portico
WING_X = (HALF + 0.6, 26.0)
WING_Y = (3.6, 14.0)
WING_H = 10.6
DOME_C = (0.0, 8.4)

# ---------------------------------------------------------------- columns (one paintable part each)
def column(name, x, y):
    bm = new_bm()
    add_box(bm, (0.9, 0.9, 0.14), (x, y, H0 + 0.07))                       # plinth
    add_cyl(bm, 0.42, 0.40, 0.12, (x, y, H0 + 0.14), segs=20)                # lower torus
    add_cyl(bm, 0.37, 0.36, 0.1, (x, y, H0 + 0.26), segs=20)                 # upper torus
    shaft_h = HC - 0.36 - 0.95
    add_cyl(bm, 0.34, 0.29, shaft_h, (x, y, H0 + 0.36), flutes=12, flute_depth=0.07)
    zc = H0 + 0.36 + shaft_h
    add_cyl(bm, 0.31, 0.31, 0.06, (x, y, zc), segs=20)                       # necking ring
    add_cyl(bm, 0.30, 0.44, 0.7, (x, y, zc + 0.06), segs=16)                 # bell
    for k in range(8):                                                       # acanthus leaves, two tiers
        a = k * math.pi / 4 + (math.pi / 8 if k % 2 else 0)
        for tier, (rr, zz, hh) in enumerate(((0.33, 0.2, 0.34), (0.39, 0.45, 0.3))):
            vs = add_box(bm, (0.16, 0.07, hh), (0, 0, 0))
            bmesh.ops.rotate(bm, cent=Vector(), matrix=Matrix.Rotation(-0.35, 3, "X"), verts=vs)
            bmesh.ops.rotate(bm, cent=Vector(), matrix=Matrix.Rotation(a + math.pi / 2, 3, "Z"), verts=vs)
            bmesh.ops.translate(bm, vec=Vector((x + rr * math.cos(a), y + rr * math.sin(a), zc + 0.06 + zz)), verts=vs)
    for sx in (-1, 1):                                                       # corner volutes
        for sy in (-1, 1):
            add_sphere(bm, 0.11, (x + sx * 0.38, y + sy * 0.38, zc + 0.68), sub=1)
    add_box(bm, (1.0, 1.0, 0.13), (x, y, zc + 0.82))                         # abacus
    return finish(bm, name, ["Stone"])

for i, x in enumerate(COLX):
    column(f"Column_{i + 1:02d}", x, FRONT)
for side, x in (("L", COLX[0]), ("R", COLX[-1])):                            # return columns down the sides
    column(f"Column_Side{side}", x, 2.4)

# ---------------------------------------------------------------- entablature + pediment
bm = new_bm()
D0, D1 = FRONT - 0.62, BACK + 0.2
add_box(bm, (2 * HALF + 0.1, D1 - D0, 0.5), (0, (D0 + D1) / 2 + 0.05, ZE + 0.25))            # architrave
add_box(bm, (2 * HALF + 0.1, D1 - D0 - 0.08, 0.06), (0, (D0 + D1) / 2 + 0.05, ZE + 0.5))     # fascia line
add_box(bm, (2 * HALF + 0.1, D1 - D0, 0.42), (0, (D0 + D1) / 2 + 0.05, ZE + 0.74))           # frieze
for k in range(int(2 * HALF / 0.32)):                                                      # dentils
    add_box(bm, (0.14, 0.12, 0.14), (-HALF + 0.16 + k * 0.32, D0 - 0.05, ZE + 1.02))
add_box(bm, (2 * HALF + 0.7, D1 - D0 + 0.5, 0.3), (0, (D0 + D1) / 2 - 0.05, ZE + 1.2))      # cornice
finish(bm, "Entablature", ["Stone"])

PW = 2 * HALF + 0.7
bm = new_bm()
add_prism(bm, PW - 0.6, PED_H - 0.35, 0.8, (0, D0 + 0.55, ZC))                             # tympanum, set back
add_prism(bm, PW - 0.2, PED_H - 0.2, D1 - D0, (0, (D0 + D1) / 2 + 0.25, ZC))               # roof mass behind
for sx in (-1, 1):                                                                         # raking cornices
    vs = add_beam(bm, (sx * (PW / 2 + 0.1), 0, ZC + 0.02), (0, 0, ZC + PED_H + 0.05), 0.75, 0.3)
    bmesh.ops.translate(bm, vec=Vector((0, D0 + 0.2, 0)), verts=vs)
add_box(bm, (PW + 0.1, 0.8, 0.22), (0, D0 + 0.2, ZC + 0.08))                               # horizontal cornice
finish(bm, "Pediment", ["Stone"])

# ---------------------------------------------------------------- portico floor, steps, back wall
bm = new_bm()
STEPS, RISE, TREAD = 9, H0 / 9, 0.42
SW = HALF - 1.4
add_box(bm, (2 * HALF + 0.6, BACK - FRONT + 1.6, H0 - 0.07), (0, (FRONT + BACK) / 2 - 0.1, (H0 - 0.07) / 2))  # podium core
for s_ in range(STEPS):                                                                    # step cores, set back under the stones
    add_box(bm, (2 * SW, TREAD * (STEPS - s_) - 0.02, RISE - 0.02), (0, FRONT - 0.7 - (STEPS - s_) * TREAD / 2 + 0.02, RISE * (s_ + 0.5) - 0.01))
finish(bm, "StepsCore", ["Grout"])

bm = new_bm()
for sx in (-1, 1):                                                                         # side cheek blocks
    depth = STEPS * TREAD + 0.7
    add_box(bm, (2 * HALF + 0.6 - 2 * SW, depth, H0 + 0.35), (sx * (SW + (HALF + 0.3 - SW) / 2), FRONT - depth / 2, (H0 + 0.35) / 2))
    add_box(bm, (2 * HALF + 0.8 - 2 * SW, depth + 0.1, 0.12), (sx * (SW + (HALF + 0.3 - SW) / 2), FRONT - depth / 2, H0 + 0.41))
finish(bm, "StepsSides", ["Blocks"])

bm = stone_bm()
for s_ in range(STEPS):                                                                    # each step: a row of painted stones
    yf = FRONT - 0.7 - (STEPS - s_) * TREAD
    lay(bm, -SW, SW, yf, yf + TREAD, RISE * s_, RISE * (s_ + 1), length=(0.8, 1.5), rows=TREAD + 0.035, gap=0.03, front_full=True)
finish_stones(bm, "Steps", ["StoneBlock"])

bm = stone_bm()
lay(bm, -HALF - 0.3, HALF + 0.3, FRONT - 0.7, BACK, H0 - 0.07, H0, length=(1.0, 1.6), depth=(0.7, 0.9))
finish_stones(bm, "PorticoFloor", ["StoneBlock"])

bm = new_bm()
WALL_H = HC + ENT
add_box(bm, (2 * HALF, 0.6, WALL_H), (0, BACK + 0.3, H0 + WALL_H / 2), 0)
for k, x in enumerate((-4.9, 0.0, 4.9)):                                                    # doors with surrounds
    w, h = (2.2, 4.2) if k == 1 else (1.6, 3.4)
    add_box(bm, (w + 0.5, 0.12, h + 0.35), (x, BACK - 0.04, H0 + (h + 0.35) / 2), 0)
    add_box(bm, (w, 0.14, h), (x, BACK - 0.08, H0 + h / 2), 1)
for x in (-6.6, -3.3, 3.3, 6.6):                                                            # upper windows
    add_box(bm, (1.25, 0.1, 1.7), (x, BACK - 0.03, H0 + 5.3), 0)
    add_box(bm, (0.95, 0.12, 1.4), (x, BACK - 0.07, H0 + 5.3), 1)
finish(bm, "PorticoWall", ["Stone", "Glass"])

# ---------------------------------------------------------------- main block behind and the dome
bm = new_bm()
add_box(bm, (2 * HALF + 1.2, BODY_Y[1] - BODY_Y[0], ZC - 0.2), (0, sum(BODY_Y) / 2 + 0.6, (ZC - 0.2) / 2))
add_box(bm, (2 * HALF + 1.5, BODY_Y[1] - BODY_Y[0] + 0.3, 0.3), (0, sum(BODY_Y) / 2 + 0.6, ZC - 0.05))
finish(bm, "MainBlock", ["StoneWing"])

cx, cy = DOME_C
ZD = ZC + 2.3                       # drum base, high enough that the ring of columns clears the pediment
bm = new_bm()
add_cyl(bm, 4.6, 4.5, ZD - (ZC - 0.2) + 0.4, (cx, cy, ZC - 0.2), segs=24)                     # base rising from the roof
add_cyl(bm, 3.5, 3.5, 3.4, (cx, cy, ZD + 0.4), segs=24)                                      # drum core
for k in range(20):                                                                        # ring of columns
    a = k * 2 * math.pi / 20
    px, py = cx + 3.95 * math.cos(a), cy + 3.95 * math.sin(a)
    add_cyl(bm, 0.19, 0.17, 2.9, (px, py, ZD + 0.4), segs=8)
    add_box(bm, (0.42, 0.42, 0.12), (px, py, ZD + 3.36), rot_z=a)
for k in range(10):                                                                        # drum windows
    a = (k + 0.5) * 2 * math.pi / 10
    vs = add_box(bm, (0.7, 0.12, 1.3), (0, 0, 0), 1)
    bmesh.ops.rotate(bm, cent=Vector(), matrix=Matrix.Rotation(a + math.pi / 2, 3, "Z"), verts=vs)
    bmesh.ops.translate(bm, vec=Vector((cx + 3.47 * math.cos(a), cy + 3.47 * math.sin(a), ZD + 1.9)), verts=vs)
add_cyl(bm, 4.35, 4.35, 0.35, (cx, cy, ZD + 3.42), segs=24)                                   # drum cornice
add_cyl(bm, 3.75, 3.6, 0.9, (cx, cy, ZD + 3.77), segs=24)                                     # attic
finish(bm, "DomeDrum", ["Stone", "Glass"])

bm = new_bm()
ZDOME = ZD + 4.6
R = 3.55
rings, segs = 7, 24
verts = []
for i in range(rings + 1):                                                                 # dome shell, slightly raised
    t = i / rings * (math.pi / 2) * 0.93
    rr, zz = R * math.cos(t), R * 0.95 * math.sin(t)
    verts.append([bm.verts.new((cx + rr * math.cos(2 * math.pi * k / segs), cy + rr * math.sin(2 * math.pi * k / segs), ZDOME + zz)) for k in range(segs)])
for i in range(rings):
    for k in range(segs):
        bm.faces.new((verts[i][k], verts[i][(k + 1) % segs], verts[i + 1][(k + 1) % segs], verts[i + 1][k]))
top = bm.faces.new(verts[-1])
for k in range(0, segs, 2):                                                                # ribs
    a = 2 * math.pi * k / segs
    for i in range(rings):
        t0 = i / rings * (math.pi / 2) * 0.93; t1 = (i + 1) / rings * (math.pi / 2) * 0.93
        p0 = Vector((cx + (R + 0.05) * math.cos(t0) * math.cos(a), cy + (R + 0.05) * math.cos(t0) * math.sin(a), ZDOME + R * 0.95 * math.sin(t0)))
        p1 = Vector((cx + (R + 0.05) * math.cos(t1) * math.cos(a), cy + (R + 0.05) * math.cos(t1) * math.sin(a), ZDOME + R * 0.95 * math.sin(t1)))
        d = p1 - p0
        vs = add_box(bm, (0.16, 0.16, d.length + 0.05), (0, 0, 0))
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        bmesh.ops.rotate(bm, cent=Vector(), matrix=q.to_matrix(), verts=vs)
        bmesh.ops.translate(bm, vec=(p0 + p1) / 2, verts=vs)
finish(bm, "Dome", ["Lead"])

bm = new_bm()
ZL = ZDOME + R * 0.95 * math.sin(math.pi / 2 * 0.93) - 0.1
add_cyl(bm, 0.75, 0.75, 0.3, (cx, cy, ZL), segs=12)
for k in range(8):
    a = k * math.pi / 4
    add_cyl(bm, 0.07, 0.07, 1.1, (cx + 0.58 * math.cos(a), cy + 0.58 * math.sin(a), ZL + 0.3), segs=6)
add_cyl(bm, 0.45, 0.45, 1.1, (cx, cy, ZL + 0.3), segs=12, mat=1)
add_cyl(bm, 0.78, 0.78, 0.15, (cx, cy, ZL + 1.4), segs=12)
add_sphere(bm, 0.6, (cx, cy, ZL + 1.55), sub=2, squash=0.8)
add_sphere(bm, 0.16, (cx, cy, ZL + 2.1), sub=1)
add_cyl(bm, 0.035, 0.035, 2.6, (cx, cy, ZL + 2.2), segs=6, mat=2)
finish(bm, "Lantern", ["Stone", "Glass", "Iron"])

# ---------------------------------------------------------------- wings
def wing(name, sx):
    bm = new_bm()
    x0, x1 = WING_X
    xc = sx * (x0 + x1) / 2; L = x1 - x0
    yf, yb = WING_Y
    add_box(bm, (L, yb - yf, 4.0), (xc, (yf + yb) / 2, 2.0), 2)                                # rusticated ground floor
    add_box(bm, (L + 0.1, yb - yf + 0.12, 0.25), (xc, (yf + yb) / 2, 4.1), 0)                  # string course
    add_box(bm, (L, yb - yf, WING_H - 4.2), (xc, (yf + yb) / 2, 4.2 + (WING_H - 4.2) / 2), 0)  # upper floors
    add_box(bm, (L + 0.3, yb - yf + 0.4, 0.4), (xc, (yf + yb) / 2, WING_H + 0.1), 0)           # cornice
    add_box(bm, (L, 0.25, 0.2), (xc, yf + 0.05, WING_H + 0.4), 0)                              # balustrade base
    add_box(bm, (L, 0.3, 0.16), (xc, yf + 0.05, WING_H + 1.12), 0)                             # balustrade rail
    n_bal = int(L / 0.42)
    for k in range(n_bal):
        bx = sx * (x0 + 0.2 + k * L / n_bal)
        add_cyl(bm, 0.09, 0.06, 0.62, (bx, yf + 0.05, WING_H + 0.5), segs=6)
    for k in range(int(L / 2.4)):                                                              # pilasters + windows
        wx = sx * (x0 + 1.2 + k * 2.4)
        add_box(bm, (1.3, 0.12, 2.0), (wx, yf - 0.05, 1.9), 0)          # ground window surround
        add_box(bm, (1.0, 0.14, 1.7), (wx, yf - 0.07, 1.9), 1)
        for zf in (5.6, 8.6):
            add_box(bm, (1.25, 0.12, 2.05), (wx, yf - 0.05, zf), 0)
            add_box(bm, (0.95, 0.14, 1.75), (wx, yf - 0.07, zf), 1)
            add_box(bm, (1.45, 0.25, 0.14), (wx, yf - 0.1, zf + 1.12), 0)   # little window cornice
    finish(bm, name, ["StoneWing", "Glass", "Blocks"])

wing("WingLeft", -1)
wing("WingRight", 1)

# ---------------------------------------------------------------- the quad, laid out like the real one
QY0, QY1 = -28.0, 3.6          # front edge of the quad, wing fronts
FORE = -10.0                   # forecourt ends here, lawns begin
PATH = 3.6                     # half width of the central path
bm = new_bm()
add_box(bm, (64, QY1 - FORE, 0.06), (0, (QY1 + FORE) / 2, -0.03))                 # grout bed under the forecourt
add_box(bm, (2 * PATH, FORE - QY0, 0.06), (0, (FORE + QY0) / 2, -0.03))           # under the central path
add_box(bm, (64, 2.4, 0.06), (0, QY0 - 1.2, -0.03))                               # under the front path
finish(bm, "PavingBed", ["Grout"])
STEP_FOOT = FRONT - STEPS * TREAD - 0.7
under_steps = lambda x, y: abs(x) < HALF + 0.35 and y > STEP_FOOT - 0.02
for name, xa, xb in (("PavingForecourtLeft", -32, 0), ("PavingForecourtRight", 0, 32)):
    bm = stone_bm()
    lay(bm, xa, xb, FORE, QY1, 0.0, 0.06, skip=under_steps)
    finish_stones(bm, name, ["StoneBlock"])
bm = stone_bm()
lay(bm, -PATH, PATH, QY0, FORE, 0.0, 0.06)
finish_stones(bm, "PavingPath", ["StoneBlock"])
bm = stone_bm()
lay(bm, -32, 32, QY0 - 2.4, QY0, 0.0, 0.06)
finish_stones(bm, "PavingFront", ["StoneBlock"])
LW = 32 - PATH
for name, sx in (("LawnLeft", -1), ("LawnRight", 1)):
    bm = new_bm()
    add_box(bm, (LW, FORE - QY0, 0.14), (sx * (PATH + LW / 2), (FORE + QY0) / 2, 0.02))
    finish(bm, name, ["Grass"])
for name, sx in (("HedgeLeft", -1), ("HedgeRight", 1)):
    bm = new_bm()
    for (y0, y1) in ((FORE - 0.4, -17.0), (-19.0, QY0 + 0.4)):                   # along the path, with a gap to walk through
        add_box(bm, (0.7, y0 - y1, 0.75), (sx * (PATH + 0.45), (y0 + y1) / 2, 0.37))
    add_box(bm, (LW - 1.0, 0.7, 0.75), (sx * (PATH + 0.5 + (LW - 1.0) / 2), FORE - 0.45, 0.37))  # along the forecourt
    finish(bm, name, ["Leaves"])

def tree(name, x, y, s):
    bm = new_bm()
    add_cyl(bm, 0.28 * s, 0.18 * s, 3.2 * s, (x, y, 0), segs=7, mat=1)
    for (dx, dy, dz, r) in ((0, 0, 4.6, 2.2), (1.3, 0.4, 3.9, 1.6), (-1.2, -0.3, 4.0, 1.7), (0.3, -1.1, 5.2, 1.5), (-0.4, 1.0, 5.4, 1.4)):
        add_sphere(bm, r * s, (x + dx * s, y + dy * s, dz * s), mat=0, sub=1)
    finish(bm, name, ["Leaves", "Bark"])

for i, (x, y, sc) in enumerate(((21, -13, 1.25), (-22, -13, 1.1), (12, -22, 0.95), (-11, -23, 1.0), (28, -23, 1.15), (-28, -21, 1.2))):
    tree(f"Tree_{i + 1}", x, y, sc)

bm = new_bm()
for x in (-SW - 1.6, SW + 1.6, -13, 13):
    y = FRONT - STEPS * TREAD - 1.8 if abs(x) < 10 else -6.5
    add_cyl(bm, 0.1, 0.08, 3.6, (x, y, 0), segs=6)
    add_box(bm, (0.42, 0.42, 0.55), (x, y, 3.85))
    add_cyl(bm, 0.3, 0.05, 0.3, (x, y, 4.12), segs=6)
for y in (-14.5, -22.5):                                                          # lamps along the path
    for sx in (-1, 1):
        add_cyl(bm, 0.09, 0.07, 3.2, (sx * (PATH - 0.3), y, 0), segs=6)
        add_box(bm, (0.38, 0.38, 0.5), (sx * (PATH - 0.3), y, 3.45))
finish(bm, "Lamps", ["Iron"])

# benches along the path, facing it
for i, (sx, y) in enumerate(((-1, -13.0), (1, -13.0), (-1, -21.0), (1, -21.0))):
    bm = new_bm()
    x = sx * (PATH - 0.55)
    add_box(bm, (0.5, 2.0, 0.1), (x, y, 0.47))                                    # seat
    add_box(bm, (0.08, 2.0, 0.45), (x + sx * 0.24, y, 0.78))                      # back
    for dy in (-0.8, 0.8):
        add_box(bm, (0.46, 0.1, 0.42), (x, y + dy, 0.21), 1)                      # iron legs
    finish(bm, f"Bench_{i + 1}", ["Stone", "Iron"])

# planters with round bushes at the foot of the steps
for name, sx in (("PlanterLeft", -1), ("PlanterRight", 1)):
    bm = new_bm()
    px, py = sx * (SW + 3.4), FRONT - STEPS * TREAD - 3.2
    add_box(bm, (2.4, 1.6, 0.8), (px, py, 0.4), 1)
    add_box(bm, (2.6, 1.8, 0.1), (px, py, 0.85), 1)
    for (dx, dy, r) in ((-0.6, 0, 0.6), (0.55, 0.1, 0.65), (0.0, -0.2, 0.5)):
        add_sphere(bm, r, (px + dx, py + dy, 0.9 + r * 0.6), mat=0, sub=1)
    finish(bm, name, ["Leaves", "Blocks"])

print("objects", len(bpy.data.objects), "tris", sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"))
bpy.ops.wm.save_as_mainfile(filepath=out.replace(".glb", ".blend"))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True)
print("wrote", out)
