extends RefCounted
## One clock per strike. Persist the attack, never the physical key / finger.
const Clash=preload("res://scripts/combat/weapon_clash.gd")
const Air=preload("air_spin.gd")
const Blade=preload("sweep.gd")
const Vfx=preload("feedback.gd")
const Motion=preload("res://data/movement.gd")
const Reaction=preload("res://data/hit_reaction.gd")
const ATTACKS=[null,
	preload("res://data/warrior_v3/attack_01.tres"),
	preload("res://data/warrior_v3/attack_02.tres"),
	preload("res://data/warrior_v3/attack_03.tres"),
	preload("res://data/warrior_v3/attack_04.tres"),
	preload("res://data/warrior_v3/attack_05.tres"),
	preload("res://data/warrior_v3/attack_06.tres")]
var c
var p
var s:Dictionary
var spec
var air=Air.new()
var blade=Blade.new()
var vfx=Vfx.new()
var held:=false
var hold:=0.
var buffered:=0.
var combo_aim:=Vector3.ZERO
# A light tap and a long press share a wind-up. No hit or lunge until release.
const TAP_LEAD:=.105
const TAP_PREVIEW:=.145
var heavy:=-1.
var ignore_hold:=false
var move_dir:=Vector3.ZERO
var moving:=false
var pressed:=false
var second_tap:=false
var was_down:=false
var advance:=0.
var hit_stop:=0.
var hit_shake:=0.
var deflected:=-1

func _init(combat):
	c=combat
	p=c.player
	if not c.state.has("v3"):
		c.state.v3={"action":0,"serial":0,"slam_step":0,"clip":"","phase":0.,"elapsed":0.,"angle":0.,
			"combo":0,"timer":0.,"ratio":0.,"charging":false,"glow":0.,"chase":0.,
			"used":false,"landing":0.,"turns":0,"shock":false,"sound":false,"impact":false,
			"recovery":0.,"speed":1.,"momentum":Vector3.ZERO}
		c.state.swing=-1.
		c.state.next=0.
	s=c.state.v3
	spec=ATTACKS[s.action]
	# Migrate a pre-combo save without swinging twice or sweeping from the
	# old pose. Keep serial, normalized progress and the per-target ledger.
	if s.action in [1,2,3,4]:
		var period:float=spec.duration/s.speed
		if s.clip!=String(spec.clip) or not is_equal_approx(c.state.period,period):
			s.clip=String(spec.clip)
			c.state.period=period
			s.elapsed=s.phase*period
			s.chase=0.
			s.erase("last_path")
	if not s.has("slam_step"):
		# Pre-0.5.1 heavy attacks had one hit. Never replay a resolved contact.
		s.slam_step=0
		if s.action==5:
			if s.shock or s.impact or not c.state.hit.is_empty():
				s.slam_step=3
				s.shock=true
				s.phase=maxf(s.phase,spec.shock_phases.y)
			c.state.period=spec.duration/s.speed
			s.elapsed=s.phase*c.state.period
	if s.action==6:
		air.turns=s.turns
		air.period=s.period
		air.prep=s.prep
		air.recover=s.recover
		air.easing=.11
		air.angle=s.angle
	elif not s.action and s.landing<=0.:
		cancel_input()
	c.add_child(vfx)
	vfx.setup(c)

func cancel_input():
	if s.charging:c.feedback.emit("forge_end")
	if not s.action and (held or s.charging) and vfx.is_inside_tree():vfx.cut()
	held=false
	hold=0.
	pressed=false
	second_tap=false
	was_down=false
	buffered=0.
	combo_aim=Vector3.ZERO
	heavy=-1.
	s.charging=false
	if not s.action and s.landing<=0.:
		s.clip=""
		s.phase=0.
		s.glow=0.
		s.ratio=0.
		c.state.swing=-1.
		c.swing=-1.

func finish():
	s.action=0
	s.slam_step=0
	s.clip=""
	s.elapsed=0.
	s.phase=0.
	s.glow=0.
	s.angle=0.
	s.ratio=0.
	s.chase=0.
	s.erase("last_path")
	spec=null
	c.state.swing=-1.
	c.swing=-1.

