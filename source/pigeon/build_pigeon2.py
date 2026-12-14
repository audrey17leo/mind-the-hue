"""Chunky low-poly pigeon in the style of Audrey's reference, with a soft watercolour wash on every colour.

Separate pieces, each its own colour: purple head with a tuft, big white eyes, orange beak and legs,
blue-grey body, white wing patches with grey stripes, tail feathers sticking up.
Front faces -Y in Blender (+Z in Godot). About 0.5 m tall. Origin between the feet.

python3 build_pigeon2.py out.glb wash.png
"""
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

out, wash = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene

def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1.0,)

COLS = {"PigeonHead": "#6c5a8f", "PigeonBody": "#6f93a3", "PigeonBelly": "#86a6b3", "PigeonWing": "#f1f3f6",
        "PigeonStripe": "#8fa9bd", "PigeonTail": "#55788c", "PigeonOrange": "#f0a03c", "PigeonEye": "#f7f7f4",
        "PigeonPupil": "#23232e", "PigeonCere": "#f4f1ec"}
img = bpy.data.images.load(wash)
MATS = {}
for name, hx in COLS.items():
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.85
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"; mix.inputs["Factor"].default_value = 1.0
    mix.inputs[7].default_value = srgb(hx)
    nt.links.new(tn.outputs["Color"], mix.inputs[6]); nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Base Color"].default_value = srgb(hx)
    m["tri_scale"] = 3.0
    MATS[name] = m
ORDER = list(COLS)
bm = bmesh.new()

def mat_i(name): return ORDER.index(name)

def blob(center, radii, segs, rings, mat, rot=None):
    r = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(radii), verts=vs)
    if rot: bmesh.ops.rotate(bm, cent=Vector(), matrix=rot, verts=vs)
    bmesh.ops.translate(bm, vec=Vector(center), verts=vs)
    for f in {f for v in vs for f in v.link_faces}: f.material_index = mat_i(mat)
    return vs

def disc(center, normal, radius, thick, segs, mat):
    r = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=thick)
    vs = r["verts"]
    q = Vector((0, 0, 1)).rotation_difference(Vector(normal).normalized())
    bmesh.ops.rotate(bm, cent=Vector(), matrix=q.to_matrix(), verts=vs)
    bmesh.ops.translate(bm, vec=Vector(center), verts=vs)
    for f in {f for v in vs for f in v.link_faces}: f.material_index = mat_i(mat)
    return vs

def strut(p0, p1, r, segs, mat):
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0
    rr = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r * 0.85, depth=d.length)
    vs = rr["verts"]
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.rotate(bm, cent=Vector(), matrix=q.to_matrix(), verts=vs)
    bmesh.ops.translate(bm, vec=(p0 + p1) / 2, verts=vs)
    for f in {f for v in vs for f in v.link_faces}: f.material_index = mat_i(mat)
    return vs

def wedge(base_c, tip, w, h, mat):
    base_c, tip = Vector(base_c), Vector(tip)
    axis = (tip - base_c).normalized(); side = axis.cross(Vector((0, 0, 1))).normalized(); upv = side.cross(axis).normalized()
    b = [bm.verts.new(base_c + side * sx * w + upv * sz * h) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    t = bm.verts.new(tip)
    fs = [bm.faces.new((b[k], b[(k + 1) % 4], t)) for k in range(4)] + [bm.faces.new(list(reversed(b)))]
    for f in fs: f.material_index = mat_i(mat)

# body: a chubby egg, broad at the chest, tipping up towards the tail
blob((0, 0.03, 0.215), (0.165, 0.2, 0.165), 10, 7, "PigeonBody", Matrix.Rotation(-0.18, 3, "X"))
blob((0, -0.045, 0.17), (0.13, 0.12, 0.12), 8, 6, "PigeonBelly")
# head: big, round, purple, sat forward on the body
blob((0, -0.07, 0.39), (0.125, 0.13, 0.135), 10, 7, "PigeonHead")
for k, (dx, ang) in enumerate(((-0.02, -0.35), (0.0, 0.0), (0.02, 0.35))):          # tuft
    wedge((dx, -0.05 + k * 0.012, 0.505), (dx + math.sin(ang) * 0.02, -0.03 + k * 0.012, 0.565), 0.008, 0.012, "PigeonHead")
# eyes: white discs with dark pupils, set forward on each side of the head
for sx in (1, -1):
    n = Vector((sx * 0.92, -0.38, 0.08)).normalized()
    c = Vector((0, -0.07, 0.40)) + Vector((sx * 0.112, -0.05, 0.0))
    disc(c, n, 0.047, 0.014, 12, "PigeonEye")
    disc(c + n * 0.009 + Vector((0, -0.006, 0.0)), n, 0.024, 0.008, 10, "PigeonPupil")
# beak with the little white cere on top
wedge((0, -0.185, 0.375), (0, -0.255, 0.365), 0.022, 0.016, "PigeonOrange")
blob((0, -0.19, 0.392), (0.02, 0.024, 0.012), 6, 4, "PigeonCere")
# wings: white patches on each side with three grey stripes across the feathers
for sx in (1, -1):
    blob((sx * 0.148, 0.07, 0.215), (0.035, 0.11, 0.075), 8, 5, "PigeonWing", Matrix.Rotation(-0.25, 3, "X"))
    for k in range(3):
        y = 0.085 + k * 0.03
        vs = blob((sx * 0.178, y, 0.205), (0.012, 0.009, 0.06), 6, 3, "PigeonStripe", Matrix.Rotation(-0.25, 3, "X"))
# tail feathers fanning up at the back
for k, dx in enumerate((-0.035, 0.0, 0.035)):
    base = Vector((dx, 0.2, 0.25)); tip = Vector((dx * 2.2, 0.31, 0.37 + (0.02 if k == 1 else 0)))
    blob(((base + tip) / 2), (0.018, 0.075, 0.016), 6, 4, "PigeonTail",
         Vector((0, 1, 0)).rotation_difference((tip - base).normalized()).to_matrix())
# legs and three-toed feet
for sx in (1, -1):
    x = sx * 0.055
    strut((x, 0.0, 0.0), (x, 0.01, 0.1), 0.017, 6, "PigeonOrange")
    for ang in (-0.5, 0.0, 0.5):
        d = Vector((math.sin(ang), -math.cos(ang), 0))
        strut((x, 0.0, 0.012), (x + d.x * 0.065, d.y * 0.065, 0.012), 0.012, 5, "PigeonOrange")
    strut((x, 0.0, 0.012), (x, 0.04, 0.012), 0.01, 5, "PigeonOrange")

bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("Pigeon"); bm.to_mesh(me); bm.free()
for m in ORDER: me.materials.append(MATS[m])
ob = bpy.data.objects.new("Pigeon", me); scn.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.03)
bpy.ops.object.mode_set(mode="OBJECT")
for p in me.polygons: p.use_smooth = False

