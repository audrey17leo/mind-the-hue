"""Low-poly paper pigeon for Mind the Hue, papered with the Higgsfield watercolour pieces.

Front faces -Y in Blender (+Z in Godot). About 0.6 m nose to tail, a bit bigger than life
so it reads from the game camera. Every face gets its own spot on the atlas (left and right
sides have separate copies), so painting one side never paints the other.

python3 build_pigeon.py out.glb atlas.png rects.json
"""
import bpy, bmesh, sys, math, json
from mathutils import Vector, Matrix

out, atlas_path, rects_path = sys.argv[-3:]
R = json.load(open(rects_path))
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")
tag = {}                      # face -> group name

def face(vs, group):
    f = bm.faces.new(vs); tag[f] = group; return f

# ------------------------------------------------ body: a hexagonal lathe along Y, faceted like folded card
ys = [-0.215, -0.16, -0.06, 0.06, 0.17, 0.26]
rs = [0.32, 0.84, 1.0, 0.93, 0.64, 0.3]
zo = [0.0, -0.006, 0.0, 0.012, 0.036, 0.062]
RX, RZ, ZC, NSIDE = 0.115, 0.13, 0.25, 6
rings = []
for y, r, z0 in zip(ys, rs, zo):
    ring = []
    for j in range(NSIDE):
        a = j * 2 * math.pi / NSIDE
        ring.append(bm.verts.new((RX * r * math.cos(a), y, ZC + z0 + RZ * r * math.sin(a))))
    rings.append(ring)
for i in range(len(rings) - 1):
    for j in range(NSIDE):
        j2 = (j + 1) % NSIDE
        face((rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j]), "body")
front = bm.verts.new((0, -0.245, ZC + 0.005)); back = bm.verts.new((0, 0.29, ZC + 0.072))
for j in range(NSIDE):
    j2 = (j + 1) % NSIDE
    face((rings[0][j2], rings[0][j], front), "body")
    face((rings[-1][j], rings[-1][j2], back), "body")

# ------------------------------------------------ neck: a short tilted hexagonal collar
def collar(p0, p1, r0, r1, n, group):
    p0, p1 = Vector(p0), Vector(p1); axis = (p1 - p0).normalized()
    side = axis.cross(Vector((1, 0, 0))).normalized(); up2 = axis.cross(side)
    a = [bm.verts.new(p0 + (Vector((1, 0, 0)) * math.cos(t) + side * math.sin(t)) * r0) for t in [k * 2 * math.pi / n for k in range(n)]]
    b = [bm.verts.new(p1 + (Vector((1, 0, 0)) * math.cos(t) + side * math.sin(t)) * r1) for t in [k * 2 * math.pi / n for k in range(n)]]
    for k in range(n):
        k2 = (k + 1) % n
        face((a[k], a[k2], b[k2], b[k]), group)
    return a, b

NECK0, NECK1 = Vector((0, -0.15, 0.325)), Vector((0, -0.195, 0.41))
collar(NECK0, NECK1, 0.078, 0.056, 6, "neck")

# ------------------------------------------------ head: a low icosphere, a touch narrow
HC = Vector((0, -0.208, 0.445))
res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.074)
for v in res["verts"]:
    v.co.x *= 0.82; v.co.y *= 1.08
    v.co += HC
for f in {f for v in res["verts"] for f in v.link_faces}: tag[f] = "head"

