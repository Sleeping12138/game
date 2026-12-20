"""Author four unrooted clips on the existing warrior, in a fresh background scene."""
from pathlib import Path
from math import sin, cos, tau, radians
import sys
import argparse
import bpy
from mathutils import Vector, Quaternion, Euler

parser = argparse.ArgumentParser()
parser.add_argument('--source', required=True, type=Path)
parser.add_argument('--out', required=True, type=Path)
args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
assert bpy.app.background and args.source.is_file()
out = args.out.resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(args.source.resolve()), bone_heuristic='BLENDER')
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start = 0
scene.render.fps_base = 1
rig = bpy.data.objects['Vanguard']
skin = bpy.data.objects['Warrior']
rig.animation_data_clear()
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
# The game already owns the worn items, axe and both sockets.
for obj in list(scene.objects):
    if obj not in [skin, rig]:
        bpy.data.objects.remove(obj, do_unlink=True)
bones = rig.pose.bones
rest = {b.name:b.bone.matrix_local.to_quaternion() for b in bones}
prev = {}
offsets = {}
def euler(x=0, y=0, z=0):
    return Euler(tuple(radians(v) for v in (x,y,z)), 'XYZ').to_quaternion()

def orient(label, model):
    """Absolute armature-space change of basis, independent of parent roll."""
    b = bones[label]
    offsets[label] = model
    delta = offsets.get(b.parent.name, Quaternion()).inverted() @ model
    q = rest[label].inverted() @ delta @ rest[label]
    if label in prev and q.dot(prev[label]) < 0:
        q.negate()
    prev[label] = q.copy()
    b.rotation_quaternion = q

def point(label, direction):
    b = bones[label].bone
    v = b.tail_local - b.head_local
    orient(label, v.rotation_difference(Vector(direction).normalized()))

def pelvis(x,y,z,pitch,roll,twist):
    bones['Hips'].location = rest['Hips'].inverted() @ (Vector((x,y,z))-bones['Hips'].bone.head_local)
    orient('Hips', euler(pitch,roll,twist))

def torso(spine, chest, neck, head):
    for name, angles in zip(['Spine','Chest','Neck','Head'], [spine,chest,neck,head]):
        orient(name,euler(*angles))
    for side in ['.L','.R']:
        orient('Clavicle'+side, offsets['Chest'])

def sweep(keys, t):
    # C1 periodic cubic segment through catch, pull, finish and high-elbow recovery.
    s = (t%1)*len(keys)
    i = int(s)
    t = s-i
    a,b,c,d = [Vector(keys[j%len(keys)]) for j in range(i-1,i+3)]
    return b + .5*t*((c-a) + t*((2*a-5*b+4*c-d) + t*(3*(b-c)+d-a)))

def stroke(t):
    # Blender +Z up, -Y forward. At t=0 the right hand enters the water.
    w = tau*t
    roll = 12*sin(w-.23)
    pelvis(.012*sin(w), .095, .552+.016*cos(2*w+.36), 74+2*sin(w*2), roll*.45, -3*sin(w))
    torso((71,roll*.73,0),(65,roll,-5*cos(w)),(34,roll*.44,0),(9+3*sin(2*w),roll*.3,7*sin(w)))
    upper = [(.57,-.82,.08), (.61,-.67,-.4), (.65,-.14,-.78), (.57,.61,-.56),
             (.54,.83,-.08), (.76,.52,.53), (.87,-.08,.58), (.70,-.61,.40)]
    lower = [(.28,-.96,-.29),(.23,-.6,-.86),(-.06,.01,-1.),(-.23,.52,-.81),
             (-.30,.91,-.28),(.24,.72,.34),(.76,-.39,-.38),(.36,-.85,-.29)]
    for side,k in [('.R',-1),('.L',1)]:
        a = t+(.5 if k==1 else 0.)
        u = sweep(upper,a)
        v = sweep(lower,a)
        u.x *= k
        v.x *= k
        point('UpperArm'+side, u)
        point('Forearm'+side, v)
        point('Hand'+side, v+Vector((.06*k,-.12,-.13)))
        # Alternating flutter kick, knee and toe follow the thigh.
        p = a*tau*3
        orient('Thigh'+side, euler(77+19*sin(p),-3*k,k*3))
        orient('Shin'+side, euler(91+18*sin(p-.92),-2*k,k*2))
        orient('Foot'+side, euler(143+16*sin(p-1.47),-6*k,k*4))