# ---------------------------------------------------------------- watercolour bake in the Paint Mage's style
# Every wash comes from real paint: density, granulation, hard dried edges and hue drift are all read from
# Audrey's painted green wash photo, projected over the pigeon in 3D and recoloured. Cream paper underneath.
import cv2, numpy as np
N = 2048
src = cv2.imread(wash.replace("wash_grey", "wash_green"))
lab = cv2.cvtColor(src, cv2.COLOR_BGR2LAB).astype(np.float32)
Lr = lab[..., 0]; D = -(Lr - Lr.mean()) / Lr.std()                      # more pigment where the paint is darker
Ds = cv2.GaussianBlur(D, (0, 0), 10); Ds = (Ds - Ds.mean()) / Ds.std()  # the wash shapes, without the grain
G = D - cv2.GaussianBlur(D, (0, 0), 3)                                  # granulation only
H = lab[..., 2] - lab[..., 1]; H = cv2.GaussianBlur(H, (0, 0), 6); H = (H - H.mean()) / H.std()   # real hue drift
TS = src.shape[0]
def tri(field, pos, nrm, scale, off):
    w = np.abs(nrm) ** 4; w = w / w.sum()
    out = 0
    for k, (i, j) in enumerate(((1, 2), (0, 2), (0, 1))):
        u = ((pos[:, i] * scale + off[0] + k * 0.31) * TS).astype(int) % TS
        v = ((pos[:, j] * scale + off[1] + k * 0.17) * TS).astype(int) % TS
        out = out + w[k] * field[v, u]
    return out
