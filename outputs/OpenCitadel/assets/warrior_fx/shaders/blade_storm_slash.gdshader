shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Based on Spellbook GD, ps_Idyllic (Alkaliii, MIT). See ../licenses/Spellbook.txt.
// Unwrap the procedural polygon into the authored radial section. The same
// elapsed clock now drives shape, leading clipping plane, UVs and splits.
uniform vec4 core_color:source_color=vec4(1.0,.966,.837,1.);
uniform vec4 body_color:source_color=vec4(1.,.732,.237,1.);
uniform vec4 edge_color:source_color=vec4(.79,.187,.069,1.);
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
float easeOutCubic(float x){
	return 1.-pow(1.-clamp(x,0.,1.),3.);
}
vec2 spherize(vec2 uv,vec2 center,float strength) {
	vec2 delta=uv-center;
	float delta2=dot(delta,delta);
	return uv+delta*delta2*delta2*strength;
}
void vertex(){
	float h=1.-UV.y;
	vec2 p=VERTEX.xz;
	float r=max(.01,length(p));
	float bend=(width*(1.+.34*finish)-1.)*(.32+sin(UV.x*3.14159))*h;
	VERTEX.xz=p*(r-bend)/r;
	VERTEX.y+=.11*sin(7.*UV.x+clock*8.+seed)*h;
}
void fragment(){
	float p=clamp(progress,0.,1.);
	float sweep=easeOutCubic(p*3.2);
	vec2 uv=spherize(UV,vec2(.62,.65),.12);
	vec2 d=texture(noise_tex,vec2(uv.x*.93-clock*.69+seed,uv.y*.33+p*.17)).rg-.5;
	float wave=low?d.x:texture(noise_tex,vec2(uv.x*1.62-clock*.91,uv.y*.76+seed)).b-.5;
	vec2 warped=uv+vec2(.022*d.x, (.083*d.x+.035*d.y+.074*wave)*(1.15-uv.y))*distortion;
	vec3 cut=texture(slash_mask,warped).rgb;
	float u=1.-(1.-warped.x)/length_scale;
	float v=warped.y;
	float noise=low?d.y+.5:texture(fracture,vec2(uv.x*.88-clock*.52,uv.y*.57+seed)).r;
	float tail=mix(-.12,.77,smoothstep(.42,1.14,p))+.45*fade;
	float body=1.-abs(v-.76)*1.24+.14*d.y;
	float tear=u-tail+(.22*noise+.16*body-.23)*distortion;
	float a=smoothstep(-.02,.032,tear)*smoothstep(-.015,.012,sweep-u);
	float core=1.-smoothstep(.041,.079,abs(v-.865-.028*d.x));
	float blade=max(core,cut.b*.77);
	float grade=.22+.39*v+.14*u+.21*blade+.07*d.x;
	grade-=.145*(1.-smoothstep(.37,.74,v));
	vec3 base=texture(ramp,vec2(clamp(grade,0.,.999),.5)).rgb;
	base=mix(base,mix(edge_color.rgb,body_color.rgb,smoothstep(.23,.76,v)),.32);
	base=mix(base,core_color.rgb,clamp(core*(.8+.36*u)+.22*cut.b,0.,1.));
	base=mix(base,edge_color.rgb,.73*smoothstep(.92,.99,v));
	float splits=smoothstep(.14,.66,cut.g)*(.95-.46*smoothstep(.72,.86,v));
	float scuff=wave*.26+d.y*.21+noise*.14;
	float notch=smoothstep(.07,.21,(.7-u)*.26+scuff*.65)*(1.-smoothstep(.46,.82,v));
	float hooks=(.74-v)*.63+(1.-u)*.34+wave*.21;
	float serrate=1.-smoothstep(.06,.19,hooks-noise);
	float alpha=cut.r*(1.-splits)*a*COLOR.a*gain*(1.-notch)*serrate;
	float spine=1.-smoothstep(.019,.042,abs(v-.923-.031*d.x));
	base=mix(base,core_color.rgb,spine*.68);
	alpha*=mix(.37,1.,smoothstep(.12,.74,v))*(1.-smoothstep(.58,.98,p))*(1.-fade);
	ALBEDO=base*intensity*(.9+.18*COLOR.r+.1*finish);
	ALPHA=clamp(alpha,0.,1.);
}
