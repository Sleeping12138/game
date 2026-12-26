shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D turbulence:filter_linear,repeat_enable;
uniform sampler2D wind:filter_linear,repeat_enable;
uniform float clock=0.;
uniform float gain=.64;
uniform float seed=0.;
uniform float fade=0.;
uniform float speed=1.;
uniform bool low=false;
varying float altitude;
void vertex(){
	float w=sin(UV.x*3.14159);
	VERTEX.y+=.127*sin(12.*UV.x-6.8*clock+seed)*w;
	VERTEX.xz*=1.+.032*cos(8.*UV.x-5.*clock+seed)*w;
	altitude=clamp(VERTEX.y/3.6,0.,1.);
}
void fragment(){
	float t=clock*speed;
	vec2 st=vec2(UV.x-t*.67+seed,UV.y*.72+.1*t);
	vec2 noise=texture(turbulence,st).rg-.5;
	float shear=low?noise.y:texture(turbulence,vec2(UV.x*1.6+t*.29,UV.y*.72-t*.13)).b-.5;
	float fiber=texture(wind,vec2(UV.x-t*.4+seed,UV.y*.58+.23*noise.r+.082*shear+.08*t)).r;
	float n=.38*noise.r+.32*noise.g+.34*shear;
	float a=smoothstep(.15,.47,UV.y+n*.5)*(1.-smoothstep(.85,.995,UV.y));
	float edge=smoothstep(.78,.82,UV.y)*(1.-smoothstep(.86,.89,UV.y));
	float split=smoothstep(-.19,.13,n+.14+UV.x*.12-fade);
	float shape=max(fiber*a*1.15,edge*.85);
	ALBEDO=mix(vec3(.54,.54,.56),vec3(.99,.95,.84),floor(shape*3.)/3.);
	ALPHA=gain*shape*split*(1.-.56*altitude)*smoothstep(.0,.23,UV.x)*(1.-smoothstep(.92,1.,UV.x))*COLOR.a;
}
