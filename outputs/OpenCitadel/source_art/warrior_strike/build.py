"""Bake the lab's own poses and single-hand attacks in Blender on the original rig.
Authoring units: X screen-right, Y up, Z toward a frontal spectator.
"""
import bpy,sys,math,json
from pathlib import Path
from mathutils import Vector as V, Quaternion as Q, Matrix as M
from math import radians as rad,sin,cos,pi,sqrt
import os
source = Path(__file__).resolve().parent
project = Path(os.environ.get("GAME_ROOT", Path.home()/"Desktop/DuskKeep/outputs/OpenCitadel"))
folder = Path(os.environ['ARM_DIR']).resolve()
folder.mkdir(parents=True, exist_ok=True)
kaykit = project.parents[1]/'Art/animations/kaykit_character_animations/v001/source/free/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_CombatMelee.glb'
def load(file):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.context.scene.render.fps=60
 bpy.ops.import_scene.gltf(filepath=str(file),bone_heuristic='BLENDER',disable_bone_shape=True)
 return next(o for o in bpy.data.objects if o.type=='ARMATURE')
C=M(((1,0,0),(0,0,1),(0,-1,0))).to_quaternion()
def absq(j):return C @ j.matrix.to_quaternion() @ j.bone.matrix_local.to_quaternion().inverted() @ C.inverted()
def quat(q):return [q.x,q.y,q.z,q.w]
kay=load(kaykit)
for t in kay.animation_data.nla_tracks:t.mute=True
reference={}
for clip in ['Idle','Attack_Chop','Attack_Slice','Attack_Stab']:
 a=bpy.data.actions['Melee_2H_'+clip]
 kay.animation_data.action=a
 arr=[]
 for i in range(61):
  u=a.frame_range.y*i/60.
  bpy.context.scene.frame_set(int(u),subframe=u%1)
  arr.append([absq(kay.pose.bones[k]) for k in ('hips','spine','chest')])
 reference[clip]=arr
rig=load(project/'assets/warrior/Warrior_Axe_Idle.glb')
scene=bpy.context.scene
# Keep the exact production idle, including its relaxed left arm.
idle=[]
for tr in rig.animation_data.nla_tracks:tr.mute=True
idle_action=next(a for a in bpy.data.actions if a.name.startswith('Idle'))
rig.animation_data.action=idle_action
for f in range(61):
 start,end=idle_action.frame_range
 u=start+(end-start)*f/60.
 scene.frame_set(int(u),subframe=u%1.)
 idle.append(({j.name:absq(j) for j in rig.pose.bones},{j.name:C@j.head for j in rig.pose.bones}))
print('ORIGINAL IDLE',idle_action.name,idle[0][1]['Weapon.R'],idle[0][1]['Weapon.L'])
rig.animation_data_clear()
for act in list(bpy.data.actions):bpy.data.actions.remove(act)
bones=rig.pose.bones
B={j.name:C@j.bone.head_local for j in bones}
R={j.name:j.bone.matrix_local.to_quaternion() for j in bones}
X=V((1,0,0));Y=V((0,1,0));Z=V((0,0,1))
# The runtime mesh is the field game's default "rust", expressed in
# Weapon.R coordinates. Bind this exact geometry once on the original rig.
sword=bpy.data.objects['BattleAxe']
sword.name='RustSword'
blade=json.loads((source/'sword.json').read_text())
wr=bones['Weapon.R'].bone.matrix_local
tri=blade['indices']
verts=[wr@V(v) for v in blade['vertices']]
faces=[(a,c,b) for a,b,c in zip(tri[::3],tri[1::3],tri[2::3])
       if (verts[b]-verts[a]).cross(verts[c]-verts[a]).length_squared>1e-16]
