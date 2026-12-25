extends RefCounted
## V009 uses the same rest transforms and the same right sword socket as the lab.
## Remap its phases to skill beats so shoulder, grip AND counterarm stay together.
const B=preload("book.gd")
const LIB=preload("res://assets/warrior/Combat.res")
const CUT_A=&"DiagonalL"
const CUT_B=&"DiagonalR"
const STAB=&"Thrust"
const RISE=&"Launcher"
const Y=Vector3.UP
var hero
var bones:Skeleton3D
var shoulder:int
var weapon:int
func _init(p):
	hero=p
	bones=p.avatar.bones
	shoulder=bones.find_bone("UpperArm.R")
	weapon=bones.find_bone("Weapon.R")

# Monotone cubic phase interpolation. At a direction change, the angular
# velocity eases to zero, while a hit between keys carries its momentum.
func slope(points,i):
	if i<=0 or i>=points.size()-1:return 0.
	var a=points[i-1]
	var b=points[i]
	var c=points[i+1]
	var left=(b[1]-a[1])/(b[0]-a[0])
	var right=(c[1]-b[1])/(c[0]-b[0])
	if left*right<=0.:return 0.
	return 2.*left*right/(left+right)
func phase(points,t):
	for i in range(1,points.size()):
		if t>points[i][0]:continue
		var a=points[i-1]
		var b=points[i]
		var dur=b[0]-a[0]
		var u=clampf((t-a[0])/dur,0.,1.)
		var tangent=(1.-u)*slope(points,i-1)-u*slope(points,i)
		return lerpf(a[1],b[1],u*u*(3.-2.*u))+u*(1.-u)*dur*tangent
	return points.back()[1]
func clip(label,at,weight=1.):
	var take:Animation=LIB.get_animation(label)
	var hip=take.position_track_interpolate(0,clampf(at,0.,1.))
	bones.set_bone_pose_position(1,bones.get_bone_pose_position(1).lerp(hip,weight))
	for i in range(1,bones.get_bone_count()):
		var q=take.rotation_track_interpolate(i,clampf(at,0.,1.))
		if weight<1.:q=bones.get_bone_pose_rotation(i).slerp(q,weight)
		bones.set_bone_pose_rotation(i,q)
func level_cut(height,weight):
	# Redirect the whole arm around its shoulder. No stretching or wrist-only rotation.
	var root=bones.get_bone_global_pose(shoulder)
	var edge=bones.get_bone_global_pose(weapon)
	var v=edge.origin+edge.basis.y*hero.avatar.blade_reach-root.origin
	var flat=v.slide(Y)
	if flat.length()<.1:return
	var y=clampf(height-root.origin.y,-v.length()*.85,v.length()*.85)
	var goal=flat.normalized()*sqrt(v.length_squared()-y*y)+Y*y
	var delta=Quaternion(v.normalized(),goal.normalized())
	root.basis=Basis(Quaternion.IDENTITY.slerp(delta,weight))*root.basis
	bones.set_bone_global_pose(shoulder,root)
func feet(keep,weight):
	for i in range(16,22):
		var q=keep[i].basis.get_rotation_quaternion()
		bones.set_bone_pose_rotation(i,bones.get_bone_pose_rotation(i).slerp(q,weight))
	var hips=bones.get_bone_pose_position(1)
	bones.set_bone_pose_position(1,hips.lerp(keep[1].origin,weight))
func rapid(t,beats):
	# Each contact crosses the forward plane, alternating cuts and backhand lifts.
	# Starting at the blade's high rear point avoids replaying an idle draw ten times.
	var at=.235 if beats.size()%2==0 else .66
	for i in beats.size():
		var edge=beats[i]
		var interval=(beats[i+1]-edge)*.5 if i+1<beats.size() else .074
		if t>edge+interval:continue
		var start=0. if i==0 else (beats[i-1]+edge)*.5
		var high=.235+.023*(i%3)
		var low=.685-.012*(i%3)
		var a=high if i%2==0 else low
		var b=low if i%2==0 else high
		at=phase([[start,a],[edge,.477],[edge+interval,b]],t)
		break
	clip(CUT_A,at)
	level_cut(.84+.20*cos(10.*t),.67 if t>.61 and t<.98 else .13)
