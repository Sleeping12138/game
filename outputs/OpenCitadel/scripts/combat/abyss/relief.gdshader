shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform bool distant = false;
uniform float hurt = 0.0;
uniform float aura = 0.0;
uniform float mood = 0.0;
uniform float night = 0.0;
uniform float opacity = 1.0;
uniform vec3 tell : source_color = vec3(1.,.65,.27);
uniform float cutoff = -1000.0;
// Dither only the pixels of geometry actually covering the knight.
// Projection is in view metres, so it follows orbit and zoom automatically.
uniform vec3 warrior_foot = vec3(0.,-1000.,0.);
uniform sampler2D pigment : filter_linear_mipmap, repeat_disable;
uniform sampler2D carving : filter_linear_mipmap, repeat_disable;
uniform sampler2D pack_orm : filter_linear_mipmap, repeat_disable;
uniform sampler2D veins : filter_linear_mipmap, repeat_disable;
uniform float clock_face = 0.0;
#include "res://scripts/combat/strike_response.gdshaderinc"
varying vec3 site;
void vertex() {
    VERTEX = strike_pose(VERTEX,MODEL_MATRIX,MODEL_NORMAL_MATRIX);
    site = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
uniform vec3 finish_bias=vec3(0.); // flesh, cloth, polished shell
void fragment() {
    if (site.y < cutoff) { discard; }
    float fade = opacity;
    if (warrior_foot.y > -90.) {
        vec3 local = (VIEW_MATRIX * vec4(site-warrior_foot,0.)).xyz;
        vec3 rise = (VIEW_MATRIX * vec4(0.,1.72,0.,0.)).xyz;
        float height = clamp(dot(local.xy,rise.xy)/max(dot(rise.xy,rise.xy),.01),0.,1.);
        float gap = length(local.xy-rise.xy*height);
        float depth = local.z-rise.z*height;
        float cover = smoothstep(.18,.62,depth) * (1.-smoothstep(.37,.76,gap));
        fade *= 1.-.87*cover;
    }
    if (fade < 1.0 && fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(.06711,.00583)))) > fade) {discard;}
    vec2 panel = floor(UV*4.0);
    float m = panel.x+panel.y*4.;
    float crystal = float(abs(m-2.)<.1);
    float ember = float(abs(m-13.)<.1);
    float ghost = float(abs(m-14.)<.1);
    vec3 c=pow(max(COLOR.rgb,vec3(.0002)),vec3(.454545));
    vec3 energy=texture(veins,UV).rgb;
    vec3 maps=texture(pack_orm,UV).rgb;
    vec3 n=normalize(NORMAL);
    vec3 al=vec3(.89);
    if (!distant) {
        al=texture(pigment,UV).rgb;
        vec2 slope=texture(carving,UV).rg*2.-1.;
        n=normalize(n+(TANGENT*slope.x+BINORMAL*slope.y)*(.66-.36*crystal));
    }
    if (!FRONT_FACING) n=-n;
    float edge=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.5);
    float metal=maps.b;
    vec3 base=c*(.32+.79*al)*(1.-night*.20);
    vec3 glow=vec3(.045,.069,.09)*c*(1.-metal)+energy*(c*.71+vec3(.17))*(.34+ghost*.20+ember*.12);
    glow+=vec3(.11,.23,.38)*edge*(.46+metal*.68);
    if (crystal>.5) {
        vec2 coords=fract(UV*4.);
        vec2 slide=clamp(coords+n.xy*(.032+.095*edge),vec2(.062),vec2(.938));
        vec3 band=texture(veins,(panel+slide)*.25).rgb;
        float thread=fract(.47*coords.x+.82*coords.y-.125*clock_face+n.y*.083);
        float flow=smoothstep(.38,.49,thread)*(1.-smoothstep(.49,.59,thread));
        base*=vec3(.71,.63,1.)*(.9+.20*flow);
        glow+=band*vec3(.31,.28,.47)*(.44+.48*flow+.54*aura);
        glow+=vec3(.28,.17,.56)*edge+vec3(.10,.03,.13)*flow;
    }
    float bright=max(c.r,max(c.g,c.b));
    glow+=tell*(max(0.,aura)*(.26+.55*edge)*smoothstep(.61,.94,bright)+.32*mood);
    vec3 surface=vec3(maps.r,mix(maps.g,.18,crystal),metal);
    float polish=crystal;

    float spectral=ghost;
    #include "res://scripts/combat/lit_finish.gdshaderinc"
}
