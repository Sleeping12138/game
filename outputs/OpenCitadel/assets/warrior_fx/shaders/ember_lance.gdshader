shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D steel : filter_nearest,repeat_disable;
uniform sampler2D ash : filter_linear,repeat_enable;
uniform float clock;
uniform float age;
uniform float seed;
uniform float gain;
uniform float curve;
uniform float scarlet;
void vertex(){
	float u=UV.x;
	float k=sin(u*3.141593);
	VERTEX.y+=curve*k+(.33*sin(9.*u+seed+clock*9.)+.18*sin(18.*u+seed))*k*(UV.y-.5);
	VERTEX.z+=k*.048*sin(6.*u+seed);
}
void fragment(){
	vec2 uv=floor(UV*vec2(206.,44.))/vec2(206.,44.);
	vec2 n=texture(ash,vec2(uv.x*.95-clock*1.72+seed,uv.y*.4-uv.x*.63)).rg-.5;
	float cut=texture(steel,uv).g;
	float y=abs(uv.y-.5+.04*n.x+.02*sin(12.*uv.x+seed));
	float r=.12+.26*uv.x+.063*sin(9.*uv.x+seed)+.16*n.x-.11*cut;
	float body=1.-smoothstep(r-.045,r+.02,y);
	float spine=1.-smoothstep(.038,.087,y);
	float thread=1.-smoothstep(.008,.033,abs(y-.195+.077*n.y));
	float fade=smoothstep(-.16,.09,uv.x-age*age*.82+.13*n.x);
	float spark=clamp(max(spine,thread*.86),0.,1.);
	vec3 heat=mix(vec3(1.,.21,.025),vec3(1.,.745,.14),smoothstep(.23,.43,.43-y+.08*n.x));
	heat=mix(heat,vec3(1.,.058,.093),scarlet*.74);
	ALBEDO=mix(heat,vec3(1.,.986,.829),spark);
	ALPHA=clamp(gain*fade*max(.91*body,thread)*(1.-smoothstep(.38,1.,age)),0.,1.);
}