mesh=bpy.data.meshes.new('RustSword')
mesh.from_pydata(verts,[],faces)
mesh.update()
sword.data=mesh
sword.vertex_groups.clear()
sword.vertex_groups.new(name='Weapon.R').add(list(range(len(verts))),1.,'REPLACE')
colors=mesh.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
for i,value in enumerate(blade['colors']):
 colors.data[i].color_srgb=tuple(bytes.fromhex(value)[k]/255. for k in range(3))+(1.,)
mat=bpy.data.materials.new('RustIron')
mat.use_nodes=True
shader=mat.node_tree.nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value=.64
vc=mat.node_tree.nodes.new('ShaderNodeVertexColor')
vc.layer_name='Color'
mat.node_tree.links.new(vc.outputs['Color'],shader.inputs['Base Color'])
mesh.materials.append(mat)
print('RUST SWORD',len(verts),len(faces))
def rot(axis,d):return Q(axis,rad(d))
def align(a,b):return a.normalized().rotation_difference(b.normalized())
def clamp(t):return min(1.,max(0.,t))
def mix(a,b,t):return a+(b-a)*t
def basis(x,y):
 y=y.normalized();z=x.cross(y).normalized();x=y.cross(z)
 return M((x,y,z)).transposed().to_quaternion()
def ik(a,b,c,target,pole):
 v=target-a;u=v.normalized()
 d=max(abs(b-c)+.0001,min(b+c-.0001,v.length))
 s=(b*b-c*c+d*d)/(2*d)
 return a+u*s+(pole-u*pole.dot(u)).normalized()*sqrt(max(0,b*b-s*s))
# time, grip XYZ relative to upper spine, yaw, blade elevation, roll,
# torso twist, forward lean, squat, foot spread, fore/aft step.
guard=(-.37,.195,-.277,-16,12,-18,-5,5,.025,.193,.028)
# grip tuple is lateral, depth, height. All curves return to a common stance.
highL=(-.195,.31,.105,-63,49,-36,-38,-6,.081,.267,-.04)
# The return cut uses the other edge. Keep the thumb toward the guard,
# follow the inside of the elbow, and share lowL with the thrust windup.
highR=(.242,.505,.105,63,49,-145,38,-6,.081,.267,.04)
lowR=(.184,.35,-.178,59,-29,-35,34,20,.126,.289,.132)
lowL=(-.184,.35,-.178,-59,-29,-145,-34,20,.126,.289,-.132)
mid=(0,.422,-.04,0,6,-36,0,9,.085,.275,.06)
pull=(0,.234,-.144,0,0,0,-16,2,.085,.247,-.07)
push=(0,.401,-.125,0,0,0,4,25,.094,.265,.152)
under=(.013,.342,-.244,3,-17,-54,-18,22,.153,.298,-.06)
wind=(-.213,.34,-.237,10,-17,-93,-24,24,.153,.304,-.076)
lift=(-.215,.422,.002,9,12,-87,11,8,.073,.281,.092)
over=(-.34,.31,.281,2,75,-82,18,-12,.014,.251,.112)
crest=(-.385,.31,.291,0,87,-84,15,-13,.007,.235,.126)
hold=(-.25,.227,.078,-115,32,-31,-45,-4,.116,.29,-.06)
smash=(.104,.378,-.20,16,-22,-66,18,24,.141,.275,.14)
# Behind the crown, with the shaft pointing up and away from the hair.
air=(-.35,-.16,.21,-189,42,-90,-13,-14,.0,.137,.048)
side=(-.492,.08,.14,-105,34,-53,-36,-5,.018,.174,.04)
# v007. Broader cuts driven by the shoulder and elbow, unchanged grip frame.
wide_start=(-.34,.23,.235,-80,56,-39,-52,-12,.048,.267,-.04)
wide_return=(.355,.48,.216,76,57,-145,53,-11,.052,.267,.04)
cross_end=(.33,.278,-.202,75,-20,-35,51,25,.139,.289,.132)
back_end=(-.26,.294,-.225,-69,-22,-145,-49,25,.152,.289,-.132)
cock=(-.171,.128,-.102,5,-3,0,-38,-6,.094,.247,-.07)
drive=(-.05,.456,-.124,6,-1,0,13,30,.093,.265,.152)
scoop=(-.10,.297,-.267,-3,-15,-54,-25,24,.171,.298,-.06)
dip=(-.34,.215,-.3,4,-11,-93,-35,32,.160,.304,-.076)
rise=(-.221,.558,-.02,9,10,-87,14,7,.073,.281,.092)
arc_top=(-.325,.31,.312,18,74,-84,15,-13,.003,.251,.112)
finish_top=(-.367,.28,.323,4,98,-84,12,-13,.002,.235,.126)
clips={
'Guard':[(0,guard),(1,guard)],
'DiagonalL':[(0,guard),(.24,wide_start),(.30,wide_start),(.46,mid),(.64,cross_end),(.73,cross_end),(1,guard)],
'DiagonalR':[(0,cross_end),(.25,wide_return),(.305,wide_return),(.465,mid[:5]+(-144,)+mid[6:]),(.64,back_end),(.73,back_end),(1,guard)],
'Thrust':[(0,back_end),(.28,cock),(.35,cock),(.535,drive),(.642,drive),(.79,scoop),(1,guard)],
'Launcher':[(0,scoop),(.19,dip),(.378,rise),(.555,arc_top),(.655,finish_top),(1,guard)],
'Charge':[(0,guard),(.48,highL),(1,hold)],
'ChargeLoop':[(0,hold),(1,hold)],
'Heavy':[(0,hold),(.19,highL),(.39,mid[:5]+(-46,)+mid[6:]),(.54,smash),(.69,smash),(1,guard)],
'Wheel':[(0,guard),(.082,side),(.175,air),(.82,air),(.919,side),(1,guard)],
'Land':[(0,guard),(.32,under),(1,guard)],
'Jump':[(0,guard),(1,guard)]
}
def sample(keys,u):
 for (a,A),(b,T) in zip(keys,keys[1:]):
  if u<=b:
   w=clamp((u-a)/(b-a));w=w*w*(3-2*w)
   return [mix(x,y,w) for x,y in zip(A,T)]
 return keys[-1][1]
