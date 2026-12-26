shader_type spatial;
render_mode cull_disabled,world_vertex_coords;

uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform float purity;
uniform float elapsed;
varying vec3 point;
float speck(vec3 p) {
	vec3 a=fract(p*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
void vertex() {
	point=VERTEX;
}
void fragment() {
	vec3 stroke=floor(point*vec3(12.,7.,12.));
	float fleck=speck(stroke);
	float flake=speck(floor(stroke*.41));
	float broad=speck(floor(point*1.21));
	vec3 ink=COLOR.rgb*(.75+.16*fleck+.19*flake+.13*broad);
	float moss=smoothstep(.61,.816,.52*broad+.31*flake+.17*fleck);
	ink=mix(ink,ink.g*vec3(.714,.91,.723),moss*.77);
	float line=(COLOR.a-.5)*4.;
	float wet=1.-smoothstep(.01,.28,abs(point.y-line));
	ink*=1.-.40*wet;
	vec2 nick=texture(relief,vec2(.02,.77)+fract(point.xz*.61+point.y)*.209).xy-.5;
	ink+=clamp(dot(nick,vec2(-.244,.41)),-.045,.05);
	ink+=mix(vec3(.201,.025,.055),vec3(.053,.197,.177),purity)*wet*(.38+.74*flake)*(.78+.22*sin(elapsed*2.3+point.x*4.));
	ink+=vec3(.086,.067,.083)*smoothstep(.84,.98,fleck);
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB?ink:pow(ink,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.62*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.57,.89,radiance_keep);
	ROUGHNESS=.86;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
