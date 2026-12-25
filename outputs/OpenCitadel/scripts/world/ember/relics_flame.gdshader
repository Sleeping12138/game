shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords;

uniform float elapsed;
uniform bool sparks = true;
varying vec2 p;
varying float beat;

void vertex() {
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	beat = dot(VERTEX.xz,vec2(1.625,2.934));
	VERTEX += 1.13*(side*UV.x+vec3(0.,UV.y,0.));
	p = sign(UV)*1.13+vec2(0.,.62);
}

// Layered tongues use the simulation clock and a world-anchored phase. Only
// the two triangles over each cup are alpha blended, including its sparks.
void fragment() {
	float t = elapsed*4.25+beat;
	float y = max(p.y,0.);
	float h = y*(.78 + .083*sin(t*1.23)+.075*sin(t*2.27));
	float w = p.x-.18*y-.118*y*sin(6.4*y-t)-.064*y*cos(12.3*y-1.63*t);
	float base = smoothstep(-.15,.14,p.y);
	float tongue = abs(w+.036*sin(9.*y-t))+.34*h;
	float fork = abs(w-.30+.09*h)+.215*h+.035*sin(t+9.*h);
	float split = abs(w+.31-.025*h)+.26*h-.034*sin(.8*t+8.*h);
	float strand=abs(w+.142*y-.119*sin(4.72*y-.88*t))+.138*h+.037*sin(6.*y-t);
	float flame = min(min(tongue-.392,strand-.188),min(fork-.211,split-.218));
	flame+=.043*sin(7.2*p.x+4.71*y-t*1.1)*y;
	float shell = (1.-smoothstep(-.023,.068,flame))*base;
	float heat = 1.-smoothstep(-.27,.012,flame+.104*y);
	float core = (1.-smoothstep(.06,.21,tongue+.19*h))*base;
	float glow = max(0.,1.-length(vec2(p.x*1.08,p.y-.37)));
	vec3 ink = mix(vec3(1.,.195,.022),vec3(1.,.95,.21),heat);
	ink = mix(ink,vec3(1.,1.,.76),core);
	float alpha = max(.65*glow*glow,shell);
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
	ALPHA = alpha;
}
