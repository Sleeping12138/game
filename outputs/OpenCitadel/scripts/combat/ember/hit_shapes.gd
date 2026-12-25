extends RefCounted
## Ground coordinates are metres measured at the player's feet. The same four
## values are passed unchanged to footprint.gdshader. Do not pad them twice.
const BOX=0.
const ARC=1.
const CAPSULE=2.
const EXCEPT_SAFE=3.
const SHOT_PAD=.28
const CHARGE_PAD=.24
const MARK_PAD=.12
const CHAIN_R=.315
const WAVE_HALF=.39
const WAVE_COS=.927
const CAGE_HALF=.24
const CAGE_COS=.919
const SANCTUARY=1.56
const CONTACT=.2
const VENT=4.

static func lane(size:Vector2)->Vector4:
	return Vector4(BOX,size.x+.12,.5*size.y+.14,-.12)

static func square(radius:float)->Vector4:
	return Vector4(BOX,radius,radius,-radius)

static func sector(spec:Vector3)->Vector4:
	# X is nominal reach, Y is total aperture in degrees, Z is the dead zone.
	return Vector4(ARC,spec.x+.16,spec.z,cos(deg_to_rad(spec.y*.5)))

static func ring(outer:float,inner:=0.,cut:=-1.)->Vector4:
	return Vector4(VENT if cut>-1. else ARC,outer,maxf(0.,inner),cut)

static func strip(travel:float,radius:float)->Vector4:
	return Vector4(CAPSULE,travel,radius,0.)

static func contains(s:Vector4,origin:Vector3,face:Vector3,point:Vector3)->bool:
	var v:=point-origin
	v.y=0.
	if face.is_zero_approx():face=AXIS
	var along:=v.dot(face)
	var side:=v.dot(face.cross(Vector3.UP))
	if s.x==BOX:return along>=s.w and along<=s.y and absf(side)<=s.z
	if s.x==CAPSULE:return Vector2(side,along-clampf(along,0.,s.y)).length_squared()<s.z*s.z
	var r:=v.length()
	if s.x==VENT:return r>=s.z and r<s.y and (r==0. or along>r*s.w)
	return r>=s.z and r<=s.y and (s.w<=-1. or r<=CONTACT or along>=r*s.w)

# Direct sweeps use the same inner cut-outs, aiming angles and reach in both passes.
const CROC_BITE=Vector3(1.6,89,0)
const CROC_ROLL=Vector3(1.77,360,0)
const TAIL=Vector3(2.3,150,0)
const FANG=Vector3(1.5,74,0)
const JAWS=[.49,-.49,0.]
const BREATH=[.58,-.58,0.]
const HOOF=Vector3(1.7,97,0)
const PUNCH=Vector3(1.5,78,0)
const FIST=Vector3(2.5,78,0)
const RIGHT=Vector3(1.5,84,0)
const BELLOWS=Vector3(4,60,0)
const CLAY=Vector3(1.8,98,0)
const COUNTER=Vector3(2.57,165,0)
const SPIN=Vector3(1.9,360,0)
const DANCE=Vector3(2.43,155,0)
const SHEAR=Vector3(2,70,0)
const SNIP=Vector3(1.32,72,0)
const OAR=Vector3(2.5,161,1)
const SMITH=Vector3(2.53,89,0)
const HAMMERS=[.54,-.54,0.]
const RHYTHM=[0.,.65,1.6]
const EXECUTE=Vector3(3.8,360,1.5)
const BLADE=Vector3(2.4,161,0)
const AXE=Vector3(1.4,123,0)
const SEDUCE=Vector3(4,132,1)
const TEETH=Vector3(1.3,93,0)
const FLAME=Vector3(4.5,70,0)
const TWIN_A=Vector3(1.8,97,0)
const TWIN_B=Vector3(2.11,122,0)
const WING=Vector3(3.8,160,1)
const BEAK=Vector3(2,69,0)
const PECK=Vector3(2.41,74,0)
static func hot_blade(lit:bool,j:int)->Vector3:
	return Vector3(2.35 if lit else 2.,104. if j<2 else 55.,0.)

# Lane dimensions. Width is the full width before lateral tolerance.
const FIRE=Vector2(3.5,.65)
const BRAND=Vector2(2.,1.6)
const GUARD=Vector2(3.6,.8)
const RAM=Vector2(1.6,1.2)
const SNARE=Vector2(6.,.65)
const CRACK=Vector2(5.,.69)
const HORN=Vector2(2.2,.93)
const WHALE=Vector2(3.6,2.4)
const HOOK=Vector2(6.,.66)
const SENTENCE=Vector2(3.,1.6)
const SPEAR=Vector2(4.,.79)
const SUCTION=Vector2(3.,2.3)
const PRESS=Vector2(3.5,2.4)

# Travel, half width, and speed in metres per second. Both passes use the same step.
const IMP=Vector3(7.,.19,8.)
const SCALE=Vector3(3.6,.14,6.)
const GOURD=Vector3(6.,.19,7.5)
const BOLT=Vector3(10.,.19,12.5)
const SPRAY=Vector3(5.,.35,6.)
const SALVO=Vector3(7.,.12,9.)
const CROSS=Vector3(3.4,.13,9.)
const CHARM=Vector3(7.,.19,8.)
const FAN=Vector3(9.,.136,10.)
const WISPS=Vector3(10.,.14,11.)
const FAN_ANGLES=[-.82,-.52,.12,.42,.72]
const SPLIT=[-.53,.53]
# Charge distance, half width, duration.
const CROC=Vector3(3.,.72,.4)
const FOAL=Vector3(7.,.61,.63)
const TWINS=Vector3(4.4,.47,.46)
const DIVE=Vector3(8.,.9,.67)
const STAMP_R=1.4
const STAMP_SHIFT=1.51
const SLAP_R=2.
const SUN_R=2.6
const CAGE_R=2.7
const BOMB_R=2.2
const SNIP_STEP=1.2
const SPOUT_R=.9
const RAIN_R=.95
const PRINT_R=1.
const SEAL_R=.8
const WHIRL_R=.97
const AXIS=Vector3.BACK


static func returning(length:float)->Vector3:
	return Vector3(length,SALVO.y,SALVO.z)

static func shelter(pads:Array,p:Vector3)->bool:
	for pad:Vector3 in pads:
		if Vector2(p.x-pad.x,p.z-pad.z).length()<=SANCTUARY:return true
	return false
