shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// UV sets authored for each connected patch, packed R occlusion, G roughness, B metal.
uniform sampler2D pigment : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_disable;
uniform sampler2D crystal : source_color, filter_linear_mipmap, repeat_disable;
uniform bool nearby=true;
uniform float hurt = 0.0;
uniform float lava_light=0.;
uniform float aura = 0.0;
uniform float mood = 0.0;
// The inner, hot row of feathers brightens as the seal weakens.
varying vec3 body_pos;
uniform float opacity = 1.0;
uniform vec3 tell : source_color = vec3(1.,.65,.27);
uniform float cutoff = -1000.0;
// Dither only the pixels of geometry actually covering the knight.
// Projection is in view metres, so it follows orbit and zoom automatically.
uniform vec3 warrior_foot = vec3(0.,-1000.,0.);
#include "res://scripts/combat/strike_response.gdshaderinc"
varying vec3 site;
void vertex() {
    body_pos = VERTEX;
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
    vec3 n = normalize(NORMAL);
    if (nearby) {
        vec3 map=texture(detail,UV).rgb*2.-1.;
        n=normalize(n*max(.32,map.z)+.74*(TANGENT*map.x+BINORMAL*map.y));
    }
    if (!FRONT_FACING) {n = -n;}
    vec3 c=texture(pigment,UV).rgb;
    vec3 response=texture(orm,UV).rgb;
    vec3 magma=texture(crystal,UV).rgb;
    if (!OUTPUT_IS_SRGB) {
        c=pow(max(c,vec3(.0015)),vec3(.45455));
        magma=pow(magma,vec3(.45455));
    }
    float edge=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.8);
    vec2 cell=floor(body_pos.xy*19.+body_pos.z*13.);
    float grain=fract(52.982*fract(dot(cell,vec2(.06711,.00583))))-.5;
    vec3 base=c*(1.+.046*grain)*mix(vec3(.94,.95,1.05),vec3(1.),lava_light);
    float heat_level=.57+.065*sin(TIME*3.2+body_pos.y*5.+body_pos.x*2.)+.13*lava_light+.19*clamp(aura,0.,1.);
    vec3 glow=magma*heat_level;
    float bounce=max(0.,-n.y)*lava_light;
    glow+=vec3(.8,.26,.046)*(edge*(.10+.17*lava_light)+.23*bounce)*(.36+.64*response.b);
    glow+=vec3(.08,.19,.39)*edge*(1.-lava_light);
    if (mood>.01) {
        float inner = smoothstep(.47,.95,abs(body_pos.x))*(1.-smoothstep(2.,3.68,abs(body_pos.x)));
        inner *= smoothstep(.74,1.62,body_pos.y);
        float hot = clamp((mood-.24)*1.84,0.,1.);
        vec3 heat = mix(vec3(1.,.36,.045),vec3(1.1,1.01,.81),hot);
        glow=mix(glow,heat*(.79+.21*max(0.,n.y)),inner*mood);
    }
    float brightest=max(c.r,max(c.g,c.b));
    float marker=smoothstep(.78,.98,brightest);
    glow+=c*marker*(.054+.083*max(0.,n.y));
    glow+=tell*(max(0.,aura)*(.26+edge*.44)*marker + .085*mood);
    vec3 surface=response;
    float polish=0.;

    float spectral=0.;
    #include "res://scripts/combat/lit_finish.gdshaderinc"
}
