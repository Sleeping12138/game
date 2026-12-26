shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap,specular_schlick_ggx;
uniform sampler2D pigment:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief:hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D surface:filter_linear_mipmap,repeat_disable;
#include "res://shaders/environment/grass_clouds.gdshaderinc"
#include "res://ford/spots.gdshaderinc"
uniform float elapsed;
uniform vec3 traveler;
uniform bool reduced=false;
uniform bool timber=false;
varying vec3 local;
varying vec3 p;
varying vec3 ink;
void vertex(){
	local=VERTEX;
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 id=floor(vec2(UV.x,1.-UV.y)*4.);
	float k=id.x+4.*id.y;
	if(k==8.||k==9.||k==11.){p.xz+=vec2(.034,.018)*sin(1.9*elapsed+.7*p.z+.98*p.x)*smoothstep(.0,1.3,max(VERTEX.y,length(VERTEX.xz)*.8));}
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
	ink=OUTPUT_IS_SRGB?sqrt(COLOR.rgb):COLOR.rgb;
}
void fragment(){
	vec3 orm=reduced ? vec3(.91,.83,0.) : texture(surface,UV).rgb;
	vec3 a=texture(pigment,UV).rgb*ink;
	float dt=reduced ? smoothstep(.17,.77,cloud_field(p.xz*.38+p.y*.12)) : lit_canopy(p);
	vec2 id=floor(vec2(UV.x,1.-UV.y)*4.);
	float k=id.x+id.y*4.;
	vec3 axis=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
	float up=smoothstep(.07,.81,abs(axis.y));
	float var=cloud_hash(floor(p.xz*7.91+p.y*vec2(5.,6.8)));
	if(!reduced)NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=.39;AO=orm.r;ROUGHNESS=orm.g;METALLIC=orm.b*.65;
	float pool=1.-smoothstep(.1,3.6,length((local.xz-vec2(.03,.3))*vec2(1.2,.94)));
	float night=smoothstep(-.47,-.03,p.y);
	ALBEDO=a*mix(vec3(.85,.89,1.04),vec3(1.08,1.,.97),pool);
	EMISSION=a*(vec3(.11,.136,.17)+vec3(.287,.247,.186)*pool)*night+vec3(.014,.041,.05)*(1.-night);
	if(timber){
		vec2 src=p.xz-traveler.xz;
		float edge=1.-smoothstep(.03,.56,length(vec2(src.x*.75+.661*src.y-.31,src.y*.75-.661*src.x)*vec2(.71,1.41)));
		float cut=.982+.11*var+.18*(dt-.5);
		ALBEDO*=cut*(1.-.50*edge);
		EMISSION+=a*up*(.165+.233*pool)*vec3(1.,.88,.71)*cut;
		EMISSION*=1.-.62*edge;
	} else {
		float green=float(k==8.||k==11.);
		vec3 glade=mix(vec3(.039,.103,.189),vec3(.342,.481,.454),dt);
		ALBEDO=a*(.65+.39*dt)*(.91+.16*var);
		EMISSION=a*glade*(.315+.62*up+.103*green)+vec3(.007,.026,.057);
		if(k==8. && local.y<0. && ink.g>ink.r*1.9){
			float scatter=cloud_field(floor(p.xz*8.+p.y*5.)*.174);
			ALBEDO*=mix(vec3(.39,.463,.464),vec3(.84,.93,.94),scatter);
			EMISSION=(.32+.45*scatter)*EMISSION+vec3(.004,.019,.025);
		}
		if(k==8.||k==11.)EMISSION+=ink*vec3(.04,.067,.038)*fract((1.-UV.y)*4.);
		if(k==2.)EMISSION+=ink*vec3(.13,.13,.10)*up;
	}
}
