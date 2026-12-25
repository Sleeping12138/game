shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, fog_disabled;
varying vec3 pos;
uniform vec3 hero;
void vertex() {
    pos=VERTEX;
}
float tile(vec2 p) {
    return fract(52.982*fract(dot(p,vec2(.06711,.00583))));
}
void fragment() {
    vec2 uv=pos.xz;
    float dist=length(uv-.25*hero.xz);
    float patch=tile(floor(uv*7.));
    float cell=tile(floor(uv*.95));
    float beam=clamp(1.-dist*.113,0.,1.);
    vec3 bottom=vec3(.026,.064,.112);
    vec3 upper=vec3(.075,.218,.264);
    vec3 stone=mix(bottom,upper,beam)*(.89+.139*patch+.124*cell);
    float grid=step(.961,max(fract(uv.x),fract(uv.y)));
    stone+=vec3(.021,.044,.057)*grid*beam;
    stone+=vec3(.033,.087,.097)*max(0.,1.-length(uv-hero.xz)*.37);
    ALBEDO=OUTPUT_IS_SRGB?stone:pow(stone,vec3(2.2));
}
