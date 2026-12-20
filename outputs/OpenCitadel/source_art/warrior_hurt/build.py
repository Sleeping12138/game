"""Author six non-looping clips on the existing warrior, in a fresh background scene."""
from pathlib import Path
from math import sin, cos, tau, radians
import sys
import argparse
import bpy
from mathutils import Vector, Quaternion, Euler

parser = argparse.ArgumentParser()
parser.add_argument('--source', required=True, type=Path)
parser.add_argument('--motion', required=True, type=Path)
parser.add_argument('--out', required=True, type=Path)
args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
assert bpy.app.background and args.source.is_file()
out = args.out.resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
# Sample the torso recoil from KayKit Character Animations 1.1 (CC0).
# Keep the short warrior's arm and leg proportions and hand sockets.
import numpy as np
def impulses():
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(args.motion.resolve()), bone_heuristic='BLENDER')
    arm = bpy.data.objects['Rig_Medium']
    for tr in arm.animation_data.nla_tracks:
        tr.mute = True
    data = {}
    for key, count in [('Hit_A',9),('Hit_B',12),('Death_A',24)]:
        action = bpy.data.actions[key]
        arm.animation_data.action = action
        data[key] = []
        for i in range(count+1):
            t = action.frame_range[1] * i / count
            bpy.context.scene.frame_set(int(t),subframe=t-int(t))
            row = []
            for nm in ['chest','head']:
                b = arm.pose.bones[nm]
                q = (b.matrix @ b.bone.matrix_local.inverted()).to_quaternion()
                row.append(q.to_euler().x * 180 / 3.141592653589793)
            data[key].append(row)
    return data
impulse = impulses()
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

# hip pitch, chest pitch, neck, head, side lean, turn, hip travel,
# R/L leg (thigh, shin, foot pitch), R/L upper and lower arm vectors.
base = (0,3,0,0,0,0,0,
        (-6,5,0),(-3,6,0),(-.54,-.15,-.81),(-.35,-.63,-.68),(.52,-.08,-.85),(.22,-.39,-.89))
def hit(i, heavy):
    chest,head = impulse['Hit_B' if heavy else 'Hit_A'][i]
    # Hit_A was a forward flinch. Invert the pitch for a glancing backstep.
    if not heavy:
        chest,head = -.58*chest,-.66*head
    a = max(0,min(1,-head/(40 if heavy else 11)))
    k = 1 if heavy else -.68
    return (chest*.43,chest*.74+3,head*.54,head*.8,11*k*a,-22*k*a,.083*a,
            (-6-32*a,5+11*a,3*a),(-3+18*a,6+14*a,7*a),
            (-.54-.28*a,-.15-.45*a,-.81+.56*a),(-.35,-.63,-.68+.89*a),
            (.52+.22*a,-.08+.44*a,-.85+.58*a),(.22+.3*a,-.39-.21*a,-.89+.81*a))

brace=(-13,-27,-12,-23,-13,16,.135,(-57,7,-16),(6,35,20),
       (-.81,-.5,-.1),(-.54,-.76,.28),(.78,.36,-.46),(.72,-.63,-.38))
drop=(-43,-42,-21,-6,-10,10,.176,(-97,-8,-34),(-21,51,23),
      (-.82,-.42,.36),(-.31,-.74,.52),(.74,.43,-.53),(.49,-.49,-.69))
seat=(-65,-64,-39,-27,-4,4,.14,(-125,-62,-60),(-93,-29,-45),
      (-.75,-.46,.30),(-.32,-.79,.44),(.72,-.22,-.54),(.52,-.8,-.24))
bounce=(-78,-75,-43,-54,-2,0,.10,(-132,-87,-74),(-111,-57,-51),
        (-.86,-.45,.16),(-.57,-.82,.17),(.81,-.52,-.30),(.50,-.86,.05))
back=(-74,-66,-18,-66,0,-3,.08,(-108,-64,-81),(-101,-72,-69),
      (-.80,-.55,-.42),(-.42,-.85,-.28),(.85,-.40,-.41),(.63,-.65,-.29))
tuck=(-57,-42,-5,23,9,-9,.08,(-128,-31,-45),(-107,-25,-16),
      (-.77,-.56,.29),(-.35,-.88,.36),(.83,.19,-.53),(.29,.06,-.98))
push=(-39,3,28,32,15,-20,.105,(-107,2,-5),(-82,15,-2),
      (-.64,-.76,.20),(-.18,-.79,.62),(.75,.55,-.51),(.04,.09,-.98))
