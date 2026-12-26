shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D pigment : source_color, filter_linear_mipmap;
uniform float strength = 1.0;
void fragment(){
    float rim = pow(1.0 - max(dot(NORMAL, VIEW),0.), 1.5);
    float band = smoothstep(.38, .93, texture(pigment, UV).g);
    vec3 mist = mix(vec3(.26,.78,.87),vec3(.88,.995,1.),max(band,rim));
    ALBEDO = OUTPUT_IS_SRGB ? mist : pow(mist,vec3(2.2));
    ALPHA = strength * (.29 + rim * .56);
}