func cancel(rolling:=false):
	s.erase("rebound")
	if c.arts:c.arts.clear_queue()
	if rolling and s.action>0:
		# Keep the unplayed part of THIS strike, including its authored
		# duration. A one-second clip would outlast even a completed roll.
		s.recovery=maxf(0.,c.state.period-s.elapsed)
		c.state.next=s.recovery
	finish()
	cancel_input()
	s.combo=0
	c.EmberGear.interrupt(c)
	s.landing=0.
	s.timer=0.
	ignore_hold=true
	advance=0.
	vfx.cut()

# Only mask locomotion during committed motion. The original knight still
# owns all stepping, gravity, double-jump, dodge and water collision logic.
var presses:Dictionary={}
var roll_vector:=Vector3.ZERO
func move():return move_dir
func running():return false
func cancel_sprint():
	move_dir=Vector3.ZERO

func stage_chord(pad,skill:bool):
	# On key-up, commit the visible light wind-up before calculating the
	# skill hand-off. The normal combo/impact gates still apply.
	if skill and held and not s.charging and not pad.active("attack") and not s.action:
		_release()
	# K+J near the end of a committed cut is a jump attack, not a queued
	# ground combo followed by a jump. Keep both halves on the jump clock.
	if pad.presses.has("jump") and pad.presses.has("attack") and s.action in [1,2,3,4,5] \
			and c.state.period-s.elapsed<=Motion.INPUT_BUFFER and not s.charging:
		pad.jump_attack=true
		pad.presses.erase("attack")

func drive(dt:float,pad,speed:float,double:bool,can_roll:bool)->bool:
	if s.has("rebound"):
		presses.clear()
		move_dir=Vector3.ZERO
		moving=false
		return p.drive(dt,self,0.,false,false)
	var dir:Vector3=pad.move()
	moving=dir.length_squared()>.001
	# A tap from the last part of a skill can already have been released.
	var taps:=int(pad.presses.get("attack",0)) if c.arts.queue==0 else 0
	pressed=pressed or taps>0
	second_tap=taps>1
	var aim:Vector3=dir if moving or not taps else c.arts.attack_aim
	if not aim.is_zero_approx():
		if s.action in [1,2,3,4] and (pressed or held or buffered>0.):
			combo_aim=aim.normalized()
		elif taps and not moving and not s.action and not s.landing and not s.charging \
				and not pad.presses.has("roll") and Motion.phase(p.roll_cooldown,p.roll_period)<0.:
			p.face=aim.normalized()
	var jump:bool=pad.presses.has("jump")
	var can_jump:bool=jump and not p.in_water() and p.on_tread(dt)
	if can_jump and s.action==4 and s.chase>0.:
		c.arts.clear_queue()
		finish()
		cancel_input()
		s.combo=0
		pressed=pad.presses.has("attack")
	var input=pad
	var keep_face:Vector3=p.face
	var preserve:=false
	var dodge:bool=pad.presses.has("roll") and can_roll and not p.in_water() and p.roll_ready(dt)
	if not dodge and not p.in_water() and not Reaction.locked(c.state):
		if s.action>0 or s.landing>0. or s.charging:
			input=self
			presses.clear()
			move_dir=Vector3.ZERO
			if s.action==6:
				s.momentum=s.momentum.move_toward(dir*speed*spec.drift,dt*8.)
				move_dir=s.momentum
				speed=1.
				preserve=true
			elif s.action:
				if s.phase<spec.lock_turn and moving:p.face=dir.normalized()
				# Ease out of the planted stance after the last damage sample.
				# Keep facing through the follow-through, even when strafing.
				var release_at:float=maxf(spec.active.y,spec.unlock_move)
				if s.phase>release_at:
					move_dir=dir
					speed*=smoothstep(release_at,.95,s.phase)
					preserve=s.phase<spec.chain.y
			elif s.charging:
				move_dir=dir
				speed*=.256
	var rolled:bool=p.drive(dt,input,speed,double,can_roll)
	if preserve:p.face=keep_face
	if rolled:cancel(true)
	return rolled

