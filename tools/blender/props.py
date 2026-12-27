"""Arbres et mobilier low-poly (stage 3), construits par code. Lancer par run.sh.

Cotes en pixels du monde, Z en haut. Avant vers +Y dans Blender (-Z dans Godot) :
c'est le bras du lampadaire et l'assise du banc. Couleurs reprises de tree() et
furniture() dans tools/citySprites.py, ombrage cuit dans les sommets.
"""
import math
import os
import sys

import bmesh
import bpy
import mathutils

# Lumiere venue du nord-ouest, comme le reflet des arbres dessines
SUN = mathutils.Vector((-0.5, 0.4, 0.77)).normalized()

TRUNK = (88, 70, 58)
IRON = (40, 42, 54)
GLASS = (255, 232, 160)


def box(x0, y0, x1, y1, z0, z1, color):
    points = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    faces = [[4, 5, 6, 7]] + [[i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4] for i in range(4)]
    return points, faces, color


def prism(sides, radius, z0, z1, color, top=True):
    ring = [(radius * math.cos(2 * math.pi * i / sides), radius * math.sin(2 * math.pi * i / sides))
            for i in range(sides)]
    points = [(x, y, z) for z in (z0, z1) for x, y in ring]
    faces = [[i, (i + 1) % sides, (i + 1) % sides + sides, i + sides] for i in range(sides)]
    if top:
        faces.append(list(range(sides, 2 * sides)))
    return points, faces, color


def flat(half, z, color):
    """Carre a plat : fosse de l'arbre, couvercle de la poubelle"""
    points = [(-half, -half, z), (half, -half, z), (half, half, z), (-half, half, z)]
    return points, [[0, 1, 2, 3]], color


def ball(x, y, z0, z1, radius, color):
    """Feuillage facette : icosaedre (20 triangles) entre les hauteurs z0 et z1"""
    mesh = bmesh.new()
    bmesh.ops.create_icosphere(mesh, subdivisions=1, radius=1.0)
    mesh.verts.ensure_lookup_table()
    top = max(v.co.z for v in mesh.verts)
    wide = max(math.hypot(v.co.x, v.co.y) for v in mesh.verts)
    middle, half = (z0 + z1) / 2, (z1 - z0) / 2
    points = [(x + v.co.x / wide * radius, y + v.co.y / wide * radius, middle + v.co.z / top * half)
              for v in mesh.verts]
    faces = [[v.index for v in f.verts] for f in mesh.faces]
    mesh.free()
    return points, faces, color


MODELS = {
    "tree_big": [
        prism(5, 2.0, 0.0, 12.0, TRUNK, False),
        ball(0.0, 0.0, 7.0, 21.0, 11.0, (62, 128, 72)),
        ball(-2.5, 2.5, 15.0, 26.0, 7.0, (84, 140, 62)),
    ],
    "tree": [
        flat(4.5, 0.15, TRUNK),
        prism(4, 1.0, 0.0, 6.0, TRUNK, False),
        ball(0.0, 0.0, 5.0, 11.5, 4.5, (58, 116, 66)),
        ball(-1.0, 1.0, 9.0, 14.0, 3.0, (86, 148, 80)),
    ],
    "lamp": [
        box(-0.8, -0.8, 0.8, 0.8, 0.0, 26.0, IRON),
        box(-0.5, 0.8, 0.5, 1.5, 24.5, 25.5, IRON),
        box(-2.0, 1.0, 2.0, 5.0, 23.5, 25.5, IRON),
        box(-1.0, 2.0, 1.0, 4.0, 25.5, 26.0, GLASS),
    ],
    # Le dossier est au fond (-Y), l'assise regarde la rue
    "bench": [
        box(-5.0, -1.5, 5.0, 2.0, 1.8, 2.8, (126, 86, 54)),
        box(-5.0, -2.0, 5.0, -1.0, 2.8, 5.0, (168, 120, 74)),
        box(-4.5, -1.5, -3.5, 1.5, 0.0, 1.8, IRON),
        box(3.5, -1.5, 4.5, 1.5, 0.0, 1.8, IRON),
    ],
    "bin": [
        box(-2.5, -2.5, 2.5, 2.5, 0.0, 5.0, (58, 96, 92)),
        flat(1.5, 5.05, (34, 56, 56)),
    ],
    "hydrant": [
        prism(6, 2.5, 0.0, 4.0, (196, 62, 52)),
        prism(6, 1.5, 4.0, 5.5, (226, 90, 70)),
    ],
}


def build(name, parts):
    mesh = bmesh.new()
    color_layer = mesh.loops.layers.float_color.new("Color")
    for points, faces, color in parts:
        verts = [mesh.verts.new(p) for p in points]
        made = [mesh.faces.new([verts[i] for i in face]) for face in faces]
        # Une face seule (fosse, couvercle) regarde le ciel
        if len(made) > 1:
            bmesh.ops.recalc_face_normals(mesh, faces=made)
        for face in made:
            face.normal_update()
            face.smooth = False
            normal = face.normal
            if name.startswith("tree"):
                shade = 0.6 + 0.55 * max(normal.dot(SUN), 0.0)
            else:
                shade = 1.0 if normal.z > 0.6 else (0.55 if normal.y < -0.6 else 0.7)
            # Godot affiche la couleur des sommets telle quelle : pas de conversion
            rgba = [min(c / 255.0 * shade, 1.0) for c in color] + [1.0]
            for loop in face.loops:
                loop[color_layer] = rgba
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    data.calc_loop_triangles()
    count = len(data.loop_triangles)
    print(name, count, "triangles")
    if count > 60:
        raise ValueError("%s : %d triangles (60 au plus)" % (name, count))
    data.color_attributes.active_color_index = 0
    return bpy.data.objects.new(name, data)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    for name, parts in MODELS.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.collection.objects.link(build(name, parts))
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB",
                export_yup=True, export_materials="NONE", export_vertex_color="ACTIVE",
                export_cameras=False, export_lights=False, export_animations=False)


main()
