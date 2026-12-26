extends RefCounted
## Every volume has a world-space anchor, a time and a single release flag.
## The same records drive the floor marks, damage and checkpoint recovery.
const UP=Vector3.UP
const COURT=preload("res://scripts/world/boss_arena.gd").CRIMSON
const PREPARE={
	1:[.75,.90,.56],2:[.65,.72,.62],3:[.70,.85,.66],4:[1.,.92,1.65],5:[1.05,.85,.82],
	7:[.80,.70,.86],8:[.82,.64,1.2],9:[.60,1.15,.84],10:[.82,.90,.68],11:[2.4,.95,.76],
	12:[1.25,.95,1.1],13:[.62,.86,.68],14:[1.1,.82,.72],15:[.82,.72,1.],
	16:[1.2,.94,1.3,1.55],17:[1.1,1.05,1.,1.45],18:[1.05,1.25,1.,1.36],
	19:[1.45,1.1,1.3,1.65],20:[1.35,1.,2.2,1.6],21:[1.,1.5,1.2,1.55],
	22:[.95,1.2,1.45,1.45,1.05,1.15,1.35,1.3,1.55,2.2,1.55,2.5]
}
const REACH={
	1:[5.,5.,1.8],2:[3.8,3.8,1.7],3:[5.,5.,1.9],4:[3.2,1.35,0.],5:[3.6,4.,1.6],
	7:[3.6,3.6,1.8],8:[3.5,1.65,3.],9:[5.,5.,1.55],10:[3.8,4.,1.6],11:[4.5,4.5,1.6],
	12:[4.,2.6,4.],13:[4.,1.4,2.],14:[4.,5.,1.35],15:[5.,2.2,5.],
	16:[5.,2.8,2.2,7.],17:[4.5,3.6,3.2,4.8],18:[2.5,3.6,3.,3.],
	19:[5.5,5.,5.,4.5],20:[5.,2.2,5.,5.8],21:[6.,6.,6.,5.],
	22:[5.5,16.,4.5,16.,4.,5.,13.,15.,17.,17.,17.,17.]
}
# Timers count from wind-up. A zero slot belongs exclusively to a chain or threshold.
const CD={
	1:[6.,0.,2.8],2:[5.,0.,3.5],3:[6.,0.,3.2],4:[5.,5.,8.],5:[4.5,5.,0.],
	7:[7.,0.,3.5],8:[4.,4.8,7.],9:[5.,0.,3.5],10:[3.5,5.,4.],11:[9.,0.,3.2],
	12:[7.,4.,8.],13:[7.,0.,3.6],14:[8.,4.2,5.],15:[3.,3.,3.],
	16:[6.,4.5,7.,13.],17:[6.,5.,10.,13.],18:[7.,7.5,6.,8.],19:[9.,5.5,7.,14.],
	20:[6.,5.5,12.,14.],21:[4.,8.,7.,12.],22:[4.5,8.,9.,11.,5.5,10.,9.,15.,10.,13.,11.,0.]
}
const RECOVERY={100:0.,200:1.2,201:1.25,300:0.,302:1.,400:1.2,402:0.,700:0.,801:1.15,900:0.,902:1.25,
	1100:0.,1101:1.5,1202:2.,1300:.9,1301:1.2,1402:1.45,1602:1.8,1701:1.3,1703:2.,1803:0.,
	1901:1.3,1903:2.,2001:1.5,2003:2.,2103:2.,2207:0.,2211:3.}
const CAPS={1500:1,1502:1,1600:1,1602:1,1603:1,1703:2,1902:1,2201:2,2203:1,2211:2}
const CHAIN=[100,200,300,700,900,1100,1300]
var events:=[]
var delay:float
var face:Vector3

func lane(at:Vector3,dir:Vector3,length:float,width:float,damage:float,after:=0.):
	events.append({"p":at,"axis":dir,"reach":length,"span":width*.5,"damage":damage,"at":delay+after,"done":false})

func fan(at:Vector3,dir:Vector3,radius:float,degrees:float,damage:float,inner:=0.,after:=0.):
	events.append({"p":at,"axis":dir,"reach":radius,"angle":deg_to_rad(degrees*.5),"inner":inner,"damage":damage,"at":delay+after,"done":false})

