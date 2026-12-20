extends RefCounted
## All times come from the saved status, including a refreshed poison timer.
const Y=Vector3.UP
const WHITE=Color("e2fcff")

func poison(f,p:Vector3,left:int,next_tick:float,age:float):
	var base:Vector3=p+Y*1.78
	for i in clampi(left,0,3):
		var a:float=(i-1)*.58
		var fade:=smoothstep(.28,0.,next_tick) if i==left-1 else 0.
		var v:Vector3=(f._up*cos(a)+f._right*sin(a)).normalized()
		var q:Vector3=base+v*.276-Y*fade*.38+Y*.044*sin(6.*age+i)
		var color:=Color("c1fa46").lerp(Color("ebb543"),fade)
		f.glow(q,.32,f.alpha(Color("76df22"),.46))
		f.leaf(q,v,.345,Color("224821"))
		f.leaf(q+f._view*.018,v,.272,color)
		f.taper(q-v*.094,q+v*.095,.025,.004,WHITE)

func snare(f,p:Vector3,age:float,remaining:float):
	var k:=smoothstep(0.,.16,age)
	var loose:=1.-smoothstep(0.,.18,remaining)
	for strand in 3:
		var a:=Vector3.ZERO
		for i in 13:
			var b:Vector3=p+f.dir(float(i)*TAU/12.+strand*.93)*(.29+loose*.18)+Y*(.08+.12*strand+.077*sin(i*1.047+strand*1.95)+.05*k)
			if i>0:
				f.line(a,b,.043,f.alpha(Color("344159"),1.-loose))
				f.line(a,b,.023,f.alpha(WHITE,1.-loose))
			a=b
		if k>.6: f.star(a,.071*(1.-loose),WHITE)

func mark(f,p:Vector3,age:float):
	var q:Vector3=p+Y*(1.56+.07*sin(age*5.))+f._right*.35
	var axis:Vector3=f._up*.86+f._right*.46
	f.glow(q,.53,Color("aa86f899"))
	f.leaf(q,axis,.66,Color("d89bff"))
	f.leaf(q+f._view*.008,axis,.585,Color("221631"))
	for i in 5:
		var a:Vector3=q+axis*(i-2)*.079
		for side in [-1.,1.]:
			f.taper(a,a+axis*.111+f._right*.116*side,.09,.001,Color("30204c"))
	f.taper(q-axis*.39,q+axis*.26,.033,.005,Color("f1d6ff"))

# Independent visual response to a confirmed break event. A rejected cast
# cannot continue its previous warning or release while fragments are visible.
func interrupt(f,age:float):
	if age<0. or age>.55: return
	var k:=age/.55
	match f.id:
		25,7:
			var wide:bool=f.id==25
			var center:Vector3=f.floor_at(f.end) if wide else f.target
			var half:=2.25 if wide else .31
			for side:float in [-1.,1.]:
				var knot:=center+Vector3(side*half,.21,.0)
				if wide: knot=f.floor_at(f.end+Vector3(side*half,.21,.0))
				f.burst(knot,age,.36,.64,WHITE,7)
				for i in 8:
					var tip:=knot.lerp(center,1.-sqrt(k))
					tip+=Vector3(0.,.17+.34*sin(PI*k),sin(2.4*i)*(.58 if wide else .29))
					var mid:=tip.lerp(knot,.5)+Y*.41*sin(i*1.3+k*5.)
					f.taper(tip,mid,.009,.033*(1.-k),WHITE)
					f.taper(mid,knot,.033*(1.-k),.009,WHITE)
		26:
			var nest:Vector3=f.floor_at(f.end+Y*.31)
			f.burst(nest,age,.36,1.0,Color("c9f679"),16)
			for i in 12:
				var v:Vector3=f.dir(2.4*i)
				var p:=nest+v*(.18+k*.81)+Y*(k*(1.-k)*(1.8+.88*sin(i))-.24*k)
				f.shard(p,p+(Y+v)*.27*(1.-k),.148*(1.-k),Color("94eac0") if i%2 else WHITE)
		31:
			var start:Vector3=f.anchor("weapon_socket",Vector3(-.52,.83,.25))
			var stop:Vector3=f.target+Y*.72
			var cut:=start.lerp(stop,.52)+Y*.33
			for to in [start,stop]:
				var tip:=cut.lerp(to,sqrt(k))
				f.taper(tip,to,.019,.06*(1.-k),Color("f3be56"))
				f.star(tip,.19*(1.-k),WHITE)
			f.burst(cut,age,.43,.93,Color("fcd068"),14)