# Keep the off hand out of the handle corridor on every clip, including
# shared boundaries. Targets are measured relative to the clavicle base.
loose=(.427,-.364,.093)
open_left=(.421,-.144,.29)
trail_left=(.504,-.26,-.17)
drive_left=(.448,-.204,.197)
ready_left=(.493,-.303,-.072)
charge_left=(.366,-.096,.342)
motions={
 'DiagonalL':[(0,loose),(.26,(.50,-.08,.37)),(.41,drive_left),(.64,(.515,-.22,-.33)),(.73,(.515,-.22,-.33)),(1,loose)],
 'DiagonalR':[(0,(.515,-.22,-.33)),(.31,(.49,-.17,-.36)),(.47,ready_left),(.64,(.49,-.151,.325)),(.73,(.49,-.151,.325)),(1,loose)],
 'Thrust':[(0,(.49,-.151,.325)),(.32,(.36,-.13,.405)),(.53,(.49,-.196,-.36)),(.66,(.49,-.196,-.36)),(.79,ready_left),(1,loose)],
 'Launcher':[(0,ready_left),(.213,(.417,-.01,.38)),(.405,(.55,-.19,.01)),(.63,(.439,-.305,-.30)),(.83,(.436,-.18,.12)),(1,loose)],
 'Charge':[(0,loose),(.48,open_left),(1,charge_left)],
 'ChargeLoop':[(0,charge_left),(.50,(.369,-.085,.352)),(1,charge_left)],
 'Heavy':[(0,charge_left),(.19,open_left),(.42,ready_left),(.6,trail_left),(.69,trail_left),(1,loose)],
 'Wheel':[(0,loose),(.175,(.433,-.323,.121)),(.45,(.407,-.35,.065)),(.82,(.42,-.329,.134)),(1,loose)],
 'Land':[(0,loose),(.32,(.491,-.26,.20)),(1,loose)],
 'Jump':[(0,loose),(.37,(.398,-.16,.313)),(.68,(.516,-.193,.139)),(1,loose)]
}
def counter_arm(clip,t,q,a):
 target=a+V(sample(motions[clip],t))
 clav,up,fore,hand,sock=['Clavicle.L','UpperArm.L','Forearm.L','Hand.L','Weapon.L']
 rest=B[up]-B[clav]
 shoulder=a+(q['Chest']@rest*.74+(target-a).normalized()*rest.length*.26).normalized()*rest.length
 elbow=ik(shoulder,(B[fore]-B[up]).length,(B[hand]-B[fore]).length+(B[sock]-B[hand]).length,target,V((.55,-.74,-.70)))
 ext=(target-elbow).normalized()
 shifts=[align(rest,shoulder-a),align(B[fore]-B[up],elbow-shoulder),align(B[hand]-B[fore],ext),align(B[sock]-B[hand],ext)]
 for key,delta in zip((clav,up,fore,hand),shifts):
  q[key]=delta
 q[sock]=q[hand].copy()

