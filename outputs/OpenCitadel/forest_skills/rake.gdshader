shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D ash : filter_linear,repeat_enable;
uniform sampler2D chip : filter_nearest,repeat_enable;
uniform float time;
uniform bool low;
varying float cut_time;

void vertex(){
	// NORMAL stores the tangent shared by both vertices of a section.
	// Give each claw a projected bevel even when its plane is edge-on.
	float u = UV.x;
	float index = UV2.x;
	cut_time = time - index * .006;
	float fade = 1. - smoothstep(.10,.34,cut_time);
	float span = pow(max(0.,sin(3.141593*u)),.65);
	vec3 tangent = mat3(MODELVIEW_MATRIX)*NORMAL;
	vec2 across = normalize(vec2(-tangent.y,tangent.x)+vec2(.0001));
	vec4 camera = MODELVIEW_MATRIX*vec4(VERTEX,1.);
	camera.xy += across * (UV.y-.5) * (.357-.069*abs(index)) * span * (.43+.57*fade);
	POSITION = PROJECTION_MATRIX*camera;
}

void fragment(){
	float u = UV.x;
	float k = cut_time;
	float head = smoothstep(-.056,.041,k);
	float tail = smoothstep(.076,.347,k);
	float p = 1. - smoothstep(.117,.334,k);
	vec2 st = vec2(u - k*1.86 + .23*UV2.x,UV.y*.34-u*.63);
	vec2 flow = texture(ash,st).rg-.5;
	float rock = low ? flow.y : texture(chip,st*vec2(1.9,.84)).r-.5;
	float v = UV.y-.50+.035*flow.x+.016*sin(15.*u+17.*k);
	float d = abs(v);
	float erode = .062*flow.y + .046*rock;
	float spine = 1.-smoothstep(.045,.105,d);
	float edge = 1.-smoothstep(.15,.31,d+erode);
	float torn = 1.-smoothstep(.23,.316,d+.29*flow.x+.12*rock);
	float seam = 1.-smoothstep(.009,.056,abs(v-.307+erode));
	float fade = smoothstep(-.08,.095,u-tail+erode) * smoothstep(.0,.119,head-u);
	float pulse = smoothstep(-.05,.0,k)*p;
	vec3 ink = mix(vec3(.61,.02,.115),vec3(1.,.152,.092),edge);
	ink = mix(ink,vec3(1.,.57,.18),smoothstep(.242,.37,.4-d+erode*.68));
	ink = mix(ink,vec3(1.,.998,.863),max(spine,seam*.76));
	ALBEDO = ink;
	ALPHA = min(1.,max(max(torn*.64,edge),seam*.88)*fade*pulse);
}
