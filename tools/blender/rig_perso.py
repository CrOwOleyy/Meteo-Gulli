# -*- coding: utf-8 -*-
"""Rig et animation d'un modèle de singe fourni (GLB statique) pour Météo Toboo.

Lancement (Blender 4.2+ ou 5.x, sans interface) :

    blender --background --factory-startup --python tools/blender/rig_perso.py -- \
        --src chemin/model.glb --joints tools/blender/perso_joints.json \
        --out build/singe_perso [--preview build/singe_perso/preview] [--blend build/singe_perso/perso.blend]

Étapes :
    1. import, soudure des coutures UV, allègement (≈42k faces), mise à
       l'échelle (1,35 m, pieds au sol, face vers -Y) ;
    2. nouvelle tenue : chemise → t-shirt jaune, short → jean (recoloration
       de la texture dans des masques UV calculés depuis le maillage) ;
    3. armature depuis le JSON des articulations, poids automatiques
       (chaleur des os) + mâchoire en dégradé manuel, 4 influences max ;
    4. accessoires (lunettes, parapluie, nuage imprimé, bonnet et écharpe) ;
    5. les 8 clips de l'appli (idle, talk, wave, jump, sun, cold, rain, cloud)
       calculés avec une IK à deux os, cibles relatives à ce corps ;
    6. export singe.glb et singe_froid.glb, vérification des clips, aperçus.

Le JSON des articulations est dans l'espace du modèle normalisé (après
l'étape 1) : regénère-le si tu changes la normalisation.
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

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


SRC = opt("--src")
JOINTS = opt("--joints", "tools/blender/perso_joints.json")
OUT_DIR = os.path.abspath(opt("--out", "build/singe_perso"))
PREVIEW_DIR = opt("--preview")
BLEND_PATH = opt("--blend")
if not SRC:
    raise SystemExit("--src chemin/vers/model.glb est obligatoire")

HEIGHT = 1.35          # hauteur cible, comme Toboo
DECIMATE = 0.11        # ≈ 42k faces
TEX_SIZE = 1024        # textures exportées
FPS = 30
TAU = 2 * math.pi
HIDDEN = (0.001, 0.001, 0.001)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS


# --------------------------------------------------------------------------
# Couleurs
# --------------------------------------------------------------------------
def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def rgb_to_hsv(rgb):
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0.0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    dd = np.maximum(d, 1e-6)
    h = np.where(mx == r, ((g - b) / dd) % 6, np.where(mx == g, (b - r) / dd + 2, (r - g) / dd + 4)) / 6.0
    h = np.where(d > 1e-6, h, 0.0)
    return h, s, mx


def hsv_to_rgb(h, s, v):
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    choices = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    out = np.zeros(h.shape + (3,), np.float32)
    for k, (a, b, c) in enumerate(choices):
        m = i == k
        out[m] = np.stack([a[m], b[m], c[m]], -1)
    return out


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# --------------------------------------------------------------------------
# 1. Import et préparation (identique à la mesure des articulations)
# --------------------------------------------------------------------------
def import_model():
    bpy.ops.import_scene.gltf(filepath=SRC)
    meshes = [o for o in scene.objects if o.type == "MESH"]
    if len(meshes) != 1:
        raise SystemExit(f"Un seul maillage attendu, trouvé {len(meshes)}")
    body = meshes[0]
    for o in list(scene.objects):
        if o is not body:
            bpy.data.objects.remove(o)
    body.name = body.data.name = "Perso"
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(body.data)
    bm.free()
    mod = body.modifiers.new("dec", "DECIMATE")
    mod.ratio = DECIMATE
    bpy.ops.object.modifier_apply(modifier=mod.name)
    me = body.data
    me.validate(clean_customdata=False)
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    mn, mx = co.min(0), co.max(0)
    s = HEIGHT / (mx[2] - mn[2])
    co = (co - np.array([(mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, mn[2]])) * s
    me.vertices.foreach_set("co", co.ravel())
    me.update()
    for p in me.polygons:
        p.use_smooth = True
    print(f"modèle : {len(me.vertices)} sommets, {len(me.polygons)} faces")
    return body


def body_coords(body):
    me = body.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


# --------------------------------------------------------------------------
# 2. Nouvelle tenue (recoloration dans des masques UV)
# --------------------------------------------------------------------------
def base_color_image(body):
    mat = body.data.materials[0]
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    link = next(l for l in mat.node_tree.links if l.to_socket == bsdf.inputs["Base Color"])
    return link.from_node.image


def face_data(body):
    """Triangles (indices de boucles), centroïdes 3D et UV par triangle."""
    me = body.data
    co = body_coords(body)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    lv = np.empty(len(me.loops), int)
    me.loops.foreach_get("vertex_index", lv)
    tris = []  # (face index, l0, l1, l2)
    for p in me.polygons:
        ls = list(p.loop_indices)
        for k in range(1, len(ls) - 1):
            tris.append((p.index, ls[0], ls[k], ls[k + 1]))
    tris = np.array(tris)
    cent = co[lv[tris[:, 1:]]].mean(1)
    tuv = uv[tris[:, 1:]]
    return tris, cent, tuv, lv


def raster(mask, tri_px):
    h, w = mask.shape
    for tri in tri_px:
        x0 = max(int(np.floor(tri[:, 0].min())) - 1, 0)
        x1 = min(int(np.ceil(tri[:, 0].max())) + 1, w - 1)
        y0 = max(int(np.floor(tri[:, 1].min())) - 1, 0)
        y1 = min(int(np.ceil(tri[:, 1].max())) + 1, h - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = tri
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den
        l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den
        l3 = 1 - l1 - l2
        mask[y0:y1 + 1, x0:x1 + 1] |= (l1 >= -0.08) & (l2 >= -0.08) & (l3 >= -0.08)


def grow(mask, r):
    m = mask.copy()
    for _ in range(r):
        m = m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
    return m


def blur(a, r):
    out = a.astype(np.float32)
    for axis in (0, 1):
        acc = np.zeros_like(out)
        for k in range(-r, r + 1):
            acc += np.roll(out, k, axis)
        out = acc / (2 * r + 1)
    return out


def face_neighbors(body):
    me = body.data
    by_vert = {}
    for p in me.polygons:
        for v in p.vertices:
            by_vert.setdefault(v, []).append(p.index)
    return by_vert


def recolor_outfit(body):
    img = base_color_image(body)
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    rgb = px[..., :3]
    hue, sat, val = rgb_to_hsv(rgb)

    tris, cent, tuv, lv = face_data(body)
    tri_px = tuv * np.array([w, h])

    def sample(i):
        pts = np.vstack([tri_px[i], tri_px[i].mean(0, keepdims=True)])
        xs = np.clip(pts[:, 0].astype(int), 0, w - 1)
        ys = np.clip(pts[:, 1].astype(int), 0, h - 1)
        return hue[ys, xs], sat[ys, xs], val[ys, xs]

    shirt, shorts = np.zeros(len(tris), bool), np.zeros(len(tris), bool)
    for i in range(len(tris)):
        z, x = cent[i, 2], cent[i, 0]
        hh, ss, vv = sample(i)
        if 0.36 <= z <= 0.88:
            blue = (hh > 0.47) & (hh < 0.66) & (ss > 0.25)
            spot = (hh > 0.11) & (hh < 0.2) & (ss > 0.5) & (vv > 0.72)
            if (blue | spot).sum() >= 2:
                shirt[i] = True
        if 0.2 <= z <= 0.46 and abs(x) < 0.24:
            if ((ss < 0.25) & (vv > 0.45)).sum() >= 2:
                shorts[i] = True
    print(f"tenue : {shirt.sum()} triangles de chemise, {shorts.sum()} de short")

    m_shirt, m_shorts = np.zeros((h, w), bool), np.zeros((h, w), bool)
    raster(m_shirt, tri_px[shirt])
    raster(m_shorts, tri_px[shorts])
    m_shirt = blur(grow(m_shirt, 3), 2)
    m_shorts = blur(grow(m_shorts, 3), 2)

    # Chemise bleue à pois jaunes → t-shirt jaune uni (ombrage conservé).
    w_blue = smooth(0.2, 0.35, sat) * ((hue > 0.45) & (hue < 0.68))
    w_spot = smooth(0.45, 0.6, sat) * smooth(0.65, 0.78, val) * ((hue > 0.1) & (hue < 0.21))
    w_green = smooth(0.3, 0.45, sat) * smooth(0.45, 0.6, val) * ((hue >= 0.2) & (hue <= 0.45))
    w_shirt = m_shirt * np.maximum(np.maximum(w_blue, w_spot), w_green)
    # La chemise d'origine est assez sombre : on remonte la luminosité pour
    # obtenir un jaune vif (un jaune sombre paraît kaki).
    yh, ys, _ = rgb_to_hsv(np.array(hex_rgb("#FFC83D"), np.float32)[None, None, :])
    yellow = hsv_to_rgb(np.full_like(val, yh[0, 0]), np.full_like(val, ys[0, 0] * 0.9), np.clip(0.42 + 0.68 * val, 0, 1))
    rgb[:] = rgb * (1 - w_shirt[..., None]) + yellow * w_shirt[..., None]

    # Short blanc → jean.
    hue, sat, val = rgb_to_hsv(rgb)
    w_white = m_shorts * smooth(0.3, 0.18, sat) * smooth(0.4, 0.55, val)
    dh, ds, _ = rgb_to_hsv(np.array(hex_rgb("#3A6FB0"), np.float32)[None, None, :])
    denim = hsv_to_rgb(np.full_like(val, dh[0, 0]), np.full_like(val, ds[0, 0]), np.clip(val * 0.72, 0, 1))
    rgb[:] = rgb * (1 - w_white[..., None]) + denim * w_white[..., None]

    px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    img.update()


def shrink_textures():
    for im in bpy.data.images:
        if im.size[0] > TEX_SIZE:
            im.scale(TEX_SIZE, TEX_SIZE)
        im.file_format = "PNG"
        try:
            im.pack()
        except RuntimeError as e:
            print("pack", im.name, e)


# --------------------------------------------------------------------------
# 3. Armature
# --------------------------------------------------------------------------
PARENT = {
    "hips": "root", "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck", "jaw": "head",
    "upper_arm_L": "chest", "forearm_L": "upper_arm_L", "hand_L": "forearm_L",
    "upper_arm_R": "chest", "forearm_R": "upper_arm_R", "hand_R": "forearm_R",
    "thigh_L": "hips", "shin_L": "thigh_L", "foot_L": "shin_L",
    "thigh_R": "hips", "shin_R": "thigh_R", "foot_R": "shin_R",
    "tail_1": "hips", "tail_2": "tail_1", "tail_3": "tail_2", "tail_4": "tail_3", "tail_5": "tail_4",
    "prop_glasses": "head", "prop_umbrella": "hand_L",
}
NON_DEFORM = {"root", "prop_glasses", "prop_umbrella"}


EYES = [(-0.094, 1.144), (0.009, 1.144)]  # (x, z) des yeux du modèle normalisé


def load_rest():
    data = json.load(open(JOINTS, encoding="utf-8"))
    rest = {"root": (Vector((0, 0, 0)), Vector((0, 0.2, 0)))}
    for name, (h, t) in data["bones"].items():
        rest[name] = (Vector(h), Vector(t))
    # Os d'accessoires : à l'échelle ~0, l'accessoire se replie sur la tête
    # de l'os, placée à l'intérieur du corps pour rester invisible.
    grip = (rest["hand_L"][0] + rest["hand_L"][1]) / 2
    rest["prop_umbrella"] = (grip, grip + Vector((0, 0, 0.16)))
    gx = sum(e[0] for e in EYES) / 2
    gz = sum(e[1] for e in EYES) / 2
    rest["prop_glasses"] = (Vector((gx, -0.04, gz)), Vector((gx, -0.04, gz + 0.06)))
    return rest


REST = load_rest()


def least_aligned_axis(d):
    d = d.normalized()
    axes = [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))]
    return min(axes, key=lambda a: abs(a.dot(d)))


def build_armature():
    data = bpy.data.armatures.new("Perso_Rig")
    arm = bpy.data.objects.new("Perso_Rig", data)
    scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    order = ["root"] + [n for n in PARENT if n in REST]
    for name in order:
        h, t = REST[name]
        b = data.edit_bones.new(name)
        b.head, b.tail = h, t
        if name in PARENT:
            b.parent = data.edit_bones[PARENT[name]]
            b.use_connect = False
        b.align_roll(least_aligned_axis(t - h))
        b.use_deform = name not in NON_DEFORM
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    data.display_type = "STICK"
    return arm


# --------------------------------------------------------------------------
# 4. Poids
# --------------------------------------------------------------------------
VOXEL = 0.008  # taille de voxel du clone utilisé pour les poids automatiques


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def heat_weights(body, arm):
    """Poids automatiques calculés sur un clone remaillé en voxels (fermé,
    régulier), puis transférés au vrai maillage : la diffusion de chaleur
    échoue directement sur le maillage généré par IA."""
    proxy = body.copy()
    proxy.data = body.data.copy()
    proxy.name = "Proxy"
    scene.collection.objects.link(proxy)
    activate(proxy)
    rm = proxy.modifiers.new("remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = VOXEL
    bpy.ops.object.modifier_apply(modifier=rm.name)
    print(f"clone voxel : {len(proxy.data.vertices)} sommets")
    activate(proxy)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    filled = sum(1 for v in proxy.data.vertices if v.groups)
    print(f"clone : {filled}/{len(proxy.data.vertices)} sommets pondérés")
    for vg in proxy.vertex_groups:
        body.vertex_groups.new(name=vg.name)
    activate(body)
    dt = body.modifiers.new("dt", "DATA_TRANSFER")
    dt.object = proxy
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    bpy.ops.object.modifier_apply(modifier=dt.name)
    bpy.data.objects.remove(proxy)


def limb_of(name):
    for key in ("arm_L", "hand_L"):
        if name.endswith(key):
            return "armL"
    for key in ("arm_R", "hand_R"):
        if name.endswith(key):
            return "armR"
    if name.split("_")[0] in ("thigh", "shin", "foot"):
        return "leg" + name[-1]
    if name.startswith("tail"):
        return "tail"
    return "core"


def seg_dist(co, a, b):
    """Distance de chaque point au segment [a, b]."""
    a, b = np.array(a), np.array(b)
    ab = b - a
    t = np.clip(((co - a) @ ab) / max(float(ab @ ab), 1e-9), 0, 1)
    return np.linalg.norm(co - (a + t[:, None] * ab), axis=1)


def skin(body, arm):
    heat_weights(body, arm)
    # Les os d'accessoires sont exclus du calcul automatique mais doivent
    # déformer leurs propres objets (lunettes, parapluie).
    for b in arm.data.bones:
        if b.name.startswith("prop_"):
            b.use_deform = True
    body.parent = arm
    body.modifiers.new("Armature", "ARMATURE").object = arm
    names = [b.name for b in arm.data.bones if b.use_deform and not b.name.startswith("prop_")]
    idx = {vg.name: vg.index for vg in body.vertex_groups}
    n = len(body.data.vertices)
    W = np.zeros((n, len(names)), np.float32)
    col = {name: k for k, name in enumerate(names)}
    inv = {i: name for name, i in idx.items()}
    for v in body.data.vertices:
        for g in v.groups:
            name = inv.get(g.group)
            if name in col:
                W[v.index, col[name]] = g.weight
    co = body_coords(body)

    # Sommets sans poids (échec de la chaleur) : os le plus proche.
    empty = W.sum(1) < 1e-4
    if empty.any():
        segs = [(REST[nm][0], REST[nm][1]) for nm in names]
        for i in np.where(empty)[0]:
            p = Vector(co[i])
            dists = []
            for a, b in segs:
                ab = b - a
                t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
                dists.append((p - (a + ab * t)).length)
            W[i, int(np.argmin(dists))] = 1.0
        print(f"poids : {empty.sum()} sommets rattachés à l'os le plus proche")

    # Mélanges impossibles (main collée à la cuisse sur le clone voxel…) :
    # un sommet ne garde que les membres compatibles avec le membre le plus
    # proche (bras/jambe, bras/queue, gauche/droite sont incompatibles ; le
    # tronc est compatible avec tout).
    dist = np.stack([seg_dist(co, REST[nm][0], REST[nm][1]) for nm in names], 1)
    limb = [limb_of(nm) for nm in names]
    nearest = [limb[k] for k in dist.argmin(1)]
    cleaned = 0
    for i, g in enumerate(nearest):
        if g == "core":
            continue
        for k, lk in enumerate(limb):
            if lk != g and lk != "core" and W[i, k] > 0 and dist[i, k] > dist[i].min() + 0.03:
                cleaned += 1
                W[i, k] = 0
    lost = W.sum(1) < 1e-4
    W[lost, dist[lost].argmin(1)] = 1.0
    print(f"poids : {cleaned} influences incompatibles supprimées")

    # Mâchoire : tout ce qui est sous la ligne de bouche, devant la charnière.
    hinge = REST["jaw"][0]
    jw = (smooth(0.93, 0.905, co[:, 2]) * smooth(hinge.y + 0.03, hinge.y - 0.06, co[:, 1])
          * smooth(0.80, 0.85, co[:, 2]) * (np.abs(co[:, 0] - hinge.x) < 0.2))
    head_c, jaw_c = col["head"], col["jaw"]
    take = W[:, head_c] * jw + W[:, col["neck"]] * jw * 0.5
    W[:, jaw_c] += take
    W[:, head_c] -= W[:, head_c] * jw
    W[:, col["neck"]] -= W[:, col["neck"]] * jw * 0.5

    # 4 influences max, normalisées.
    order = np.argsort(-W, axis=1)
    keep = np.zeros_like(W, bool)
    np.put_along_axis(keep, order[:, :4], True, axis=1)
    W = np.where(keep, W, 0)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-8)

    for vg in list(body.vertex_groups):
        body.vertex_groups.remove(vg)
    groups = {name: body.vertex_groups.new(name=name) for name in names}
    for k, name in enumerate(names):
        vg = groups[name]
        nz = np.where(W[:, k] > 1e-3)[0]
        for i in nz:
            vg.add([int(i)], float(W[i, k]), "REPLACE")
    stats = {name: int((W[:, k] > 0.5).sum()) for k, name in enumerate(names)}
    print("poids (sommets > 0.5) :", stats)
    weak = [nm for nm, c in stats.items() if c == 0]
    if weak:
        print("ATTENTION os sans sommets dominants :", weak)


# --------------------------------------------------------------------------
# 5. Accessoires (bmesh, comme build_toboo.py)
# --------------------------------------------------------------------------
def material(name, color, rough=0.55, image=None, double=False, metal=0.0):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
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


def make_image(name, pixels):
    hh, ww = pixels.shape[:2]
    img = bpy.data.images.new(name, ww, hh, alpha=False)
    rgba = np.ones((hh, ww, 4), np.float32)
    rgba[..., :3] = pixels
    img.pixels.foreach_set(rgba.ravel())
    img.file_format = "PNG"
    try:
        img.pack()
    except RuntimeError:
        pass
    return img


def stripes(w, h, a, b, n, vertical):
    px = np.empty((h, w, 3), np.float32)
    idx = np.arange(w)[None, :].repeat(h, 0) if vertical else np.arange(h)[:, None].repeat(w, 1)
    size = (w if vertical else h)
    px[(idx * n // size) % 2 == 0] = hex_rgb(a)
    px[(idx * n // size) % 2 == 1] = hex_rgb(b)
    return px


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
        for v in verts:
            w = {weights: 1.0} if isinstance(weights, str) else weights(v.co)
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


def sphere(B, center, radii, mat, w, rot=None, segs=(24, 16), cut=None):
    verts = bmesh.ops.create_uvsphere(B.bm, u_segments=segs[0], v_segments=segs[1], radius=1.0, calc_uvs=True)["verts"]
    if cut is not None:
        bmesh.ops.delete(B.bm, geom=[v for v in verts if v.co.z < cut - 1e-6], context="VERTS")
        verts = [v for v in verts if v.is_valid]
    m = (Matrix.Translation(Vector(center)) @ (rot.to_matrix().to_4x4() if rot else Matrix.Identity(4))
         @ Matrix.Diagonal((*radii, 1.0)))
    bmesh.ops.transform(B.bm, matrix=m, verts=verts)
    B.finish(verts, mat, w)


def cylinder(B, p1, p2, r1, r2, mat, w, segs=16, caps=True):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    verts = bmesh.ops.create_cone(B.bm, cap_ends=caps, cap_tris=False, segments=segs, radius1=r1, radius2=r2,
                                  depth=d.length, calc_uvs=True)["verts"]
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.transform(B.bm, matrix=Matrix.Translation((p1 + p2) / 2) @ q.to_matrix().to_4x4(), verts=verts)
    B.finish(verts, mat, w)


def rx(deg):
    return Quaternion((1, 0, 0), math.radians(deg))


def ry(deg):
    return Quaternion((0, 1, 0), math.radians(deg))


def front_y(co, x, z, rx_=0.02, rz_=0.02):
    """Avant de la surface (y minimal) autour du point (x, z)."""
    m = (np.abs(co[:, 0] - x) < rx_) & (np.abs(co[:, 2] - z) < rz_)
    return float(co[m, 1].min()) if m.any() else None


def weight_from(arm, body, co_bone_names):
    """Fonction de poids qui recopie ceux du sommet du corps le plus proche."""
    co = body_coords(body)
    me = body.data
    inv = {vg.index: vg.name for vg in body.vertex_groups}

    def fn(p):
        i = int(np.argmin(((co - np.array(p)) ** 2).sum(1)))
        return {inv[g.group]: g.weight for g in me.vertices[i].groups if inv[g.group] in co_bone_names}
    return fn


def build_accessories(arm, body):
    co = body_coords(body)
    deform = {b.name for b in arm.data.bones if b.use_deform}
    glass = material("Verre", "#1B1D2A", 0.08)
    frame = material("Monture", "#FF4F9A", 0.35)
    umb = material("Parapluie", "#F2463A", 0.5, image=make_image("parapluie", stripes(256, 32, "#F2463A", "#FFD23F", 8, True)), double=True)
    metal = material("Manche", "#5A5F66", 0.35, metal=0.6)
    yellow = material("Jaune", "#FFD23F", 0.4)
    badge = material("Nuage", "#FFFFFF", 0.5)

    B = Builder()
    # Nuage blanc imprimé sur le t-shirt (côté gauche de la poitrine).
    cx, cz = 0.075, 0.66
    yf = front_y(co, cx, cz, 0.05, 0.04)
    torso_w = weight_from(arm, body, deform)
    for dx, dz, rx_, rz_ in ((-0.03, -0.006, 0.026, 0.02), (0.0, 0.008, 0.033, 0.027), (0.031, -0.006, 0.024, 0.019)):
        y = front_y(co, cx + dx, cz + dz, 0.012, 0.012) or yf
        sphere(B, (cx + dx, y + 0.004, cz + dz), (rx_, 0.01, rz_), badge, torso_w, segs=(16, 10))

    # Lunettes de soleil (os prop_glasses).
    eyes = EYES
    lens_y = min(front_y(co, ex, ez, 0.05, 0.045) for ex, ez in eyes) - 0.012
    for ex, ez in eyes:
        sphere(B, (ex, lens_y, ez), (0.047, 0.012, 0.039), glass, "prop_glasses")
        sphere(B, (ex, lens_y + 0.004, ez), (0.053, 0.01, 0.045), frame, "prop_glasses")
    mid = sum(e[0] for e in eyes) / 2
    cylinder(B, (eyes[0][0] + 0.045, lens_y, 1.152), (eyes[1][0] - 0.045, lens_y, 1.152), 0.007, 0.007, frame, "prop_glasses", segs=8)
    cylinder(B, (eyes[0][0] - 0.05, lens_y + 0.01, 1.15), (mid - 0.16, 0.03, 1.16), 0.006, 0.006, frame, "prop_glasses", segs=6)
    cylinder(B, (eyes[1][0] + 0.05, lens_y + 0.01, 1.15), (mid + 0.14, 0.03, 1.16), 0.006, 0.006, frame, "prop_glasses", segs=6)

    # Parapluie (os prop_umbrella), modélisé droit dans la main au repos.
    g = REST["prop_umbrella"][0]
    cylinder(B, g + Vector((0, 0, -0.04)), g + Vector((0, 0, 0.66)), 0.012, 0.012, metal, "prop_umbrella", segs=10)
    sphere(B, g + Vector((0, 0, 0.6)), (0.5, 0.5, 0.26), umb, "prop_umbrella", segs=(32, 16), cut=0.0)
    sphere(B, g + Vector((0, 0, 0.87)), (0.025, 0.025, 0.03), yellow, "prop_umbrella", segs=(10, 8))
    sphere(B, g + Vector((0, -0.02, -0.06)), (0.022, 0.035, 0.022), yellow, "prop_umbrella", segs=(10, 8))
    acc = B.to_object("Perso_Accessoires", arm)

    # Hiver : bonnet + écharpe.
    beanie = material("Bonnet", "#E2453B", 0.8)
    band = material("BonnetBord", "#F5F0E6", 0.85)
    scarf = material("Echarpe", "#FFB52E", 0.8, image=make_image("echarpe", stripes(64, 128, "#FFB52E", "#E8452E", 8, False)))
    W = Builder()
    tilt = rx(-15)
    center = Vector((-0.035, 0.075, 1.165))
    sphere(W, center, (0.178, 0.198, 0.15), beanie, "head", rot=tilt, segs=(32, 16), cut=0.0)
    sphere(W, center + tilt @ Vector((0, 0, 0.012)), (0.185, 0.205, 0.035), band, "head", rot=tilt, segs=(32, 12))
    sphere(W, center + tilt @ Vector((0, 0, 0.175)), (0.05, 0.05, 0.05), band, "head", segs=(16, 12))
    m = (np.abs(co[:, 2] - 0.835) < 0.015) & (co[:, 0] > -0.15) & (co[:, 0] < 0.15) & (co[:, 1] > -0.15) & (co[:, 1] < 0.25)
    nx = co[m, 0]
    ny = co[m, 1]
    ncx, ncy = (nx.min() + nx.max()) / 2, (ny.min() + ny.max()) / 2
    rxn, ryn = (nx.max() - nx.min()) / 2 + 0.025, (ny.max() - ny.min()) / 2 + 0.025
    sphere(W, (ncx, ncy, 0.835), (rxn, ryn, 0.045), scarf, "chest", segs=(24, 12))
    sphere(W, (ncx + 0.06, ncy - ryn + 0.01, 0.745), (0.042, 0.016, 0.095), scarf, "chest", rot=ry(-8))
    winter = W.to_object("Perso_Hiver", arm)
    print(f"cou : centre ({ncx:.3f},{ncy:.3f}) rayons ({rxn:.3f},{ryn:.3f}) ; verres à y={lens_y:.3f}")
    return acc, winter


# --------------------------------------------------------------------------
# 6. Poses et clips
# --------------------------------------------------------------------------
AXES = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "Z": Vector((0, 0, 1))}


def qrot(rots):
    q = Quaternion()
    for axis, deg in rots:
        q = Quaternion(AXES[axis], math.radians(deg)) @ q
    return q


def two_bone(upper, lower, target, pole):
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


SH = {"L": REST["upper_arm_L"][0], "R": REST["upper_arm_R"][0]}
WRIST_REST = {"L": REST["forearm_L"][1], "R": REST["forearm_R"][1]}
ELBOW_REST = {"L": REST["upper_arm_L"][1], "R": REST["upper_arm_R"][1]}
# Le bras droit du modèle est soudé au dos et au short : il reste près de sa
# pose d'origine (petits gestes seulement). Les grands gestes passent par le
# bras gauche, libre.
RELAX = {"L": Vector((0.27, 0.02, 0.27)), "R": WRIST_REST["R"].copy()}


def right_small(dx=0.0, dy=0.0, dz=0.0):
    return RELAX["R"] + Vector((dx, dy, dz))
POLE = {"L": Vector((0.4, 0.8, -0.4)), "R": Vector((-0.4, 0.8, -0.4))}
CHIN = Vector((-0.036, -0.198, 0.882))


def up_v(side, spread=0.24, height=0.42):
    s = 1 if side == "L" else -1
    return SH[side] + Vector((s * spread, -0.05, height))


def arm(pose, side, target, pole=None):
    part, elbow = two_bone(f"upper_arm_{side}", f"forearm_{side}", target, pole if pole is not None else POLE[side])
    pose.update(part)
    return elbow


def reach_with_hand(pose, side, tip, pole, iterations=8):
    """Place le BOUT de la main sur `tip` (la main prolonge l'avant-bras) :
    utile quand l'avant-bras est long et le bras court."""
    hand_len = (REST[f"hand_{side}"][1] - REST[f"hand_{side}"][0]).length
    tip = Vector(tip)
    wrist = tip - Vector((0, 0, hand_len))
    for _ in range(iterations):
        _, elbow = two_bone(f"upper_arm_{side}", f"forearm_{side}", wrist, pole)
        wrist = tip - (wrist - elbow).normalized() * hand_len
    return arm(pose, side, wrist, pole)


def arms(pose, tl, tr, pl=None, pr=None):
    arm(pose, "L", tl, pl)
    arm(pose, "R", tr, pr)


def legs(pose, root_z=0.0, hips_rot=(), lift_l=0.0, lift_r=0.0, inward=0.0):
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


def tail(pose, t, amp=8.0, freq=1):
    for k in range(1, 6):
        ph = TAU * freq * t - 0.7 * k
        pose[f"tail_{k}"] = {"rot": [("Z", amp * math.sin(ph)), ("Y", 0.5 * amp * math.sin(ph + 1))]}


def smooth_keys(t, ks):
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
    if t <= a or t >= d:
        return 0.0
    if t < b:
        u = (t - a) / (b - a)
    elif t > c:
        u = (d - t) / (d - c)
    else:
        return 1.0
    return u * u * (3 - 2 * u)


JAW_MAX = 9.0  # bouche fusionnée au maillage : ouverture limitée


def clip_idle(t):
    w = TAU * t
    br = 0.5 - 0.5 * math.cos(w)
    pose = {}
    legs(pose, root_z=-0.004 * br, hips_rot=[("Y", 1.5 * math.sin(w))])
    pose["spine"] = {"rot": [("Y", -1.0 * math.sin(w))]}
    pose["chest"] = {"rot": [("X", -2.0 * br)]}
    pose["head"] = {"rot": [("Y", -2.5 * math.sin(w)), ("X", 2.5 * br - 1), ("Z", 5 * math.sin(w + 0.8))]}
    lift = Vector((0, 0, 0.012 * br))
    arms(pose, RELAX["L"] + lift, RELAX["R"] + lift)
    tail(pose, t, amp=6)
    return pose


def clip_talk(t):
    w = TAU * t
    pose = {}
    legs(pose, hips_rot=[("Y", 1.5 * math.sin(w))])
    pose["chest"] = {"rot": [("Y", 2 * math.sin(w)), ("Z", 4 * math.sin(w))]}
    pose["head"] = {"rot": [("X", 3 * math.sin(2 * w)), ("Y", 3 * math.sin(w)), ("Z", 6 * math.sin(w + 1))]}
    jaw = JAW_MAX / 2 + JAW_MAX / 2 * math.sin(5 * w) * (0.75 + 0.25 * math.sin(2 * w))
    pose["jaw"] = {"rot": [("X", jaw)]}
    arms(pose, Vector((0.20, -0.20, 0.56 + 0.04 * math.sin(2 * w))),
         right_small(0.01, -0.02, 0.025 * math.sin(2 * w + 1.5)),
         Vector((0.5, 0.6, -0.6)))
    tail(pose, t, amp=6)
    return pose


def clip_wave(t):
    """Coucou du bras gauche : la pose de repos du modèle est déjà un coucou."""
    e = env(t, 0.0, 0.22, 0.78, 1.0)
    osc = math.sin(TAU * 3 * (t - 0.2) / 0.6) if 0.2 < t < 0.8 else 0.0
    pose = clip_idle(0)
    target = RELAX["L"].lerp(WRIST_REST["L"] + Vector((0.03 * osc * e, 0, 0)), e)
    pole = POLE["L"].lerp(ELBOW_REST["L"] - SH["L"], e)
    arm(pose, "L", target, pole)
    pose["hand_L"] = {"rot": [("Y", -18 * osc * e)]}
    pose["head"] = {"rot": [("Y", -6 * e), ("Z", 8 * e)]}
    pose["chest"] = {"rot": [("Y", -3 * e)]}
    pose["jaw"] = {"rot": [("X", 5 * e)]}
    tail(pose, t, amp=10, freq=2)
    return pose


def clip_jump(t):
    h = smooth_keys(t, [(0, 0), (0.16, -0.09), (0.40, 0.42, "out"), (0.58, 0.0, "in"),
                        (0.64, -0.07, "out"), (0.80, 0), (1, 0)])
    tuck = smooth_keys(t, [(0, 0), (0.30, 0), (0.42, 0.08), (0.54, 0), (1, 0)])
    bend = smooth_keys(t, [(0, 0), (0.16, 14), (0.32, -8), (0.48, 0), (0.64, 10), (0.80, 0), (1, 0)])
    a = smooth_keys(t, [(0, 0), (0.16, -1), (0.34, 1), (0.52, 1), (0.68, 0.15), (0.85, 0), (1, 0)])
    jaw = smooth_keys(t, [(0, 0), (0.30, JAW_MAX), (0.56, JAW_MAX), (0.70, 3), (1, 0)])
    pose = {}
    lift = max(h, 0.0) + tuck
    legs(pose, root_z=h, lift_l=lift, lift_r=lift)
    pose["spine"] = {"rot": [("X", bend)]}
    pose["head"] = {"rot": [("X", -0.6 * bend)]}
    pose["jaw"] = {"rot": [("X", jaw)]}
    back = SH["L"] + Vector((0.08, 0.22, -0.38))
    target = RELAX["L"].lerp(up_v("L"), a) if a > 0 else RELAX["L"].lerp(back, -a)
    arm(pose, "L", target, Vector((1.0, 0.4, -0.3)) if a > 0 else None)
    arm(pose, "R", right_small(-0.03 * abs(a), -0.03 * a, 0.05 * a))
    tail(pose, t, amp=14)
    return pose


def clip_sun(t):
    w = TAU * t
    pose = {}
    legs(pose, root_z=-0.035 * abs(math.sin(2 * w)), hips_rot=[("Y", 6 * math.sin(w)), ("Z", 9 * math.sin(w))])
    pose["spine"] = {"rot": [("Y", -4 * math.sin(w))]}
    pose["chest"] = {"rot": [("Z", -6 * math.sin(w))]}
    pose["head"] = {"rot": [("X", 6 * math.sin(2 * w)), ("Y", 8 * math.sin(w))]}
    pose["jaw"] = {"rot": [("X", JAW_MAX * (0.6 + 0.3 * math.sin(2 * w)))]}
    ul = 0.5 + 0.5 * math.sin(2 * w)
    arms(pose, RELAX["L"].lerp(up_v("L", 0.22), ul), right_small(-0.02, -0.02, 0.04 * math.sin(2 * w + 1)),
         Vector((1, 0.3, -0.3)))
    pose["prop_glasses"] = {"scale": (1, 1, 1)}
    tail(pose, t, amp=14, freq=2)
    return pose


def clip_cold(t):
    w = TAU * t
    pose = {}
    legs(pose, root_z=-0.02, inward=0.02)
    pose["spine"] = {"rot": [("X", 8)]}
    pose["chest"] = {"rot": [("X", 6), ("Y", 2.5 * math.sin(4 * w))]}
    pose["neck"] = {"rot": [("X", -6)]}
    pose["head"] = {"rot": [("X", -4), ("Z", 3 * math.sin(4 * w + 1)), ("Y", 2 * math.sin(4 * w))]}
    pose["jaw"] = {"rot": [("X", 2.5 + 2.5 * math.sin(8 * w))]}
    jitter = Vector((0, 0, 0.008 * math.sin(4 * w)))
    arms(pose, Vector((-0.06, -0.20, 0.62)) + jitter, right_small(0.04, -0.05, 0.06) - jitter,
         Vector((1, -0.3, -1)))
    tail(pose, t, amp=4, freq=4)
    return pose


def clip_rain(t):
    w = TAU * t
    pose = {}
    legs(pose, hips_rot=[("Y", 2 * math.sin(w))])
    pose["chest"] = {"rot": [("X", 4)]}
    pose["head"] = {"rot": [("X", -8), ("Z", 8 + 3 * math.sin(w))]}
    # Parapluie dans la main gauche, penché au-dessus de la tête.
    arms(pose, Vector((0.25, -0.17, 0.80 + 0.01 * math.sin(w))), right_small(0.03, -0.03, 0.03),
         Vector((1, 0.2, -1)))
    pose["prop_umbrella"] = {"abs": qrot([("X", -6), ("Y", -(8 + 3 * math.sin(w)))]), "scale": (1, 1, 1)}
    tail(pose, t, amp=4)
    return pose


def clip_cloud(t):
    w = TAU * t
    pose = {}
    legs(pose, hips_rot=[("Y", 3 * math.sin(w))])
    pose["chest"] = {"rot": [("Y", -2 * math.sin(w))]}
    pose["head"] = {"rot": [("Y", 10 + 2 * math.sin(w)), ("X", 4), ("Z", -6 + 4 * math.sin(w))]}
    # Bout de la main gauche posé sous le menton, coude en bas. Bras droit au repos.
    reach_with_hand(pose, "L", CHIN + Vector((0.01, -0.03, -0.035)), Vector((0.6, 0.0, -1)))
    arm(pose, "R", right_small(0.02, -0.02, 0.02))
    tail(pose, t, amp=5)
    return pose


CLIPS = [
    ("idle", 72, clip_idle, 2),
    ("talk", 36, clip_talk, 1),
    ("wave", 54, clip_wave, 1),
    ("jump", 45, clip_jump, 1),
    ("sun", 48, clip_sun, 2),
    ("cold", 24, clip_cold, 1),
    ("rain", 48, clip_rain, 2),
    ("cloud", 72, clip_cloud, 2),
]
DEFAULT_SCALE = {"prop_umbrella": HIDDEN, "prop_glasses": HIDDEN}
_LAST_Q = {}


def set_pose(arm_obj, pose):
    deltas = {}
    for bone in arm_obj.data.bones:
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
        pb = arm_obj.pose.bones[bone.name]
        pb.rotation_quaternion = basis
        pb.location = m.inverted() @ Vector(spec.get("loc", (0, 0, 0)))
        pb.scale = spec.get("scale", DEFAULT_SCALE.get(bone.name, (1, 1, 1)))


def use_action(arm_obj, act):
    ad = arm_obj.animation_data
    ad.action = act
    if hasattr(ad, "action_slot") and getattr(act, "slots", None) and ad.action_slot is None:
        ad.action_slot = act.slots[0]


def bake_clips(arm_obj):
    arm_obj.animation_data_create()
    actions = {}
    for name, frames, fn, step in CLIPS:
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm_obj.animation_data.action = act
        _LAST_Q.clear()
        keys = list(range(0, frames + 1, step))
        if keys[-1] != frames:
            keys.append(frames)
        for f in keys:
            set_pose(arm_obj, fn(f / frames))
            for pb in arm_obj.pose.bones:
                for path in ("rotation_quaternion", "location", "scale"):
                    pb.keyframe_insert(path, frame=f, group=pb.name)
        act.use_frame_range = True
        act.frame_start, act.frame_end = 0, frames
        actions[name] = act
    use_action(arm_obj, actions["idle"])
    scene.frame_set(0)
    return actions


# --------------------------------------------------------------------------
# 7. Export, vérification, aperçus
# --------------------------------------------------------------------------
def export_glb(path, objects, arm_obj):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    wanted = dict(
        filepath=path, export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_rest_position_armature=False,
        export_optimize_animation_size=False, export_skins=True,
        export_morph=False, export_yup=True, export_apply=False,
        export_image_format="JPEG", export_jpeg_quality=85,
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
        found[anim["name"]] = round(max(doc["accessors"][s["input"]]["max"][0] for s in anim["samplers"]), 2)
    print(f"{os.path.basename(path)}: {len(data) / 1024:.0f} Ko, animations {found}")
    missing = [n for n, *_ in CLIPS if n not in found]
    if missing:
        raise SystemExit(f"Clips manquants dans {path}: {missing}")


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
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    return cam


def aim(cam, loc, target):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


def render_previews(arm_obj, actions, cam, winter, folder):
    os.makedirs(folder, exist_ok=True)
    r = scene.render
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
        try:
            r.engine = engine
            break
        except TypeError:
            continue
    r.resolution_x, r.resolution_y, r.resolution_percentage = 300, 380, 100
    shots = [("idle", 0, "front"), ("idle", 0, "three"), ("talk", 9, "front"), ("wave", 30, "front"),
             ("jump", 18, "front"), ("sun", 12, "front"), ("cold", 6, "winter"), ("rain", 24, "front"),
             ("rain", 24, "three"), ("cloud", 36, "front"), ("cloud", 36, "three"), ("idle", 30, "winter3"),
             ("talk", 0, "face"), ("talk", 4, "face"), ("jump", 30, "front"), ("sun", 36, "three"),
             ("cold", 6, "three"), ("idle", 0, "back")]
    paths = []
    for i, (name, frame, view) in enumerate(shots):
        use_action(arm_obj, actions[name])
        scene.frame_set(frame)
        winter.hide_render = not view.startswith("winter")
        cam.data.lens = 90 if view == "face" else 40
        if view in ("three", "winter3"):
            aim(cam, (2.6, -2.7, 1.2), (0, 0, 0.8))
        elif view == "back":
            aim(cam, (0.6, 3.6, 1.0), (0, 0, 0.75))
        elif view == "face":
            aim(cam, (0, -1.8, 1.06), (-0.04, 0, 1.02))
        else:
            aim(cam, (0, -3.6, 0.9), (0, 0, 0.85))
        r.filepath = os.path.join(folder, f"{i:02d}_{name}_{view}.png")
        bpy.ops.render.render(write_still=True)
        paths.append(r.filepath)
    winter.hide_render = True
    contact_sheet(paths, os.path.join(folder, "planche.png"), cols=6)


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
    body = import_model()
    recolor_outfit(body)
    shrink_textures()
    arm_obj = build_armature()
    skin(body, arm_obj)
    acc, winter = build_accessories(arm_obj, body)
    actions = bake_clips(arm_obj)
    cam = setup_stage()

    winter.hide_set(True)
    export_glb(os.path.join(OUT_DIR, "singe.glb"), [arm_obj, body, acc], arm_obj)
    winter.hide_set(False)
    export_glb(os.path.join(OUT_DIR, "singe_froid.glb"), [arm_obj, body, acc, winter], arm_obj)
    winter.hide_set(True)
    winter.hide_render = True
    if PREVIEW_DIR:
        render_previews(arm_obj, actions, cam, winter, os.path.abspath(PREVIEW_DIR))
    if BLEND_PATH:
        use_action(arm_obj, actions["idle"])
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(BLEND_PATH), compress=True)
        print("blend:", BLEND_PATH)


main()