# The target is the working center of the sword blade, not the
# wrist. A virtual elbow-to-edge link accounts for the blade, closed
# hand and forearm so that limited reach never gets paid for by folding a wrist.
def weapon_arm(q,pos,head,frame,roll,goal,draw=0.,clearance=0.,reach_up=0.):
 cl,up,fore,hand,sock=[s+'.R' for s in ('Clavicle','UpperArm','Forearm','Hand','Weapon')]
 root=pos[cl]
 neutral=q['Chest']@(B[up]-B[cl])
 aim=(goal-root).normalized()
 v=(neutral.normalized()*.6+aim*.4+Y*.06).normalized()
 # Allow the shoulder to reach forward smoothly for the long thrust.
 for i in range(7):
  d=(goal-root-v*neutral.length).length
  v=v.lerp(aim,.3*clamp((d-1.04)/.09)).normalized()
 q[cl]=align(B[up]-B[cl],v)
 sh=head(up)
 L1=(B[fore]-B[up]).length
 L2=(B[hand]-B[fore]).length
 natural=B[sock]-B[hand]
 ref=frame@rot(Z,roll)@X
 reach=clamp(((goal-sh).length-.98)/.11)
 bend=rad(18+20*reach*reach*(3-2*reach))
 forward=(natural.normalized()*cos(bend)+Z*sin(bend)).normalized()
 link=natural+L2*forward+.718*Z
 pole=V((-.85,-.9,.20)).lerp(V((-1.36,.67,1.15)),reach_up)
 # Shorten the elbow target after computing the original wrist bend.
 # This leaves the shoulder reach continuous and the rigid grip intact.
 goal=goal-(goal-sh).normalized()*draw+Z*clearance
 elbow=ik(sh,L1,link.length,goal,pole)
 grip_frame=basis(ref,goal-elbow)@basis(-Y,link).inverted()
 q[hand]=grip_frame
 q[sock]=grip_frame.copy()
 q[fore]=grip_frame@align(B[hand]-B[fore],forward)
 q[up]=align(q[fore]@(B[fore]-B[up]),elbow-sh)@q[fore]
 head(fore);head(hand);head(sock)