func circle(at:Vector3,radius:float,damage:float,inner:=0.,after:=0.):
	fan(at,face,radius,360.,damage,inner,after)

func sign_at(at:Vector3,radius:float,tag:String,after:=0.):
	circle(at,radius,0.,0.,after)
	events.back().tag=tag

func make(e:Dictionary,move:int,aim:Vector3):
	var id:int=e.court_id
	var p:Vector3=e.pos
	face=e.face
	var side:=UP.cross(face)
	delay=PREPARE[id][move]
	e.aim=aim
	e.age=0.
	e.prepare=delay
	e.move_index=move
	e.mode="wind"
	e.phase_hits=0
	e.seal_time=0.
	e.wind=.001
	e.strike=0.
	match id*100+move:
		100:sign_at(aim,1.,"paper")
		101:circle(e.get("imprint",aim),1.,10.)
		102:lane(p,face,1.8,.88,6.)
		200:sign_at(p,.62,"look")
		201:lane(p,face,3.8,1.1,13.)
		202:lane(p,face,1.7,.84,7.)
		300:circle(aim,.9,5.)
		301:lane(e.get("landing",p),face,2.,.96,10.)
		302:fan(p,face,1.9,90.,8.)
		400:circle(p,3.2,11.,1.3)
		401:circle(p,1.35,9.)
		402:sign_at(p,.62,"wilt")
		500:lane(p,face,3.6,.8,9.)
		501:circle(aim,.9,8.)
		502:fan(p,face,1.6,175.,7.)
		700:sign_at(aim,.77,"scent")
		701:circle(p,3.6,5.)
		702:fan(p,face,1.8,100.,9.)
		800:lane(aim,face,1.35,.96,8.)
		801:
			fan(p,face,1.65,100.,5.)
			fan(p,face,1.65,100.,7.,0.,.48)
		802:fan(p,face,3.,80.,8.)
		900:sign_at(p,.8,"tear")
		901:sign_at(p,.95,"repair")
		902:fan(p,face,1.55,120.,8.)
		1000:fan(p,face,3.8,120.,10.,2.)
		1001:
			lane(p-side*1.1,face,4.,.7,6.)
			lane(p+side*1.1,face,4.,.7,6.,.55)
		1002:fan(p,face,1.6,100.,8.)
		1100:sign_at(e.get("moonlit",p),.89,"heat")
		1101:fan(p,face,4.5,75.,12.)
		1102:lane(p,face,1.6,1.1,8.)
		1200:sign_at(aim,1.9,"eddy")
		1201:lane(p,face,2.6,1.2,10.)
		1202:lane(p,face,4.,1.4,8.)
		1300:sign_at(aim,1.4,"gather")
		1301:circle(p,1.4,12.)
		1302:lane(p,face,2.,1.,9.)
		1400:sign_at(p,4.,"dirge")
		1401:circle(aim,.8,7.)
		1402:circle(p,1.35,9.)
		1500:
			for k in [-1.,1.]:
				lane(p,face,5.,.58,8.)
				events.back().curve=k*1.12
		1501:lane(p,face,2.2,1.2,11.)
		1502:
			for k in [-1,1]:circle(aim+side*1.35*k,.7,9.)
		1600:lane(p,face,5.,2.2,13.)
		1601:lane(p,face,2.8,1.2,10.)
		1602:
			circle(p,1.5,16.)
			for i in 4:circle(p+face.rotated(UP,(i+.5)*PI*.5)*1.9,.85,16.,0.,.65)
		1603:
			for k in [-1,1]:lane(p+side*1.65*k,face,7.,1.3,14.)
		1700:lane(p,face,4.5,1.2,9.)
		1701:fan(p,face,3.6,100.,16.,1.1)
		1702:sign_at(p,.9,"slip")
		1703:
			for i in 3:
				var edge:float=[4.8,3.1,1.5][i]
				circle(p,edge+.375,10.,edge-.375,i*.85)
				events.back().opening=.9
		1800:lane(p,face,2.5,1.2,11.,.75)
		1801:
			lane(p,face,2.5,1.2,8.)
			lane(aim,-face,2.5,1.2,10.,.7)
		1802:lane(p,face,3.,1.4,12.,.9)
		1803:sign_at(p,1.,"link",2.)
		1900:lane(p,face,5.5,2.8,10.)
		1901:circle(aim,1.55,14.)
		1902:
			for k in [-1,0,1]:lane(p+side*k*2.1,face,5.,.65,13.)
		1903:
			fan(p,side,4.5,180.,12.,1.6)
			fan(p,-side,4.5,180.,12.,1.6,1.25)
		2000:fan(p,face,5.,95.,12.)
		2001:circle(p,2.2,15.)
		2002:sign_at(p,1.25,"grow")
		2003:
			for wave in 2:
				for i in 6:
					if i==0 or i==3+wave:continue
					fan(p,face.rotated(UP,i*PI/3.),5.8,60.,13.,0.,wave*1.1)
		2100:circle(aim,1.1,11.)
		2101:
			circle(e.get("ink",aim),2.8,12.,2.15)
			events.back().opening=1.
		2102:lane(aim-face*1.1,face,2.2,2.2,14.)
		2103:
			lane(aim-side*2.5,side,5.,.9,10.)
			var hook:=face.rotated(UP,-.56)
			lane(aim-hook*2.,hook,4.,.9,10.,.9)
		2200:
			lane(p,face.rotated(UP,-.115),5.5,1.,9.)
			lane(p,face.rotated(UP,.115),5.5,1.,9.,.72)
		2201:
			for i in 3:
				circle(aim,1.05,8.,0.,.7*i)
				events.back().sample_at=.7*i
		2202:fan(p,face,4.5,110.,16.)
		2203:lane(aim-side*COURT,side,COURT*2.,2.2,15.)
		2204:
			fan(p,face,4.,120.,12.)
			lane(p,-face,5.,1.5,12.,.95)
		2205:
			var echo:Dictionary=e.get("memory",{})
			if echo.get("code",2204)==2200:lane(aim,echo.axis,5.5,1.,8.)
			else:fan(aim,echo.get("axis",face),4.,120.,8.)
		2206:
			circle(aim,2.7,11.,1.25)
			circle(aim-side*4.6,2.7,11.,1.25,1.)
		2207:
			sign_at(e.home+side*3.,1.4,"seal",4.5)
			sign_at(e.home-side*3.,1.4,"seal",4.5)
		2208:
			lane(p-face*COURT-side*1.65,face,COURT*2.,1.3,10.)
			lane(p-face*COURT+side*1.65,face,COURT*2.,1.3,10.,1.)
		2209:circle(p,COURT,18.)
		2210:
			for k in [-1,1]:lane(p+side*k*1.7,face.rotated(UP,.32*k),8.,1.25,12.,.55*(k+1))
		2211:
			for i in 3:circle(p,COURT*(3-i)/3.,14.,COURT*(2-i)/3.,1.25*i)
	e.volumes=events
	e.release_end=events.back().at
	e.finish=e.release_end+float(RECOVERY.get(id*100+move,[.85,1.1,1.25][e.rank]))
	e.finish=maxf(e.finish,e.prepare+.001)
	e.time=delay
	e.action_code=id*100+move

static func contains(v:Dictionary,at:Vector3)->bool:
	var delta:Vector3=(at-v.p).slide(UP)
	var depth:float=delta.dot(v.axis)
	if v.has("span"):
		return depth>=0. and depth<=v.reach and absf(delta.dot(UP.cross(v.axis))-bend(v,depth))<=v.span
	if v.has("opening") and passage(v,at):return false
	var r:=delta.length()
	return r>=v.inner and r<=v.reach and depth>=cos(v.angle)*r-.0001

static func bend(v:Dictionary,depth:float)->float:
	return v.get("curve",0.)*sin(PI*depth/v.reach)

static func passage(v:Dictionary,at:Vector3)->bool:
	var delta:Vector3=(at-v.p).slide(UP)
	return delta.dot(v.axis)>=0. and absf(delta.dot(UP.cross(v.axis)))<=v.get("opening",1.2)
