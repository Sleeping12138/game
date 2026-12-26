shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D ash : filter_linear, repeat_enable;
uniform sampler2D chip : filter_nearest, repeat_enable;
uniform bool economy;
varying float phase;

void vertex() {
	// Two vertices share the centreline and tangent. The transverse bevel
	// remains visible when a sweeping blade turns edge-on to the camera.
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	vec3 tangent = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec2 side = normalize(vec2(-tangent.y, tangent.x) + vec2(.00001));
	p.xy += side * UV2.y * (UV.y - .5);
	POSITION = PROJECTION_MATRIX * p;
	phase = UV2.x;
}

void fragment() {
	float u = UV.x;
	vec2 sample_at = vec2(1.07*u - phase*1.8, UV.y*.42 - .37*u + .32*phase);
	vec2 noise = texture(ash, sample_at).rg - .5;
	float grain = economy ? noise.g : texture(chip, sample_at*vec2(2.25,1.35)).r - .5;
	float v = UV.y - .5 + noise.r*.055 + sin(16.*u + 12.*phase)*.014;
	float d = abs(v);
	float cut = noise.g*.092 + grain*.059;
	float spine = 1. - smoothstep(.026, .089, d + .19*cut);
	float body = 1. - smoothstep(.16, .30, d + cut);
	float rag = 1. - smoothstep(.19, .35, d + .22*noise.r + .14*grain);
	float rim = 1. - smoothstep(.004, .05, abs(v - .32 + cut));
	float tip = smoothstep(0.,.074,u)*smoothstep(0.,.039,1.-u);
	vec3 hue = mix(COLOR.rgb * .64, COLOR.rgb, body);
	hue = mix(hue, min(vec3(1.),COLOR.rgb*1.37+vec3(.39,.31,.13)), smoothstep(.079,.21,.23-d+.4*cut));
	ALBEDO = mix(hue, vec3(1.,1.,.92), max(spine,.72*rim));
	ALPHA = max(max(.72*rag,body),.86*rim) * tip * COLOR.a;
}
