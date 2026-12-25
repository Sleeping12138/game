extends RefCounted
## Additional pose tracks for the existing warrior skeleton. Time is always taken
## from the cast snapshot, including charge holds, hit stop and restored casts.
const B = preload("book.gd")
const SIDE = Vector3.RIGHT
var bones: Skeleton3D
var joints: Dictionary

func _init(hero):
	bones = hero.avatar.bones
	joints = hero.avatar.index

# Acceleration, hold and release. All keys are in local simulation seconds.
static func window(t: float, start: float, full: float, relax: float, end: float) -> float:
	return smoothstep(start, full, t) * (1.0 - smoothstep(relax, end, t))

func turn(index: int, rotation: Basis):
	var pose := bones.get_bone_global_pose(index)
	pose.basis = rotation * pose.basis
	bones.set_bone_global_pose(index, pose)

# Work in the model's axes, +Z forward. Distribute the rotation up the spine
# while the head tracks the target. Legs and the weapon grip stay on their clip.
func body(lean: float, twist: float, tilt: float, weight: float):
	if is_zero_approx(weight): return
	var q := Quaternion.from_euler(Vector3(lean, twist, tilt) * (weight * PI / 180.0))
	turn(joints.Spine, Basis(Quaternion.IDENTITY.slerp(q, .42)))
	turn(joints.Chest, Basis(Quaternion.IDENTITY.slerp(q, .58)))
	turn(joints.Neck, Basis(Quaternion.IDENTITY.slerp(q.inverse(), .72)))

# Direct the free arm from the shoulder, retaining the clip's actual elbow bend.
func reach(toward: Vector3, weight: float):
	if weight <= 0.0: return
	var pivot: int = joints["UpperArm.L"]
	var from := bones.get_bone_global_pose(joints["Hand.L"]).origin - bones.get_bone_global_pose(pivot).origin
	var aim := Quaternion(from.normalized(), toward.normalized())
	turn(pivot, Basis(Quaternion.IDENTITY.slerp(aim, minf(weight, 1.0))))

