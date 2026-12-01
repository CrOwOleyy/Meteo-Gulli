# -*- coding: utf-8 -*-
"""Rendus 3D des éléments d'interface de Météo Toboo (Blender, sans interface).

    blender --background --factory-startup --python tools/blender/render_ui_assets.py -- \
        --out assets/ui [--monkey build/singe_perso/perso.blend] [--icons android/app/src/main/res]
        [--only clouds,sun,...]

Produit des PNG transparents (style dessin animé 3D, matières brillantes) :
    cloud.png, cloud_b.png, cloud_grey.png, cloud_dark.png   nuages volumineux
    sun_core.png, sun_rays.png                                soleil (rayons à part pour tourner)
    drop.png, flake.png, bolt.png, moon.png                   pluie, neige, éclair, lune
    logo.png                                                  « MÉTÉO TOBOO » en relief doré
    france.png + lib/core/france_3d_layout.dart               carte de France en relief + projection
    toboo_portrait.png, toboo_full.png                        le singe riggé (si --monkey)
"""
import math
import os
import re
import sys

import bmesh
import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Matrix, Vector

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.abspath(opt("--out", os.path.join(ROOT, "assets", "ui")))
MONKEY = opt("--monkey")
ICONS = opt("--icons")
ONLY = set(opt("--only", "").split(",")) - {""}
os.makedirs(OUT, exist_ok=True)


def wanted(name):
    return not ONLY or name in ONLY


# --------------------------------------------------------------------------
# Scène, lumières, matières
# --------------------------------------------------------------------------
def fresh_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_render()


def setup_render():
    sc = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = engine
            break
        except TypeError:
            continue
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    for attr, value in (("taa_render_samples", 64), ("use_raytracing", True), ("use_shadows", True)):
        try:
            setattr(sc.eevee, attr, value)
        except (AttributeError, TypeError):
            pass
    try:
        sc.view_settings.view_transform = "Standard"
        sc.view_settings.look = "None"
    except TypeError:
        pass
    world = bpy.data.worlds.new("Ciel")
    sc.world = world
    try:
        world.use_nodes = True
    except (AttributeError, TypeError):
        pass
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.72, 1.0, 1)  # ombres bleutées
    bg.inputs[1].default_value = 0.9
    key = bpy.data.objects.new("Cle", bpy.data.lights.new("Cle", "SUN"))
    key.data.energy = 3.4
    key.data.angle = math.radians(12)
    key.data.color = (1.0, 0.96, 0.88)
    key.rotation_euler = Euler((math.radians(52), 0, math.radians(-38)))
    rim = bpy.data.objects.new("Contre", bpy.data.lights.new("Contre", "SUN"))
    rim.data.energy = 2.2
    rim.data.color = (0.85, 0.93, 1.0)
    rim.rotation_euler = Euler((math.radians(-125), 0, math.radians(25)))
    for o in (key, rim):
        sc.collection.objects.link(o)
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.type = "ORTHO"
    cam.data.sensor_fit = "HORIZONTAL"
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def set_in(node, name, value):
    if name in node.inputs:
        node.inputs[name].default_value = value


def material(name, color, rough=0.45, coat=0.0, emission=0.0, sss=0.0, sheen=0.0, ramp=None, ramp_axis="Z"):
    """Matière Principled. ramp = [(position, '#hex'), ...] : dégradé selon un axe local."""
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except (AttributeError, TypeError):
        pass
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = (*srgb(color), 1)
    set_in(bsdf, "Base Color", rgb)
    set_in(bsdf, "Roughness", rough)
    set_in(bsdf, "Coat Weight", coat)
    set_in(bsdf, "Coat Roughness", 0.12)
    set_in(bsdf, "Subsurface Weight", sss)
    set_in(bsdf, "Subsurface Radius", (0.5, 0.7, 1.0))
    set_in(bsdf, "Subsurface Scale", 0.15)
    set_in(bsdf, "Sheen Weight", sheen)
    set_in(bsdf, "Emission Color", rgb)
    set_in(bsdf, "Emission Strength", emission)
    if ramp:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        cr = nt.nodes.new("ShaderNodeValToRGB")
        nt.links.new(tc.outputs["Generated"], sep.inputs[0])
        nt.links.new(sep.outputs[ramp_axis], cr.inputs["Fac"])
        els = cr.color_ramp.elements
        while len(els) > 1:
            els.remove(els[-1])
        for i, (pos, col) in enumerate(ramp):
            e = els[0] if i == 0 else els.new(pos)
            e.position = pos
            e.color = (*srgb(col), 1)
        nt.links.new(cr.outputs["Color"], bsdf.inputs["Base Color"])
        if emission > 0:
            nt.links.new(cr.outputs["Color"], bsdf.inputs["Emission Color"])
    return m


