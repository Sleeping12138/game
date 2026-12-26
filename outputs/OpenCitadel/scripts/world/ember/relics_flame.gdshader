shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords;

uniform float elapsed;
uniform vec3 hero;
uniform vec2 arena;
uniform float focus;
uniform sampler2D noise_tex: filter_linear_mipmap,repeat_enable;
varying float fade;
uniform bool sparks = true;
varying vec2 p;
varying float beat;

void vertex() {
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	beat=dot(VERTEX.xz,vec2(1.625,2.934));
	fade=(1.-smoothstep(14.,20.,length(VERTEX.xz-hero.xz)))*(1.-.43*focus);
	vec3 ray=normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 gap=VERTEX-hero-vec3(0.,.94,0.);
	float fore=dot(gap,ray);
	if(fore>.3)fade*=smoothstep(1.33,2.03,length(gap-fore*ray));
	if(distance(VERTEX.xz,arena)<21. && VERTEX.y>hero.y+.6){
		if(distance(hero.xz,arena)>24. && dot(arena-hero.xz,normalize(ray.xz))>9.)fade=0.;
		if(focus>.12 && dot(VERTEX.xz-arena,normalize(ray.xz))>1.89)fade=0.;
	}
	if(fade<.003)VERTEX.y-=120.;
	VERTEX += vec3(0.,.178*abs(UV.y),0.)+1.13*(side*UV.x+vec3(0.,1.29*UV.y,0.));
	p = sign(UV)*1.13+vec2(0.,.62);
}

// Layered tongues use the simulation clock and a world-anchored phase. Only
// the two triangles over each cup are alpha blended, including its sparks.
void fragment() {
	float t = elapsed*4.25+beat;
	vec2 fire_uv=vec2(p.x*.16+beat*.14,p.y*.125-.048*t);
	vec2 roll=texture(noise_tex,fire_uv).rg-.5;
	float y=max(p.y,0.);
	float lift=smoothstep(.03,1.66,y);
	float h = y*(.70 + .083*sin(t*1.23)+.075*sin(t*2.27));
	float w = p.x-.135*y*sin(beat+.273*t)-.082*y*sin(6.4*y-t)-.064*y*cos(12.3*y-1.63*t);
	w+=.208*roll.r*(.47+lift);
	h+=.231*roll.g*lift;
	float base=smoothstep(-.13,.08,p.y);
	float tongue = abs(w+.036*sin(9.*y-t))+.29*h;
	float fork = abs(w-.30+.09*h)+.215*h+.035*sin(t+9.*h);
	float split = abs(w+.31-.025*h)+.26*h-.034*sin(.8*t+8.*h);
	float strand=abs(w+.142*y-.119*sin(4.72*y-.88*t))+.138*h+.037*sin(6.*y-t);
	float flame = min(min(tongue-.392,strand-.188),min(fork-.211,split-.218));
	flame+=.042*sin(7.2*p.x+4.71*y-t*1.1)*y;
	flame+=.128*roll.g+.019*sin(19.*y+7.*w-t*2.6);
	flame+=smoothstep(1.39,1.73,y)*.53;
	float shell = (1.-smoothstep(-.023,.068,flame))*base;
	float heat = 1.-smoothstep(-.27,.012,flame+.104*y);
	float core=(1.-smoothstep(.079,.283,abs(w+.154*roll.g)+.28*h))*base;
	float glow = max(0.,1.-length(vec2(p.x*1.08,p.y-.37)));
	vec3 ink=mix(vec3(1.,.128,.013),vec3(1.,.695,.024),smoothstep(.04,.71,heat));
	ink=mix(ink,vec3(1.,.929,.154),smoothstep(.61,.98,heat));
	ink = mix(ink,vec3(1.,.963,.53),core);
	float alpha=max(.55*glow*glow,shell);
	// Counter-rotating outer tongue sheds a spark at each split.
	float lick=abs(w+.16*y-.168*sin(7.*y-1.07*t))+.113*h;
	float loose=(1.-smoothstep(.12,.168,lick))*smoothstep(.17,.55,y)*(1.-smoothstep(1.22,1.58,y));
	ink=mix(ink,vec3(1.,.48,.018),loose*(1.-core)*.78);
	alpha=max(alpha,.86*loose);
	if (sparks) {
		for (int i=0; i<4; ++i) {
			float j = float(i);
			float life = fract(.129*t+j*.27);
			vec2 pos = vec2(.35*sin(beat+4.14*j)+.29*life+.095*cos(2.*t+j),.31+1.32*life);
			float ember = (1.-smoothstep(.005,.038,length((p-pos)*vec2(1.3,.68))))*sin(3.14159*life);
			alpha = max(alpha,ember);
			ink = mix(ink,vec3(1.,.81,.16),ember);
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? ink : pow(ink,vec3(2.2));
	ALPHA = alpha*fade;
}