func one_hand(a, s, air: bool):
	var t: float = s.t
	var path: int = s.ctx.branch
	var master: bool = s.ctx.rank == 3
	var weight := 1.0 if master else .7
	match s.id:
		1: # Spin: draw in, fan out at alternating heights, or spiral upward.
			var sweep := window(t, .08, .23, .74, .94)
			var climb := smoothstep(.17, .73, t)
			var height: float
			match path:
				0:
					height = lerpf(1.38, .49, climb)
					body(15, -9, 6, sweep * weight)
					reach(Vector3(.56, -.35, .77), sweep * weight)
				1:
					height = 1.02 + (.39 if master else .24) * cos((t - .17) * PI / .0933)
					body(-6, 5, -7, sweep * weight)
					reach(Vector3(.35, .25, -1), sweep * weight)
				2:
					height = .67 + 1.32 * climb
					body(-12, 8, 10, sweep * weight)
					reach(Vector3(.85, .62, -.24), sweep * weight)
			a.level_cut(height, sweep * weight)
		2: # Draw blood to the chest, throw the arms open, or point skyward.
			var gather := window(t, .03, .2, .28, .46)
			var lift := smoothstep(.28, .57, t)
			body(11, -8, 0, gather * weight)
			match path:
				0:
					body(-6, 17, 0, lift * weight)
					reach(Vector3(.3, .06, 1), gather * .7)
					reach(Vector3(-.34, -.51, .61), lift * weight)
				1:
					body(-19, -7, 5, lift * weight)
					reach(Vector3(.89, .37, -.39), lift * weight)
				2:
					body(-6, -17, -9, lift * weight)
					reach(Vector3(.33, .89, .26), lift * weight)
					turn(a.shoulder, Basis(SIDE, .32 * lift * weight))
		3: # Blade contact uses the original sweep. Animate the off hand between cuts.
			var flow := window(t, .01, .21, 1.31, 1.5)
			var rhythm := sin(TAU * t / (.42 if path == 0 else .608))
			match path:
				0: reach(Vector3(.75, -.23, -.7 + .35 * rhythm), flow * weight)
				1: reach(Vector3(.84, .29 * rhythm, .36), flow * weight)
				2:
					reach(Vector3(.53, .88 if air else .36, -.22), flow * weight)
					if air and master and t > 1.46 and s.queue != 8:
						body(20, -13, 0, smoothstep(1.55, 1.71, t))
		4: # Preserve the .32 s launch contact; follow it into three different arcs.
			var rise := window(t, .365, .49, .57, .705)
			var coil := window(t, .01, .15, .19, .27)
			match path:
				0:
					body(17, -14, 0, coil * weight)
					body(-11, 4, -8, rise * weight)
					reach(Vector3(.62, .38, -.52), rise * weight)
				1:
					body(9, 17, -9, coil * weight)
					body(-14, -31, 8, rise * weight)
					reach(Vector3(.4, .93, -.55), rise * weight)
				2:
					body(21, 6, 6, coil * weight)
					body(15, 12, 6, rise * weight)
					reach(Vector3(.21, -.26, .82), rise * weight)
		5: # Open shout, braced shield, two-arm pull.
			var draw := window(t, .025, .19, .24, .37)
			var push := window(t, .22, .36, .51, .73)
			match path:
				0:
					body(17, -10, 0, draw * weight)
					body(-18, 5, -8, push * weight)
					reach(Vector3(.72, .51, -.63), push * weight)
				1:
					body(13, -19, -6, push * weight)
					reach(Vector3(.17, .05, 1), push * weight)
					a.level_cut(1.48, push * weight)
				2:
					body(-11, 9, 0, draw * weight)
					body(16, -16, 5, push * weight)
					reach(Vector3(.88, .38, .1), draw * weight)
					reach(Vector3(-.22, -.36, .87), push * weight)
		7: # On a short charge the return starts as soon as a wall is reached.
			var clock: float = t if not s.back else t - s.back + .59
			var drive := window(t, .015, .13, .52, .71) * (1.0 - smoothstep(.59, .76, clock))
			var recoil := window(clock, .62, .84, .97, 1.22)
			match path:
				0:
					body(14, -8, 4, drive * weight)
					reach(Vector3(.31, -.16, .86), drive * weight)
					a.level_cut(.89, drive)
				1:
					body(7, 12, -8, drive * weight)
					body(-7, -21, -9, recoil * weight)
					reach(Vector3(.68, .01, -.43), recoil * weight)
				2:
					body(11, -11, 12, drive * weight)
					body(-6, 18, 6, recoil * weight)
					reach(Vector3(.89, .16, .15), maxf(drive, recoil) * weight)
		9:
			var lunge := window(t, .012, .094, .223, .296)
			match path:
				0:
					body(11, 0, -8, lunge * weight)
					a.level_cut(.59, lunge)
					reach(Vector3(.48, -.25, -.8), lunge * weight)
				1:
					body(-6, -9, 11, lunge * weight)
					a.level_cut(1.23, lunge * weight)
					reach(Vector3(.85, .24, -.16), lunge * weight)
				2: # A true cross-body draw in place of the narrow stab.
					var enhanced: bool = s.ctx.get("draw_cut", false)
					a.clip(a.CUT_B, a.phase([[0., .124], [.062, .261], [.137, .478], [.229, .664], [.32, .8]], t))
					body(8, -15 if enhanced else -7, -9, lunge * weight)
					a.level_cut(1.12 if enhanced else .84, lunge)
		10:
			var side := -1.0 if s.wave == 1 else 1.0
			# The projectile interpolates the last two sword frames across
			# .147 s. Leave that interval intact down to a 30 Hz simulation.
			var wind := window(t, .0, .063, .075, .11)
			var throw := window(t, .182, .235, .26, .36)
			match path:
				0:
					body(-7, -18 * side, 7 * side, wind * weight)
					reach(Vector3(.91, .22, -.46), throw * weight)
				1:
					body(7, 19 * side, 0, throw * weight)
					reach(Vector3(.35, -.31, .88), window(t, .14, .23, .28, .36) * weight)
				2: # The clock parks at .075 while the button is down.
					var amount := smoothstep(0., s.MOON_HOLD, s.ctx.charge)
					var tension := wind * (.32 + amount * .68) * weight
					body(-15, -23 * side, -9 * side, tension)
					reach(Vector3(.37, 0, .9), tension)
					if s.wave != 3: a.level_cut(1.96, tension)
					body(16, 6 * side, 0, throw * weight * (.4 + amount * .6))
		11: # The actor vanishes during the flurry. Emphasise launch and re-entry.
			var hide := window(t, .0, .095, .16, .24)
			var appear := window(t, .98, 1.09, 1.16, 1.302)
			body(15, -9, 6, hide * weight)
			match path:
				0:
					a.clip(a.RISE, lerpf(.54, .26, smoothstep(1.12, 1.28, t)), appear * weight)
					reach(Vector3(.65, .79, .18), appear * weight)
				1:
					body(-9, 11, -7, appear * weight)
					reach(Vector3(.92, .2, .22), appear * weight)
				2:
					body(18, -21, 8, appear * weight)
					a.level_cut(.47, appear)
					reach(Vector3(.32, .19, -.91), appear * weight)
		12:
			var dash := window(t, .005, .067, .16, .245)
			match path:
				0:
					body(17, 0, -15 if s.ctx.again else 15, dash * weight)
					reach(Vector3(.3, -.26, -.88), dash * weight)
				1:
					body(19, -13, -6, dash * weight)
					reach(Vector3(.18, -.14, 1), dash * weight)
					a.level_cut(1.26, dash * weight)
				2:
					body(12, 8, -13, dash * weight)
					reach(Vector3(.91, .14, -.38), dash * weight)
		13:
			var left := window(t, .04, .18, .23, .42)
			var right := window(t, .45, .59, .71, .95)
			var draw := maxf(left, right)
			match path:
				0:
					body(-7, 18 * (left - right), 0, draw * weight)
					reach(Vector3(.82, .22, -.42), draw * weight)
				1: # Two opposing diagonals meeting at chest height.
					var slope := smoothstep(.19, .36, t) + smoothstep(.66, .83, t)
					if t > .42: slope -= smoothstep(.42, .59, t)
					a.level_cut(1.74 - 1.26 * slope, window(t, .0, .157, .82, .948) * weight)
					body(5, 0, 13 * (left - right), draw * weight)
				2:
					body(15, -8, 0, draw * weight)
					a.level_cut(.46, draw * weight)
					reach(Vector3(.47, -.31, .81), draw * weight)
		15: # Ease out before the measured blade sweep, then prepare the next grip.
			var impact: float = B.TIME[15][s.chain - 1]
			var wind := window(t, .0, .13, impact - .1, impact - .047)
			var follow := window(t, impact + .05, impact + .14, .51, .665)
			var side := 1.0 if s.chain == 1 else -1.0
			match path:
				0:
					body(9, -13 * side, -7 * side, wind * weight)
					body(6, 16 * side, 7 * side, follow * weight)
				1:
					body(-8, -19 * side, 2, wind * weight)
					reach(Vector3(.7, .34, .48), follow * weight)
				2:
					body(-4, 8 * side, 12 * side, wind * weight)
					reach(Vector3(.83, -.12, -.58), maxf(wind, follow) * weight)

	if master: follow_through(a, s, path, t)

