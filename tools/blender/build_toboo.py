# -*- coding: utf-8 -*-
"""Toboo, le singe météo : modélisation, rig, animations et export GLB.

Lancement (Blender 4.2+ ou 5.x, sans interface) :

    blender --background --factory-startup --python tools/blender/build_toboo.py -- \
        --out assets/models [--blend tools/blender/toboo.blend] [--preview build/preview]

Produit :
    singe.glb        tenue de tous les jours (t-shirt jaune à nuage, short en jean,
                     baskets rouges)
    singe_froid.glb  même singe avec bonnet et écharpe (temps froid ou neige)

Toboo est un personnage original : ne pas le remplacer par la copie d'une
mascotte existante.

Clips exportés (noms exacts attendus par l'appli) :
    idle, talk, wave, jump, sun, cold, rain, cloud

Principes du rig :
    - un squelette humanoïde simple + une queue de 6 os ;
    - un os « jaw » pour la bouche (rotation X = ouverture) ;
    - deux os d'accessoires (prop_umbrella, prop_glasses) dont l'échelle vaut
      ~0 partout sauf dans le clip qui les montre (rain, sun) ;
    - chaque morceau du maillage est pondéré à 100 % sur un os (rigide),
      sauf le torse et la queue qui ont des poids fondus.
"""
import json
import math
import os
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

# --------------------------------------------------------------------------
# Arguments
# --------------------------------------------------------------------------
ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


OUT_DIR = os.path.abspath(opt("--out", "assets/models"))
BLEND_PATH = opt("--blend")
PREVIEW_DIR = opt("--preview")
ICONS_DIR = opt("--icons")  # ex. android/app/src/main/res
FPS = 30
TAU = 2 * math.pi
HIDDEN = (0.001, 0.001, 0.001)  # échelle d'un accessoire rangé

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS

# --------------------------------------------------------------------------
# Couleurs, textures, matériaux
# --------------------------------------------------------------------------


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_image(name, pixels):
    """pixels : tableau HxWx3 en sRGB (0..1). L'image est empaquetée en PNG."""
    h, w = pixels.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = pixels
    img.pixels.foreach_set(rgba.ravel())
    img.file_format = "PNG"
    try:
        img.pack()
    except RuntimeError as exc:  # pragma: no cover - dépend de la version
        print("pack image:", exc)
    return img


