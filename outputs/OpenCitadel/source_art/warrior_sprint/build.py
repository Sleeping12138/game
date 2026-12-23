"""Create an editable in-place action from the approved studio rig, then export a clean carrier."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Euler, Quaternion, Vector

reference, folder = map(Path, sys.argv[sys.argv.index('--') + 1:])
folder.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(reference))
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
rig = bpy.data.objects['Vanguard']
body = bpy.data.objects['Warrior']
bones = rig.pose.bones
rest = {j.name: j.bone.matrix_local.to_quaternion() for j in bones}
base = {j.name: j.matrix.to_quaternion() @ rest[j.name].inverted() for j in bones}
high = bones['Hips'].head.z
joint_ref = {j.name: j.head.copy() for j in bones}
rig.animation_data_clear()
rig.animation_data_create().action = bpy.data.actions.new('SwordSprint')
scene.render.fps = 120
scene.render.fps_base = 1
scene.frame_start = 0
scene.frame_end = 39  # key 40 repeats 0
scene.use_preview_range = False
for f, name in [(8,'Left support'), (18,'Reference flight'), (28,'Right support'), (38,'Opposite flight')]:
    scene.timeline_markers.new(name, frame=f)

def rot(x, y=0., z=0.):
    return Euler(tuple(map(math.radians, (x,y,z))), 'XYZ').to_quaternion()

def curve(f, samples):
    # Every second frame is a control point, including across the loop seam.
    u = f * .5
    i, t = int(u), u % 1
    a,b,c,d = (samples[(i+k) % len(samples)] for k in (-1,0,1,2))
    return b + .5*t*((c-a) + t*((2*a-5*b+4*c-d) + t*(-a+3*b-3*c+d)))

def leg(pose, side, f):
    # Model-space swing, extension, flat support and toe-off. Keep the bent
    # recovery leg clear of the straight weapon arm.
    thigh = [39,20,-7,-35,-57,-70,-76,-78,-74,-67,-57,-41,-26,-15,5,32,47,50,46,40]
    shin  = [105,112,114,99,72,41,17,3,-9,-17,-22,-17,5,30,47,38,48,65,83,97]
    foot  = [74,79,75,62,47,30,16,8,5,3,-8,-16,-8,0,0,5,21,39,53,63]
    sign = 1 if side=='R' else -1
    for part, angles, out, twist in [('Thigh',thigh,6,4), ('Shin',shin,1,0), ('Foot',foot,0,-6)]:
        q = rot(curve(f,angles),sign*out,sign*twist)
        for peak, lead in [(18,'R'), (38,'L')]:
            ref = base[part+'.'+lead]
            if lead != side:
                ref = Quaternion((ref.w,ref.x,-ref.y,-ref.z))
            dist = abs((f-peak+20)%40-20)
            q = q.slerp(ref, .5+.5*math.cos(math.pi*min(dist/6,1)))
        pose[part+'.'+side] = q

previous = {}
for frame in range(41):
    scene.frame_set(frame)
    f = frame % 40
    a = math.tau * (f-18)/40
    swing = .5 - .5*math.cos(a)
    bounce = math.sin(2*a)
    pose = base.copy()
    pose['Hips'] = rot(4*math.sin(a)**2,0,7*swing) @ base['Hips']
    pose['Spine'] = rot(1.7*bounce,0,-9*swing) @ base['Spine']
    pose['Chest'] = rot(1.6*bounce,0,-14*swing) @ base['Chest']
    pose['Neck'] = rot(-1.1*bounce,0,2*swing) @ base['Neck']
    pose['Head'] = rot(-1.4*bounce,0,4*swing) @ base['Head']
    pose['Clavicle.L'] = rot(3*bounce,0,22*swing) @ base['Clavicle.L']
    for part, arc in [('UpperArm.L',103),('Forearm.L',88),('Hand.L',88)]:
        pose[part] = rot(arc*swing+3*bounce,0,7*swing) @ base[part]
    # The grip, forearm and upper arm move together. Local keys cancel chest
    # twist. Neither the runtime sword nor its socket needs a separate track.
    follow = rot(1.25*bounce,0,1.2*math.sin(a)+5.5*swing)
    for part in ('UpperArm.R','Forearm.R','Hand.R'):
        pose[part] = follow @ base[part]
    leg(pose,'R',f)
    leg(pose,'L',(f+20)%40)
    z = curve(f,[.591,.581,.556,.516,.481,.501,.539,.564,.583,high])
    hips = bones['Hips']
    hips.location = rest['Hips'].inverted() @ (Vector((0.,0.,z)) - hips.bone.head_local)
    hips.keyframe_insert('location',frame=frame,group='Hips')
    for j in bones:
        k = j.name
        if k == 'Root' or k.startswith('Weapon.'):
            continue
        r = rest[k]
        q = (r.inverted() @ pose[j.parent.name].inverted() @ pose[k] @ r).normalized()
        if k in previous and previous[k].dot(q)<0:
            q.negate()
        previous[k] = q
        j.rotation_mode = 'QUATERNION'
        j.rotation_quaternion = q
        j.keyframe_insert('rotation_quaternion',frame=frame,group=k)
scene.frame_set(18)
bpy.context.view_layer.update()
err = max((j.head-joint_ref[j.name]).length for j in bones)
print('frame 18 reference joint error',err)
assert err < .0001
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'WarriorSprint.blend'))
# Keep the studio sword and lighting only in the editable .blend.
for obj in list(bpy.data.objects):
    if obj not in (rig,body):
        bpy.data.objects.remove(obj,do_unlink=True)
scene.frame_end = 40
scene.frame_set(0)
bpy.ops.export_scene.gltf(filepath=str(folder/'WarriorSprint.glb'),export_format='GLB',
    use_selection=True,export_yup=True,export_animations=True,export_animation_mode='ACTIONS',
    export_anim_single_armature=True,export_frame_range=True,export_force_sampling=True,
    export_skins=True,export_def_bones=False,export_optimize_animation_size=False,
    export_extras=False,export_cameras=False,export_lights=False)