# The extra mastery beat is timed to the cast, never to an ambient clock.
# Only the off hand moves during flurry strikes and the triple combo window.
func follow_through(a, s, path: int, t: float):
	match s.id:
		1:
			var apex := window(t, .62, .748, .79, .93)
			if path == 0: reach(Vector3(.18, .44, .9), apex)
			if path == 2: body(-7, 0, -18, apex)
		2:
			var surge := window(t, .38, .565, .61, .7)
			if path == 0: turn(a.shoulder, Basis(SIDE, .24 * surge))
			if path == 1: body(-4, 16, 0, surge)
			if path == 2: reach(Vector3(.88, .18, .3), surge)
		3:
			if path == 0: reach(Vector3(.09, -.35, .82), window(t, 1.095, 1.21, 1.38, 1.49))
			if path == 1: reach(Vector3(.43, -.6, .48), window(t, .75, .95, 1.04, 1.23))
		4:
			if path == 1: body(14, 5, -6, window(t, .5, .6, .638, .72))
			if path == 2: a.level_cut(1.15, window(t, .48, .595, .63, .72))
		5:
			var hold := window(t, .39, .55, .62, .74)
			if path == 0: reach(Vector3(.94, -.51, -.14), hold)
			if path == 1: body(0, 18, -4, hold)
			if path == 2: a.level_cut(1.58, hold)
		7:
			if path == 0 and s.back:
				body(-13, 0, 0, window(t - s.back, .0, .075, .12, .27))
			if path == 2 and s.back:
				reach(Vector3(.32, .12, .95), window(t - s.back, .0, .11, .2, .39))
		9:
			var exit := window(t, .15, .212, .238, .31)
			if path == 0: a.level_cut(.98, exit)
			if path == 1: a.level_cut(.47, exit)
		10:
			var release := window(t, .182, .25, .283, .359)
			if path == 0 and s.wave == 3: reach(Vector3(.85, .63, .08), release)
			if path == 1: a.level_cut(1.39, release)
			if path == 2 and s.ctx.charge >= s.MOON_HOLD: reach(Vector3(.42, .16, -.71), release)
		11:
			var settle := window(t, 1.10, 1.19, 1.222, 1.31)
			if path == 0: body(13, 0, 0, settle)
			if path == 1: reach(Vector3(.28, -.37, .89), settle)
			if path == 2: body(-7, 22, 0, settle)
		12:
			var lean := window(t, .074, .138, .174, .235)
			if path == 0: body(-4, 15, 0, lean)
			if path == 1: a.level_cut(.75, lean)
			if path == 2: reach(Vector3(.5, .0, -.7), lean)
		13:
			var finish := window(t, .718, .827, .86, .966)
			if path == 0: reach(Vector3(-.35, -.21, .91), finish)
			if path == 1: reach(Vector3(.91, .3, .15), finish)
			if path == 2: body(-7, 16, 0, finish)
		15:
			var wait := window(t, .41, .515, .564, .66)
			if path == 0: reach(Vector3(.9, .2, .3), wait)
			if path == 1: reach(Vector3(.06, -.17, .95), wait)
			if path == 2: reach(Vector3(.39, .84, -.16), wait)