def umbrella_pixels(w=256, h=32):
    """Parapluie à 8 quartiers rouge et jaune."""
    px = np.empty((h, w, 3), np.float32)
    u = np.arange(w)[None, :].repeat(h, 0)
    red, yellow = np.array(hex_rgb("#F2463A")), np.array(hex_rgb("#FFD23F"))
    px[(u * 8 // w) % 2 == 0] = red
    px[(u * 8 // w) % 2 == 1] = yellow
    return px


def scarf_pixels(w=64, h=128):
    """Écharpe à rayures horizontales."""
    px = np.empty((h, w, 3), np.float32)
    v = np.arange(h)[:, None].repeat(w, 1)
    px[(v // 16) % 2 == 0] = hex_rgb("#FFB52E")
    px[(v // 16) % 2 == 1] = hex_rgb("#E8452E")
    return px


def material(name, color, rough=0.55, image=None, double=False, metal=0.0):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True  # toujours vrai à partir de Blender 5
    except (AttributeError, TypeError):
        pass
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = tuple(to_linear(c) for c in hex_rgb(color))
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    m.use_backface_culling = not double
    m.diffuse_color = (*rgb, 1.0)
    return m


FUR = material("Fourrure", "#9A5B2C", 0.7)
FUR_DARK = material("FourrureFoncee", "#5E3A1A", 0.7)
SKIN = material("Peau", "#F3D2A2", 0.6)
SHIRT = material("TShirt", "#FFC83D", 0.65)
BADGE = material("Nuage", "#FFFFFF", 0.5)
SHORTS = material("Short", "#3A6FB0", 0.75)
SHOE = material("Basket", "#E8452E", 0.4)
SOLE = material("Semelle", "#F4F4F0", 0.6)
ACCENT = material("Accent", "#FFFFFF", 0.45)
EYE = material("Oeil", "#FFFFFF", 0.2)
PUPIL = material("Pupille", "#17120E", 0.15)
MOUTH = material("Bouche", "#6B1F24", 0.5)
TONGUE = material("Langue", "#EE7B8A", 0.45)
NOSE = material("Nez", "#3B2414", 0.3)
UMBRELLA = material("Parapluie", "#F2463A", 0.5,
                    image=make_image("parapluie", umbrella_pixels()), double=True)
METAL = material("Manche", "#5A5F66", 0.35, metal=0.6)
YELLOW = material("Jaune", "#FFD23F", 0.4)
GLASS = material("Verre", "#1B1D2A", 0.08)
FRAME = material("Monture", "#FF4F9A", 0.35)
BEANIE = material("Bonnet", "#E2453B", 0.8)
BEANIE_BAND = material("BonnetBord", "#F5F0E6", 0.85)
SCARF = material("Echarpe", "#FFB52E", 0.8, image=make_image("echarpe", scarf_pixels()))
GROUND = material("Sol", "#DDE6EE", 0.9)

# --------------------------------------------------------------------------
# Squelette (espace armature : Z vers le haut, le singe regarde vers -Y)
# --------------------------------------------------------------------------
UP, FWD, SIDE = (0, -1, 0), (0, 0, 1), (1, 0, 0)  # références de roll
TAIL_PTS = [(0, 0.11, 0.47), (0, 0.23, 0.40), (0, 0.35, 0.41), (0, 0.44, 0.51),
            (0, 0.46, 0.65), (0, 0.40, 0.75), (0, 0.31, 0.75)]

BONES = [
    # nom, tête, queue, parent, référence de roll
    ("root", (0, 0, 0), (0, 0.25, 0), None, FWD),
    ("hips", (0, 0, 0.42), (0, 0, 0.55), "root", UP),
    ("spine", (0, 0, 0.55), (0, 0, 0.68), "hips", UP),
    ("chest", (0, 0, 0.68), (0, 0, 0.82), "spine", UP),
    ("neck", (0, 0, 0.82), (0, 0, 0.88), "chest", UP),
    ("head", (0, 0, 0.88), (0, 0, 1.30), "neck", UP),
    ("jaw", (0, -0.06, 0.975), (0, -0.20, 0.92), "head", FWD),
    ("eye_L", (0.068, -0.20, 1.112), (0.068, -0.27, 1.112), "head", FWD),
    ("eye_R", (-0.068, -0.20, 1.112), (-0.068, -0.27, 1.112), "head", FWD),
    ("prop_glasses", (0, -0.25, 1.11), (0, -0.25, 1.18), "head", UP),
]
for s, side in ((1, "L"), (-1, "R")):
    BONES += [
        (f"upper_arm_{side}", (0.15 * s, 0, 0.78), (0.22 * s, -0.01, 0.60), "chest", UP),
        (f"forearm_{side}", (0.22 * s, -0.01, 0.60), (0.26 * s, -0.03, 0.43), f"upper_arm_{side}", UP),
        (f"hand_{side}", (0.26 * s, -0.03, 0.43), (0.28 * s, -0.04, 0.35), f"forearm_{side}", UP),
        (f"thigh_{side}", (0.077 * s, 0, 0.43), (0.08 * s, 0, 0.245), "hips", UP),
        (f"shin_{side}", (0.08 * s, 0, 0.245), (0.08 * s, 0.005, 0.075), f"thigh_{side}", UP),
        (f"foot_{side}", (0.08 * s, 0.005, 0.075), (0.08 * s, -0.12, 0.03), f"shin_{side}", FWD),
    ]
BONES.append(("prop_umbrella", (-0.27, -0.035, 0.39), (-0.27, -0.035, 0.55), "hand_R", UP))
for k in range(len(TAIL_PTS) - 1):
    BONES.append((f"tail_{k + 1}", TAIL_PTS[k], TAIL_PTS[k + 1],
                  "hips" if k == 0 else f"tail_{k}", SIDE))

REST = {name: (Vector(h), Vector(t)) for name, h, t, _p, _r in BONES}
DEFAULT_SCALE = {"prop_umbrella": HIDDEN, "prop_glasses": HIDDEN}


def build_armature():
    data = bpy.data.armatures.new("Toboo_Rig")
    arm = bpy.data.objects.new("Toboo_Rig", data)
    scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent, roll_ref in BONES:
        b = data.edit_bones.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = data.edit_bones[parent]
            b.use_connect = False
        b.align_roll(Vector(roll_ref))
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    data.display_type = "STICK"
    return arm


# --------------------------------------------------------------------------
# Construction du maillage (bmesh + poids posés à la main)
# --------------------------------------------------------------------------
class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.verify()
        self.dl = self.bm.verts.layers.deform.verify()
        self.groups, self.mats = [], []

    def _index(self, seq, item):
        if item not in seq:
            seq.append(item)
        return seq.index(item)

    def finish(self, verts, mat, weights):
        mi = self._index(self.mats, mat)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = mi
            f.smooth = True
        for i, v in enumerate(verts):
            if isinstance(weights, str):
                w = {weights: 1.0}
            elif isinstance(weights, list):
                w = weights[i]
            else:
                w = weights(v.co)
            for bone, val in w.items():
                if val > 1e-4:
                    v[self.dl][self._index(self.groups, bone)] = val

    def to_object(self, name, arm):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        obj = bpy.data.objects.new(name, me)
        scene.collection.objects.link(obj)
        for g in self.groups:
            obj.vertex_groups.new(name=g)
        for m in self.mats:
            me.materials.append(m)
        obj.parent = arm
        obj.modifiers.new("Armature", "ARMATURE").object = arm
        return obj


def sphere(B, center, radii, mat, w, rot=None, segs=(24, 16), cut=None, bend=0.0):
    """Ellipsoïde. cut=0 garde la demi-sphère haute (dans le repère local).
    bend > 0 relève les extrémités en X (forme de sourire)."""
    verts = bmesh.ops.create_uvsphere(B.bm, u_segments=segs[0], v_segments=segs[1],
                                      radius=1.0, calc_uvs=True)["verts"]
    if cut is not None:
        bmesh.ops.delete(B.bm, geom=[v for v in verts if v.co.z < cut - 1e-6], context="VERTS")
        verts = [v for v in verts if v.is_valid]
    m = (Matrix.Translation(Vector(center))
         @ (rot.to_matrix().to_4x4() if rot else Matrix.Identity(4))
         @ Matrix.Diagonal((*radii, 1.0)))
    bmesh.ops.transform(B.bm, matrix=m, verts=verts)
    if bend:
        for v in verts:
            v.co.z += bend * (v.co.x - center[0]) ** 2
    B.finish(verts, mat, w)


def cylinder(B, p1, p2, r1, r2, mat, w, segs=16, caps=True):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    verts = bmesh.ops.create_cone(B.bm, cap_ends=caps, cap_tris=False, segments=segs,
                                  radius1=r1, radius2=r2, depth=d.length, calc_uvs=True)["verts"]
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.transform(B.bm, matrix=Matrix.Translation((p1 + p2) / 2) @ q.to_matrix().to_4x4(),
                        verts=verts)
    B.finish(verts, mat, w)


def capsule(B, p1, p2, r, mat, w):
    cylinder(B, p1, p2, r, r, mat, w, segs=14, caps=False)
    sphere(B, p1, (r, r, r), mat, w, segs=(14, 10))
    sphere(B, p2, (r, r, r), mat, w, segs=(14, 10))


def catmull(p0, p1, p2, p3, u):
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u
                  + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)


def tail_tube(B, mat, sub=4, ring=10, r0=0.03, r1=0.014):
    """Queue : tube lisse le long des os tail_1..tail_6, poids fondus entre os voisins."""
    pts = [Vector(p) for p in TAIL_PTS]
    nseg = len(pts) - 1
    samples = []  # (position, segment, fraction)
    for k in range(nseg):
        p0, p3 = pts[max(k - 1, 0)], pts[min(k + 2, nseg)]
        for j in range(sub):
            u = j / sub
            samples.append((catmull(p0, pts[k], pts[k + 1], p3, u), k, u))
    samples.append((pts[-1], nseg - 1, 1.0))
    n = len(samples)
    rings, weights, all_verts = [], [], []
    for i, (p, k, u) in enumerate(samples):
        t = (samples[min(i + 1, n - 1)][0] - samples[max(i - 1, 0)][0]).normalized()
        a = t.cross(Vector((1, 0, 0))).normalized()
        b = t.cross(a)
        r = r0 + (r1 - r0) * i / (n - 1)
        w = {f"tail_{k + 1}": 1.0}
        if u < 0.5 and k > 0:
            w = {f"tail_{k}": 0.5 - u, f"tail_{k + 1}": 0.5 + u}
        elif u > 0.5 and k < nseg - 1:
            w = {f"tail_{k + 1}": 1.5 - u, f"tail_{k + 2}": u - 0.5}
        ring_verts = []
        for j in range(ring):
            ang = TAU * j / ring
            ring_verts.append(B.bm.verts.new(p + r * (math.cos(ang) * a + math.sin(ang) * b)))
            weights.append(w)
        rings.append(ring_verts)
        all_verts += ring_verts
    faces = []
    for i in range(n - 1):
        for j in range(ring):
            jn = (j + 1) % ring
            faces.append(B.bm.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j])))
    for idx, end in ((0, -1), (n - 1, 1)):
        p = samples[idx][0]
        t = (samples[min(idx + 1, n - 1)][0] - samples[max(idx - 1, 0)][0]).normalized()
        tip = B.bm.verts.new(p + t * end * r1)
        all_verts.append(tip)
        weights.append(dict(weights[idx * ring]))
        for j in range(ring):
            faces.append(B.bm.faces.new((rings[idx][j], rings[idx][(j + 1) % ring], tip)))
    bmesh.ops.recalc_face_normals(B.bm, faces=faces)
    B.finish(all_verts, mat, weights)


def zblend(spec):
    """Poids fondus le long de Z : [(os, z), ...] trié par z croissant."""
    def fn(co):
        if co.z <= spec[0][1]:
            return {spec[0][0]: 1.0}
        for (b0, z0), (b1, z1) in zip(spec, spec[1:]):
            if co.z <= z1:
                u = (co.z - z0) / (z1 - z0)
                return {b0: 1 - u, b1: u}
        return {spec[-1][0]: 1.0}
    return fn


def rx(deg):
    return Quaternion((1, 0, 0), math.radians(deg))


def ry(deg):
    return Quaternion((0, 1, 0), math.radians(deg))


def rz(deg):
    return Quaternion((0, 0, 1), math.radians(deg))


def build_body(arm):
    B = Builder()
    # --- Tête
    sphere(B, (0, 0, 1.04), (0.24, 0.22, 0.215), FUR, "head", segs=(32, 20))
    sphere(B, (0, -0.145, 0.985), (0.145, 0.115, 0.09), SKIN, "head")          # museau
    sphere(B, (0, -0.206, 0.948), (0.098, 0.062, 0.022), MOUTH, "head", bend=3.2)  # sourire
    sphere(B, (0, -0.17, 0.926), (0.118, 0.092, 0.045), SKIN, "jaw")           # menton
    sphere(B, (0, -0.19, 0.943), (0.055, 0.045, 0.016), TONGUE, "jaw")
    sphere(B, (0, -0.258, 1.032), (0.034, 0.019, 0.021), NOSE, "head")
    for s, side in ((1, "L"), (-1, "R")):
        sphere(B, (0.065 * s, -0.13, 1.10), (0.098, 0.10, 0.10), SKIN, "head")  # masque
        eb = f"eye_{side}"
        sphere(B, (0.068 * s, -0.205, 1.112), (0.052, 0.032, 0.064), EYE, eb)
        sphere(B, (0.062 * s, -0.234, 1.106), (0.028, 0.012, 0.035), PUPIL, eb, segs=(16, 12))
        sphere(B, (0.052 * s, -0.246, 1.124), (0.011, 0.006, 0.012), EYE, eb, segs=(8, 6))
        sphere(B, (0.068 * s, -0.203, 1.112), (0.056, 0.037, 0.068), SKIN, eb,
               segs=(20, 14), cut=0.62)                                         # paupière
        sphere(B, (0.072 * s, -0.172, 1.198), (0.046, 0.016, 0.012), FUR_DARK, "head",
               rot=ry(6 * s), segs=(12, 8))                                     # sourcil
        q = rz(20 * s)
        sphere(B, (0.29 * s, 0.0, 1.07), (0.088, 0.035, 0.092), FUR, "head", rot=q)   # oreille
        sphere(B, (0.295 * s, -0.022, 1.07), (0.06, 0.014, 0.064), SKIN, "head", rot=q)

    # --- Corps
    torso_w = zblend([("hips", 0.52), ("spine", 0.62), ("chest", 0.74)])
    sphere(B, (0, 0, 0.86), (0.075, 0.07, 0.06), FUR, "neck")
    sphere(B, (0, 0, 0.665), (0.175, 0.145, 0.19), SHIRT, torso_w, segs=(32, 18))
    # nuage blanc imprimé sur le t-shirt
    for x, z, rx_, rz_ in ((-0.038, 0.672, 0.034, 0.026), (0.0, 0.69, 0.043, 0.036),
                           (0.04, 0.672, 0.032, 0.025)):
        sphere(B, (x, -0.138, z), (rx_, 0.014, rz_), BADGE, torso_w, segs=(16, 10))
    sphere(B, (0, 0, 0.495), (0.168, 0.14, 0.095), SHORTS, "hips")

    for s, side in ((1, "L"), (-1, "R")):
        sh, el = REST[f"upper_arm_{side}"]
        wr, ht = REST[f"hand_{side}"]
        hip, knee = REST[f"thigh_{side}"]
        ankle = REST[f"shin_{side}"][1]
        # bras
        sphere(B, sh, (0.062, 0.062, 0.062), SHIRT, f"upper_arm_{side}")
        cylinder(B, sh, sh.lerp(el, 0.55), 0.064, 0.058, SHIRT, f"upper_arm_{side}")
        capsule(B, sh, el, 0.04, FUR, f"upper_arm_{side}")
        capsule(B, el, wr, 0.037, FUR, f"forearm_{side}")
        hq = Vector((0, 0, 1)).rotation_difference((ht - wr).normalized())
        sphere(B, wr.lerp(ht, 0.55), (0.046, 0.032, 0.055), SKIN, f"hand_{side}", rot=hq)
        sphere(B, wr.lerp(ht, 0.35) + Vector((-0.02 * s, -0.03, 0)), (0.018, 0.018, 0.026),
               SKIN, f"hand_{side}", segs=(12, 8))
        # jambes
        cylinder(B, Vector((0.078 * s, 0, 0.47)), Vector((0.08 * s, 0, 0.355)), 0.072, 0.068,
                 SHORTS, f"thigh_{side}")
        capsule(B, hip, knee, 0.043, FUR, f"thigh_{side}")
        capsule(B, knee, ankle, 0.04, FUR, f"shin_{side}")
        # baskets
        sphere(B, (0.08 * s, -0.04, 0.055), (0.068, 0.115, 0.052), SHOE, f"foot_{side}")
        sphere(B, (0.08 * s, -0.04, 0.02), (0.072, 0.12, 0.022), SOLE, f"foot_{side}")
        sphere(B, (0.142 * s, -0.045, 0.06), (0.01, 0.055, 0.022), ACCENT, f"foot_{side}",
               segs=(12, 8))

    tail_tube(B, FUR)

    # --- Parapluie (os prop_umbrella, visible seulement dans « rain »)
    base = Vector((-0.27, -0.035, 0.0))
    cylinder(B, base + Vector((0, 0, 0.33)), base + Vector((0, 0, 1.06)), 0.012, 0.012, METAL,
             "prop_umbrella", segs=10)
    sphere(B, base + Vector((0, 0, 1.0)), (0.44, 0.44, 0.24), UMBRELLA, "prop_umbrella",
           segs=(32, 16), cut=0.0)
    sphere(B, base + Vector((0, 0, 1.245)), (0.025, 0.025, 0.03), YELLOW, "prop_umbrella",
           segs=(10, 8))
    sphere(B, base + Vector((0, -0.02, 0.31)), (0.022, 0.035, 0.022), YELLOW, "prop_umbrella",
           segs=(10, 8))

    # --- Lunettes de soleil (os prop_glasses, visibles seulement dans « sun »)
    for s in (1, -1):
        sphere(B, (0.07 * s, -0.262, 1.112), (0.062, 0.018, 0.05), GLASS, "prop_glasses")
        sphere(B, (0.07 * s, -0.258, 1.112), (0.068, 0.014, 0.056), FRAME, "prop_glasses")
        cylinder(B, (0.13 * s, -0.25, 1.12), (0.2 * s, -0.05, 1.12), 0.006, 0.006, FRAME,
                 "prop_glasses", segs=6)
    cylinder(B, (-0.02, -0.275, 1.125), (0.02, -0.275, 1.125), 0.008, 0.008, FRAME,
             "prop_glasses", segs=8)
    return B.to_object("Toboo", arm)


def build_tuft(arm):
    """Mèche sur le crâne (retirée dans la version bonnet)."""
    B = Builder()
    base = Vector((0, -0.02, 1.235))
    for ex, ey, h in ((20, 0, 0.11), (8, 28, 0.085), (8, -28, 0.085)):
        d = Euler((math.radians(ex), math.radians(ey), 0)).to_quaternion() @ Vector((0, 0, 1))
        d = Vector((d.x, -abs(d.y), d.z))  # vers l'avant
        cylinder(B, base, base + d * h, 0.035, 0.003, FUR_DARK, "head", segs=10)
    return B.to_object("Toboo_Meche", arm)


def build_winter(arm):
    """Bonnet + écharpe pour le temps froid."""
    B = Builder()
    tilt = rx(-20)  # bonnet basculé vers l'arrière pour dégager les yeux
    center = Vector((0, 0.02, 1.14))
    sphere(B, center, (0.255, 0.24, 0.20), BEANIE, "head", rot=tilt, segs=(32, 16), cut=0.0)
    cylinder(B, center + tilt @ Vector((0, 0, -0.005)), center + tilt @ Vector((0, 0, 0.05)),
             0.262, 0.252, BEANIE_BAND, "head", segs=32)
    sphere(B, center + tilt @ Vector((0, 0, 0.23)), (0.055, 0.055, 0.055), BEANIE_BAND, "head",
           segs=(16, 12))
    # écharpe
    sphere(B, (0, 0, 0.835), (0.155, 0.135, 0.055), SCARF, "chest", segs=(24, 12))
    sphere(B, (0.075, -0.15, 0.72), (0.045, 0.018, 0.10), SCARF, "chest", rot=ry(-8))
    return B.to_object("Toboo_Hiver", arm)


# --------------------------------------------------------------------------
# Poses : rotations exprimées dans les axes de l'armature (parent au repos)
# --------------------------------------------------------------------------
AXES = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "Z": Vector((0, 0, 1))}


def qrot(rots):
    q = Quaternion()
    for axis, deg in rots:
        q = Quaternion(AXES[axis], math.radians(deg)) @ q
    return q


def two_bone(upper, lower, target, pole):
    """IK analytique 2 os. Retourne (pose partielle, position du coude)."""
    s, e_rest = REST[upper]
    w_rest = REST[lower][1]
    a, b = (e_rest - s).length, (w_rest - e_rest).length
    dvec = Vector(target) - s
    d = min(max(dvec.length, abs(a - b) + 1e-4), a + b - 1e-4)
    u = dvec.normalized()
    cos_a = (a * a + d * d - b * b) / (2 * a * d)
    sin_a = math.sqrt(max(0.0, 1 - cos_a * cos_a))
    p = Vector(pole)
    p_perp = p - p.dot(u) * u
    if p_perp.length < 1e-6:
        p_perp = u.orthogonal()
    p_perp.normalize()
    elbow = s + a * (cos_a * u + sin_a * p_perp)
    wrist = s + u * d
    du = (e_rest - s).normalized().rotation_difference((elbow - s).normalized())
    dl = (w_rest - e_rest).normalized().rotation_difference((wrist - elbow).normalized())
    return {upper: {"q": du}, lower: {"q": du.inverted() @ dl}}, elbow


def mir(v):
    return Vector((-v[0], v[1], v[2]))


HAND_L = Vector((0.25, -0.05, 0.45))   # main gauche au repos (repère du torse)
HAND_R = mir(HAND_L)
POLE_L = Vector((0.4, 0.8, -0.4))      # coude vers l'arrière et l'extérieur


def arms(pose, tl, tr, pl=POLE_L, pr=None):
    pose.update(two_bone("upper_arm_L", "forearm_L", tl, pl)[0])
    pose.update(two_bone("upper_arm_R", "forearm_R", tr, pr if pr is not None else mir(pl))[0])


def legs(pose, root_z=0.0, hips_rot=(), lift_l=0.0, lift_r=0.0, inward=0.0):
    """Pieds plantés au sol quel que soit le mouvement du bassin."""
    hq = qrot(hips_rot)
    pose["root"] = {"loc": (0, 0, root_z)}
    pose["hips"] = {"q": hq}
    pivot_rest = REST["hips"][0]
    pivot = pivot_rest + Vector((0, 0, root_z))
    for side, lift, s in (("L", lift_l, 1), ("R", lift_r, -1)):
        ankle = REST[f"shin_{side}"][1] + Vector((-inward * s, 0, lift))
        target = pivot_rest + hq.inverted() @ (ankle - pivot)
        pose.update(two_bone(f"thigh_{side}", f"shin_{side}", target, (0.15 * s, -1, 0))[0])
        pose[f"foot_{side}"] = {"abs": Quaternion()}


def tail(pose, t, amp=12.0, freq=1, curl=0.0):
    for k in range(1, len(TAIL_PTS)):
        ph = TAU * freq * t - 0.7 * k
        pose[f"tail_{k}"] = {"rot": [("Z", amp * math.sin(ph)), ("Y", 0.5 * amp * math.sin(ph + 1)),
                                     ("X", curl)]}


def blink(t, at, width=0.045):
    d = abs(t - at)
    return 1.0 if d > width else max(0.08, d / width)


def eyes(pose, openness=1.0, rots=()):
    for side in ("L", "R"):
        pose[f"eye_{side}"] = {"scale": (1, 1, openness), "rot": list(rots)}


def smooth_keys(t, ks):
    """Interpolation par segments : ks = [(t, v[, easing])], easing in/out/s."""
    if t <= ks[0][0]:
        return ks[0][1]
    for k0, k1 in zip(ks, ks[1:]):
        if t <= k1[0]:
            u = (t - k0[0]) / (k1[0] - k0[0])
            ease = k1[2] if len(k1) > 2 else "s"
            u = u * u if ease == "in" else 1 - (1 - u) ** 2 if ease == "out" else u * u * (3 - 2 * u)
            return k0[1] + (k1[1] - k0[1]) * u
    return ks[-1][1]


def env(t, a, b, c, d):
    """Enveloppe douce : 0 avant a, 1 entre b et c, 0 après d."""
    if t <= a or t >= d:
        return 0.0
    if t < b:
        u = (t - a) / (b - a)
    elif t > c:
        u = (d - t) / (d - c)
    else:
        return 1.0
    return u * u * (3 - 2 * u)


# ---- Clips -----------------------------------------------------------------
def clip_idle(t):
    w = TAU * t
    br = 0.5 - 0.5 * math.cos(w)
    pose = {}
    legs(pose, root_z=-0.004 * br, hips_rot=[("Y", 2.0 * math.sin(w))])
    pose["spine"] = {"rot": [("Y", -1.2 * math.sin(w))]}
    pose["chest"] = {"rot": [("X", -2.0 * br)]}
    pose["head"] = {"rot": [("Y", -2.5 * math.sin(w)), ("X", 2.5 * br - 1), ("Z", 5 * math.sin(w + 0.8))]}
    eyes(pose, blink(t, 0.62))
    lift = Vector((0, 0, 0.012 * br))
    arms(pose, HAND_L + lift, HAND_R + lift)
    tail(pose, t, amp=12)
    return pose


def clip_talk(t):
    w = TAU * t
    pose = {}
    legs(pose, hips_rot=[("Y", 1.5 * math.sin(w))])
    pose["chest"] = {"rot": [("Y", 2 * math.sin(w)), ("Z", 4 * math.sin(w))]}
    pose["head"] = {"rot": [("X", 3 * math.sin(2 * w)), ("Y", 3 * math.sin(w)), ("Z", 6 * math.sin(w + 1))]}
    jaw = 10 + 10 * math.sin(5 * w) * (0.75 + 0.25 * math.sin(2 * w))
    pose["jaw"] = {"rot": [("X", jaw)]}
    eyes(pose, blink(t, 0.8, 0.06))
    arms(pose, Vector((0.23, -0.10, 0.50 + 0.03 * math.sin(2 * w + 1.5))),
         Vector((-0.20, -0.17, 0.58 + 0.04 * math.sin(2 * w))),
         POLE_L, Vector((-0.5, 0.6, -0.6)))
    tail(pose, t, amp=10)
    return pose


def clip_wave(t):
    e = env(t, 0.0, 0.22, 0.78, 1.0)
    osc = math.sin(TAU * 3 * (t - 0.2) / 0.6) if 0.2 < t < 0.8 else 0.0
    pose = clip_idle(0)
    relaxed = two_bone("upper_arm_R", "forearm_R", HAND_R, mir(POLE_L))[0]
    up = relaxed["upper_arm_R"]["q"].slerp(qrot([("Y", 85), ("X", -15)]), e)
    fore = relaxed["forearm_R"]["q"].slerp(qrot([("Y", 40 + 25 * osc)]), e)
    pose["upper_arm_R"] = {"q": up}
    pose["forearm_R"] = {"q": fore}
    pose["hand_R"] = {"rot": [("Y", 12 * osc * e)]}
    pose["head"] = {"rot": [("Y", 8 * e), ("Z", -8 * e)]}
    pose["chest"] = {"rot": [("Y", 4 * e)]}
    pose["jaw"] = {"rot": [("X", 12 * e)]}
    tail(pose, t, amp=14, freq=2)
    return pose


def clip_jump(t):
    h = smooth_keys(t, [(0, 0), (0.16, -0.09), (0.40, 0.42, "out"), (0.58, 0.0, "in"),
                        (0.64, -0.07, "out"), (0.80, 0), (1, 0)])
    tuck = smooth_keys(t, [(0, 0), (0.30, 0), (0.42, 0.08), (0.54, 0), (1, 0)])
    bend = smooth_keys(t, [(0, 0), (0.16, 14), (0.32, -8), (0.48, 0), (0.64, 10), (0.80, 0), (1, 0)])
    a = smooth_keys(t, [(0, 0), (0.16, -1), (0.34, 1), (0.52, 1), (0.68, 0.15), (0.85, 0), (1, 0)])
    jaw = smooth_keys(t, [(0, 0), (0.30, 18), (0.56, 18), (0.70, 5), (1, 0)])
    pose = {}
    lift = max(h, 0.0) + tuck
    legs(pose, root_z=h, lift_l=lift, lift_r=lift)
    pose["spine"] = {"rot": [("X", bend)]}
    pose["head"] = {"rot": [("X", -0.6 * bend)]}
    pose["jaw"] = {"rot": [("X", jaw)]}
    arms(pose, HAND_L, HAND_R)
    for side, s in (("L", 1), ("R", -1)):
        rel = pose[f"upper_arm_{side}"]["q"]
        target = qrot([("Y", -125 * s), ("X", -10)]) if a > 0 else qrot([("X", 35)])
        pose[f"upper_arm_{side}"] = {"q": rel.slerp(target, abs(a))}
    eyes(pose, 1.0)
    tail(pose, t, amp=20, freq=1)
    return pose


def clip_sun(t):
    w = TAU * t
    dip = -0.035 * abs(math.sin(2 * w))
    pose = {}
    legs(pose, root_z=dip, hips_rot=[("Y", 7 * math.sin(w)), ("Z", 10 * math.sin(w))])
    pose["spine"] = {"rot": [("Y", -4 * math.sin(w))]}
    pose["chest"] = {"rot": [("Z", -6 * math.sin(w))]}
    pose["head"] = {"rot": [("X", 6 * math.sin(2 * w)), ("Y", 8 * math.sin(w))]}
    pose["jaw"] = {"rot": [("X", 12 + 4 * math.sin(2 * w))]}
    up_l = Vector((0.40, -0.06, 1.00))
    ul, ur = 0.5 + 0.5 * math.sin(w), 0.5 - 0.5 * math.sin(w)
    arms(pose, HAND_L.lerp(up_l, ul), HAND_R.lerp(mir(up_l), ur), Vector((1, 0.3, -0.3)))
    pose["prop_glasses"] = {"scale": (1, 1, 1)}
    eyes(pose, 1.0)
    tail(pose, t, amp=22, freq=2)
    return pose


def clip_cold(t):
    w = TAU * t
    pose = {}
    legs(pose, root_z=-0.02, inward=0.02)
    pose["spine"] = {"rot": [("X", 8)]}
    pose["chest"] = {"rot": [("X", 6), ("Y", 2.5 * math.sin(4 * w))]}
    pose["neck"] = {"rot": [("X", -6)]}
    pose["head"] = {"rot": [("X", -4), ("Z", 3 * math.sin(4 * w + 1)), ("Y", 2 * math.sin(4 * w))]}
    pose["jaw"] = {"rot": [("X", 4 + 4 * math.sin(8 * w))]}
    jitter = Vector((0, 0, 0.008 * math.sin(4 * w)))
    arms(pose, Vector((-0.07, -0.20, 0.68)) + jitter, Vector((0.07, -0.22, 0.72)) - jitter,
         Vector((1, -0.3, -1)), Vector((-1, -0.3, -1)))
    eyes(pose, 0.75)
    tail(pose, t, amp=6, freq=4, curl=-10)
    return pose


def clip_rain(t):
    w = TAU * t
    pose = {}
    legs(pose, hips_rot=[("Y", 2 * math.sin(w))])
    pose["chest"] = {"rot": [("X", 4)]}
    pose["head"] = {"rot": [("X", -8), ("Z", -8 + 3 * math.sin(w))]}
    arms(pose, Vector((0.03, -0.20, 0.66)), Vector((-0.17, -0.19, 0.84 + 0.01 * math.sin(w))),
         Vector((1, -0.2, -1)), Vector((-1, 0.2, -1)))
    pose["prop_umbrella"] = {"abs": qrot([("X", -6), ("Y", 6 + 3 * math.sin(w))]), "scale": (1, 1, 1)}
    eyes(pose, blink(t, 0.3))
    tail(pose, t, amp=6, curl=-8)
    return pose


def clip_cloud(t):
    w = TAU * t
    pose = {}
    legs(pose, hips_rot=[("Y", 3 * math.sin(w))])
    pose["chest"] = {"rot": [("Y", -2 * math.sin(w))]}
    pose["head"] = {"rot": [("Y", 10 + 2 * math.sin(w)), ("X", 4), ("Z", -6 + 4 * math.sin(w))]}
    pose["jaw"] = {"rot": [("X", 2)]}
    right, elbow = two_bone("upper_arm_R", "forearm_R", Vector((-0.02, -0.23, 0.82)),
                            Vector((-0.6, -0.2, -1)))
    pose.update(right)
    pose.update(two_bone("upper_arm_L", "forearm_L", elbow + Vector((0.03, -0.03, -0.05)),
                         Vector((1, -0.2, -1)))[0])
    eyes(pose, blink(t, 0.5), rots=[("X", -8)])
    tail(pose, t, amp=8)
    return pose


CLIPS = [  # nom, durée en images, fonction, pas d'échantillonnage
    ("idle", 72, clip_idle, 2),
    ("talk", 36, clip_talk, 1),
    ("wave", 54, clip_wave, 1),
    ("jump", 45, clip_jump, 1),
    ("sun", 48, clip_sun, 2),
    ("cold", 24, clip_cold, 1),
    ("rain", 48, clip_rain, 2),
    ("cloud", 72, clip_cloud, 2),
]


# --------------------------------------------------------------------------
# Application des poses et cuisson des clips
# --------------------------------------------------------------------------
_LAST_Q = {}


def set_pose(arm, pose):
    deltas = {}
    for bone in arm.data.bones:  # parents avant enfants (ordre de création)
        spec = pose.get(bone.name, {})
        parent = deltas[bone.parent.name] if bone.parent else Quaternion()
        if "abs" in spec:
            q = parent.inverted() @ spec["abs"]
        elif "q" in spec:
            q = spec["q"]
        else:
            q = qrot(spec.get("rot", ()))
        deltas[bone.name] = parent @ q
        m = bone.matrix_local.to_3x3()
        basis = (m.inverted() @ q.to_matrix() @ m).to_quaternion()
        last = _LAST_Q.get(bone.name)
        if last is not None and last.dot(basis) < 0:
            basis.negate()
        _LAST_Q[bone.name] = basis.copy()
        pb = arm.pose.bones[bone.name]
        pb.rotation_quaternion = basis
        pb.location = m.inverted() @ Vector(spec.get("loc", (0, 0, 0)))
        pb.scale = spec.get("scale", DEFAULT_SCALE.get(bone.name, (1, 1, 1)))


def bake_clips(arm):
    arm.animation_data_create()
    actions = {}
    for name, frames, fn, step in CLIPS:
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm.animation_data.action = act
        _LAST_Q.clear()
        keys = list(range(0, frames + 1, step))
        if keys[-1] != frames:
            keys.append(frames)
        for f in keys:
            set_pose(arm, fn(f / frames))
            for pb in arm.pose.bones:
                for path in ("rotation_quaternion", "location", "scale"):
                    pb.keyframe_insert(path, frame=f, group=pb.name)
        act.use_frame_range = True
        act.frame_start, act.frame_end = 0, frames
        actions[name] = act
        print(f"clip {name}: {frames} images ({frames / FPS:.2f} s)")
    use_action(arm, actions["idle"])
    scene.frame_set(0)
    return actions


def use_action(arm, act):
    ad = arm.animation_data
    ad.action = act
    if hasattr(ad, "action_slot") and getattr(act, "slots", None) and ad.action_slot is None:
        ad.action_slot = act.slots[0]


# --------------------------------------------------------------------------
# Export GLB + vérification
# --------------------------------------------------------------------------
def export_glb(path, objects, arm):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    wanted = dict(
        filepath=path, export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_rest_position_armature=False,
        export_optimize_animation_size=False, export_skins=True,
        export_morph=False, export_yup=True, export_apply=False,
    )
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in wanted.items() if k in props})
    check_glb(path)


def check_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + size])
    found = {}
    for anim in doc.get("animations", []):
        dur = max(doc["accessors"][s["input"]]["max"][0] for s in anim["samplers"])
        found[anim["name"]] = round(dur, 2)
    print(f"{os.path.basename(path)}: {len(data) / 1024:.0f} Ko, animations {found}")
    missing = [n for n, *_ in CLIPS if n not in found]
    if missing:
        raise SystemExit(f"Clips manquants dans {path}: {missing}")