func sample(s,keep,growth=null):
	var t=s.t
	var air=not s.on_land()
	var spin=0.
	var plant=0.
	match s.id:
		1:
			# Squat, reach out from the shoulder and keep the edge level on the way up.
			clip(CUT_A,phase([[0.,.17],[.098,.245],[.171,.489],[.239,.594],[.74,.612],[.88,.79],[1.04,1.]],t))
			level_cut(.97+.093*sin(t*TAU*3.),smoothstep(.105,.21,t)*(1.-smoothstep(.81,.97,t)))
			spin=TAU*(4. if s.route(1,1) else 3.)*smoothstep(.109,B.SPIN_LINK,t)
		2:
			clip(RISE,phase([[0.,.12],[.19,.2],[.35,.363],[.53,.503],[.64,.514],[.70,.52]],t))
		3:
			rapid(t,s.beats())
			if s.route(3,2,3) and t>1.46 and air and s.queue!=8:
				# Carry the last backhand up into the descending cut. The hold
				# can be extended by a late hit, so key the drop to the impact.
				var left=s.duration-t
				clip(CUT_B,phase([[-.28,.12],[-.132,.22],[-.04,.49],[.0,.62]],-left),smoothstep(1.46,1.58,t))
			plant=.82
		4:
			clip(RISE,phase([[0.,.04],[.20,.185],[.274,.233],[.32,.36],[.417,.504],[.534,.673],[.609,.688],[.74,1.]],t))
			if s.route(4,0,3):
				level_cut(1.04,smoothstep(.34,.43,t))
				spin=TAU*2.*smoothstep(.34,.72,t)
		5:
			clip(CUT_A,phase([[0.,.06],[.185,.21],[.29,.29],[.34,.46],[.443,.671],[.544,.717],[.79,1.]],t))
			level_cut(1.1,smoothstep(.29,.43,t)*(1.-smoothstep(.55,.77,t))*.82)
		7:
			var v=t if not s.back else t-s.back+.59
			if v<1.04:
				clip(STAB,phase([[0.,.065],[.066,.23],[.144,.52],[.519,.617],[.65,.335],[.915,.062],[1.04,0.]],v))
				if v>.78:clip(CUT_A,.219,smoothstep(.78,1.04,v))
			else:
				clip(CUT_A,phase([[1.04,.219],[1.144,.28],[1.23,.485],[1.334,.691],[1.49,1.]],v))
				level_cut(.81,smoothstep(1.05,1.17,v)*(1.-smoothstep(1.345,1.49,v)))
			if s.ctx.get("again",false) and s.route(7,1,3) and v>1.295:
				clip(CUT_B,phase([[1.295,.12],[1.364,.26],[1.42,.48],[1.54,.69],[1.68,.88]],v),smoothstep(1.295,1.364,v))
			spin=TAU*smoothstep(.89,1.226,v)
		9:
			clip(&"Spear" if LIB.has_animation(&"Spear") else STAB,t/B.DURATION[9])
		10:
			if s.wave==3:
				clip(RISE,phase([[0.,.52],[.083,.654],[.118,.50],[.147,.385],[.224,.16],[.39,.12]],t))
			else:
				clip(CUT_B if s.wave==1 else CUT_A,phase([[0.,.207],[.074,.248],[.147,.423 if s.wave==1 else .459],[.243,.683],[.39,1.]],t))
				level_cut(.91,.91)
			if Vector2(hero.velocity.x,hero.velocity.z).length()>.1:plant=.92
		11:
			rapid(t,s.beats())
			plant=.69
		12:
			# Keep the point trailing for the entire dash, even on early contact.
			clip(STAB,phase([[0.,.072],[.065,.002],[.216,.025],[.245,.065]],t))
			level_cut(.52,.55)
		13:
			# Draw in from the outside on each side and pause the sword in front.
			if t<.42:
				clip(CUT_B,phase([[0.,.104],[.149,.227],[.28,.464],[.42,.502]],t))
			else:
				clip(CUT_B,.502)
				clip(CUT_A,phase([[.42,.458],[.594,.209],[.746,.474],[.826,.494],[1.,.476]],t),smoothstep(.42,.58,t))
			level_cut(.87,.96)
		15:
			if s.chain==1:
				clip(CUT_A,phase([[0.,0.],[.188,.224],[.31,.477],[.443,.686],[.67,.709]],t))
			else:
				clip(CUT_A,phase([[0.,.709],[.116,.662],[.273,.485],[.42,.205],[.68,.21]],t))
				# Recover to a raised single-hand guard where the left palm can join.
				if t>.437:clip(RISE,.486,smoothstep(.437,.68,t))
	if growth:growth.one_hand(self,s,air)
	if air:plant=maxf(plant,.92)
	if plant>0.:feet(keep,plant)
	if not air:
		hero.avatar._ground_feet()
		hero.avatar.melee._clear_ground()
	if spin:hero.rig.transform=Transform3D(Basis(Y,spin),Vector3.ZERO)

