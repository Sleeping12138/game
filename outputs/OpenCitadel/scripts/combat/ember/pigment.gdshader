shader_type spatial;
render_mode unshaded, cull_disabled;
// Model UVs are planar metre coordinates baked before skinning, so square
// highlights travel with each bone. The flat normal preserves the large cuts.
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
varying vec3 site;
void vertex() {
    body_pos = VERTEX;
    site = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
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
    if (!FRONT_FACING) {n = -n;}
    vec3 c = COLOR.rgb;
    c = pow(max(c,vec3(.0015)),vec3(.45455));
    float key = dot(n,normalize(vec3(-.48,.84,.52)));
    float sky = clamp(dot(n,normalize(vec3(.53,.77,-.33))),0.,1.);
    float edge = pow(clamp(1.-abs(n.z),0.,1.),2.8);
    float k = floor(clamp(.52+key*.55,0.,1.)*6.)/6.;
    vec2 cell=floor(UV*18.);
    float tile=fract(52.982*fract(dot(cell,vec2(.06711,.00583))));
    float grain=step(.81,tile)*.047 - step(tile,.155)*.04;
    vec3 shade = mix(vec3(.52,.55,.74),vec3(1.13,1.055,.99),k);
    vec3 col=c*(shade+grain);
    float dusk=clamp(dot(n,normalize(vec3(.50,-.73,.32))),0.,1.);
    col*=mix(vec3(.92,.95,1.04),vec3(1.),lava_light);
    col+=vec3(.73,.23,.033)*(edge*(.10+.33*lava_light)+dusk*dusk*(.12+.49*lava_light));
    col+=vec3(.23,.44,.77)*(edge*.18+sky*sky*.11);
    if (mood>.01) {
        float inner = smoothstep(.47,.95,abs(body_pos.x))*(1.-smoothstep(2.,3.68,abs(body_pos.x)));
        inner *= smoothstep(.74,1.62,body_pos.y);
        float hot = clamp((mood-.24)*1.84,0.,1.);
        vec3 heat = mix(vec3(1.,.36,.045),vec3(1.1,1.01,.81),hot);
        col=mix(col,heat*(.75+.23*k),inner*mood);
    }
    float brightest=max(c.r,max(c.g,c.b));
    float marker=smoothstep(.78,.98,brightest);
    col+=c*marker*(.14+.18*sky);
    col+=tell*(max(0.,aura)*(.26+edge*.44)*marker + .085*mood);
    col=mix(col,vec3(1.,.85,.70),clamp(hurt*.88,0.,1.));
    ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col,vec3(0.)),vec3(2.2));
}
