"""Blender FK right arm and sword, planted leg IK and a separate balancing arm.
Y-up authoring space, +Z faces targets. Segment lengths are from the original rig.
The sword retains its bind transform in the right palm throughout.
"""
clips["Spear"] = [(0,guard),(1,guard)]
new_actions = {'Spear','Heavy','Charge','ChargeLoop'}
def ease(x):
 p=clamp(x)
 return p*p*(3.-2.*p)

# Torso yaw, lean, squat, foot spacing and step.
# Arm curves are clavicle direction, elbow direction, blade pitch / yaw /
# palm roll / extension. Counterweight describes the free hand relative to chest.
brace=(-32,-8,.098,.259,-.067)
lifted=(-.195,.052,-.084,-.181,.068,-.134,191.8,1.25,-14,15)
balance=(.338,-.117,.457)
smash_pose=(25,41,.168,.254,.188)
smashed=(-.118,-.070,.166,-.031,-.142,.178,-2,0,17,42)
behind=(.388,-.194,-.411)
cocked=(-.21,.008,-.059,-.191,.101,-.061,1,0,0,36)
lunging=(-.148,-.016,.176,-.104,-.004,.205,0,0,57,42)
drive_pose=(22,58,.155,.172,.323)
forward=(.224,-.171,.495)
trail=(.326,-.05,-.530)
def sample_new(clip,u):
 w=0.
 if clip=='Charge':
  # Draw up the outside of the sword shoulder and drop the point behind.
  w=1-ease(u/.34)
  body=sample([(0,guard[6:]),(.43,(-25,2,.068,.245,-.034)),(.73,(-37,-9,.081,.262,-.053)),(1,brace)],u)
  hand=list(sample([(0,(-.211,.016,-.04,-.172,-.10,.10,58,-25,-20,24)),(.57,(-.211,.065,-.012,-.188,.116,.081,126,8,-23,24)),(1,lifted)],u))
  hand[6]=54+137.8*ease((u-.05)/.95)
  counter=sample([(0,loose),(.63,(.379,-.045,.432)),(1,balance)],u)
 elif clip=='ChargeLoop':
  b=sin(2*pi*u)
  body=list(brace);body[1]-=b*.9;body[2]+=.006*b
  hand=list(lifted);hand[6]+=b*.55
  counter=list(balance);counter[1]-=b*.009
 elif clip=='Heavy':
  # The blade accelerates through the top of the arc. The pelvis and shoulders
  # move first, then compress in the ground contact pose and brace for recoil.
  w=ease((u-.78)/.22)
  body=sample([(0,brace),(.097,(-37,-12,.109,.27,-.061)),(.242,(-8,1,.064,.246,.084)),(.39,smash_pose),(.461,(26,43,.177,.254,.188)),(.61,smash_pose),(.76,(16,20,.096,.224,.042)),(.93,(8,12,.085,.211,.043))],u)
  hand=list(sample([(0,lifted),(.095,(-.195,.057,-.074,-.181,.061,-.134,192.6,1.25,-14,15)),(.24,(-.195,.072,.043,-.163,.139,.073,128,0,-15,23)),(.342,(-.144,-.021,.163,-.068,-.098,.198,12,0,6,37)),(.382,smashed),(.61,smashed),(.77,(-.132,.021,.188,-.134,-.009,.207,9,3,-7,44)),(.975,(-.195,.041,.118,-.177,-.012,.10,20,-27,-5,31))],u))
  if u<=.10:hand[6]=191.8+.8*ease(u/.10)
  elif u<=.38:
   x=clamp((u-.10)/.28)
   hand[6]=192.6-194.6*(x*x*(1.68-.68*x))
  counter=sample([(0,balance),(.133,(.312,-.116,.482)),(.314,(.569,-.141,-.056)),(.414,behind),(.61,behind),(.95,loose)],u)
 else:
  # The spear-like thrust is a point attack with the leading shoulder extended.
  w=max(1-ease(u/.148),ease((u-.848)/.152))
  body=sample([(0,(-36,16,.129,.205,.037)),(.15,(-40,18,.145,.222,.022)),(.347,drive_pose),(.532,(24,62,.169,.161,.349)),(.747,drive_pose),(.996,(13,11,.068,.195,.124))],u)
  hand=list(sample([(0,cocked),(.15,cocked),(.249,(-.143,.02,.158,-.090,-.009,.191,.5,0,12,42)),(.36,lunging),(.766,lunging),(.912,(-.162,.034,.166,-.122,.02,.219,7,5,6,47)),(.984,(-.187,-.016,.096,-.138,-.111,.165,16,-11,4,26))],u))
  counter=sample([(0,forward),(.162,forward),(.375,trail),(.77,trail),(1,loose)],u)
 return body,hand,counter,w