func _start(id:int,ratio:=0.):
	if id==5:
		c.feedback.emit("forge_end")
		c.feedback.emit(ATTACKS[id].sound.resource_path.get_file().get_basename())
	spec=ATTACKS[id]
	s.serial+=1
	s.action=id
	if id==1 or id>4:c.EmberGear.interrupt(c)
	s.slam_step=0
	s.elapsed=0.
	s.phase=0.
	s.clip=String(spec.clip)
	# Share the effective rate with pose blending and dodge recovery.
	s.speed=clampf(c._sheet.haste,.35,3.)*spec.speed
	s.ratio=ratio
	s.angle=0.
	s.chase=0.
	s.charging=false
	s.combo=id if id<=4 else 0
	s.timer=.8
	s.shock=false
	s.sound=false
	s.impact=false
	s.erase("last_path")
	buffered=0.
	heavy=-1.
	c.state.hit.clear()
	c.state.charged=false
	c.state.period=spec.duration/s.speed
	if id==6:
		s.used=true
		s.turns=air.turns
		s.period=air.period
		s.prep=air.prep
		s.recover=air.recover
		s.momentum=Vector3(p.velocity.x,0.,p.velocity.z)
		if p.flip_age>=0.:p._end_flip()

func _next_id()->int:
	return ATTACKS[s.combo].next if s.combo else 1

func _lead(period:float,attack)->float:
	# Credit only the visible wind-up. Never preview contact, even at max haste.
	return minf(minf(hold,TAP_LEAD),period*attack.active.x*.90)

func _next():
	if buffered>0. and not combo_aim.is_zero_approx():p.face=combo_aim
	combo_aim=Vector3.ZERO
	_start(_next_id())

func _press(airborne:bool):
	if s.landing>0. or s.recovery>0. or s.action>4 or heavy>=0.:return
	if airborne:
		if not s.used and not s.action:
			air.plan(p,ATTACKS[6])
			if air.turns==0 and p.velocity.y<0.:
				c.arts.land_basic(air.flight)
			else:_start(6)
		return
	held=true
	hold=0.

func charge_ratio(seconds:float)->float:
	var attack=ATTACKS[5]
	var full:float=attack.full
	if c.d.gear.get("hands",{}).get("id")=="forge_gloves":full*=.8
	if seconds+.00001>=full:return 1.
	return attack.ratio(remap(seconds,attack.threshold,full,attack.threshold,attack.full))

func _release():
	held=false
	if hold+.00001>=ATTACKS[5].threshold:
		var ratio=charge_ratio(hold)
		if s.action:heavy=ratio
		else:_start(5,ratio)
	elif not s.action:
		_next()
		# The beginning of this motion was already shown while the key was down.
		s.elapsed=_lead(c.state.period,spec)
	elif s.action<=4 and buffered<=0.:
		var wait:float=(spec.chain.y-s.phase)*c.state.period
		# Accept the next tap on first contact (including a hit-stop press).
		# Slow weapons can take more than the nominal buffer to reach the gate.
		if s.phase>=spec.chain.x or s.impact or wait<=spec.buffer:
			buffered=maxf(spec.buffer,wait+.04)
		else:combo_aim=Vector3.ZERO
	hold=0.

