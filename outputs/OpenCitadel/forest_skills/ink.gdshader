shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
void fragment(){
    vec3 rgb = COLOR.rgb;
    ALBEDO = OUTPUT_IS_SRGB ? rgb : pow(rgb, vec3(2.2));
    float a = COLOR.a;
    if (UV.x > -1.) {
        float r = max(0., 1. - length(UV - vec2(1.)));
        a *= r * r;
    }
    ALPHA = a;
}
