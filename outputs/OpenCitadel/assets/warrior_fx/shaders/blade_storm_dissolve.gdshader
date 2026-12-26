shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never,shadows_disabled,fog_disabled;
// REEBOO Labs vfx_slash (MIT, ../licenses/REEBOO.txt). INSTANCE_CUSTOM
// replaced with the actual local beat. Pixel erosion runs from heel to tip.
uniform sampler2D noise_texture:filter_nearest,repeat_enable;
uniform float age=0.;
uniform float seed=0.;
uniform float gain=1.;
uniform float trail_length=.94;
uniform float sweep_power=.62;
void fragment(){
	float head=pow(age,sweep_power)*1.55;
	float behind=head-UV.x;
	float trail=smoothstep(-.021,.021,behind)*(1.-smoothstep(0.,trail_length,behind));
	float inner=1.-trail*1.34;
	vec2 uv=floor(UV*vec2(115.,13.))/vec2(115.,13.);
	float n=texture(noise_texture,uv*vec2(1.,.44)-vec2(.78*age,seed)).r;
	float x=uv.y-inner+.45*(n-.5)-smoothstep(.42,.99,age)*.66;
	float body=smoothstep(-.03,.07,x);
	float hot=smoothstep(.70,.84,UV.y)*(1.-smoothstep(.88,.995,UV.y));
	vec3 tone=mix(vec3(.86,.235,.076),vec3(1.,.685,.26),step(.36,UV.y));
	ALBEDO=mix(tone,vec3(1.,.933,.727),max(hot,1.-smoothstep(.045,.13,x)));
	ALPHA=clamp(trail*body*COLOR.a*gain*(1.-smoothstep(.88,1.,age)),0.,1.);
}
