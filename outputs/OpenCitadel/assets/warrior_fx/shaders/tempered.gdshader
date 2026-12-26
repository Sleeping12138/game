shader_type spatial;
render_mode blend_mix,unshaded,depth_draw_never,cull_disabled,shadows_disabled,fog_disabled;

// Coordinates follow the forged edge from the heel (u=0) to the tip.
// blade_type: horizontal cleaver, rising fang, overhand swing, splitting crown.
uniform sampler2D forge_noise : filter_linear,repeat_enable;
uniform sampler2D splinter : filter_nearest,repeat_enable;
uniform float blade_type;
uniform float moment;
uniform float power;
uniform float salt;
uniform float reveal;
uniform float erosion;
uniform float width;
uniform float rough;
uniform float burn;
uniform float lightness;
uniform vec3 origin;
uniform vec4 bodies[10];
uniform int body_count;
varying vec3 pt;
varying vec3 center;

void vertex(){
	float u=UV.x;
	float v=UV.y;
	float belly=sin(3.1415926*u);
	float flow=u*14.0-11.0*moment+salt;
	float wave=.33*sin(flow)+.18*sin(2.7*flow+2.6*v);
	float curl=belly*(1.0-v);
	if(blade_type<1.5){
		VERTEX.y+=curl*(wave*rough+.81*(width-1.0));
		VERTEX.xz*=1.0+curl*(.28*(1.0-width)+.078*wave);
		if(blade_type>.5){
			VERTEX.y+=.27*sin(flow*.52)*belly+.17*sin(4.4*moment+salt)*u;
		}
	}
	if(blade_type>2.5){
		float side=atan(VERTEX.z,VERTEX.x);
		float tooth=sin(9.*side+1.3)+.54*sin(17.*side);
		VERTEX.y*=.79+.26*sin(4.0*side+salt)+.13*tooth;
		float bend=(1.-u)*(.12*tooth+.21*(.5-v));
		VERTEX.xz=mat2(vec2(cos(bend),sin(bend)),vec2(-sin(bend),cos(bend)))*VERTEX.xz;
		VERTEX.xz*=1.0-.14*erosion*belly;
	}
	pt=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	center=(VIEW_MATRIX*vec4(origin,1.)).xyz;
}
float line(float x,float size){
	return 1.0-smoothstep(size,size+.018,abs(x));
}
void fragment(){
	bool crown=blade_type>2.5;
	bool fang=blade_type>.5 && blade_type<1.5;
	vec2 cells=crown ? vec2(92.,40.) : vec2(258.,64.);
	vec2 uv=mix(UV,(floor(UV*cells)+.5)/cells,.79);
	float u=uv.x;
	float v=uv.y;
	float shift=moment*(fang?.71:.91);
	vec2 st=vec2(u*(crown?.58:1.08)-shift+salt, v*.48-.26*u+.071*moment+salt*.88);
	vec3 smoke=texture(forge_noise,st).rgb-.5;
	float tear=texture(splinter,vec2(.62*st.x-.21*v,st.y-.27*shift)).g-.5;
	float field=(smoke.g*.67+smoke.r*.52+.54*tear)*rough;
	// Curved teeth travel independently of the crisp, constant-temperature edge.
	float comb=fract(u*5.6-v*1.29-shift*3.21+salt+.43*field);
	float tusk=comb*comb*(1.0-smoothstep(.84,1.0,comb));
	float scar=.062*sin(14.0*u+salt-shift*8.)+.17*field+.074*sin(24.*u-4.7*shift+salt);
	float root=crown?.29:.085;
	float h=v+scar*(1.-v)+.23*field-root-.27*(1.-u)-.29*tusk;
	float front=1.0-smoothstep(reveal-.035,reveal+.015,u-.037*field);
	float fall=u-.77*erosion-.068-.17*(1.-v)+.16*field;
	float ripped=smoothstep(-.024,.018,h-.76*erosion);
	float core=line(v-.875-.034*field,.037);
	float rim=line(v-.983,.011);
	float gutter=abs(v-.64+.47*scar-.15*field+.09*tusk);
	float vein=line(gutter,.014)*smoothstep(.14,.73,u);
	float cleft=line(h-.066,.016);
	float scale=smoothstep(.13,.73,h+.17*field+.15*u+.085*scar);
	float cuts=smoothstep(.0,.017,h-.14)*step(.62,comb)*step(h,.184+.13*field);
	float split=max(ripped*(1.-cuts),max(core,rim)*(1.0-smoothstep(.46,.97,erosion)));
	float heat=clamp(scale*.79+.13*u+.09*burn+.24*field,0.,1.);
	float tooth=fract(3.5*u-1.82*v+.6*field+salt-.86*moment);
	float gash=line(v-.54+.19*field+.42*pow(1.-u,2.)-.078*sin(17.*u-8.*moment),.016);
	float splits=abs(v-.485-.346*(u-.25)+.095*field+.093*sin(5.*u+salt-moment*5.));
	float torn=1.-smoothstep(.047,.169,splits);
	float split2=smoothstep(.43,.62,tooth)*(1.-smoothstep(.87,.96,tooth));
	ripped*=1.-.87*max(torn*step(.1,u)*step(u,.82),split2*(1.-smoothstep(.37,.76,v)));
	if(crown){
		ripped*=smoothstep(.15,.28,h+.35*tusk+field*.17);
		ripped*=1.-.9*line(v-.694+.052*sin(15.*u+salt)+.18*field,.022);
	}
	vec3 hot=vec3(1.,.985,.825);
	vec3 bronze=vec3(.25,.025,.038);
	vec3 plum=mix(bronze,vec3(.72,.069,.028),smoothstep(.03,.18,h));
	vec3 color=mix(plum,vec3(1.,.241,.017),smoothstep(.13,.36,heat));
	color=mix(color,vec3(1.,.61,.034),smoothstep(.42,.64,heat));
	color=mix(color,vec3(1.,.862,.26),smoothstep(.65,.88,heat));
	color=mix(color,vec3(1.,.234,.025),smoothstep(.91,.952,v));
	color=mix(color,hot,max(core,max(rim,vein)));
	color=mix(color,vec3(1.,.52,.026),cleft*.92);
	float ins=step(.034,h);
	float glow=smoothstep(.035,.67,v);
	float occlusion=1.;
	// Frame-space clearance goes with the view even in the two independent worlds.
	vec2 eye=(pt-center).xy/vec2(1.02,1.37);
	occlusion=.063+.937*smoothstep(.67,1.55,length(eye));
	for(int j=0;j<10;j++){
		if(j>=body_count){break;}
		vec4 b=bodies[j];
		vec3 delta=(pt-center)-b.xyz;
		vec2 c=delta.xy*vec2(1.04,.76);
		float k=smoothstep(-.12,.51,delta.z);
		occlusion*=1.-k*.72*(1.-smoothstep(.29,1.03,dot(c,c)*b.w));
	}
	float edge=smoothstep(-.105,.075,fall)*front*(1.-erosion*.39);
	float opacity=split*mix(.55,1.,glow)*mix(.87,1.,ins);
	color=mix(color,vec3(1.,.94,.58),gash);
	color=mix(color,vec3(.225,.014,.031),torn*.72);
	opacity=max(opacity,gash*.91*smoothstep(.1,.48,u));
	if(crown){ opacity*=.91; }
	opacity=max(opacity,cleft*.87*(1.-erosion)*smoothstep(.26,.48,u));
	if(fang){opacity*=mix(.96,.72,smoothstep(.5,4.,pt.z-center.z));}
	ALBEDO=color*lightness;
	ALPHA=clamp(occlusion*opacity*power*edge,0.,1.);
}
