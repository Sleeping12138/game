"""Load the exported animation into a fresh Blender scene, inspect its skin and sample the action."""
import bpy, math, sys
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.fps=120
bpy.ops.import_scene.gltf(filepath=sys.argv[-1], bone_heuristic='BLENDER',disable_bone_shape=True)
rig=next(o for o in scene.objects if o.type=='ARMATURE')
body=next(o for o in scene.objects if o.type=='MESH')
assert len(rig.pose.bones)==22 and body.find_armature()==rig and len(body.data.materials)==1
assert not any(o.type in {'CAMERA','LIGHT'} for o in scene.objects)
assert all(math.isfinite(v.normal.length) and v.normal.length>.5 for v in body.data.vertices)
for t in rig.animation_data.nla_tracks:t.mute=True
rig.animation_data.action=act=bpy.data.actions['SwordSprint']
assert abs(act.frame_range[1]-act.frame_range[0]-40)<.001
def pt(name):return rig.pose.bones[name].head
bounds=[]
bends=[]
for f in range(41):
    scene.frame_set(f)
    graph=bpy.context.evaluated_depsgraph_get()
    mesh=body.evaluated_get(graph).data
    bounds.append(min(v.co.z for v in mesh.vertices))
    bends.append(math.degrees((pt('Hand.R')-pt('Forearm.R')).angle(pt('Forearm.R')-pt('UpperArm.R'))))
    assert pt('Hand.R').y > pt('UpperArm.R').y and pt('Weapon.R').y > pt('Forearm.R').y
    if f==0:first=[v.co.copy() for v in mesh.vertices]
    if f==40:err=max((v.co-p).length for v,p in zip(mesh.vertices,first))
print('triangles',len(mesh.loop_triangles),'skin',len(body.vertex_groups),'min/max sole',min(bounds),max(bounds),'max elbow bend',max(bends),'seam',err)
assert max(bends)<1.5 and min(bounds)>-.001 and max(bounds)>.1 and err<.0001
