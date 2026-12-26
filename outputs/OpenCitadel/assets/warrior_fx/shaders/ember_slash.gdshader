shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Sweep adapted from Spellbook GD (MIT, ../licenses/Spellbook.txt).
// UV.x travels towards the iron, UV.y crosses the spine. Keep the cutting line continuous.
uniform sampler2D slash_mask:filter_nearest,repeat_disable;
uniform sampler2D noise_tex:filter_linear,repeat_enable;
uniform sampler2D fracture:filter_nearest,repeat_enable;
uniform sampler2D ramp:source_color,filter_nearest,repeat_disable;
uniform float progress=0.0;
uniform float clock=0.0;
uniform float intensity=1.0;
uniform float gain=1.0;
uniform float width=1.0;
uniform float length_scale=1.0;
uniform float distortion=1.0;
uniform float finish=0.0;
uniform float seed=0.;
uniform float fade=0.;
uniform bool low=false;
void vertex(){
	float plume=sin(3.141593*UV.x);
	float under=1.-UV.y;
	vec2 radial=normalize(VERTEX.xz);
	float expansion=(width*(1.35+.28*finish)-1.)*plume;
	VERTEX.xz+=radial*(.065-under*expansion*(.46+.89*plume));
	float curl=sin(11.*UV.x+clock*9.5+seed*4.);
	VERTEX.y+=plume*under*(.52*curl+.28+.23*sin(21.*UV.x+clock*12.));
}
void fragment(){
	float p=clamp(progress,0.,1.);
	float sweep=1.-pow(1.-min(1.,p*3.4),3.);
	vec2 uv=mix(UV, floor(UV*vec2(238.,52.))/vec2(238.,52.),.65);
	vec2 t=vec2(uv.x*.82+clock*.86+seed,uv.y*.58-uv.x*.57+seed);
	vec3 flow=texture(noise_tex,t).rgb-.5;
	float n=low?flow.b:texture(fracture,vec2(t.x*1.12,t.y*.67+clock*.29)).r-.5;
	float wave=(flow.x*.86+.61*flow.y+.73*n)*distortion;
	vec2 st=vec2(uv.x,uv.y+(.17*wave+.026*sin(14.*uv.x+clock*9.))*(1.08-uv.y));
	vec3 cut=texture(slash_mask,st).rgb;
	float u=1.-(1.-st.x)/length_scale;
	float v=st.y;
	float e=1.-u;
	float tongue=sin(8.*u+clock*5.+seed)*.05;
	float saw=fract(u*3.4+v*.65+.9*wave+seed);
	float tip=mix(-.11,.74,smoothstep(.38,1.,p))+.49*fade;
	float tooth=wave*.48+.12*tongue+.22*saw+.45*cut.g;
	float under=v-(.14+tooth+.22*e-.19*finish);
	float coverage=smoothstep(-.04,.02,under)*smoothstep(-.06,.04,u-tip+(.16*wave+.4*v-.35)*(1.1-v));
	float edge=smoothstep(.22,.9,v);
	float white=1.-smoothstep(.035,.09,abs(v-.804+flow.y*.04));
	float core=1.-smoothstep(.016,.044,abs(UV.y-.959+.012*flow.x));
	float veins=abs(v-.62+.16*wave+.23*e+.14*tongue);
	float filament=(1.-smoothstep(.006,.035,veins))*smoothstep(-.03,.19,under);
	float gold=.6*edge+.34*u+.21*wave+.14*cut.b;
	vec3 col=mix(vec3(.42,.036,.024),vec3(1.,.22,.023),smoothstep(-.03,.41,under));
	col=mix(col,vec3(1.,.595,.046),smoothstep(.39,.66,gold));
	col=mix(col,vec3(1.,.877,.37),smoothstep(.68,.93,gold));
	col=mix(col,texture(ramp,vec2(clamp(gold,0.,.999),.5)).rgb,.19);
	col=mix(col,vec3(1.,.29,.013),smoothstep(.866,.916,v));
	col=mix(col,vec3(1.,.982,.817),max(max(white,core),filament*.94));
	float temper=1.-smoothstep(.61,.986,p);
	float trail=smoothstep(.0,.25,u)*smoothstep(-.01,.036,sweep-u);
	float nick=(1.-smoothstep(.01,.066,abs(under-.042)))*step(.2,saw);
	float a=coverage*mix(.31,1.,smoothstep(.01,.69,v))+.35*nick*smoothstep(.04,.47,u-tip);
	a*=mix(1.,cut.r,.42)*mix(1.,.29,step(.48,cut.g)*(1.-edge));
	a=max(a,smoothstep(tip,tip+.09,u)*max(core,white));
	ALBEDO=col*intensity*(1.02+.18*finish);
	ALPHA=clamp(a*trail*temper*COLOR.a*gain*(1.-fade),0.,1.);
}
