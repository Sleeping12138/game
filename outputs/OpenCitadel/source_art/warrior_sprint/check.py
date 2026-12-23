"""Validate contact, loop, reference silhouette and intersections in the saved Blender scene."""
import bpy, math
from mathutils.bvhtree import BVHTree

scene = bpy.context.scene
rig = bpy.data.objects['Vanguard']
bones = rig.pose.bones
body = bpy.data.objects['Warrior']
parts = [o for o in scene.objects if o.parent==rig and o.parent_bone=='Weapon.R']
assert len(parts)==6 and len(bones)==22
def point(key):
    return bones[key].head
def tree(o):
    mesh = o.evaluated_get(graph).data
    return BVHTree.FromPolygons([o.matrix_world@v.co for v in mesh.vertices],[list(f.vertices) for f in mesh.polygons])
def slope(vec):
    projected = scene.camera.matrix_world.inverted().to_3x3() @ vec
    return math.degrees(math.atan2(-projected.y,-projected.x))
violations = []
lows = []
for f in range(41):
    scene.frame_set(f)
    graph = bpy.context.evaluated_depsgraph_get()
    skin = tree(body)
    angle = math.degrees((point('UpperArm.R')-point('Forearm.R')).angle(point('Hand.R')-point('Forearm.R')))
    arm = slope(point('Hand.R')-point('UpperArm.R'))
    blade = slope(bpy.data.objects['Tip'].matrix_world.translation-bpy.data.objects['Pommel'].matrix_world.translation)
    boots = min((body.matrix_world@v.co).z for v in body.evaluated_get(graph).data.vertices)
    lows.append(boots)
    tip = min((o.matrix_world@v.co).z for o in parts for v in o.evaluated_get(graph).data.vertices)
    print('frame %02d elbow %.2f arm %.2f blade %.2f boots %.4f tip %.4f'%(f,angle,arm,blade,boots,tip))
    if angle<177 or abs(arm)>7 or abs(blade-22)>3 or tip<=0 or boots<-.001:
        violations.append((f,'pose'))
    for ob in parts:
        if tree(ob).overlap(skin):
            violations.append((f,ob.name))
    if not f:
        first = [j.matrix.copy() for j in bones]
    if f==40:
        assert all(max(abs(x-y) for a,b in zip(j.matrix,m) for x,y in zip(a,b))<1e-5 for j,m in zip(bones,first))
print('violations',violations,'boot range',min(lows),max(lows))
assert not violations and min(lows[:20])<.01 and min(lows[20:])<.01