squat=(-10,37,24,15,7,-12,.05,(-71,26,3),(-41,58,34),
       (-.46,-.76,-.46),(-.36,-.86,.33),(.53,.56,-.62),(.16,.24,-.96))
ready=(4,18,10,8,1,3,0,(-26,13,0),(-7,26,12),
       (-.73,-.09,-.66),(-.29,-.67,-.64),(.59,.18,-.73),(.43,-.52,-.65))
def between(a,b,k):
    if isinstance(a,tuple):
        return tuple(between(x,y,k) for x,y in zip(a,b))
    return a+(b-a)*k

def sample(points,i):
    for (f,a),(g,b) in zip(points,points[1:]):
        if i<=g:
            t = (i-f)/(g-f)
            return between(a,b,t*t*(3-2*t))
    return points[-1][1]

def die(i):
    end = (-72,-60,-13,-67,0,-7,.07,(-99,-71,-73),(-108,-59,-72),
           (-.85,-.36,-.4),(-.60,-.7,-.29),(.65,-.70,-.42),(.27,-.92,-.35))
    p = sample([(0,base),(5,brace),(11,drop),(14,seat),(16,bounce),(21,end)],i)
    chest,head=impulse['Death_A'][i]
    return (p[0],p[1]*.62+chest*.38,p[2],p[3]*.74+head*.26)+p[4:]

def pose(p,i,name):
    hips,chest,neck,head,roll,twist,travel,r,l,ru,rf,lu,lf = p
    yaw = -32*max(0.,min(1.,(i-12)/8)) if name=='Death' else twist*.46
    pelvis(.002*roll,travel,.564,hips,roll*.28,twist*.24)
    torso(((hips+chest)*.5,roll*.56,twist*.6),(chest,roll,twist),
           (neck,roll,twist*.67),(head,roll*.85,yaw))
    for side,k,leg,u,f in [('.R',-1,r,ru,rf),('.L',1,l,lu,lf)]:
        point('UpperArm'+side,u)
        point('Forearm'+side,f)
        orient('Hand'+side,offsets['Forearm'+side] @ euler(-4,k*6,0))
        for n,angle in zip(['Thigh','Shin','Foot'],leg):
            orient(n+side,euler(angle,-3*k,4*k))

# Sample deformed vertices rather than the armature bounds: hair and boots
# are the limiting contacts for the short warrior. No horizontal root track.
def floor_pose():
    bpy.context.view_layer.update()
    geo=skin.evaluated_get(bpy.context.evaluated_depsgraph_get())
    xyz=np.empty(len(geo.data.vertices)*3,dtype=np.float32)
    geo.data.vertices.foreach_get('co',xyz)
    low=float(xyz[2::3].min())
    bones['Hips'].location += rest['Hips'].inverted() @ Vector((0,0,.004-low))
    return .568-low

clips=[('HitLight',9,lambda i:hit(i,False)),('HitHeavy',12,lambda i:hit(i,True)),
       ('Stagger',5,lambda i:sample([(0,base),(3,hit(3,True)),(5,brace)],i)),
       ('Knockdown',9,lambda i:sample([(0,brace),(3,drop),(5,seat),(7,bounce),(9,back)],i)),
       ('StandUp',15,lambda i:sample([(0,back),(4,tuck),(7,push),(10,squat),(13,ready),(15,base)],i)),
       ('Death',24,die)]
for name,count,fn in clips:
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
        pose(fn(i),i,name)
        height=floor_pose()
        print(name, i, "hip height",round(height,3))
        for key in offsets:
            b = bones[key]
            b.keyframe_insert('rotation_quaternion',frame=i,group=key)
        bones['Hips'].keyframe_insert('location',frame=i,group='Hips')
    print(name,action.frame_range[:])
    rig.animation_data.action = None

scene.frame_end = 15
rig.animation_data.action = bpy.data.actions['StandUp']
scene.frame_set(0)
rig.show_in_front = False
rig.hide_render = False
bpy.ops.object.select_all(action='DESELECT')
for obj in [rig,skin]: obj.select_set(True)
bpy.context.view_layer.objects.active = rig
scene.tool_settings.use_keyframe_insert_auto = False
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'WarriorHurt.blend'))
res = bpy.ops.export_scene.gltf(filepath=str(out/'WarriorHurt.glb'),export_format='GLB',
    use_selection=True,export_yup=True,export_animations=True,export_animation_mode='ACTIONS',
    export_anim_single_armature=True,export_frame_range=False,export_force_sampling=True,
    export_skins=True, export_def_bones=False, export_optimize_animation_size=False,
    export_extras=False,export_cameras=False,export_lights=False)
assert res == {'FINISHED'}