func _advance(dt:float,down:bool):
	var airborne:bool=p.airborne_for_attack(dt)
	if not airborne:
		if s.used:
			if s.action==6:finish()
			s.landing=ATTACKS[6].landing
			if c.arts.queue==c.arts.B.BASIC:
				c.arts.buffered=maxf(c.arts.buffered,s.landing+.04)
		s.used=false
	elif held and p.jumped_this_step and not s.charging and not s.action:
		# J may precede K by one input sample. Convert only a live preview,
		# never a charge or a walk off a ledge, to the matching aerial attack.
		held=false
		hold=0.
		pressed=true
	elif s.action in [1,2,3,4,5] or held:
		cancel()
	if s.landing>0.:
		s.landing=maxf(0.,s.landing-dt)
		s.clip="Land" if s.landing>0. else ""
		s.phase=1.-s.landing/ATTACKS[6].landing
		return
	s.recovery=maxf(0.,s.recovery-dt)
	s.chase=maxf(0.,s.chase-dt)
	if not s.action and s.combo:
		s.timer-=dt
		if s.timer<=0.:s.combo=0
	# A key-up and the next key-down can arrive between physics frames.
	# Close the old hold first so two taps cannot merge into a charge.
	if pressed and held:_release()
	if second_tap and not airborne and not s.action:
		_press(false)
		if held:_release()
	if pressed or (down and not was_down and not ignore_hold):
		if not held:_press(airborne)
	if held and not down:_release()
	if held:
		hold+=dt
		if hold+.00001>=ATTACKS[5].threshold:
			s.charging=true
			s.combo=0
	if s.action:
		var prev:float=s.phase
		s.elapsed+=dt
		s.phase=air.sample(s.elapsed,spec) if s.action==6 else minf(1.,s.elapsed/c.state.period)
		if s.action==6:s.angle=air.angle
		# A fast strike can cross both thresholds on the same tick. Finish
		# its final sweep before replacing the clip and its list of hits.
		if s.action<=4 and prev>=spec.active.y and s.phase>=spec.chain.y and (heavy>=0. or s.charging or buffered>0.):
			if heavy>=0.:_start(5,heavy)
			elif s.charging:finish()
			else:_next()
		elif s.phase>=1. and s.action!=6:
			finish()
		elif s.action!=6:
			var window:Vector2=spec.active
			advance=spec.advance*(clampf(inverse_lerp(window.x,window.y,s.phase),0.,1.)-clampf(inverse_lerp(window.x,window.y,prev),0.,1.))
	if s.action:
		s.glow=(.3+.61*s.ratio if s.action==5 else .25) if s.phase<spec.active.y else 0.
		# Start air on the committed wind-up. A held preview is still silent.
		var lead:=.046 if s.action<=4 else 0.
		if s.action!=5 and not s.sound and s.phase+lead/c.state.period>=spec.active.x:
			s.sound=true
			c.feedback.emit(spec.sound.resource_path.get_file().get_basename())
	elif held:
		if s.charging and s.clip!="ChargeLoop":c.feedback.emit("forge")
		if hold<=TAP_PREVIEW:
			var next=ATTACKS[_next_id()]
			var period:float=next.duration/(clampf(c._sheet.haste,.35,3.)*next.speed)
			s.clip=String(next.clip)
			s.phase=_lead(period,next)/period
		else:
			s.clip="ChargeLoop" if s.charging else "Charge"
			s.phase=fposmod((hold-ATTACKS[5].threshold)*1.4,1.) if s.charging else hold/ATTACKS[5].threshold
		s.ratio=charge_ratio(hold)
		s.glow=(.16+.79*s.ratio)*ATTACKS[5].radiance if s.charging else .15*(1.-smoothstep(.08,.16,hold))
	buffered=maxf(0.,buffered-dt)

