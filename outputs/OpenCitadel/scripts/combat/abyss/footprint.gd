extends RefCounted
## Horizontal footprint shared by the prediction, contact solver and overlay.
## The tested point is the character's foot centre. Radius is inclusive.
const UP=Vector3.UP
const CIRCLE=0
const STRIP=1
const FAN=2

static func disc(p:Vector3,r:float,inner:=0.)->Dictionary:
	return {"kind":CIRCLE,"p":p,"q":p,"r":r,"inner":inner,"dir":Vector3.BACK,"half":PI}

static func strip(p:Vector3,q:Vector3,r:float)->Dictionary:
	var d=q-p
	d.y=0.
	if d.length_squared()<.0001:return disc(p,r)
	d=d.normalized()
	return {"kind":STRIP,"p":p,"q":q,"r":r,"inner":0.,"dir":d,"half":0.}

static func fan(p:Vector3,v:Vector3,r:float,half:float,inner:=0.)->Dictionary:
	return {"kind":FAN,"p":p,"q":p+v*r,"r":r,"inner":inner,"dir":v.normalized(),"half":half}

static func focus(s:Dictionary)->Vector3:
	if s.kind==CIRCLE:return s.p
	return s.p.lerp(s.q,.5)

static func inside(s:Dictionary,x:Vector3)->bool:
	var off:Vector3=x-s.p
	off.y=0.
	if s.kind==STRIP:
		var v:Vector3=s.q-s.p
		v.y=0.
		off-=s.dir*clampf(off.dot(s.dir),0.,v.length())
	var d2=off.length_squared()
	if d2>s.r*s.r+.00001 or d2<s.inner*s.inner-.00001:return false
	return s.kind!=FAN or off.dot(s.dir)>=sqrt(d2)*cos(s.half)-.0001

static func reachable(world,s:Dictionary,x:Vector3,bridge:=false)->bool:
	if not inside(s,x) or world.solid(x):return false
	var diff=absf(world.ground(x)-world.ground(s.p))
	if diff>.54:return false
	return world.clear(s.p,x,.54,bridge)
