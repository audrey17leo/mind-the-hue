"""Soft, painterly pigeon in the style of Audrey's tanuki reference.

Rounded smooth forms instead of facets, and a gouache-style paint job baked into one texture:
broad visible brush strokes, a warm painted light and cool shadow, and colours that blend softly
(purple head into an iridescent neck into a blue-grey body, a pale belly, white wings with grey bars).
Front faces -Y in Blender (+Z in Godot). Origin between the feet. About 0.55 m tall.

python3 build_pigeon3.py -- out.glb
"""
import bpy, bmesh, sys, math
import numpy as np, cv2
from mathutils import Vector, Matrix

out = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
bm = bmesh.new()
PIECES = ["Feather", "Wing", "Tail", "Beak", "Cere", "Leg", "Eye", "Shine"]
def pi(n): return PIECES.index(n)

def tag(vs, piece):
    for f in {f for v in vs for f in v.link_faces}: f.material_index = pi(piece)

def blob(center, radii, piece, rot=None, segs=28, rings=18):
    vs = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)["verts"]
    bmesh.ops.scale(bm, vec=Vector(radii), verts=vs)
    if rot: bmesh.ops.rotate(bm, cent=Vector(), matrix=rot, verts=vs)
    bmesh.ops.translate(bm, vec=Vector(center), verts=vs)
    tag(vs, piece); return vs

def rod(p0, p1, r0, r1, piece, segs=10):
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0
    vs = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=d.length)["verts"]
    bmesh.ops.rotate(bm, cent=Vector(), matrix=Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix(), verts=vs)
    bmesh.ops.translate(bm, vec=(p0 + p1) / 2, verts=vs)
    tag(vs, piece); return vs

HEAD_C = Vector((0, -0.07, 0.385)); HEAD_R = (0.118, 0.122, 0.118)
# one soft pear of a body, chest pushed forward, and a round head sat into it
blob((0, 0.02, 0.2), (0.165, 0.195, 0.165), "Feather", Matrix.Rotation(-0.2, 3, "X"), 36, 22)
blob(HEAD_C, HEAD_R, "Feather", None, 30, 20)
for k, (dx, lean) in enumerate(((-0.018, -0.35), (0.0, 0.0), (0.018, 0.35))):    # a soft little tuft
    blob((dx, -0.06 + k * 0.004, 0.505), (0.011, 0.011, 0.03), "Feather", Matrix.Rotation(lean, 3, "Y") @ Matrix.Rotation(0.25, 3, "X"), 10, 8)
# bead eyes with a painted shine, like the tanuki's
for sx in (1, -1):
    n = Vector((sx * 0.66, -0.71, 0.14)).normalized()
    c = HEAD_C + Vector((n.x * HEAD_R[0], n.y * HEAD_R[1], n.z * HEAD_R[2])) * 0.93
    q = Vector((0, 0, 1)).rotation_difference(n).to_matrix()
    blob(c, (0.019, 0.023, 0.011), "Eye", q, 14, 10)
    blob(c + n * 0.008 + Vector((0, 0, 0.008)) + Vector((-sx * 0.004, 0, 0)), (0.0055, 0.0055, 0.003), "Shine", q, 8, 6)
rod((0, -0.18, 0.372), (0, -0.248, 0.358), 0.02, 0.004, "Beak", 12)
blob((0, -0.184, 0.389), (0.017, 0.02, 0.009), "Cere", None, 10, 8)
for sx in (1, -1):                                                                   # wings folded against the body
    blob((sx * 0.146, 0.07, 0.215), (0.042, 0.12, 0.088), "Wing", Matrix.Rotation(-0.28, 3, "X") @ Matrix.Rotation(sx * 0.12, 3, "Z"), 20, 14)
blob((0, 0.235, 0.29), (0.075, 0.105, 0.022), "Tail", Matrix.Rotation(0.65, 3, "X"), 20, 12)    # a fanned tail tipping up
for sx in (1, -1):
    x = sx * 0.055
    rod((x, 0.0, 0.0), (x, 0.012, 0.1), 0.015, 0.018, "Leg", 10)
    for ang in (-0.5, 0.0, 0.5):
        d = Vector((math.sin(ang), -math.cos(ang), 0))
        rod((x, 0.0, 0.01), (x + d.x * 0.06, d.y * 0.06, 0.008), 0.011, 0.007, "Leg", 8)
    rod((x, 0.0, 0.01), (x, 0.035, 0.01), 0.009, 0.006, "Leg", 8)

bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("Pigeon"); bm.to_mesh(me); bm.free()
for p in me.polygons: p.use_smooth = True
ob = bpy.data.objects.new("Pigeon", me); scn.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.012)
bpy.ops.object.mode_set(mode="OBJECT")
print("pigeon tris", sum(len(p.vertices) - 2 for p in me.polygons))

# ---------------------------------------------------------------- gouache stroke fields
def stroke_field(seed, n=2200, size=1024):
    r = np.random.default_rng(seed)
    low = cv2.resize(r.random((6, 6)).astype(np.float32), (size, size), interpolation=cv2.INTER_CUBIC)
    img = np.zeros((size, size), np.float32)
    for _ in range(n):
        x, y = r.uniform(0, size, 2)
        L, W = r.uniform(40, 110), r.uniform(14, 32)
        ang = r.normal(35, 22)
        v = (low[int(y) % size, int(x) % size] - 0.5) * 1.6 + r.normal(0, 0.18)
        for ox in (-size, 0, size):                                  # wrap so the field tiles
            for oy in (-size, 0, size):
                cx, cy = x + ox, y + oy
                if -L < cx < size + L and -L < cy < size + L:
                    cv2.ellipse(img, (int(cx), int(cy)), (int(L / 2), int(W / 2)), ang, 0, 360, float(v), -1, cv2.LINE_AA)
    img = cv2.GaussianBlur(img, (0, 0), 2.2)
    return (img - img.mean()) / (img.std() + 1e-6)
S1, S2 = stroke_field(3), stroke_field(9)
TS = 1024
def tri(field, pos, nrm, scale):
    w = np.abs(nrm) ** 4; w = w / w.sum(1, keepdims=True)
    out = 0
    for k, (i, j) in enumerate(((1, 2), (0, 2), (0, 1))):
        u = ((pos[:, i] * scale + k * 0.37) * TS).astype(int) % TS
        v = ((pos[:, j] * scale + k * 0.21) * TS).astype(int) % TS
        out = out + w[:, k] * field[v, u]
    return out

