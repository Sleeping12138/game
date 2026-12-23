shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float power = 0.;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 src=textureLod(screen,uv,0.).rgb;
	vec3 near_avg=textureLod(screen,uv,2.4).rgb;
	vec3 far_avg=textureLod(screen,uv,4.15).rgb;
	vec3 hot=max(near_avg-.54,vec3(0.))*.23+max(far_avg-.41,vec3(0.))*.24;
	// Only the blade pass blooms. Keep the forest exposure and HUD untouched.
	COLOR=vec4(src+hot*vec3(1.05,.95,.78)*power*1.53,1.);
}
