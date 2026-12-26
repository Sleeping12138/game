extends "Storm.gd"
## A visual-only variation on the first remaster. All beats still come from the real skill.
var releases=[]
var spark=preload("EmberSparks.gd").new()
var rupture=preload("EmberRupture.gd").new()
func make(key,asset,shader,prior):
	super.make(key,asset,{"slash":"ember_slash","heat":"ember_halo","wind":"ember_wind"}.get(shader,shader),prior)
func init(st):
	super.init(st)
	add_child(spark)
	add_child(rupture)
	make("echo","PrimarySlash","heat",4)
	for j in 2:make("peel"+str(j),"PrimarySlash","ember_plume",1)
	make("crest","Guillotine","heat",4)
	bounce.omni_range=5.16
	bounce.light_color=Color("ff7320")
func begin(id,branch=-1):
	super.begin(id,branch)
	direction=1.
	speed=0.
func clear_all():
	super.clear_all()
	spark.reset()
	releases.clear()
	rupture.clear()
func instances():
	return super.instances()+spark.free_sparks.size()+int(rupture.visible)
func hit(pos,id,branch=-1,cut=1,face=Vector3.BACK,first=true):
	var count=contacts
	super.hit(pos,id,branch,cut,face,first)
	if contacts>count:
		var axis=Y.cross(face)*direction
		if trail.velocity.length()>1.:axis=axis.lerp(trail.velocity.normalized(),.53)
		spark.contact(pos,axis,roundi([1,3,5][q]*par[9]),heavy)
func burst(id,n,pos,axis,strong):
	super.burst(id,n,pos,axis,strong)
	if not strong:
		var signum=1. if n%2==0 or n>=11 else -1.
		releases.push_front([beats[n-1],tip_ang,signum,n])
		if releases.size()>2:releases.pop_back()
	if strong and on(12):
		rupture.explode(self,pos)
		spark.shower(pos,true,roundi(par[9]*[9,22,38][q]),par[0],12)
	elif n==1 and on(10):
		spark.shower(pos,false,roundi(par[9]*[5,11,17][q]),par[0],10)
func halo(source,node,energy):
	if not source.visible:return
	var age=source.material_override.get_shader_parameter("progress")
	bind(node,source.transform,{"life":age,"clock":stamp,"heat":energy*par[3],"width":par[1]})
func peel(t,origin):
	if q<1 or not on(2) or t>4.98:return
	for i in mini(releases.size(),q):
		var hit=releases[i]
		var age=(t-hit[0])/(.668 if hit[3]<3 or hit[3]>=11 else .588)
		if age<0. or age>=1.:continue
		var a=hit[1]+hit[2]*(1.59+age*(5.6-2.2*age)*par[5])
		var b=turn(a,.0,hit[2],par[0],.92*par[7])
		var strength=par[3]*(1.-smoothstep(4.69,4.98,t))
		bind(layers["peel"+str(i)],Transform3D(b,origin+Y*.98),{"age":age,"seed":hit[3]*1.73,"tilt":hit[2],"gain":strength})
func tick(dt,s):
	super.tick(dt,s)
	if not cast and not fading:return
	var t=stamp
	var pos=stage.p.position if cast else impact_at
	var spin=signf(layers.main0.transform.basis.determinant())
	var tempo=1.-smoothstep(.0,.146,absf(t-beats[clampi(fired-1,0,beats.size()-1)]))
	peel(t,pos)
	if q>0:
		halo(layers.main0,layers.heat,.79)
		if q>1:halo(layers.main1,layers.echo,.52)
		halo(layers.last,layers.crest,.88)
	spark.animate(self,dt,t,pos,spin,tempo)
	if heavy and on(12):
		var age=t-beats.back()
		rupture.animate(self,age)
		if age<.4 and q:
			bounce.position=impact_at+Y*.83+stage.p.face*1.24
			bounce.light_energy=(1.-smoothstep(.0,.4,age))*3.75*par[12]
	elif rupture.visible:rupture.clear()