# Two-handed poses use world-space grip keys before the existing IK solve.
# A single set of deltas drives both palms and the actual blade. Keep low
# strikes at or above the fitted clearance, with the feet on their IK targets.
func two_handed(s, key: Array) -> Array:
	var q := key.duplicate()
	var path: int = s.ctx.branch
	var t: float = s.t
	var master: bool = s.ctx.rank == 3
	var weight := 1.0 if master else .67
	match s.id:
		6:
			var wind := window(t, .08, .28, .34, .448) * weight
			var brace := window(t, .39, .481, .61, .89) * weight
			match path:
				0: # Wide cross-body draw, broad stance on impact.
					q[0] -= 24 * wind
					q[5] -= 19 * wind - 12 * brace
					q[8] += .076 * brace
				1: # High guard, downstroke followed by a slow lever out.
					var pull := window(t, .51, .7, .73, .91) * weight
					q[1] -= 41 * wind - 36 * pull
					q[3] += .157 * wind + .105 * pull
					q[6] -= 12 * wind + 17 * pull
				2: # Press into the ground, snap the blade back as the rock rises.
					var kick := window(t, .51, .61, .64, .8) * weight
					q[2] += .21 * wind
					q[1] += 47 * kick
					q[6] += 10 * brace - 24 * kick
					q[7] += .049 * brace
		8:
			var shift := .0 if s.airborne else .09
			var flight := window(t - shift, .04, .22, .47, .65) * weight
			var land := .0 if s.land < .0 else window(t - s.land, -.06, .03, .12, .27) * weight
			match path:
				0: # Tuck until the last turn, then absorb the fall.
					q[1] -= 29 * flight
					q[7] += .10 * flight + .074 * land
					q[6] += 22 * flight + 9 * land
				1: # Raise the blade like a lightning rod, rebound on impact.
					q[1] -= 58 * flight - 26 * land
					q[2] += .265 * flight
					q[3] += .17 * flight + .116 * land
					q[5] += 29 * flight
					q[6] -= 15 * land
				2:
					q[0] -= 33 * flight
					q[5] -= 18 * flight - 16 * land
					q[8] += .079 * land
					q[7] += .04 * land
		14:
			var leap := window(t, .14, .37, .56, .743) * weight
			var land := .0 if s.land < .0 else window(t - s.land, -.03, .047, .14, .3) * weight
			match path:
				0:
					q[5] -= 23 * leap
					q[2] -= .16 * leap
					q[7] += .048 * land
					q[6] += 7 * land
				1:
					var spring := land if s.ctx.get("bounce", false) else .0
					q[3] += .111 * leap + .148 * spring
					q[6] -= 16 * leap + 23 * spring
					q[7] -= .13 * spring
					q[0] += (-29 if s.ctx.again else 29) * leap
				2:
					q[1] += 24 * leap
					q[4] += .109 * leap
					q[6] += 14 * leap + 10 * land
					q[7] += .076 * leap + .04 * land
		15:
			var wind := window(t, .064, .252, .361, .48) * weight
			var recover := window(t, .58, .695, .716, .852) * weight
			match path:
				0:
					var drive := 1.45 if s.chain == 5 else 1.0
					q[5] -= 17 * wind * drive
					q[0] -= 29 * wind * drive
					q[6] += 10 * recover * drive
					q[7] += .041 * recover * drive
				1:
					q[1] -= 49 * wind
					q[2] += .315 * wind
					q[5] += 35 * wind
					q[3] += .165 * wind
					q[6] -= 13 * wind
				2:
					q[0] += 42 * wind
					q[5] += 28 * wind
					q[1] += 34 * recover
					q[6] -= 23 * recover
	if master:
		# Rebound after the planted strike, with the reverse grip still locked.
		var echo := .0
		if s.id == 6: echo = window(t, .5, .588, .652, .79)
		if s.id in [8, 14] and s.land >= 0.: echo = window(t - s.land, .06, .153, .175, .263)
		if s.id == 15 and s.perfect >= 2: echo = window(t, .58, .66, .689, .79)
		if path == 0: q[5] -= 13 * echo
		if path == 1: q[3] += .075 * echo
		if path == 2: q[6] -= 8 * echo
	return q