def link(obj, mat=None):
    bpy.context.scene.collection.objects.link(obj)
    if mat is not None and hasattr(obj.data, "materials"):
        obj.data.materials.append(mat)
    return obj


def clear_props():
    for o in list(bpy.context.scene.objects):
        if o.type not in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)


def mesh_points(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        ev = o.evaluated_get(dg)
        try:
            me = ev.to_mesh()
        except RuntimeError:
            continue
        mw = ev.matrix_world
        pts += [mw @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    return pts


def frame_front(cam, objs, rx, ry, margin=1.08, tilt=0.0):
    """Caméra orthographique de face (regarde +Y), cadrée sur les objets."""
    cam.data.type = "ORTHO"
    cam.rotation_euler = Euler((math.radians(90 - tilt), 0, 0))
    cam.location = (0, -20, 0)
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    pts = [inv @ p for p in mesh_points(objs)]
    xs, ys = [p.x for p in pts], [p.y for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    cam.location = cam.matrix_world @ Vector((cx, cy, 0))
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    cam.data.ortho_scale = max(w, h * rx / ry) * margin
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    sc.render.resolution_percentage = 100


def render(name):
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(OUT, f"{name}.png")
    bpy.ops.render.render(write_still=True)
    print("rendu:", sc.render.filepath)


def shade_smooth(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True


# --------------------------------------------------------------------------
# Accessoires météo
# --------------------------------------------------------------------------
CLOUD_SHAPES = {
    "cloud": [((0, 0, 0.42), 0.82), ((-0.82, 0, 0.12), 0.6), ((0.86, 0, 0.14), 0.62), ((-0.4, 0, 0.66), 0.55),
              ((0.42, 0, 0.7), 0.58), ((-1.25, 0, -0.12), 0.42), ((1.3, 0, -0.1), 0.42)],
    "cloud_b": [((0, 0, 0.3), 0.7), ((-0.7, 0, 0.18), 0.62), ((0.72, 0, 0.05), 0.55), ((-0.2, 0, 0.75), 0.6),
                ((0.5, 0, 0.55), 0.5), ((-1.25, 0, -0.05), 0.45), ((1.2, 0, -0.12), 0.4)],
}


def make_cloud(shape, mat):
    mb = bpy.data.metaballs.new("Nuage")
    mb.resolution = 0.05
    mb.render_resolution = 0.025
    mb.threshold = 0.55
    for (x, y, z), r in CLOUD_SHAPES[shape]:
        for dy in (-0.18, 0.18):
            e = mb.elements.new()
            e.co = (x, y + dy, z)
            e.radius = r * 1.25
    # base un peu aplatie
    for i in range(9):
        e = mb.elements.new()
        e.co = (-1.3 + i * 0.325, 0, -0.18)
        e.radius = 0.62
    return link(bpy.data.objects.new("Nuage", mb), mat)


def render_clouds(cam):
    mats = {
        "cloud": material("NuageBlanc", "#FFFFFF", rough=0.6, sss=0.25, sheen=0.4),
        "cloud_b": material("NuageBlanc2", "#FFFFFF", rough=0.6, sss=0.25, sheen=0.4),
        "cloud_grey": material("NuageGris", "#C7D0DE", rough=0.6, sss=0.2, sheen=0.3),
        "cloud_dark": material("NuageOrage", "#6E7A90", rough=0.65, sss=0.1, sheen=0.2),
    }
    for name, mat in mats.items():
        if not wanted(name) and not wanted("clouds"):
            continue
        clear_props()
        obj = make_cloud("cloud_b" if name == "cloud_b" else "cloud", mat)
        frame_front(cam, [obj], 640, 400, margin=1.06)
        render(name)


def render_sun(cam):
    if not (wanted("sun") or wanted("sun_core") or wanted("sun_rays")):
        return
    clear_props()
    core_mat = material("SoleilCoeur", "#FFC62E", rough=0.35, coat=0.7, emission=0.55,
                        ramp=[(0.0, "#FF8A00"), (0.55, "#FFC21C"), (1.0, "#FFF1A0")])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0)
    core = bpy.context.active_object
    shade_smooth(core)
    core.data.materials.append(core_mat)
    ray_mat = material("Rayons", "#FF9F1C", rough=0.3, coat=0.6, emission=0.35,
                       ramp=[(0.0, "#FF7A00"), (1.0, "#FFC93C")])
    rays = []
    for i in range(12):
        a = i * math.tau / 12
        bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.24, radius2=0.03, depth=0.62)
        r = bpy.context.active_object
        r.rotation_euler = Euler((0, a, 0))  # le cône (axe Z) tourne dans le plan XZ
        r.location = (math.sin(a) * 1.38, 0, math.cos(a) * 1.38)
        r.modifiers.new("lisse", "SUBSURF").levels = 1
        shade_smooth(r)
        r.data.materials.append(ray_mat)
        rays.append(r)
    frame_front(cam, [core] + rays, 512, 512, margin=1.04)
    for r in rays:
        r.hide_render = True
    render("sun_core")
    for r in rays:
        r.hide_render = False
    core.hide_render = True
    render("sun_rays")


def render_drop(cam):
    if not wanted("drop"):
        return
    clear_props()
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=1.0)
    d = bpy.context.active_object
    for v in d.data.vertices:
        z = v.co.z
        if z > 0:
            k = (1 - z) ** 0.85
            v.co.x *= k
            v.co.y *= k
            v.co.z = z * 1.9
    shade_smooth(d)
    d.data.materials.append(material("Goutte", "#2E9BF0", rough=0.08, coat=1.0, emission=0.25,
                                     ramp=[(0.0, "#1C6FE0"), (1.0, "#8FDCFF")]))
    frame_front(cam, [d], 256, 384, margin=1.08)
    render("drop")


def render_flake(cam):
    if not wanted("flake"):
        return
    clear_props()
    parts = []

    def bar(length, width, angle, offset=(0, 0)):
        bpy.ops.mesh.primitive_cube_add(size=1)
        b = bpy.context.active_object
        b.scale = (width, 0.2, length)
        b.rotation_euler = Euler((0, angle, 0))
        dx, dz = math.sin(angle) * length / 2, math.cos(angle) * length / 2
        b.location = (offset[0] + dx, 0, offset[1] + dz)
        parts.append(b)

    for i in range(6):
        a = i * math.tau / 6
        bar(1.0, 0.17, a)
        bx, bz = math.sin(a) * 0.6, math.cos(a) * 0.6
        bar(0.34, 0.12, a + 0.75, (bx, bz))
        bar(0.34, 0.12, a - 0.75, (bx, bz))
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    f = bpy.context.active_object
    rm = f.modifiers.new("union", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.025
    sm = f.modifiers.new("doux", "SMOOTH")
    sm.iterations = 6
    shade_smooth(f)
    f.data.materials.append(material("Flocon", "#DDF2FF", rough=0.15, coat=1.0, emission=0.1, sss=0.2,
                                     ramp=[(0.0, "#9FD4FF"), (1.0, "#FFFFFF")]))
    f.rotation_euler = Euler((math.radians(28), math.radians(12), math.radians(8)))  # montre l'épaisseur
    frame_front(cam, [f], 320, 320, margin=1.06)
    render("flake")


def render_bolt(cam):
    if not wanted("bolt"):
        return
    clear_props()
    pts = [(0.18, 1.0), (-0.42, -0.02), (-0.02, -0.02), (-0.28, -1.0), (0.46, 0.2), (0.06, 0.2), (0.42, 1.0)]
    bm = bmesh.new()
    verts = [bm.verts.new((x, 0, z)) for x, z in pts]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += 0.3
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Eclair")
    bm.to_mesh(me)
    bm.free()
    b = link(bpy.data.objects.new("Eclair", me), material("Eclair", "#FFD21F", rough=0.3, coat=0.8, emission=0.5,
                                                          ramp=[(0.0, "#FF9A00"), (1.0, "#FFF08A")]))
    bev = b.modifiers.new("biseau", "BEVEL")
    bev.width = 0.06
    bev.segments = 4
    shade_smooth(b)
    b.rotation_euler = Euler((math.radians(-12), 0, math.radians(-28)))  # montre la tranche orangée
    frame_front(cam, [b], 256, 384, margin=1.08)
    render("bolt")


def render_moon(cam):
    if not wanted("moon"):
        return
    clear_props()
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=1.0)
    moon = bpy.context.active_object
    # Découpe traversante (sphère étirée en profondeur) : vrai croissant de face.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=0.86, location=(0.5, 0, 0.32))
    cutter = bpy.context.active_object
    cutter.scale = (1, 3, 1)
    cutter.hide_render = True
    cutter.display_type = "WIRE"
    boo = moon.modifiers.new("croissant", "BOOLEAN")
    boo.operation = "DIFFERENCE"
    boo.object = cutter
    shade_smooth(moon)
    moon.data.materials.append(material("Lune", "#FFE58A", rough=0.45, coat=0.4, emission=0.35,
                                        ramp=[(0.0, "#FFC94A"), (1.0, "#FFF6C8")]))
    frame_front(cam, [moon], 384, 384, margin=1.06)
    render("moon")


# --------------------------------------------------------------------------
# Logo en relief
# --------------------------------------------------------------------------
def text_obj(body, size, font, mat, extrude, offset, z, depth_y=0.0):
    cu = bpy.data.curves.new(body, "FONT")
    cu.body = body
    cu.font = font
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.extrude = extrude
    cu.bevel_depth = 0.035 * size
    cu.bevel_resolution = 4
    cu.offset = offset
    o = bpy.data.objects.new(body, cu)
    o.rotation_euler = Euler((math.radians(90), 0, 0))
    o.location = (0, depth_y, z)
    return link(o, mat)


def render_logo(cam):
    if not wanted("logo"):
        return
    clear_props()
    font = bpy.data.fonts.load(os.path.join(ROOT, "assets", "fonts", "Fredoka-Variable.ttf"))
    gold = material("Or", "#FFC93C", rough=0.22, coat=1.0, emission=0.15,
                    ramp=[(0.0, "#FF8F0A"), (0.45, "#FFC21C"), (1.0, "#FFF4A8")], ramp_axis="Y")
    white = material("Blanc", "#FFFFFF", rough=0.25, coat=1.0, emission=0.1,
                     ramp=[(0.0, "#B9DDFF"), (1.0, "#FFFFFF")], ramp_axis="Y")
    navy = material("Contour", "#0B2F6B", rough=0.35, coat=0.6)
    objs = [
        text_obj("TOBOO", 1.0, font, gold, 0.16, 0.035, -0.42),
        text_obj("TOBOO", 1.0, font, navy, 0.1, 0.1, -0.42, depth_y=0.12),
        text_obj("MÉTÉO", 0.5, font, white, 0.1, 0.02, 0.36),
        text_obj("MÉTÉO", 0.5, font, navy, 0.06, 0.06, 0.36, depth_y=0.1),
    ]
    frame_front(cam, objs, 1000, 560, margin=1.05, tilt=8)
    render("logo")


# --------------------------------------------------------------------------
# Carte de France en relief
# --------------------------------------------------------------------------
def read_france_geo():
    src = open(os.path.join(ROOT, "lib", "core", "france_geo.dart"), encoding="utf-8").read()

    def block(name):
        m = re.search(rf"{name} = <\(double, double\)>\[(.*?)\];", src, re.S)
        return [(float(a), float(b)) for a, b in re.findall(r"\((-?\d+\.\d+), (-?\d+\.\d+)\)", m.group(1))]

    bounds = {k: float(v) for k, v in re.findall(r"_(west|east|north|south) = (-?\d+\.?\d*)", src)}
    cities = [(n, float(a), float(b)) for n, a, b in re.findall(r"MapCity\('([^']+)', (-?[\d.]+), (-?[\d.]+)\)", src)]
    return block("mainland"), block("corsica"), bounds, cities


KX = math.cos(math.radians(46.5))


def smooth_outline(pts, bounds, steps=6):
    """Même lissage que FranceGeo.path (courbes quadratiques par les milieux)."""
    p = [Vector(((lon - bounds["west"]) * KX, lat - bounds["south"])) for lon, lat in pts]
    out = []
    n = len(p)
    for i in range(n):
        a = (p[i - 1] + p[i]) / 2
        b = (p[i] + p[(i + 1) % n]) / 2
        for s in range(steps):
            t = s / steps
            out.append((1 - t) ** 2 * a + 2 * (1 - t) * t * p[i] + t * t * b)
    return out


def slab(outline, height, top_mat_idx=0, side_mat_idx=1):
    bm = bmesh.new()
    bottom = [bm.verts.new((v.x, v.y, 0)) for v in outline]
    top = [bm.verts.new((v.x, v.y, height)) for v in outline]
    ft = bm.faces.new(top)
    ft.material_index = top_mat_idx
    fb = bm.faces.new(list(reversed(bottom)))
    fb.material_index = side_mat_idx
    n = len(outline)
    for i in range(n):
        f = bm.faces.new((bottom[i], bottom[(i + 1) % n], top[(i + 1) % n], top[i]))
        f.material_index = side_mat_idx
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def render_france(cam):
    if not wanted("france"):
        return
    clear_props()
    mainland, corsica, bounds, cities = read_france_geo()
    height = 0.6
    orange = material("France", "#FFB36B", rough=0.35, coat=0.6,
                      ramp=[(0.0, "#FF8C42"), (1.0, "#FFD7A0")], ramp_axis="Y")
    side = material("Bord", "#FFFFFF", rough=0.3, coat=0.8)
    objs = []
    for name, pts in (("Metropole", mainland), ("Corse", corsica)):
        bm = slab(smooth_outline(pts, bounds), height)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        o = link(bpy.data.objects.new(name, me))
        o.data.materials.append(orange)
        o.data.materials.append(side)
        bev = o.modifiers.new("biseau", "BEVEL")
        bev.width = 0.09
        bev.segments = 4
        bev.limit_method = "ANGLE"
        objs.append(o)
    # caméra inclinée de 38° vers le nord, comme un plateau télé
    tilt = math.radians(38)
    cam.data.type = "ORTHO"
    cam.rotation_euler = Euler((tilt, 0, 0))
    w = (bounds["east"] - bounds["west"]) * KX
    h = bounds["north"] - bounds["south"]
    center = Vector((w / 2, h / 2, 0))
    cam.location = center + Vector((0, -math.sin(tilt) * 30, math.cos(tilt) * 30))
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    pts = [inv @ p for p in mesh_points(objs)]
    xs, ys = [p.x for p in pts], [p.y for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    cam.location = cam.matrix_world @ Vector((cx, cy, 0))
    rx, ry = 900, 760
    cam.data.ortho_scale = max(max(xs) - min(xs), (max(ys) - min(ys)) * rx / ry) * 1.04
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    bpy.context.view_layer.update()
    render("france")
    # Homographie (plan du dessus de la carte) : (X = (lon-ouest)·kx, Y = lat-sud) → (u, v)
    src, dst = [], []
    for X, Y in ((0, 0), (w, 0), (w, h), (0, h), (w / 2, h / 2)):
        uv = world_to_camera_view(sc, cam, Vector((X, Y, height)))
        src.append((X, Y))
        dst.append((uv.x, 1 - uv.y))
    A, b = [], []
    for (X, Y), (u, v) in zip(src, dst):
        A.append([X, Y, 1, 0, 0, 0, -u * X, -u * Y]); b.append(u)
        A.append([0, 0, 0, X, Y, 1, -v * X, -v * Y]); b.append(v)
    hcoef = np.linalg.lstsq(np.array(A), np.array(b), rcond=None)[0].tolist() + [1.0]
    dart = [
        "// Généré par tools/blender/render_ui_assets.py : ne pas modifier à la main.",
        "",
        "/// Projection de la carte en relief (assets/ui/france.png).",
        "abstract final class France3dLayout {",
        f"  static const double aspect = {rx / ry:.6f};",
        "",
        "  /// Homographie (lon, lat) → (u, v) normalisés, origine en haut à gauche.",
        "  static const List<double> h = [",
        *[f"    {c:.10f}," for c in hcoef],
        "  ];",
        "  static const double west = " + f"{bounds['west']};",
        "  static const double south = " + f"{bounds['south']};",
        f"  static const double kx = {KX:.10f};",
        "",
        "  static (double, double) project(double lat, double lon) {",
        "    final x = (lon - west) * kx, y = lat - south;",
        "    final w = h[6] * x + h[7] * y + h[8];",
        "    return ((h[0] * x + h[1] * y + h[2]) / w, (h[3] * x + h[4] * y + h[5]) / w);",
        "  }",
        "}",
        "",
    ]
    path = os.path.join(ROOT, "lib", "core", "france_3d_layout.dart")
    open(path, "w", encoding="utf-8").write("\n".join(dart))
    print("projection:", path)


# --------------------------------------------------------------------------
# Le singe riggé
# --------------------------------------------------------------------------
def render_monkey(blend):
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(blend))
    sc = bpy.context.scene
    for o in list(sc.objects):
        if o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)
    cam = setup_render()
    # Ambiance chaude pour garder la fourrure bien brune.
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (1.0, 0.93, 0.85, 1)
    bg.inputs[1].default_value = 0.85
    rig = next(o for o in sc.objects if o.type == "ARMATURE")
    body = [o for o in sc.objects if o.type == "MESH" and not o.hide_render]
    ad = rig.animation_data
    act = bpy.data.actions.get("idle")
    if ad and act:
        ad.action = act
        if hasattr(ad, "action_slot") and getattr(act, "slots", None):
            ad.action_slot = act.slots[0]
    sc.frame_set(0)
    bpy.context.view_layer.update()
    # silhouette entière, de trois quarts
    cam.data.type = "ORTHO"
    cam.rotation_euler = Euler((math.radians(85), 0, math.radians(22)))
    cam.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    pts = [inv @ p for p in mesh_points(body)]
    xs, ys = [p.x for p in pts], [p.y for p in pts]
    cam.location = cam.matrix_world @ Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, 30))
    rx, ry = 560, 820
    cam.data.ortho_scale = max(max(xs) - min(xs), (max(ys) - min(ys)) * rx / ry) * 1.06
    sc.render.resolution_x, sc.render.resolution_y = rx, ry
    render("toboo_full")
    # portrait : la tête, légèrement de trois quarts
    head = rig.pose.bones["head"]
    hw = rig.matrix_world @ ((head.head + head.tail) / 2)
    cam.rotation_euler = Euler((math.radians(86), 0, math.radians(16)))
    bpy.context.view_layer.update()
    fwd = cam.matrix_world.to_3x3() @ Vector((0, 0, -1))
    cam.location = hw - fwd * 30 + Vector((0, 0, -0.03))
    cam.data.ortho_scale = 0.62
    sc.render.resolution_x = sc.render.resolution_y = 512
    render("toboo_portrait")