func step(dt:float,down:bool,blocked:bool):
	# The shared charge preview has its own phase and never owns a hit.
	var previous_phase:float=s.phase if s.action else 0.
	advance=0.
	hit_stop=0.
	hit_shake=0.
	if s.has("rebound"):
		ignore_hold=down
		was_down=down
		pressed=false
		second_tap=false
		Clash.recoil(self,dt)
		return
	if blocked:
		if s.action or held or s.landing>0.:cancel()
		s.recovery=maxf(0.,s.recovery-dt)
		ignore_hold=down
	else:
		_advance(dt,down)
	if not down:ignore_hold=false
	was_down=down
	pressed=false
	second_tap=false
	c.state.next=maxf(s.recovery,c.state.period-s.elapsed if s.action else 0.)
	c.swing=s.phase if s.action else (.10*s.phase if held else -1.)
	c.state.swing=c.swing
	if advance>0. and s.action<=4 and not s.has("last_path"):
		# A credited wind-up at high haste can cross the active edge on the
		# release tick. Seed the normal swept arc before the first lunge.
		s.last_path=blade.sample(p)
		s.last_pivot=p.global_position+Vector3.UP*.9*p.body.scale.y
	if advance>0. and not p.in_water():
		var motion:Vector3=p.face*advance
		var dest:Vector3=p.global_position+motion
		if c.world.ground(dest)>=c.world.ground(p.global_position)-p.auto_step_height-.02:
			# A melee step uses the hero's climb limit on every floor,
			# including the caves where there is no forest trail graph.
			c.Stepper.try_step(p,motion,p.auto_step_height,true)
			c._displace(motion)
			c.rules.restrict_player()
			c._hero_safe=c.world.is_safe(p.global_position)
			# An attacking step may itself cross a shallow bank.
			if p.in_water():c.enter_water()
	c.d.face=p.face
	if Clash.try_meet(self,previous_phase,dt):return
	# Sweep samples the displayed blade, including on accelerated combo links.
	var until_hit:=INF
	if s.action and s.phase<=spec.active.y:
		until_hit=air.prep-s.elapsed if s.action==6 else (spec.active.x-s.phase)*c.state.period
	p.pose(dt,moving,c.swing,c.d.ult>0.,false,until_hit)
	var points=blade.sample(p) if s.action or s.charging else PackedVector3Array()
	# The overhead finisher hits the body first and the ground just afterwards.
	var effect:bool=s.action in [4,5] and not s.shock and s.phase>=(spec.active.y if s.action==5 else .56)
	if effect:s.shock=true
	if s.action in [1,2,3,4] and s.phase>=spec.active.x:
		c.EmberGear.swing(c,s)

	if s.action==5:
		if effect:c.feedback.emit("quake")
		var prior:int=s.slam_step
		blade.slam(self)
		if not prior and s.slam_step>0:c.regalia.release(c,true)
	elif s.action:
		if s.action<=4 and s.phase>=spec.active.x and s.phase<=spec.active.y:c.regalia.release(c,false)
		blade.detect(self,points,previous_phase)
	vfx.update(dt,s,spec,points,effect)
	if c.d.ult>0.:
		c.fx.arc(p.global_position+Vector3.UP*.09,.94,.11,c.Effects.GOLD,p.face.rotated(Vector3.UP,c.d.elapsed*6),2.72)

func strike(e:Dictionary,point:Vector3):
	var dir:Vector3=p.face if s.action!=6 else c.flat(e.pos-p.global_position).normalized()
	c.state.hit[e.id]=true
	var already_hit=c._hero_hit
	var power:float=spec.power(s.ratio)
	var tremor:bool=s.action==5 and s.ratio==1.
	if tremor:
		power=spec.multiplier if s.slam_step==1 else (spec.maximum-spec.multiplier)*.5
	var before:float=e.hp
	var shield:float=e.get("shield",0.)
	c._hit(e,power,dir,true)
	# Subsequent targets still receive a full hit and sparks, not extra hit stops.
	if s.impact:c._hero_hit=already_hit
	if not e.dead and e.rank<2:
		if spec.lift>0. and c.rules.launch_enemy(e,spec.lift,dir):s.chase=spec.cancel_time
		elif e.mode not in ["wind","act"]:
			# Delay knockback until the final tremor, without overriding boss/elite immunity.
			if tremor and s.slam_step<3:
				e.recoil=Vector3.ZERO
				e.stun=maxf(e.stun,.12)
			else:
				var weight := 1.45 if c.d.gear.get("weapon", {}).get("id", "") == "mountain_maul" else 1.0
				e.recoil=dir*spec.knock*(1.+s.ratio*.85)*c.rules.knock_scale(e)*weight
	if not c.state.charged and e.owner=="":
		c.state.charged=true
		c.run.charge()
	# Shields, invulnerable frames and locked tail feathers cannot sell a
	# damaging blow. Preserve physical response, resource and hit ledgers.
	if e.hp>=before and not e.dead:
		c._hero_hit=already_hit
		if shield>e.get("shield",0.):
			vfx.deflect(point)
			if deflected!=s.serial and not s.impact:
				deflected=s.serial
				c.feedback.emit("deflect")
		return
	if not e.dead and e.rank<2 and c.actors.has(e.id):
		c.actors[e.id].model.blade_reaction(e,dir,s.action)
	vfx.contact(point,spec,s.action,not s.impact)
	if not s.impact:
		s.impact=true
		hit_stop=spec.stop
		hit_shake=spec.shake

