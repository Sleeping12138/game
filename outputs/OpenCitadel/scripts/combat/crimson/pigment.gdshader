shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// UV is the baked chart. UV2 carries flexibility and independent strand phase.
uniform sampler2D dye : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D surface_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_disable;
uniform bool bump=false;
uniform float silk_clock=0.;
uniform float gesture=0.;
uniform float hurt = 0.0;
uniform float aura = 0.0;
uniform float mood = 0.0;
uniform float night = 0.0;
uniform int apparition = 0;
uniform float opacity = 1.0;
uniform vec3 tell : source_color = vec3(1.,.65,.27);
uniform float cutoff = -1000.0;
// Dither only the pixels of geometry actually covering the knight.
// Projection is in view metres, so it follows orbit and zoom automatically.
uniform vec3 warrior_foot = vec3(0.,-1000.,0.);
#include "res://scripts/combat/strike_response.gdshaderinc"
varying vec3 site;
// 40 affine matrices. Use all four original glTF influences.
uniform bool court_pose=false;
uniform highp vec4 joint_rows[120];
void vertex() {
    if (court_pose) {
        ivec4 j=ivec4(BONE_INDICES)*3;
        vec4 w=BONE_WEIGHTS;
        vec4 x=joint_rows[j.x]*w.x+joint_rows[j.y]*w.y+joint_rows[j.z]*w.z+joint_rows[j.w]*w.w;
        vec4 y=joint_rows[j.x+1]*w.x+joint_rows[j.y+1]*w.y+joint_rows[j.z+1]*w.z+joint_rows[j.w+1]*w.w;
        vec4 z=joint_rows[j.x+2]*w.x+joint_rows[j.y+2]*w.y+joint_rows[j.z+2]*w.z+joint_rows[j.w+2]*w.w;
        mat3 basis=transpose(mat3(x.xyz,y.xyz,z.xyz));
        float sign_b=sign(dot(cross(NORMAL,TANGENT),BINORMAL));
        VERTEX=basis*VERTEX+vec3(x.w,y.w,z.w);
        NORMAL=normalize(basis*NORMAL);
        TANGENT=normalize(basis*TANGENT);
        BINORMAL=normalize(cross(NORMAL,TANGENT))*sign_b;
    }
    float flutter=UV2.y*6.283185+silk_clock*3.56;
    float weight=UV2.x*(.026+.031*clamp(gesture,0.,1.))*smoothstep(.0,.16,VERTEX.y);
    VERTEX.xz+=weight*vec2(sin(flutter+VERTEX.y*1.7),.66*sin(flutter*1.38+VERTEX.x));
    VERTEX.y+=weight*.31*cos(flutter*.93+VERTEX.z);
    if (apparition==2 || apparition==3) {
        float hem=1.-smoothstep(.1,1.38,VERTEX.y);
        VERTEX.y+=hem*(.57+.22*sin(VERTEX.x*7.+VERTEX.z*4.));
        VERTEX.xz*=1.+hem*.15;
    }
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
    if (bump) {
        vec2 slope=texture(relief,UV).rg*2.-1.;
        n=normalize(n*sqrt(max(.08,1.-dot(slope,slope)))+.68*(slope.x*TANGENT+slope.y*BINORMAL));
    }
    if (!FRONT_FACING) {n = -n;}
    vec4 orm=texture(surface_map,UV);
    vec3 c=texture(dye,UV).rgb;
    if (!OUTPUT_IS_SRGB) c=pow(max(c,vec3(.0001)),vec3(.45455));
    float edge=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),2.7);
    vec3 base=pow(max(c,vec3(.0001)),vec3(.91))*(1.-night*.15);
    vec3 glow=vec3(1.,.43,.32)*edge*(.13+.21*orm.b)+c*orm.a*.74;
    float marker=smoothstep(.78,.98,max(c.r,max(c.g,c.b)));
    glow+=tell*(max(0.,aura)*(.26+edge*.44)*marker+.32*mood);
    float spectral=float(apparition==2 || apparition==3);
    if (spectral>.5) {
        float shade=clamp(.5+n.y*.42,0.,1.);
        base=apparition==2 ? mix(vec3(.19,.07,.21),vec3(.84,.27,.33),shade) : mix(vec3(.36,.51,.64),vec3(.96,.975,.92),shade);
        glow+=vec3(.4,.49,.64)*edge;
    } else if (apparition==4) {
        base=mix(base,vec3(.92,.69,.47),.22);
    }
    vec3 surface=orm.rgb;
    float polish=0.;

    #include "res://scripts/combat/lit_finish.gdshaderinc"
}