# V008: carry the sword around the silhouette on both cuts.
# Angles in degrees; positive yaw takes the right edge toward the back.
# Preserve the original pose through the contact interval.
reach_back={
 'DiagonalL':[(.24,(-68,-20)),(.254,(-68,-20)),(.413,(0,0)),(.488,(0,0)),(.665,(73,2)),(.73,(73,2))],
 'DiagonalR':[(0,(73,2)),(.253,(78,-21)),(.26,(78,-21)),(.411,(0,0)),(.486,(0,0)),(.66,(-76,11)),(.73,(-76,11))],
 'Thrust':[(0,(-76,11)),(.208,(0,0)),(1,(0,0))],
}
exec(compile((source/'strike.py').read_text(),'strike.py','exec'))
def pose(clip,t):
 if clip in new_actions:return strike(clip,t)
 if clip=='Guard':return idle[round(t*60)]
 t0=t
 # Use one return from the last authored contact to idle, no second guard pose.
 a0={'DiagonalL':.24,'Charge':.48}.get(clip,0.)
 a1={'DiagonalL':.73,'DiagonalR':.73,'Thrust':.79,'Launcher':.655,'Heavy':.69}.get(clip,1.)
 t=max(a0,min(a1,t))
 x,z,y,yaw,elev,roll,twist,lean,squat,spread,step=sample(clips[clip],t)
 draw=clearance=0.
 if clip=='DiagonalR':
  u=clamp(t/.25)
  draw=.10*u*u*(3-2*u)
 elif clip=='Thrust' and t<.28:
  # Match DiagonalR's follow-through, then clear the belt with the pommel.
  u=t/.28
  draw=.10*(1-u*u*(3-2*u))
  clearance=.08*sin(pi*u)**2
 # Roll the blade into the steeper downward arc before the impact.
 if clip=='Heavy':
  roll=sample([(0,(-31,)),(.19,(-36,)),(.35,(-39,)),(.42,(-60,)),(.54,(-64,)),(1,(-64,))],t)[0]
 flight=clip in ['Wheel','Jump']
 if clip=='ChargeLoop':
  pulse=sin(2*pi*t)
  squat+=.011*pulse
  elev+=2*pulse+(sin(8*pi*t)*.8 if clip=='ChargeLoop' else 0)
  lean+=pulse*2
 if clip=='Jump':
  flight_lift=sin(pi*t)
  elev+=flight_lift*18.
  y+=flight_lift*.049
  lean+=7.*(t-.5)
  twist-=10.*flight_lift
 if clip=='Wheel':
  w=sin(pi*t)
  lean+=2.5*sin(4*pi*t)*w
  elev+=2*sin(6*pi*t)*w
 q={'Root':Q()}
 pos={'Root':V((0,0,0)),'Hips':B['Hips']+V((.00075*twist,-squat,-squat*.36))}
 def head(k):
  p=bones[k].parent.name
  pos[k]=pos[p]+q[p]@(B[k]-B[p])
  return pos[k]
 src={'DiagonalL':'Attack_Slice','DiagonalR':'Attack_Slice','Heavy':'Attack_Chop','Thrust':'Attack_Stab'}.get(clip)
 for idx,name in enumerate(['Hips','Spine','Chest']):
  if idx:head(name)
  a=rot(Y,twist*[.45,.76,1][idx])@rot(X,lean*[.48,.84,1][idx])
  if src:
   motion=reference[src][int(t*60)][idx]
   if clip=='DiagonalR':motion=Q((motion.w,motion.x,-motion.y,-motion.z))
   a=Q().slerp(motion,.115 if idx else .16)@a
  q[name]=a
 head('Neck');q['Neck']=rot(Y,twist*.33)@rot(X,lean*.62)
 head('Head');q['Head']=rot(Y,twist*.18)@rot(X,lean*.34+2+(22*w if clip=="Wheel" else 0))
 pivot=pos['Chest']+q['Chest']@(B['Clavicle.L']-B['Chest'])
 shaft=rot(Y,yaw)@rot(X,-elev)@Z
 center=pivot+V((x,y,z))
 for side,sign in [('R',-1),('L',1)]:
  cl,up,fore,hand,sock,thigh,shin,foot=[s+'.'+side for s in ('Clavicle','UpperArm','Forearm','Hand','Weapon','Thigh','Shin','Foot')]
  a=head(cl)
  if side=='L':
   counter_arm(clip,t,q,a)
   for k in [up,fore,hand,sock]:head(k)
  else:
   frame=rot(Y,yaw)@rot(X,-elev)
   weapon_arm(q,pos,head,frame,roll,center+shaft*.802,draw,clearance, clamp((t-.38)/.19) if clip=="Launcher" else 0.)
   # Open the upper arm laterally as the steel comes level with the hair.
   # Rotate the entire arm as a unit, preserving the wrist and hand socket.
   if clip=='Launcher':
    u=clamp((t-.415)/.17)
    opening=rot(Z,16*u*u*(3.-2.*u))@rot(X,-12*u*u*(3.-2.*u))
    gather=clamp(t/.163)*clamp((.282-t)/.119)
    opening=rot(Y,-23*gather*gather*(3-2*gather))@opening
    for k in [cl,up,fore,hand,sock]:
     q[k]=opening@q[k]
     head(k)
    # Continue the extension through the top of the rising cut.
    # Lift the elbow without rotating the hand or changing segment lengths.
    f=clamp((t-.425)/.19)
    f=f*f*(3-2*f)
    for k,next_bone,aim in [(cl,up,(-.78,.563,.316)),(up,fore,(-.548,.825,.14))]:
     rest=B[next_bone]-B[k]
     target_rot=align(q[k]@rest,V(aim))@q[k]
     q[k]=q[k].slerp(target_rot,f)
     head(next_bone)
    head(hand);head(sock)
  hip=head(thigh)
  ankle=V((sign*spread,.14,-step*sign))
  if flight:
   ankle=hip+V((sign*.046,-.417,-.095+sign*.074))
   if clip=='Jump':ankle+=V((0,(.184 if side=='R' else .064)*flight_lift,.146*sign*flight_lift))
  pole=V((sign*.52,0,1))
  knee=ik(hip,(B[shin]-B[thigh]).length,(B[foot]-B[shin]).length,ankle,pole)
  q[thigh]=align(B[shin]-B[thigh],knee-hip)
  head(shin);q[shin]=align(B[foot]-B[shin],ankle-knee)
  head(foot);q[foot]=rot(Y,sign*(10+max(0.,spread-.2)*110))@rot(X,22 if flight else 0)
 if not flight:
  pos['Hips'].y+=.14-min(pos[k].y for k in ('Foot.L','Foot.R'))
 # Blend once into the real rest pose. Keep relative wrist rotation bounded.
 start_idle=clips[clip][0][1] is guard
 end_idle=clips[clip][-1][1] is guard
 handoff=.185 if clip=="Jump" else .073 if flight else .136
 weight=clamp(max((1.-t/handoff) if start_idle else 0.,(1.-(1.-t)/handoff) if end_idle else 0.))
 if a1<1.:weight=clamp((t0-a1)/(1.-a1))
 if a0>0.:weight=max(weight,clamp(1.-t0/a0))
 if weight>0.:
  weight=weight*weight*(3.-2.*weight)
  source,rest_pos=idle[0]
  pos['Hips']=pos['Hips'].lerp(rest_pos['Hips'],weight)
  relative=q['Hand.R'].inverted()@q['Forearm.R']
  base=source['Hand.R'].inverted()@source['Forearm.R']
  for j in bones:
   key=j.name
   q[key]=q[key].slerp(source[key],weight)
   if key=='Forearm.R':q[key]=q['Hand.R'].slerp(source['Hand.R'],weight)@relative.slerp(base,weight)
   if key not in ['Root','Hips']:head(key)
 # The chest initiates a partial turn. The shoulder
 # completes the arc. The hand and forearm turn as a unit so the thumb
 # stays registered to the guard throughout the returning cut.
 if clip in reach_back:
  yaw_delta,pitch_delta=sample(reach_back[clip],t)
  if yaw_delta or pitch_delta:
   strength=1.-weight
   yaw_delta*=strength
   pitch_delta*=strength
   for k,w in [('Spine',.26),('Chest',.36),('Neck',.22),('Head',.10)]:
    q[k]=rot(Y,w*yaw_delta)@q[k]
   # Let the leading edge clear the forward knee as it passes the thigh.
   lead=0.
   if clip=='DiagonalL':
    u=clamp((t-.49)/.073)*clamp((.617-t)/.054)
    lead=10*u*u*(3-2*u)
    lead+=16*sin(pi*clamp((t0-.73)/.25))**2
   opening=rot(X,pitch_delta)@rot(Y,yaw_delta)@rot(Z,lead)
   for side in ('R','L'):
    swing=opening if side=='R' else rot(Y,.96*yaw_delta)
    for prefix in ('Clavicle','UpperArm','Forearm','Hand','Weapon'):
     k=prefix+'.'+side
     q[k]=swing@q[k]
   for j in bones:
    if j.name not in ('Root','Hips'):head(j.name)
 # v009. Finish above and behind the crown. Keep the edge aligned with
 # the palm through the lift. The shoulder drives the last half of the arc.
 if clip=='Launcher' and t0>.397:
  def ease(v):
   v=clamp(v)
   return v*v*(3.-2.*v)
  swing=ease((t0-.397)/.244)*(1.-ease((t0-.695)/.266))
  follow=ease((t0-.445)/.181)*(1.-ease((t0-.707)/.242))
  for k,amount in [('Spine',-5),('Chest',-9),('Neck',-5),('Head',-1)]:
   q[k]=rot(X,amount*follow)@q[k]
  turn=rot(Z,18.*swing)@rot(X,-49.*swing)
  for k in ['Clavicle.R','UpperArm.R','Forearm.R','Hand.R','Weapon.R']:
   q[k]=turn@q[k]
   if k in ["Forearm.R","Hand.R","Weapon.R"]:
    q[k]=rot(Z,-9.*swing)@rot(X,12.*swing)@q[k]
  for j in bones:
   if j.name not in ('Root','Hips'):head(j.name)
 return q,pos
