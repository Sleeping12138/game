shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://shaders/environment/tree_style.gdshaderinc"
#include "res://ford/spots.gdshaderinc"
#include "res://shaders/environment/relief_window.gdshaderinc"
uniform bool cut_terrain=false;
uniform vec3 subject;
varying vec3 site;
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D surface : filter_linear_mipmap,repeat_disable;
uniform sampler2D cut : filter_linear_mipmap, repeat_disable;
uniform bool evergreen=false;
uniform bool reduced=false;
varying vec3 ink;
varying float pinelight;
varying float glow;
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 cell=floor(vec2(UV.x,1.-UV.y)*4.);
	float k=cell.x+cell.y*4.;
	float pine=float(k==1.);
	float soft=float(k==8.||k==9.||k==11.);
	float wn=evergreen?pine*smoothstep(0.2,4.5,VERTEX.y):soft*.4*clamp(VERTEX.y*1.4,0.,1.);
	world.xz+=bend(world,wn);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	if(k==14.&&VERTEX.y>1.05&&VERTEX.y<2.){
		world.xz+=vec2(.036,.021)*sin(world.y*6.+elapsed*7.+world.x)*smoothstep(1.05,1.8,VERTEX.y);
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	}
	site=world;ink=COLOR.rgb;
	if(OUTPUT_IS_SRGB){ink=sqrt(ink);}
	if(k==0.)ink*=vec3(.9,.98,1.09);
	if(k==4.)ink*=vec3(1.16,1.19,1.15);
	if(k==2.)ink*=vec3(.98,1.05,1.13);
	ink*=mix(1.,sky(world.xz),.54);
	pinelight=pine;
	ink*=1.+pine*normalize(MODEL_MATRIX[0].xyz).x*vec3(.05,.036,-.06);
	glow=float(k==14.);
}
void fragment(){
	// Separate material instance, for rocks on an intervening cliff only.
	if(cut_terrain){
		vec3 delta=mat3(VIEW_MATRIX)*(site-subject-vec3(0.,.91,0.));
		if(relief_window(delta,site.y-subject.y,abs(VIEW_MATRIX[1].y),FRAGCOORD.xy))discard;
	}
	if(evergreen && pinelight>.5){vec2 fan=(vec2(UV.x,1.-UV.y)*1024.-vec2(265.5,9.5))/237.;if(texture(cut,vec2(fan.x,1.-fan.y)).r<.52){discard;}}
	vec3 orm=reduced ? vec3(1.,.82,0.) : texture(surface,UV).rgb;
	
	if(!reduced){NORMAL_MAP=texture(relief,UV).rgb; NORMAL_MAP_DEPTH=.36;}
	ALBEDO=texture(pigment,UV).rgb*ink*(1.19-.39*pinelight)*mix(vec3(1.1,1.05,.97),vec3(.72,.98,.95),pinelight);
	float dt=reduced ? smoothstep(.19,.76,cloud_field(site.xz*.38+site.y*.12)) : lit_canopy(site);
	ALBEDO*=mix(vec3(.53,.64,.764),vec3(1.04,1.1,1.15),dt);
	if(evergreen)ALBEDO*=vec3(.74,.87,.99);
	ROUGHNESS=orm.g;
	METALLIC=orm.b;
	AO=orm.r;
	EMISSION=ALBEDO*(vec3(.104,.128,.159)+vec3(.025,.041,.038)*pinelight+glow*vec3(1.74,.77,.31));
	EMISSION+=vec3(.006,.022,.054)*(1.-glow)+pinelight*dt*vec3(.01,.083,.098);
	if(evergreen && pinelight<.5)EMISSION+=vec3(.031,.009,-.026);
}
