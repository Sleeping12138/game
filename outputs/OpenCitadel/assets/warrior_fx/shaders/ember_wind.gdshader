shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform sampler2D turbulence:filter_linear,repeat_enable;
uniform sampler2D wind:filter_linear,repeat_enable;
uniform float clock;
uniform float gain;
uniform float seed;
uniform float fade;
uniform float speed;
uniform bool low;
void vertex(){
	float w=sin(UV.x*3.14159);
	VERTEX.y+=.24*sin(14.*UV.x-7.*clock+seed)*w;
	VERTEX.y+=w*(UV.y-.5)*.44;
	VERTEX.xz*=1.+.037*cos(8.*UV.x-5.*clock+seed)*w;
}
void fragment(){
	float t=clock*speed;
	vec2 s=floor(UV*vec2(210.,31.))/vec2(210.,31.);
	vec3 n=texture(turbulence,vec2(.91*s.x-t*.65+seed,.4*s.y+t*.136)).rgb-.5;
	float f=texture(wind,vec2(s.x-t*.47+seed,s.y*.58+.28*n.x+.14*n.b+.09*t)).r;
	float v=UV.y+.09*n.x+.13*n.y;
	float gold=1.-smoothstep(.018,.052,abs(v-.86));
	float cut=smoothstep(.0,.36,s.x)*(1.-smoothstep(.85,.999,s.x));
	float divide=smoothstep(-.27,.1,n.g+.47*n.r+.3*n.b+.18*s.x+.1-fade);
	float body=f*smoothstep(.04,.4,v)*(1.-smoothstep(.66,.98,v));
	float temp=clamp(.5*body+gold,0.,1.);
	vec3 ash=mix(vec3(.63,.21,.064),vec3(1.,.77,.37),smoothstep(.03,.58,body));
	ALBEDO=mix(ash,vec3(1.,.92,.63),temp);
	ALPHA=clamp((.73*body+gold*.91)*cut*gain*divide*COLOR.a,0.,.92);
}