data={}
for name in clips:
 action=bpy.data.actions.new(name)
 action.use_fake_user=True
 rig.animation_data_create().action=action
 prev={};frames=[];mingap=99;minhead=99
 for f in range(61):
  q,pos=pose(name,f/60)
  shaft=q['Weapon.R']@Z
  gap=pos['Weapon.L']-pos['Weapon.R']
  mingap=min(mingap,(gap-shaft*max(-.2494,min(1.20916,gap.dot(shaft)))).length)
  top=pos['Head']+q['Head']@(Y*.35)
  for j in range(17):
   minhead=min(minhead,(pos['Weapon.R']+q['Weapon.R']@Z*(j*.09116-.2494)-top).length)
  frames.append([list(pos['Hips']),{k:quat(v) for k,v in q.items()}])
  for j in bones:
   k=j.name
   if k=='Root':continue
   if k=='Hips':
    j.location=R[k].inverted()@C.inverted()@(pos[k]-B[k])
    j.keyframe_insert('location',frame=f,group=k)
   local=R[k].inverted()@C.inverted()@q[j.parent.name].inverted()@q[k]@C@R[k]
   if k in prev and prev[k].dot(local)<0:local.negate()
   j.rotation_mode='QUATERNION';j.rotation_quaternion=local
   j.keyframe_insert('rotation_quaternion',frame=f,group=k)
   prev[k]=local.copy()
 data[name]=frames
 print('RESULT',name,'offhand min',round(mingap,4),'head centre min',round(minhead,3))
(folder/'pose.json').write_text(json.dumps(data,separators=(',',':')))
scene.frame_start=0;scene.frame_end=60
rig.animation_data.action=bpy.data.actions['Heavy'];scene.frame_set(0)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'Lab.blend'))
bpy.ops.export_scene.gltf(filepath=str(folder/'Lab.glb'),export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_anim_single_armature=True,export_force_sampling=True,export_optimize_animation_size=False,export_skins=True,export_def_bones=False)
