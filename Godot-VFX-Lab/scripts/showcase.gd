extends Node3D
const Actors=preload("res://scripts/actors.gd")
const Native=preload("res://scripts/native_fx.gd")
const Forms=preload("res://scripts/geometry.gd")
const Vfx=preload("res://addons/maneki_vfx/maneki_vfx.gd")
const NAMES=["","Axe Slash","Heavy Ground Slam","Hit Impact","Critical Hit","Berserk Aura","Monster Dissolve","Poison Spore","Corrupted Roots","Dark Forest Atmosphere","Rare Loot Drop"]
const CN=["","战斧挥砍","战士重击","攻击命中","暴击命中","狂暴气焰","腐化消散","毒菇孢子","荆棘破土","幽林微光","稀有掉落"]
const LENGTH=[0.,.80,1.5,.65,.70,3.2,1.3,4.,2.4,6.,4.]
const OFFSET=[0.,.2,.54,.18,.18,0.,.14,0.,0.,0.,0.]
const PEAK=[0.,.367,.7,.219,.219,1.4,.567,1.5,1.067,2.5,1.6]
var actor:=Actors.new()
var fx
var native
var forms
var number:int
var amount:=1.
var continuous:=false

func setup(id:int,q:int,v:int):
	number=id
	continuous=id in [5,7,9,10]
	add_child(actor)
	actor.setup(id,q,v)
	if id in [1,2,5,8]:
		forms=Forms.new()
		add_child(forms)
		forms.setup(id,q,v)
	if id in [2,7,9]:
		native=Native.new()
		add_child(native)
		native.setup(id,q,v,Color.WHITE)
	if id not in [7,9]:
		var letter:String="ABC"[v] if id in [1,2,6,10] else "B"
		var path:="res://vfx/%02d%s%d.vfx.json"%[id,letter,q]
		fx=Vfx.create(path)
		add_child(fx)
		fx.cull=false
	restart()

func restart():
	actor.restart()
	if native: native.restart()
	if forms: forms.restart()
	sample(0,0)

func sample(t:float,dt:float,ending:=false):
	var local:=fposmod(t,LENGTH[number]) if continuous else t
	var age:float=t-OFFSET[number]
	var envelope:=1.
	if continuous:
		envelope=smoothstep(.0,.26,t)
		if ending: envelope*=1.-smoothstep(LENGTH[number]-.47,LENGTH[number],t)
	actor.sample(local,dt,envelope)
	if forms:
		forms.sample(t,actor,amount)
		forms.set_envelope(envelope)
	if native:
		if number==2: native.position=actor.focus
		native.scale=Vector3.ONE*amount
		native.sample(age,dt,envelope)
	if fx:
		fx.visible=age>=0. and (continuous or age<fx.duration()) and envelope>.001
		if not fx.visible: return
		match number:
			1: fx.position=actor.tip+(actor.tip-actor.grip)*.62
			2,5: fx.position=actor.focus
			3,4: fx.position=actor.focus+Vector3(.24,.05,-.24)
			6: fx.position=Vector3.UP*.79
		fx.scale=Vector3.ONE*amount*maxf(.004,envelope)
		fx.seek(age)
