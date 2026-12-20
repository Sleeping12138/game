"""Build a pair of opaque pines in a NEW Blender background session.
Adapted from riverfjs/stylized-tree blender/{tree_kit,plant_kit}.py,
Copyright (c) 2026 riverfjs, MIT. See ../LICENSE in this skill.
"""
import argparse
from math import cos, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector


def color(rgb):
    return tuple(((byte / 255 + 0.055) / 1.055)**2.4 for byte in bytes.fromhex(rgb)) + (1.0,)


BARK = ('795043', '925e40', '673e3a')
FOLIAGE = ('1d4342', '285952', '397866', '549966', '92b965', 'b0c873')
# Base, height, horizontal radius, offshoot count. Tail is 4.5 m above the roots.
LAYERS = ((1.26, 1.67, 1.35, 3), (1.95, 1.58, 1.12, 2),
          (2.64, 1.35, .92, 1), (3.27, 1.23, .63, 0))


def palette_material():
    material = bpy.data.materials.new('PinePalette')
    if material.node_tree is None:
        material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    colors = nodes.new('ShaderNodeVertexColor')
    colors.layer_name = 'Tint'
    colors.location = (-400, 160)
    bsdf = nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = .97
    links.new(colors.outputs['Color'], bsdf.inputs['Base Color'])
    return material


def wood(bm, far):
    count = 5 if far else 7
    previous = []
    for z, radius in ([(0, .34)] if far else [(0, .44), (.31, .29)]) + [(1.83, .17)]:
        ring = [bm.verts.new((radius*cos(i*tau/count), radius*sin(i*tau/count), z))
                for i in range(count)]
        if previous:
            for i in range(count):
                face = bm.faces.new((previous[i-1], previous[i], ring[i], ring[i-1]))
                face.material_index = i % len(BARK)
        previous = ring
    if not far:
        for i in range(4):
            yaw = tau * i/4 + .24
            rot = Matrix.Rotation(yaw, 3, 'Z')
            verts = [bm.verts.new(rot @ Vector(v)) for v in
                     ((.20, -.16, .01), (.73, 0, .01), (.20, .16, .01), (.20, 0, .52))]
            for j in range(2):
                face = bm.faces.new((verts[j], verts[j+1], verts[3]))
                face.material_index = 2-j


def add_layer(bm, center, axes, angle, hue, tilt):
    # Spawn.layer reduced to a single, sharply tapered 20-triangle whorl.
    transform = (Matrix.Translation(Vector(center)) @ Matrix.Rotation(angle, 4, 'Z')
                 @ Matrix.Rotation(tilt, 4, 'Y') @ Matrix.Diagonal((*axes, 1.0)))
    layer = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)['verts']
    for v in layer:
        z = v.co.z
        v.co.xy *= 1.18 if z < 0 else .73
        v.co.z = -.12 if z < -.8 else (.0 if z < 0.0 else (.47 if z < .8 else 1.0))
    bmesh.ops.transform(bm, matrix=transform, verts=layer)
    bm.normal_update()
    for f in {face for v in layer for face in v.link_faces}:
        n = f.normal
        light = -1 if n.z < 0.0 else int(n.z > .50 or (n.x < -.55 and n.z > .32))
        f.material_index = len(BARK) + max(0, min(len(FOLIAGE)-1, hue + light))


def crown(bm, far):
    for i, (z, h, radius, count) in enumerate(LAYERS):
        x, y, angle = .046 * i, -.030 * i, .39 + i * 1.3
        add_layer(bm, (x, y, z), (radius, .97*radius, h), angle, i+1, .04)
        if far:
            continue
        for j in range(count):
            a = angle + tau * j/count
            r = radius * (.50 if j == 1 else .55)
            location = (x + cos(a)*radius*.73, y + sin(a)*radius*.73, z - .02 + .16*j)
            add_layer(bm, location, (r, r*.91, h*.69), a, i+1+(j%2), -.16)


def pine(name, far, material):
    bm = bmesh.new()
    wood(bm, far)
    crown(bm, far)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    mesh.materials.append(material)
    colors = mesh.color_attributes.new('Tint', 'FLOAT_COLOR', 'CORNER')
    palette = tuple(map(color, BARK + FOLIAGE))
    # crown_normals: retain faceted detail, mix in the whole ellipsoid normal.
    normals = []
    for face in mesh.polygons:
        idx = face.material_index
        face.material_index = 0
        face.use_smooth = True
        for i in face.loop_indices:
            colors.data[i].color = palette[idx]
            p = mesh.vertices[mesh.loops[i].vertex_index].co
            outward = Vector((p.x/2, p.y/2, (p.z-2.25)/3)).normalized()
            normals.append(face.normal.lerp(outward, .30 if idx >= len(BARK) else 0).normalized())
    mesh.normals_split_custom_set(normals)
    assert len(mesh.polygons) <= (100 if far else 240)
    assert abs(max(v.co.z for v in mesh.vertices)-4.5) < .005
    assert all(p.area > 1.e-5 for p in mesh.polygons)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--out', type=Path, required=True)
    out = parser.parse_args(sys.argv[sys.argv.index('--')+1:]).out.resolve()
    if not bpy.app.background or bpy.data.filepath:
        raise RuntimeError('Use --background --factory-startup in a separate Blender process.')
    out.mkdir(parents=True, exist_ok=True)
    if any(out.glob('pine*.glb')) or (out / 'pine.blend').exists():
        raise FileExistsError('Select a new, empty version directory.')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = palette_material()
    for far in (False, True):
        obj = pine('PineFar' if far else 'Pine', far, material)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        path = out / ('pine_far.glb' if far else 'pine.glb')
        bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True,
                                  export_vertex_color='ACTIVE', use_selection=True,
                                  export_cameras=False, export_lights=False, export_animations=False)
        print('Exported', path, 'triangles', len(obj.data.polygons))
        obj.select_set(False)
        obj.hide_set(far)
        obj.hide_render = far
    bpy.ops.wm.save_as_mainfile(filepath=str(out / 'pine.blend'))


if __name__ == '__main__':
    main()