def hx(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a * (1 - t[:, None]) + b * t[:, None]
BODY, BELLY, HEAD, LILAC = hx("#7f97ab"), hx("#c2bfc4"), hx("#7d68a6"), hx("#a690c4")
TEAL, MAGENTA, WING, BAR, TAIL, TAILTIP = hx("#5d9c90"), hx("#a7679f"), hx("#efe8dc"), hx("#6c7f94"), hx("#62778b"), hx("#465669")
BEAK, CERE, LEG, EYE, SHINE = hx("#df9461"), hx("#f2ebe0"), hx("#e1876b"), hx("#2b2531"), hx("#fbf8f2")
WARM, COOL = hx("#fff1d6"), hx("#5b5f8c")
LIGHT = np.array([0.35, -0.45, 0.82], np.float32); LIGHT /= np.linalg.norm(LIGHT)

def paint(piece, pos, nrm):
    s1 = tri(S1, pos, nrm, 1.5); s2 = tri(S2, pos, nrm, 1.2)
    if piece == "Eye": col = np.tile(EYE, (len(pos), 1))
    elif piece == "Shine": return np.tile(SHINE, (len(pos), 1))
    elif piece == "Beak": col = mix(np.tile(BEAK, (len(pos), 1)), np.tile(hx("#c9705a"), (len(pos), 1)), ss(-0.215, -0.245, pos[:, 1]))
    elif piece == "Cere": col = np.tile(CERE, (len(pos), 1))
    elif piece == "Leg": col = np.tile(LEG, (len(pos), 1))
    elif piece == "Wing":
        col = np.tile(WING, (len(pos), 1))
        yb = pos[:, 1] + 0.012 * s1
        bars = np.maximum(ss(0.085, 0.095, yb) * (1 - ss(0.112, 0.122, yb)), ss(0.135, 0.145, yb) * (1 - ss(0.162, 0.172, yb)))
        col = mix(col, np.tile(BAR, (len(pos), 1)), bars * 0.9)
        col = mix(col, np.tile(BODY, (len(pos), 1)), ss(0.02, -0.03, pos[:, 1] + 0.01 * s2) * 0.6)   # wing root blends into the body
    elif piece == "Tail":
        col = mix(np.tile(TAIL, (len(pos), 1)), np.tile(TAILTIP, (len(pos), 1)), ss(0.27, 0.31, pos[:, 1] + 0.01 * s1))
    else:
        col = np.tile(BODY, (len(pos), 1))
        belly = ss(-0.45, -0.85, nrm[:, 1] + 0.08 * s1) * ss(0.24, 0.1, pos[:, 2])
        col = mix(col, np.tile(BELLY, (len(pos), 1)), belly * 0.7)
        col = mix(col, np.tile(HEAD, (len(pos), 1)), ss(0.47, 0.49, pos[:, 2]))      # tuft
        rel = (pos - np.array(HEAD_C)) / np.array(HEAD_R)
        dh = np.linalg.norm(rel, axis=1) + 0.06 * s1
        col = mix(col, np.tile(HEAD, (len(pos), 1)), ss(1.12, 0.92, dh) * ss(0.3, 0.345, pos[:, 2] + 0.01 * s2))
        col = mix(col, np.tile(LILAC, (len(pos), 1)), ss(0.3, 0.9, rel[:, 2]) * ss(1.1, 0.9, dh) * 0.45)
        neck = ss(0.2, 0.26, pos[:, 2]) * ss(0.36, 0.3, pos[:, 2] - 0.02 * s2) * ss(1.5, 1.05, dh)
        sheen = mix(np.tile(TEAL, (len(pos), 1)), np.tile(MAGENTA, (len(pos), 1)), ss(-0.5, 0.5, s2))
        col = mix(col, sheen, neck * 0.6)
    # painted light: warm where it faces the light, cool violet in the shadow side
    ndl = np.clip(nrm @ LIGHT, -1, 1)
    lit = ss(-0.35, 0.95, ndl + 0.08 * s1)
    col = col * (0.8 + 0.28 * lit[:, None])
    col = mix(col, col * COOL * 1.6, (1 - lit) * 0.22)
    col = mix(col, np.clip(col * WARM * 1.12, 0, 1), lit * ss(0.6, 1.0, ndl) * 0.5)
    col = col * (1 + 0.035 * s2[:, None]) + 0.012 * s1[:, None]                       # brush-to-brush value shifts
    return np.clip(col, 0, 1)

N = 2048
img = np.zeros((N, N, 3), np.float32); cover = np.zeros((N, N), np.uint8)
uvl = me.uv_layers.active.data; V = me.vertices; CN = me.corner_normals
for p in me.polygons:
    piece = PIECES[p.material_index]; li = list(p.loop_indices)
    for t in range(1, len(li) - 1):
        tl = [li[0], li[t], li[t + 1]]
        uv = np.array([[uvl[k].uv[0] * N, (1 - uvl[k].uv[1]) * N] for k in tl], np.float32)
        P3 = np.array([V[me.loops[k].vertex_index].co[:] for k in tl], np.float32)
        N3 = np.array([CN[k].vector[:] for k in tl], np.float32)
        x0, y0 = np.maximum(np.floor(uv.min(0)).astype(int) - 2, 0); x1, y1 = np.minimum(np.ceil(uv.max(0)).astype(int) + 2, N)
        if x1 <= x0 or y1 <= y0: continue
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32) + 0.5
        (ax, ay), (bx, by), (cx, cy) = uv
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9: continue
        w0 = ((by - cy) * (xx - cx) + (cx - bx) * (yy - cy)) / den
        w1 = ((cy - ay) * (xx - cx) + (ax - cx) * (yy - cy)) / den
        w2 = 1 - w0 - w1
        e = -0.6 / max(1.0, float(abs(den)) ** 0.5)
        ins = (w0 >= e) & (w1 >= e) & (w2 >= e)
        if not ins.any(): continue
        W = np.stack([w0[ins], w1[ins], w2[ins]], 1)
        pos = W @ P3; nrm = W @ N3; nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9
        img[y0:y1, x0:x1][ins] = paint(piece, pos, nrm); cover[y0:y1, x0:x1][ins] = 1
for _ in range(12):
    grown = cv2.dilate(img, np.ones((3, 3), np.uint8)); gc = cv2.dilate(cover, np.ones((3, 3), np.uint8))
    img[cover == 0] = grown[cover == 0]; cover = gc
tex_path = out.replace(".glb", "_painted.png")
cv2.imwrite(tex_path, (img[..., ::-1] * 255).astype(np.uint8))

m = bpy.data.materials.new("PigeonPainted"); m.use_nodes = True
bs = m.node_tree.nodes["Principled BSDF"]; bs.inputs["Roughness"].default_value = 0.95
tn = m.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(tex_path)
m.node_tree.links.new(tn.outputs["Color"], bs.inputs["Base Color"])
m["tri_scale"] = 0.0
me.materials.append(m)
for p in me.polygons: p.material_index = 0
bpy.ops.wm.save_as_mainfile(filepath=out.replace(".glb", ".blend"))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
print("wrote", out)
