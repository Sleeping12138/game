"""In Blender, test deformed sword faces against the hero excluding the holding hand and its forearm."""
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

arm=next(o for o in bpy.data.objects if o.type=='ARMATURE')
body=bpy.data.objects["Warrior"]
sword=bpy.data.objects["RustSword"]
labels=[body.vertex_groups[max(v.groups,key=lambda a:a.weight).group].name for v in body.data.vertices]
mask=np.array([n not in ('Hand.R','Forearm.R','Weapon.R') for n in labels])
indices=[list(face.vertices) for face in body.data.polygons if all(mask[v] for v in face.vertices)]
parts=['/'.join(set(labels[v]for v in f))for f in indices]
sword_indices=[list(face.vertices) for face in sword.data.polygons]
def world_xyz(dg,o):
    u=o.evaluated_get(dg)
    out=np.empty(len(u.data.vertices)*3,dtype=np.float32)
    u.data.vertices.foreach_get("co",out)
    mat=np.asarray(u.matrix_world)
    return out.reshape((-1,3)) @ mat[:3,:3].T+mat[:3,3]
samples=0
failures=0
for clip in ['Charge','ChargeLoop','Heavy','Spear']:
    arm.animation_data.action=bpy.data.actions[clip]
    dg=bpy.context.evaluated_depsgraph_get()
    for f in range(61):
        bpy.context.scene.frame_set(f)
        a=BVHTree.FromPolygons(world_xyz(dg,body),indices,all_triangles=True)
        b=BVHTree.FromPolygons(world_xyz(dg,sword),sword_indices,all_triangles=True)
        overlaps=a.overlap(b)
        samples+=1
        if overlaps:
            print('overlap',clip,f,len(overlaps),sorted(set(parts[i] for i,j in overlaps)))
            failures+=1
print("Body/sword intersection checks",samples,"failures",failures)
assert failures==0