def strike(clip,u):
 (twist,lean,squat,spread,step),arm,counter,w=sample_new(clip,u)
 q={'Root':Q()}
 pos={'Root':V((0,0,0)),'Hips':B['Hips']+V((.00075*twist,-squat,-squat*.26))}
 effort=ease((u-.161)/.19)*(1.-ease((u-.758)/.227)) if clip=='Spear' else 0.
 pos['Hips'].z+=.134*effort
 def head(k):
  p=bones[k].parent.name
  pos[k]=pos[p]+q[p]@(B[k]-B[p])
  return pos[k]
 for idx,name in enumerate(['Hips','Spine','Chest']):
  if idx:head(name)
  q[name]=rot(Y,twist*[.45,.76,1][idx])@rot(X,lean*[.48,.84,1][idx]+[14,5,0][idx]*effort)
 head('Neck');q['Neck']=rot(Y,twist*.33)@rot(X,lean*.55+10*effort)
 head('Head');q['Head']=rot(Y,twist*.14)@rot(X,lean*.28+1+4*effort)
 a=head('Clavicle.L')
 # A smooth counter-swing tracks the requested hand depth without an IK
 # pole flip when the arm is dropped exactly alongside the pelvis.
 cl,up,fore,hand,sock=[s+'.L' for s in ('Clavicle','UpperArm','Forearm','Hand','Weapon')]
 d=counter[2]
 shoulder,elbow,wrist=(B[up]-B[cl]),(B[fore]-B[up]),(B[hand]-B[fore])
 fwd=(.16,-.016,.13,.153,-.152,.085,-.035,.062,.251)
 dropped=(.214,-.017,.021,.189,-.138,-.041,.127,-.201,.043)
 back=(.116,.006,-.185,.046,-.067,-.219,.021,-.028,-.296)
 relaxed=(.205,-.021,.059,.102,-.214,-.013,.088,-.248,.088)
 curve=list(sample([(-.50,back),(-.044,dropped),(.48,fwd)],d))
 if clip=='Charge':curve=[mix(a,b,ease(u/.50)) for a,b in zip(relaxed,curve)]
 elif clip=='Heavy' and u>.62:curve=[mix(a,b,ease((u-.62)/.37)) for a,b in zip(curve,relaxed)]
 elif clip=='Spear' and u>.77:curve=[mix(a,b,ease((u-.77)/.22)) for a,b in zip(curve,relaxed)]
 q[cl]=align(shoulder,V(curve[0:3]))
 q[up]=align(elbow,V(curve[3:6]))
 q[fore]=align(wrist,V(curve[6:9]))
 q[hand]=align(B[sock]-B[hand],V(curve[6:9]))
 q[sock]=q[hand].copy()
 for k in ('UpperArm.L','Forearm.L','Hand.L','Weapon.L'):head(k)
 cl,up,fore,hand,sock=[s+'.R' for s in ('Clavicle','UpperArm','Forearm','Hand','Weapon')]
 head(cl)
 q[cl]=align(B[up]-B[cl],V(arm[0:3]))
 head(up)
 pitch,yaw,roll,extension=arm[6:]
 # Remove the 11.65° resting fist cant before driving pronation and pitch.
 h=rot(Y,yaw)@rot(X,-pitch)@rot(Z,roll+11.65)
 q[hand]=q[sock]=h
 direction=(B[sock]-B[hand]).normalized()
 target=direction*cos(rad(extension))+Z*sin(rad(extension))
 q[fore]=h@align(B[hand]-B[fore],target)
 q[up]=align(B[fore]-B[up],V(arm[3:6]))
 head(fore);head(hand);head(sock)
 for side,sign in [('R',-1),('L',1)]:
  thigh,shin,foot=[s+'.'+side for s in ('Thigh','Shin','Foot')]
  hip=head(thigh)
  ankle=V((sign*spread,.14,-step*sign))
  if side=='L':
   ankle.y+=.047*effort
   ankle.z+=.031*effort
  knee=ik(hip,(B[shin]-B[thigh]).length,(B[foot]-B[shin]).length,ankle,V((sign*.5,0,1)))
  q[thigh]=align(B[shin]-B[thigh],knee-hip)
  head(shin);q[shin]=align(B[foot]-B[shin],ankle-knee)
  head(foot);q[foot]=rot(Y,sign*(10+max(0.,spread-.2)*110))@rot(X,(34. if side=='L' else 0.)*effort)
 pos['Hips'].y+=.14-min(pos[k].y for k in ('Foot.L','Foot.R'))
 # Blend each arm as a chain so a neutral pose is shared with locomotion.
 if w>0.:
  base,p0=idle[0]
  pos['Hips']=pos['Hips'].lerp(p0['Hips'],w)
  rel=q[hand].inverted()@q[fore]
  rel0=base[hand].inverted()@base[fore]
  for j in bones:
   k=j.name
   q[k]=q[k].slerp(base[k],w)
  q[fore]=q[hand]@rel.slerp(rel0,w)
 for j in bones:
  if j.name not in ('Root','Hips'):head(j.name)
 return q,pos
