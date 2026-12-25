shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float elapsed;
uniform float purity;
uniform vec3 player;
varying float tint;
void vertex(){
	float seed=float(INSTANCE_ID);
	float speed=.087+.042*fract(seed*7.1243);
	float phase=fract(elapsed*speed+seed*.72851);
	float w=seed*1.457+elapsed*.82;
	vec3 p=VERTEX;
	float angle=phase*8.2+seed;
	vec3 drift=vec3(mod(seed*9.23-player.x,25.)-12.5,
		7.9-8.4*phase,mod(seed*17.81-player.z,21.)-10.5);
	drift.x+=sin(w*1.8)*.852+cos(angle)*.513;
	drift.z+=cos(1.61*w)*.52;
	p.xz=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*p.xz;
	p.xy=mat2(vec2(cos(w),sin(w)),vec2(-sin(w),cos(w)))*p.xy;
	float size=smoothstep(.0,.15,phase)*(1.-smoothstep(.83,1.,phase));
	VERTEX=drift+p*size*(.57+.44*fract(seed*.5361));
	tint=.55+.39*sin(w+seed*.163);
}
void fragment(){
	vec3 col=mix(vec3(.54,.053,.106),vec3(.998,.23,.179),tint);
	col=mix(col,vec3(.46,.84,.81),purity*.71);
	ALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
}
