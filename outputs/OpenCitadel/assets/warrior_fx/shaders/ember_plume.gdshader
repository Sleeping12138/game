shader_type spatial;
render_mode cull_disabled,depth_draw_never,shadows_disabled,unshaded,fog_disabled,blend_mix;
// Hot air peeled from the gold edge. The shoulders twist in opposite directions.
// Fade the parts that project onto the warrior, including when observing from the side.
uniform float age;
uniform float seed;
uniform float gain;
uniform float tilt;
uniform sampler2D draft:repeat_enable,filter_linear;
varying vec2 projected;
void vertex(){
	float u=UV.x;
	float x=UV.y-.59;
	float flap=sin(3.141593*u);
	float roll=3.6*u+1.68*age+seed;
	float melt=1.-pow(1.-age,3.);
	float a=(u-1.)*2.79;
	vec2 radial=vec2(cos(a),-sin(a));
	float width=(.92+.7*u)*flap;
	float r=3.64+1.28*melt+.51*flap+.37*sin(roll*1.71)+width*x;
	VERTEX.xz=radial*(r+x*width*.33);
	VERTEX.y=-.58+(.64+1.82*melt)*flap+tilt*.6*sin(roll+.75)+width*x*sin(roll)*1.23;
	projected=(mat3(MODELVIEW_MATRIX)*VERTEX).xy;
}
void fragment(){
	vec2 uv=floor(UV*vec2(190.,34.))/vec2(190.,34.);
	vec2 n=texture(draft,vec2(uv.x*1.37+age*.93,uv.y*.63+seed-uv.x*.8)).rb-.5;
	float v=uv.y+.13*n.x+.08*n.y;
	float u=uv.x;
	float head=1.-pow(1.-min(1.,age*3.78),3.);
	float reveal=smoothstep(0.,.085,head-u);
	float tail=smoothstep(.0,.2,u-.76*age*age+.16*n.x);
	float pulse=smoothstep(0.,.18,age)*(1.-smoothstep(.45,.96,age));
	float carve=smoothstep(.0,.035,v-.56+.25*u+.44*n.x+.22*n.y);
	float body=carve*(1.-smoothstep(.74,.8,v));
	float inner=1.-smoothstep(.016,.068,abs(v-.685+.065*n.x));
	float wisp=1.-smoothstep(.003,.024,abs(UV.y-.916+.029*n.y));
	float arrow=1.-smoothstep(.01,.042,abs(v-.46+.12*u+.13*n.y));
	float fade=smoothstep(1.07,2.38,length(projected));
	vec3 amber=mix(vec3(.79,.103,.018),vec3(1.,.61,.056),smoothstep(.32,.69,v));
	ALBEDO=mix(amber,vec3(1.,.982,.751),clamp(inner+.39*wisp+.67*arrow,0.,1.));
	float shape=max(max(body*mix(.46,.99,smoothstep(.36,.68,v)),wisp*.87),arrow*.91);
	ALPHA=gain*pulse*reveal*tail*shape*fade;
}