# ------------------------------------------------ beak: a little four-sided pyramid
bz, by = 0.432, -0.27
b4 = [bm.verts.new((sx * 0.016, by, bz + sz * 0.011)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
tip = bm.verts.new((0, -0.335, 0.426))
for k in range(4):
    face((b4[k], b4[(k + 1) % 4], tip), "beak")
face(list(reversed(b4)), "beak")

# ------------------------------------------------ flat paper cards: wings, tail, eyes, feet, feathers
cards = []                  # (face, slot, [uv per vertex])

def card(corners, slot, uvs):
    vs = [bm.verts.new(c) for c in corners]
    f = bm.faces.new(vs); tag[f] = "card"; cards.append((f, slot, uvs)); return f

def wing(sx, slot, shoulder_u):
    # shoulder at the front, creased once so the tip tucks in over the tail
    L0, L1, L2 = -0.125, 0.105, 0.39
    top = [0.372, 0.358, 0.318]; h = [0.165, 0.15, 0.12]
    xo = [0.112, 0.108, 0.062]; tilt = 0.035
    us = [0.0, 0.45, 1.0]
    if shoulder_u == 1.0: us = [1.0, 0.55, 0.0]
    pts = []
    for y, t, hh, x, u in zip((L0, L1, L2), top, h, xo, us):
        pts.append(((sx * x, y, t), (sx * (x + tilt), y, t - hh), u))
    for k in range(2):
        (a_t, a_b, ua), (b_t, b_b, ub) = pts[k], pts[k + 1]
        verts = [a_b, b_b, b_t, a_t] if sx > 0 else [b_b, a_b, a_t, b_t]
        uvs = [(ua, 0), (ub, 0), (ub, 1), (ua, 1)] if sx > 0 else [(ub, 0), (ua, 0), (ua, 1), (ub, 1)]
        card(verts, slot, uvs)

wing(1, "wing_L", 0.0)      # bird's left (+X): sheet wing with the shoulder on the left
wing(-1, "wing_R", 1.0)     # bird's right (-X): sheet wing with the shoulder on the right

# tail fans back and a little down; the narrow top of the painting sits against the body
card([(-0.12, 0.52, 0.228), (0.12, 0.52, 0.228), (0.12, 0.225, 0.312), (-0.12, 0.225, 0.312)], "tail",
     [(0, 0), (1, 0), (1, 1), (0, 1)])

# eyes on each side of the head
for sx, slot in ((1, "eye_L"), (-1, "eye_R")):
    x, y0, y1, z0, z1 = sx * 0.061, -0.243, -0.213, 0.44, 0.47
    if sx > 0:
        card([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], slot, [(0, 0), (1, 0), (1, 1), (0, 1)])
    else:
        card([(x, y1, z0), (x, y0, z0), (x, y0, z1), (x, y1, z1)], slot, [(0, 0), (1, 0), (1, 1), (0, 1)])

# feet flat on the ground, toes forward
for sx, slot in ((1, "foot_L"), (-1, "foot_R")):
    cx = sx * 0.045
    card([(cx - 0.045, -0.085, 0.004), (cx + 0.045, -0.085, 0.004), (cx + 0.045, 0.02, 0.004), (cx - 0.045, 0.02, 0.004)], slot,
         [(0, 0), (1, 0), (1, 1), (0, 1)])

# legs: thin four-sided struts from the feet up into the belly
for sx in (1, -1):
    a, b = collar((sx * 0.045, 0.0, 0.0), (sx * 0.045, 0.01, 0.16), 0.009, 0.007, 4, "leg")

# three loose feathers laid along the back, like layered paper
for k, (x, y, z, ang) in enumerate(((0.025, 0.0, 0.392, 0.14), (-0.03, 0.08, 0.384, -0.12), (0.01, 0.16, 0.37, 0.05))):
    w, L = 0.042, 0.17
    c = Vector((x, y, z)); fwd = Vector((math.sin(ang), math.cos(ang), -0.12)).normalized(); side = Vector((math.cos(ang), -math.sin(ang), 0))
    q = [c - fwd * L / 2 - side * w, c - fwd * L / 2 + side * w, c + fwd * L / 2 + side * w, c + fwd * L / 2 - side * w]
    card([tuple(v) for v in q], f"feather_{k}", [(0, 0), (1, 0), (1, 1), (0, 1)])

# ------------------------------------------------ UVs
bm.normal_update()
groups = {}
for f in bm.faces:
    g = tag.get(f)
    if g in ("body", "head"):
        n = f.normal
        if g == "body":
            if abs(n.x) > 0.55: slot = "body_L" if n.x > 0 else "body_R"
            elif n.z > 0.5: slot = "body_top"
            elif n.z < -0.5: slot = "belly"
            elif n.y < -0.4: slot = "breast"
            else: slot = "body_top"
        else:
            slot = ("head_L" if n.x > 0 else "head_R") if abs(n.x) > 0.45 else "head_top"
        groups.setdefault(slot, []).append(f)
    elif g in ("neck", "leg", "beak"):
        groups.setdefault({"neck": "neck", "leg": "leg", "beak": "beak"}[g], []).append(f)

def proj(slot, co):
    # which two coordinates each slot is painted from, and which way round
    if slot == "body_L": return (co.y, co.z)
    if slot == "body_R": return (-co.y, co.z)
    if slot == "head_L": return (co.y, co.z)          # painting's beak (left) to the front
    if slot == "head_R": return (-co.y, co.z)         # painting's beak (right) to the front
    if slot in ("body_top", "belly", "head_top"): return (co.x, co.y)
    if slot == "breast": return (co.x, co.z)
    if slot == "beak": return (-co.y, co.z)
    if slot == "leg": return (co.x + co.y, co.z)
    return (co.x, co.z)

INSET = {"body_L": 0.1, "body_R": 0.1, "head_L": 0.12, "head_R": 0.12, "breast": 0.12, "belly": 0.12, "beak": 0.15}
for slot, fs in groups.items():
    u0, v0, u1, v1 = R[slot]; ins = INSET.get(slot, 0.04)
    if slot == "neck":
        ax = (NECK1 - NECK0).normalized()
        for f in fs:
            cang = None
            for l in f.loops:
                d = l.vert.co - NECK0
                ang = math.atan2(d.dot(Vector((1, 0, 0)).cross(ax)), d.x)
                if cang is None: cang = ang
                while ang - cang > math.pi: ang -= 2 * math.pi
                while cang - ang > math.pi: ang += 2 * math.pi
                s = (ang + math.pi) / (2 * math.pi); t = d.dot(ax) / (NECK1 - NECK0).length
                s = min(max(s, 0.0), 1.0)
                l[uvl].uv = (u0 + (u1 - u0) * (0.04 + 0.92 * s), v0 + (v1 - v0) * (0.08 + 0.84 * t))
        continue
    pts = [proj(slot, l.vert.co) for f in fs for l in f.loops]
    smin, smax = min(p[0] for p in pts), max(p[0] for p in pts)
    tmin, tmax = min(p[1] for p in pts), max(p[1] for p in pts)
    for f in fs:
        for l in f.loops:
            s, t = proj(slot, l.vert.co)
            s = (s - smin) / max(smax - smin, 1e-6); t = (t - tmin) / max(tmax - tmin, 1e-6)
            l[uvl].uv = (u0 + (u1 - u0) * (ins + (1 - 2 * ins) * s), v0 + (v1 - v0) * (ins + (1 - 2 * ins) * t))
for f, slot, uvs in cards:
    u0, v0, u1, v1 = R[slot]
    for l, (s, t) in zip(f.loops, uvs):
        l[uvl].uv = (u0 + (u1 - u0) * s, v0 + (v1 - v0) * t)

bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts], dist=1e-6)
me = bpy.data.meshes.new("Pigeon"); bm.to_mesh(me); bm.free()
for p in me.polygons: p.use_smooth = False

# ------------------------------------------------ material: the atlas, cut out by its alpha
mat = bpy.data.materials.new("PigeonPaper"); mat.use_nodes = True
nt = mat.node_tree; bsdf = nt.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.92
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = bpy.data.images.load(atlas_path); tex.interpolation = "Linear"
rnd = nt.nodes.new("ShaderNodeMath"); rnd.operation = "ROUND"
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(tex.outputs["Alpha"], rnd.inputs[0]); nt.links.new(rnd.outputs[0], bsdf.inputs["Alpha"])
mat.use_backface_culling = False
if hasattr(mat, "surface_render_method"): mat.surface_render_method = "DITHERED"
me.materials.append(mat)
ob = bpy.data.objects.new("Pigeon", me); scn.collection.objects.link(ob)
print("pigeon faces", len(me.polygons), "verts", len(me.vertices))
bpy.ops.wm.save_as_mainfile(filepath=out.replace(".glb", ".blend"))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
print("wrote", out)