def hexrgb(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
PAPER = hexrgb("#f3ece0")                     # the mage's cream
SIENNA = hexrgb("#a8724a")
ZONE = {"PigeonHead": ("#7a5fa6", "#b4639a", 0.92), "PigeonBody": ("#86a3b3", "#5f8f9a", 0.82),
        "PigeonBelly": ("#a9bcc6", "#c4b3c6", 0.6), "PigeonWing": ("#ffffff", "#dfe3e8", 0.2),
        "PigeonStripe": ("#5d7186", "#6e5f86", 0.95), "PigeonTail": ("#4f6f86", "#6a5a92", 0.92),
        "PigeonOrange": ("#ec9a3c", "#e2683f", 0.95), "PigeonEye": ("#ffffff", "#ffffff", 0.0),
        "PigeonPupil": ("#141418", "#141418", 1.0), "PigeonCere": ("#ffffff", "#ffffff", 0.0)}
OFF = {n: (0.13 * k, 0.29 * k) for k, n in enumerate(ZONE)}
img = np.zeros((N, N, 3), np.float32); cover = np.zeros((N, N), np.uint8)
uvl = me.uv_layers.active.data; V = me.vertices
for p in me.polygons:
    li = list(p.loop_indices); nrm = np.array(p.normal[:], np.float32)
    name = ORDER[p.material_index]; c1, c2, amt = ZONE[name]; c1, c2 = hexrgb(c1), hexrgb(c2)
    for t in range(1, len(li) - 1):
        tri_l = [li[0], li[t], li[t + 1]]
        uv = np.array([[uvl[k].uv[0] * N, (1 - uvl[k].uv[1]) * N] for k in tri_l], np.float32)
        P3 = np.array([V[me.loops[k].vertex_index].co[:] for k in tri_l], np.float32)
        x0, y0 = np.maximum(np.floor(uv.min(0)).astype(int) - 2, 0); x1, y1 = np.minimum(np.ceil(uv.max(0)).astype(int) + 2, N)
        if x1 <= x0 or y1 <= y0: continue
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32) + 0.5
        (ax, ay), (bx, by), (cx, cy) = uv
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9: continue
        w0 = ((by - cy) * (xx - cx) + (cx - bx) * (yy - cy)) / den
        w1 = ((cy - ay) * (xx - cx) + (ax - cx) * (yy - cy)) / den
        w2 = 1 - w0 - w1
        e = -0.6 / max(1.0, float(np.abs(den)) ** 0.5)
        inside = (w0 >= e) & (w1 >= e) & (w2 >= e)
        if not inside.any(): continue
        pos = (w0[inside, None] * P3[0] + w1[inside, None] * P3[1] + w2[inside, None] * P3[2])
        if name == "PigeonPupil":
            col = np.tile(hexrgb("#141418"), (len(pos), 1))
        else:
            o = OFF[name]
            ds = tri(Ds, pos, nrm, 1.7, o); g = tri(G, pos, nrm, 1.7, o); hd = tri(H, pos, nrm, 1.7, o)
            mixn = np.clip(0.5 + 0.45 * hd, 0, 1)                        # the paint's own hue drift picks between pigments
            pig = c1 * (1 - mixn[:, None]) + c2 * mixn[:, None]
            if name == "PigeonBody":                                     # iridescent neck sheen just under the head
                neck = np.clip(1 - np.abs(pos[:, 2] - 0.31) / 0.07, 0, 1) * np.clip((-pos[:, 1] + 0.02) / 0.12, 0, 1)
                sheen = hexrgb("#4f9a86") * (1 - mixn[:, None]) + hexrgb("#9a5fa8") * mixn[:, None]
                pig = pig * (1 - 0.8 * neck[:, None]) + sheen * 0.8 * neck[:, None]
            cov = np.minimum(1.0, amt * 1.1) * np.clip(0.74 + 0.2 * ds + 0.05 * g, 0.3, 1.0)
            cov = np.where(g < -1.8, cov * 0.55, cov)                    # white paper sparkling through the tooth
            pig = pig * (1 - 0.07 * g[:, None])                          # pigment settling into the grain
            edge = np.exp(-((ds - 0.75) / 0.09) ** 2) * 0.13 * (amt > 0.3)   # hard edge where a wash dried
            col = (PAPER * (1 - cov[:, None]) + pig * cov[:, None]) * (1 - edge[:, None])
            if name not in ("PigeonEye", "PigeonCere"):                  # sienna stains, like the mage's robe
                st = tri(Ds, pos, nrm, 1.1, (0.61, 0.07))
                st = np.clip((st - 1.0) * 1.8, 0, 1) * np.clip(1.2 - pos[:, 2] / 0.3, 0.25, 1)
                col = col * (1 - 0.4 * st[:, None]) + SIENNA * 0.4 * st[:, None]
        img[y0:y1, x0:x1][inside] = col; cover[y0:y1, x0:x1][inside] = 1
for _ in range(12):                                                         # bleed past island edges so no seams show
    grown = cv2.dilate(img, np.ones((3, 3), np.uint8)); gc = cv2.dilate(cover, np.ones((3, 3), np.uint8))
    img[cover == 0] = grown[cover == 0]; cover = gc
grain = cv2.imread(wash, cv2.IMREAD_GRAYSCALE).astype(np.float32)
grain = cv2.resize(np.tile((grain - grain.mean()) / 255.0, (2, 2)), (N, N))
img = np.clip(img * (1 + 0.22 * grain[..., None]), 0, 1)
tex_path = out.replace(".glb", "_watercolour.png")
cv2.imwrite(tex_path, (img[..., ::-1] * 255).astype(np.uint8))
wimg = bpy.data.images.load(tex_path)
wm = bpy.data.materials.new("PigeonWatercolour"); wm.use_nodes = True
bs = wm.node_tree.nodes["Principled BSDF"]; bs.inputs["Roughness"].default_value = 0.9
tn = wm.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = wimg
wm.node_tree.links.new(tn.outputs["Color"], bs.inputs["Base Color"])
wm["tri_scale"] = 0.0
me.materials.clear(); me.materials.append(wm)
for p in me.polygons: p.material_index = 0
print("baked", tex_path)
print("pigeon faces", len(me.polygons))
bpy.ops.wm.save_as_mainfile(filepath=out.replace(".glb", ".blend"))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
print("wrote", out)