def launcher_icons(res_dir):
    """Icône d'appli : portrait du singe sur un disque turquoise."""
    import bpy as _bpy
    src = os.path.join(OUT, "toboo_portrait.png")
    im = _bpy.data.images.load(src)
    size = im.size[0]
    px = np.empty(size * size * 4, np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(size, size, 4)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    dist = np.hypot(xx - size / 2 + 0.5, yy - size / 2 + 0.5)
    circle = np.clip(size * 0.48 - dist, 0, 1)[..., None]
    top, bottom = np.array([0.243, 0.839, 0.890]), np.array([0.059, 0.608, 0.839])
    grad = bottom + (top - bottom) * (yy / size)[..., None]
    a = px[..., 3:4]
    rgb = px[..., :3] * a + grad * (1 - a)
    out = np.concatenate([rgb, circle], axis=2).astype(np.float32)
    for folder, dim in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        img = _bpy.data.images.new(f"icon_{folder}", size, size, alpha=True)
        img.pixels.foreach_set(out.ravel())
        img.scale(dim, dim)
        path = os.path.join(res_dir, f"mipmap-{folder}", "ic_launcher.png")
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
    print("icônes:", res_dir)


def main():
    fresh_scene()
    cam = bpy.context.scene.camera
    render_clouds(cam)
    render_sun(cam)
    render_drop(cam)
    render_flake(cam)
    render_bolt(cam)
    render_moon(cam)
    render_logo(cam)
    render_france(cam)
    if MONKEY and (wanted("monkey")):
        render_monkey(MONKEY)
        if ICONS:
            launcher_icons(os.path.abspath(ICONS))


main()
