extends MeshInstance3D
## Dual-rail trail derived from EDGEFLUX Lite, gennai (MIT, ../licenses/FreeVFX.txt).
## Use the combat pose, not the previous rendered BoneAttachment transform.
var rail=ImmediateMesh.new()
var samples=[]
var clock=0.
var tip=Vector3.ZERO
var base=Vector3.ZERO
var speed=0.
var velocity=Vector3.ZERO
var peak_error=0.
func _ready():
	mesh=rail
	material_override=preload("../materials/ribbon.tres")
	cast_shadow=SHADOW_CASTING_SETTING_OFF
func reset():
	samples.clear()
	rail.clear_surfaces()
	speed=0.
	velocity=Vector3.ZERO
	visible=false
func sample(frame,h,dt):
	var end=frame.origin+frame.basis.y*h
	if samples.size() and (samples.back()[1].distance_to(end)>2.8 or clock-samples.back()[2]>.09):reset()
	velocity=(end-tip)/maxf(dt,.0001) if samples.size() else Vector3.ZERO
	speed=velocity.length()
	base=frame.origin+frame.basis.y*.196
	tip=end
	samples.append([base,tip,clock])
func point(i,side,t):
	var a=samples[maxi(0,i-1)][side]
	var b=samples[i][side]
	var c=samples[i+1][side]
	var d=samples[mini(i+2,samples.size()-1)][side]
	return .5*(2.*b+(c-a)*t+(2.*a-5.*b+4.*c-d)*t*t+(-a+3.*b-3.*c+d)*t*t*t)
func draw_tick(dt,q,shown):
	var life=[.112,.149,.169][q]
	while samples and samples[0][2]<clock-life:samples.pop_front()
	clock+=dt
	rail.clear_surfaces()
	visible=shown and samples.size()>1
	if not visible:return
	rail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in samples.size()-1:
		var one=samples[i]
		var two=samples[i+1]
		var steps=clampi(ceili((one[1]-one[0]).angle_to(two[1]-two[0])/.106),1,[2,4,7][q])
		for j in steps+int(i==samples.size()-2):
			var t=float(j)/steps
			var age=clampf((clock-dt-lerpf(one[2],two[2],t))/life,0,1)
			var end=point(i,1,t)
			var inner=point(i,0,t).lerp(end,.04+.88*age*age)
			rail.surface_set_uv(Vector2(age,0))
			rail.surface_add_vertex(inner)
			rail.surface_set_uv(Vector2(age,1))
			rail.surface_add_vertex(end)
			if j==steps:peak_error=maxf(peak_error,end.distance_to(tip))
	rail.surface_end()
