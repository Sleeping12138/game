shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float clock;
uniform float gain;
varying float phase;
void vertex(){
	phase = UV2.x;
	float f = UV.y;
	float t = phase * 14.0 + clock * 7.8539816;
	float pulse = 0.67 + 0.31 * sin(t) + 0.14 * sin(phase * 10.0 - clock * 5.8904862);
	VERTEX.y *= pulse;
	VERTEX.xz += vec2(-sin(phase),cos(phase)) * (0.15*sin(6.0*f-t) + 0.29) * f;
}
void fragment(){
	float blade = 1.0 - smoothstep(0.06,1.,abs(UV.x*2.0-1.0));
	float heat = (1.-UV.y)*blade;
	ALBEDO=mix(vec3(.78,.009,.065),vec3(1.0,.275,.057),heat*heat);
	ALPHA = gain * (.3 + .69 * blade) * (1.-smoothstep(.72,1.,UV.y));
}
