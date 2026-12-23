"""Author a tucked forward somersault on Vanguard. Run only in background Blender."""
import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Quaternion, Vector

arg = argparse.ArgumentParser()
arg.add_argument("--source", type=Path, required=True)
arg.add_argument("--out", type=Path, required=True)
cfg = arg.parse_args(sys.argv[sys.argv.index('--')+1:])
assert bpy.app.background and cfg.source.is_file()
out = cfg.out.resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(cfg.source.resolve()), bone_heuristic='BLENDER')
scene = bpy.context.scene
rig = bpy.data.objects['Vanguard']
skin = bpy.data.objects['Warrior']
rig.animation_data_clear()
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
for ob in list(scene.objects):
    if ob not in (rig, skin):
        bpy.data.objects.remove(ob, do_unlink=True)
scene.render.fps, scene.render.fps_base = 60, 1
scene.frame_start, scene.frame_end = 0, 30
bones = rig.pose.bones
rest = {b.name:b.bone.matrix_local.to_quaternion() for b in bones}
for b in bones:
    b.rotation_mode = 'QUATERNION'
    b.matrix_basis.identity()
action = bpy.data.actions.new("AirFrontFlip")
rig.animation_data_create()
rig.animation_data.action = action
action.use_fake_user = True

def rot(x=0., y=0., z=0.):
    return Euler(tuple(map(math.radians, (x,y,z))), 'XYZ').to_quaternion()

def lerp(a, b, t):
    if isinstance(a,tuple):
        return tuple(lerp(x,y,t) for x,y in zip(a,b))
    return (1.-t)*a+t*b

def ease(i,a,b):
    u = max(0.,min(1.,(i-a)/(b-a)))
    return u*u*(3.-2.*u)

# Continuous pitch, in degrees. Angular momentum increases as the limbs fold
# in toward the centre, then is checked by the extending leading leg.
turns = [(0,0,0), (4,9,5), (8,47,15), (14,166,22),
         (19,270,17), (24,340,9), (28,359,1.1), (30,360,0)]
def pitch(i):
    for (a,lo,m),(b,hi,n) in zip(turns,turns[1:]):
        if i<=b:
            t=(i-a)/(b-a)
            return lerp(lo,hi,t*t*(3.-2.*t)) + (b-a)*t*(1.-t)*((1.-t)*m-t*n)

# Model-space poses before rotation. Keep the blade hand lateral to the
# near knee. A small asymmetry makes both boots readable in profile.
# Spine, chest, neck, head, left/right thigh-shin-foot angles, left upper
# arm and forearm directions, right upper arm and forearm, sword pitch.
launch = (2,4,1,0, (-36,11,0),(11,71,57),
          (.66,-.21,-.72),(.51,-.68,-.54),(-.78,-.1,-.61),(-.65,-.55,-.5),-48)
fold = (10,19,23,29, (-85,35,10),(-73,46,20),
        (.27,-.42,-.87),(-.09,-.91,-.41),(-.45,.16,-.88),(-.13,-.51,-.85),-12)
tuck = (15,23,28,31, (-94,43,15),(-88,49,19),
        (.22,-.48,-.85),(-.16,-.99,-.15),(-.39,.03,-.92),(-.3,-.64,-.74),-8)
unwind = (7,13,8,2, (-82,-4,-13),(-52,33,10),
          (.42,-.74,-.5),(.16,-.96,.22),(-.54,.19,-.82),(-.37,-.35,-.86),6)
reach = (1,4,0,-7, (-66,-1,-12),(12,72,60),
         (.51,-.84,-.09),(.1,-.95,.25),(-.53,.74,-.44),(-.45,.34,-.83),54)
recover = (1,3,0,-2, (-23,25,14),(6,67,55),
           (.67,-.22,-.71),(.52,-.64,-.59),(-.8,-.05,-.6),(-.7,-.51,-.5),-46)
poses = [(0,launch),(6,fold),(11,tuck),(16,tuck),(21,unwind),(25,reach),(30,recover)]
for i, name in [(0,'Air impulse'),(6,'Fold'),(14,'Inverted'),(21,'Open'),(26,'Reach'),(30,'Fall')]:
    scene.timeline_markers.new(name, frame=i)

previous = {}
def joint(name, delta):
    b = bones[name]
    absolute[name] = delta
    q = rest[name].inverted() @ absolute.get(b.parent.name,Quaternion()).inverted() @ delta @ rest[name]
    if name in previous and q.dot(previous[name]) < 0.:
        q.negate()
    previous[name] = q.copy()
    b.rotation_quaternion = q
    b.keyframe_insert('rotation_quaternion',frame=i,group=name)

def limb(name, direction):
    b = bones[name].bone
    joint(name, spin @ (b.tail_local-b.head_local).rotation_difference(Vector(direction).normalized()))

hips = bones["Hips"]
for i in range(31):
    for (a,p0),(b,p1) in zip(poses,poses[1:]):
        if i<=b:
            spine,chest,neck,head,left,right,lu,lf,ru,rf,blade = lerp(p0,p1,ease(i,a,b))
            break
    spin = rot(pitch(i))
    fold_weight = ease(i,0,8)*(1.-ease(i,17,26))
    # Keep the torso near the controller's centre. Translation here only
    # compensates the orbital motion of Hips. Never animate Root.
    pivot = Vector((0.,-.133*fold_weight,.38))
    centre = Vector((0.,0.,hips.bone.head_local.z+.38))
    hip_point = centre - spin @ pivot
    hips.location = rest['Hips'].inverted() @ (hip_point-hips.bone.head_local)
    hips.keyframe_insert('location',frame=i,group='Hips')
    absolute = {}
    joint('Hips',spin)
    for part,angle in [('Spine',spine),('Chest',chest),('Neck',neck),('Head',head)]:
        joint(part,spin @ rot(angle))
    for side,k,leg,u,f in [('.R',-1,right,ru,rf),('.L',1,left,lu,lf)]:
        joint('Clavicle'+side,absolute['Chest'])
        limb('UpperArm'+side,u)
        limb('Forearm'+side,f)
        if side=='.R':
            joint('Hand.R',spin @ rot(blade,0,-8))
        else:
            joint('Hand.L',absolute['Forearm.L'] @ rot(3,-4,4))
        for name,angle in zip(('Thigh','Shin','Foot'),leg):
            joint(name+side,spin @ rot(angle,-2*k,3*k))
assert len(previous)==19 and len(bones)==22
scene.frame_set(0)
bpy.ops.object.select_all(action='DESELECT')
for ob in (rig,skin):
    ob.select_set(True)
bpy.context.view_layer.objects.active = rig
rig.show_in_front = False
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'WarriorFlip.blend'))
result = bpy.ops.export_scene.gltf(filepath=str(out/'WarriorFlip.glb'),export_format='GLB',
    use_selection=True,export_yup=True,export_animations=True,export_animation_mode='ACTIONS',
    export_anim_single_armature=True,export_frame_range=False,export_force_sampling=True,
    export_skins=True,export_def_bones=False,export_optimize_animation_size=False,
    export_extras=False,export_cameras=False,export_lights=False)
assert result == {'FINISHED'}
print("Exported",action.name,tuple(action.frame_range),len(bones),"bones")
