"""Modeles low-poly des vehicules (stage 3), construits par code. Lancer par run.sh.

Toutes les cotes sont en pixels du sprite <dir>_idle_up.png, mesurees dans le
rectangle de carrosserie (CityVehicle.body_of), ligne 0 a l'avant ; les hauteurs
sont en unites du monde. UV en projection verticale sur ce rectangle, avant en
haut de l'image. Avant vers +Y dans Blender, donc -Z dans Godot.
"""
import os
import sys

import bmesh
import bpy

# 1 unite du monde = 3 px de sprite (CityVehicle.SPRITE_SCALE)
SCALE = 1.0 / 3.0
# Les parois lisent la projection rentree de 8 % : la tole, pas le trait du bord
INSET = 0.08
TOP, SIDE, BACK = 1.0, 0.7, 0.55
# Bas des roues et de la caisse au-dessus du sol (l'ombre plate passe dessous)
WHEEL_Z, BODY_Z = 0.4, 1.5


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def box(x0, y0, x1, y1, z0, z1):
    """Prisme droit : contour en px, hauteurs en unites"""
    return prism(rect(x0, y0, x1, y1), z0, z1)


def prism(outline, z0, z1):
    n = len(outline)
    points = [(x, y, z0) for x, y in outline] + [(x, y, z1) for x, y in outline]
    faces = [list(range(n)), list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]
    return points, faces


def frustum(base, top, z0, z1):
    """Habitacle : deux rectangles (x0, y0, x1, y1) de tailles differentes"""
    points, faces = prism(rect(*base), z0, z1)
    points[4:] = [(x, y, z1) for x, y in rect(*top)]
    return points, faces


def wheels(left, right, rows, z1):
    out = []
    for y0, y1 in rows:
        for x0, x1 in (left, right):
            out.append(box(x0, y0, x1, y1, WHEEL_Z, z1))
    return out


def truck(rows, cab_height, box_height, rear_wheels):
    """Camions 60 px de large : pare-chocs, capot, cabine au pare-brise incline,
    caisse, pare-chocs arriere. rows : longueur totale de la carrosserie"""
    hood = cab_height - 4.0
    # Profil de la cabine (ligne, hauteur) : pare-brise des lignes 23 a 35
    profile = [(23, BODY_Z), (23, hood), (35, cab_height), (58, cab_height), (58, BODY_Z)]
    n = len(profile)
    cab = [(x, y, z) for x in (7, 53) for y, z in profile]
    cab_faces = [list(range(n)), list(range(n, 2 * n))]
    cab_faces += [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]
    return [
        box(6, 0, 54, 6, BODY_Z, 4.0),
        box(7, 6, 53, 23, BODY_Z, hood),
        (cab, cab_faces),
        box(4, 58, 56, rows - 7, BODY_Z, box_height),
        box(1, rows - 7, 59, rows, BODY_Z, 4.0),
    ] + wheels((0, 7), (53, 60), [(11, 29), rear_wheels], 4.0)


def car():
    return [
        box(4, 0, 50, 80, BODY_Z, 5.0),
        # Pare-brise lignes 19-35, toit 35-59, lunette 59-74 ; vitres sur les flancs
        frustum((5, 19, 49, 74), (10, 35, 44, 59), 5.0, 9.0),
    ] + wheels((0, 4), (50, 54), [(5, 22), (59, 76)], 3.5)


# Pas de "scooter" : en volume il etait moins lisible que son sprite au bord de
# l'ecran ; sans .glb, le jeu garde le sprite.
# Nom (cle de GlobalGame.VEHICLES) : (taille de la carrosserie en px, parties)
MODELS = {
    "truck_big": ((60, 145), truck(145, 11.0, 16.0, (102, 120))),
    "truck_med": ((60, 114), truck(114, 10.0, 14.0, (85, 103))),
    "car": ((54, 80), car()),
}


def build(name, size, parts):
    width, length = size
    mesh = bmesh.new()
    uv_layer = mesh.loops.layers.uv.new("UVMap")
    color_layer = mesh.loops.layers.float_color.new("Color")
    for points, faces in parts:
        verts = [mesh.verts.new(((x - width / 2) * SCALE, (length / 2 - y) * SCALE, z)) for x, y, z in points]
        made = [mesh.faces.new([verts[i] for i in face]) for face in faces]
        bmesh.ops.recalc_face_normals(mesh, faces=made)
        xs = [p[0] for p in points]
        ys = [p[1] for p in points]
        middle = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)
        source = {vert: point for vert, point in zip(verts, points)}
        for face in made:
            face.normal_update()
            face.smooth = False
            normal = face.normal
            shade = TOP if normal.z > 0.6 else (BACK if normal.y < -0.6 else SIDE)
            upright = abs(normal.z) < 0.2
            for loop in face.loops:
                x, y, _z = source[loop.vert]
                if upright:
                    x = middle[0] + (x - middle[0]) * (1 - 2 * INSET)
                    y = middle[1] + (y - middle[1]) * (1 - 2 * INSET)
                # Blender compte v depuis le bas, l'export glTF le retourne
                loop[uv_layer].uv = (x / width, 1 - y / length)
                loop[color_layer] = (shade, shade, shade, 1.0)
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    data.calc_loop_triangles()
    count = len(data.loop_triangles)
    print(name, count, "triangles")
    if count > 120:
        raise ValueError("%s : %d triangles (120 au plus)" % (name, count))
    data.color_attributes.active_color_index = 0
    return bpy.data.objects.new(name, data)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    for name, (size, parts) in MODELS.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.collection.objects.link(build(name, size, parts))
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB",
                export_yup=True, export_materials="NONE", export_vertex_color="ACTIVE",
                export_cameras=False, export_lights=False, export_animations=False)


main()
