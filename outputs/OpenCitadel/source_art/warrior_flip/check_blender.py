"""Inspect the editable action and deforming GLB on a fresh Blender import."""
import bpy, sys, math, json
import numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
assert bpy.app.background
clip=Path(sys.argv[sys.argv.index("--")+1]).resolve()
if clip.suffix==".glb":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps=60
    bpy.ops.import_scene.gltf(filepath=str(clip),bone_heuristic='BLENDER',disable_bone_shape=True)
else:
    bpy.ops.wm.open_mainfile(filepath=str(clip))
scene=bpy.context.scene
rig=next(o for o in scene.objects if o.type=='ARMATURE')
skin=next(o for o in scene.objects if o.type=='MESH')
print("reimport", [(o.name,o.type) for o in scene.objects],len(rig.pose.bones),len(skin.data.materials))
assert len(scene.objects)==2 and len(rig.pose.bones)==22 and len(skin.data.materials)==1
assert all(len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1.)<1.e-3 for v in skin.data.vertices)
assert all(math.isfinite(x) for v in skin.data.vertices for x in v.normal)
assert len(bpy.data.actions)==1
action=bpy.data.actions[0]
assert 'AirFrontFlip' in action.name and abs(action.frame_range[1]-action.frame_range[0]-30)<1.e-3
for track in rig.animation_data.nla_tracks:track.mute=True
rig.animation_data.action=action
b=rig.pose.bones
prev=None
max_jump=0.
min_clearance=10.
heights=[]
bend=[]
angle=0.
for i in range(31):
    scene.frame_set(int(action.frame_range[0])+i)
    bpy.context.view_layer.update()
    graph=bpy.context.evaluated_depsgraph_get()
    geo=skin.evaluated_get(graph)
    v=np.empty(3*len(geo.data.vertices),dtype=np.float32)
    geo.data.vertices.foreach_get('co',v)
    xyz=v.reshape((-1,3))
    assert np.all(np.isfinite(xyz))
    assert b['Root'].head.length<1.e-5
    assert (b['Weapon.R'].head-b['Hand.R'].head).length<.2
    h=b['Head'].head-b['Hips'].head
    theta=math.atan2(-h.y,h.z)
    if prev is not None:
        max_jump=max(max_jump,float(np.max(np.linalg.norm(xyz-prev,axis=1))))
        angle+=math.atan2(math.sin(theta-last),math.cos(theta-last))
    prev=xyz.copy()
    last=theta
    heights.append(float(xyz[:,2].min()))
    bend.append(h.z)
    # Test along the actual iron blade from the guard to the tip.
    mesh=BVHTree.FromObject(skin,graph)
    grip=b['Weapon.R'].matrix
    for t in np.linspace(.25,1.14,24):
        pt=rig.matrix_world @ (grip @ Vector((0,float(t),0)))
        min_clearance=min(min_clearance,mesh.find_nearest(skin.matrix_world.inverted() @ pt)[3])
    if i in (0,5,14,21,25,30):
        print(i,'torso',tuple(round(y,3) for y in h),'body bounds Z',round(heights[-1],3),round(float(xyz[:,2].max()),3))
assert bend[0]>.42 and bend[14]<-.42 and bend[-1]>.42
assert abs(math.degrees(angle)-360.)<3.
print(json.dumps(dict(source=clip.name,triangles=len(skin.data.loop_triangles),bones=len(b),frames=31,forward_turn=math.degrees(angle),min_blade_distance=min_clearance,max_vertex_frame_step=max_jump,body_low=min(heights))))