def tread(t):
    w = tau*t
    pelvis(.018*sin(w),.045,.292+.032*cos(w*2),10,3*sin(w),4*cos(w))
    torso((9,2*sin(w),-3*cos(w)),(6,4*sin(w),-6*cos(w)),(0,0,0),(-5+2*sin(w*2),1,5*sin(w)))
    for side,k in [('.R',-1),('.L',1)]:
        p = 2*w+.18*k
        point('UpperArm'+side,(k*.87,-.32-.36*sin(p),-.35+.24*cos(p)))
        point('Forearm'+side,(k*(.39-.42*sin(p)),-.76+.34*cos(p),.16+.41*cos(p-.8)))
        orient('Hand'+side,offsets['Forearm'+side] @ euler(-9,k*15,0))
        p = w+k*tau*.25
        orient('Thigh'+side,euler(-47+24*sin(p),-18*k,7*k))
        orient('Shin'+side,euler(34+31*cos(p),-8*k,-8*k))
        orient('Foot'+side,euler(76+18*cos(p-.45),0,0))

def wade(t):
    w = tau*t
    pelvis(.027*sin(w),0,.565+.028*sin(2*w-.7),2,3*sin(w),9*cos(w))
    torso((7,1,0),(9,2*sin(w),-11*cos(w)),(3,0,0),(0,0,3*cos(w)))
    for side,k in [('.R',-1),('.L',1)]:
        p = w + (0 if k>0 else tau*.5)
        raise_knee = max(0.,-sin(p))
        orient('Thigh'+side,euler(-39*cos(p)-64*raise_knee,-6*k,0))
        orient('Shin'+side,euler(-36*cos(p)+38*raise_knee,0,0))
        orient('Foot'+side,euler(18*raise_knee+6*sin(p),0,k*4))
        orient('UpperArm'+side,euler(32*cos(p)-4,-10*k,-4*k))
        orient('Forearm'+side,euler(25*cos(p)-41,-7*k,0))
        orient('Hand'+side,euler(22*cos(p)-39,-4*k,0))

def emerge(t):
    # Both hands push down. The leading knee plants before the trailing foot.
    ease = t*t*(3-2*t)
    push = sin(t*tau*.5)
    lean = 28*(1-ease)+8*push
    pelvis(.022*push,.03*(1-ease),.564-.16*(1-ease)-.053*push,lean,0,-4*push)
    torso((lean,0,0),(lean*1.13,0,4*push),(lean*.54,0,0),(-2*push,0,0))
    for side,k in [('.R',-1),('.L',1)]:
        h = 1-ease
        orient('UpperArm'+side,euler(-50*h+28*push,-28*k*h,0))
        orient('Forearm'+side,euler(-69*h+16*push,-10*k*h,0))
        orient('Hand'+side,euler(-45*h+19*push,-6*k*h,0))
        orient('Thigh'+side,euler((-59 if k==1 else 17)*h-19*push, -10*k*h,0))
        orient('Shin'+side,euler((4 if k==1 else 56)*h+10*push,0,0))
        orient('Foot'+side,euler((5 if k==1 else 54)*h,0,0))

for name,count,fn in [('Wade',20,wade),('Tread',48,tread),('Swim',28,stroke),('Emerge',10,emerge)]:
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    rig.animation_data.action = action
    prev.clear()
    for b in bones:
        b.rotation_mode = 'QUATERNION'
        b.matrix_basis.identity()
    for i in range(count+1):
        offsets.clear()
        fn(i/count)
        for key in offsets:
            b = bones[key]
            b.keyframe_insert('rotation_quaternion',frame=i,group=key)
        bones['Hips'].keyframe_insert('location',frame=i,group='Hips')
    print(name,action.frame_range[:])
    rig.animation_data.action = None

scene.frame_end = 28
rig.animation_data.action = bpy.data.actions['Swim']
scene.frame_set(0)
rig.show_in_front = False
rig.hide_render = False
bpy.ops.object.select_all(action='DESELECT')
for obj in [rig,skin]: obj.select_set(True)
bpy.context.view_layer.objects.active = rig
scene.tool_settings.use_keyframe_insert_auto = False
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'WarriorSwim.blend'))
res = bpy.ops.export_scene.gltf(filepath=str(out/'WarriorSwim.glb'),export_format='GLB',
    use_selection=True,export_yup=True,export_animations=True,export_animation_mode='ACTIONS',
    export_anim_single_armature=True,export_frame_range=False,export_force_sampling=True,
    export_skins=True, export_def_bones=False, export_optimize_animation_size=False,
    export_extras=False,export_cameras=False,export_lights=False)
assert res == {'FINISHED'}