# --------------------------------------------------------------------------
# Décor de prévisualisation (non exporté)
# --------------------------------------------------------------------------
def setup_stage():
    world = bpy.data.worlds.new("Ciel")
    scene.world = world
    try:
        world.use_nodes = True
    except (AttributeError, TypeError):
        pass
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.75, 0.95, 1)
    bg.inputs[1].default_value = 0.9
    sun = bpy.data.objects.new("Soleil", bpy.data.lights.new("Soleil", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = Euler((math.radians(50), 0, math.radians(-30)))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.sensor_fit = "VERTICAL"
    cam.data.lens = 40
    scene.collection.objects.link(cam)
    scene.camera = cam
    bpy.ops.mesh.primitive_circle_add(vertices=48, radius=1.2, fill_type="NGON")
    ground = bpy.context.active_object
    ground.name = "Sol"
    ground.data.materials.append(GROUND)
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    return cam, [sun, ground]


def aim(cam, loc, target):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


def render_previews(arm, actions, cam, winter, tuft, folder):
    os.makedirs(folder, exist_ok=True)
    r = scene.render
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            r.engine = engine
            break
        except TypeError:
            continue
    r.resolution_x, r.resolution_y, r.resolution_percentage = 300, 380, 100
    shots = [("idle", 0, "front"), ("idle", 0, "three"), ("talk", 9, "front"),
             ("wave", 24, "front"), ("jump", 18, "front"), ("sun", 12, "front"),
             ("cold", 6, "winter"), ("rain", 24, "front"), ("rain", 24, "three"),
             ("cloud", 36, "front"), ("cloud", 24, "three"), ("idle", 30, "winter3"),
             ("idle", 0, "face"), ("talk", 9, "face"), ("wave", 30, "front"), ("jump", 30, "front"),
             ("sun", 36, "front"), ("cloud", 20, "face")]
    paths = []
    for i, (name, frame, view) in enumerate(shots):
        use_action(arm, actions[name])
        scene.frame_set(frame)
        is_winter = view.startswith("winter")
        winter.hide_render = not is_winter
        tuft.hide_render = is_winter
        cam.data.lens = 90 if view == "face" else 40
        if view in ("three", "winter3"):
            aim(cam, (2.6, -2.7, 1.2), (0, 0, 0.8))
        elif view == "face":
            aim(cam, (0, -1.8, 1.08), (0, 0, 1.04))
        else:
            aim(cam, (0, -3.6, 0.9), (0, 0, 0.85))
        r.filepath = os.path.join(folder, f"{i:02d}_{name}_{view}.png")
        bpy.ops.render.render(write_still=True)
        paths.append(r.filepath)
    winter.hide_render, tuft.hide_render = True, False
    contact_sheet(paths, os.path.join(folder, "planche.png"), cols=6)


def render_launcher_icons(arm, actions, cam, res_dir):
    """Icône Android : tête de Toboo sur un disque turquoise, 5 densités."""
    r = scene.render
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            r.engine = engine
            break
        except TypeError:
            continue
    size = 512
    r.resolution_x = r.resolution_y = size
    r.film_transparent = True
    ground = bpy.data.objects.get("Sol")
    if ground:
        ground.hide_render = True
    use_action(arm, actions["idle"])
    scene.frame_set(0)
    cam.data.lens = 85
    aim(cam, (0, -3.0, 1.0), (0, 0, 0.99))
    raw = os.path.join(res_dir, "_toboo_icon_raw.png")
    r.filepath = raw
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(raw)
    px = np.empty(size * size * 4, np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(size, size, 4)
    bpy.data.images.remove(im)
    os.remove(raw)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    dist = np.hypot(xx - size / 2 + 0.5, yy - size / 2 + 0.5)
    circle = np.clip(size * 0.48 - dist, 0, 1)[..., None]
    top, bottom = np.array(hex_rgb("#3ED6E3")), np.array(hex_rgb("#0F9BD6"))
    grad = bottom + (top - bottom) * (yy / size)[..., None]  # pixels Blender : bas → haut
    alpha = px[..., 3:4]
    rgb = px[..., :3] * alpha + grad * (1 - alpha)
    out = np.concatenate([rgb, circle], axis=2).astype(np.float32)
    for folder, dim in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        img = bpy.data.images.new(f"icon_{folder}", size, size, alpha=True)
        img.pixels.foreach_set(out.ravel())
        img.scale(dim, dim)
        path = os.path.join(res_dir, f"mipmap-{folder}", "ic_launcher.png")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)
    r.film_transparent = False
    if ground:
        ground.hide_render = False
    print("icônes:", res_dir)


def contact_sheet(paths, out, cols):
    w, h = scene.render.resolution_x, scene.render.resolution_y
    rows = math.ceil(len(paths) / cols)
    sheet = np.ones((rows * h, cols * w, 4), np.float32)
    for i, p in enumerate(paths):
        im = bpy.data.images.load(p)
        px = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(px)
        row, col = divmod(i, cols)
        sheet[(rows - 1 - row) * h:(rows - row) * h, col * w:(col + 1) * w] = px.reshape(h, w, 4)
        bpy.data.images.remove(im)
    img = bpy.data.images.new("planche", cols * w, rows * h, alpha=True)
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    print("planche:", out)


# --------------------------------------------------------------------------
def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    arm = build_armature()
    body = build_body(arm)
    tuft = build_tuft(arm)
    winter = build_winter(arm)
    actions = bake_clips(arm)
    cam, stage = setup_stage()

    winter.hide_set(True)
    export_glb(os.path.join(OUT_DIR, "singe.glb"), [arm, body, tuft], arm)
    winter.hide_set(False)
    export_glb(os.path.join(OUT_DIR, "singe_froid.glb"), [arm, body, winter], arm)

    winter.hide_set(True)
    winter.hide_render = True
    if PREVIEW_DIR:
        render_previews(arm, actions, cam, winter, tuft, os.path.abspath(PREVIEW_DIR))
    if ICONS_DIR:
        render_launcher_icons(arm, actions, cam, os.path.abspath(ICONS_DIR))
    if BLEND_PATH:
        use_action(arm, actions["idle"])
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(BLEND_PATH), compress=True)
        print("blend:", BLEND_PATH)


main()
