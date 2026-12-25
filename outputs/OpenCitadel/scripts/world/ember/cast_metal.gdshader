shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D pigment : filter_linear_mipmap, repeat_disable;
uniform sampler2D pore : filter_linear_mipmap, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap, repeat_disable;
uniform sampler2D ember : filter_linear_mipmap, repeat_disable;
uniform sampler2D heatmap : filter_linear_mipmap, repeat_disable;
uniform float clock;
uniform vec3 hero;
uniform int grade=2;
uniform float seal;
uniform float stage;
varying vec3 wp;
varying vec3 n0;
varying vec3 t0;
varying vec3 b0;
varying float cut;
varying float dim;
void vertex(){
 vec3 n=NORMAL,t=TANGENT,b=BINORMAL;
 if(INSTANCE_CUSTOM.x>.01){
  float angle=(INSTANCE_CUSTOM.x-.5)*6.*clock;
  vec2 v=vec2(cos(angle),sin(angle));
  mat2 rotation=mat2(v,vec2(-v.y,v.x));
  VERTEX.xy=rotation*VERTEX.xy;
  n.xy=rotation*n.xy;t.xy=rotation*t.xy;b.xy=rotation*b.xy;
 }
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 cam=normalize(INV_VIEW_MATRIX[2].xyz);
 mat3 m=mat3(MODEL_MATRIX);
 n0=normalize(m*(n/max(vec3(.00001),vec3(dot(m[0],m[0]),dot(m[1],m[1]),dot(m[2],m[2])))));
 t0=normalize(m*t);
 b0=normalize(m*b);
 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 cut=INSTANCE_CUSTOM.b;
 dim=INSTANCE_CUSTOM.g;
 if(cut>.72 && dot(root.xz-hero.xz,cam.xz)>1.25){VERTEX=vec3(0.);}
}
void fragment(){
 vec3 ray=normalize(INV_VIEW_MATRIX[2].xyz);
 vec3 sep=wp-hero-vec3(0.,.95,0.);
 float along=dot(sep,ray);
 if(wp.y>hero.y+.17 && along>.32 && length(sep-ray*along)<1.12+along*.071)discard;
 vec3 al=texture(pigment,UV).rgb;
 vec3 props=texture(orm,UV).rgb;
 vec3 hot=texture(ember,UV).rgb;
 vec3 nn=grade>0?texture(pore,UV).xyz*2.-1.:vec3(0,0,1);
 vec3 n=normalize(n0*nn.z+.67*t0*nn.x+.67*b0*nn.y);
 vec3 look=normalize(INV_VIEW_MATRIX[3].xyz-wp);
 vec3 f=textureLod(heatmap,wp.xz/202.+.5,1.7).rgb;
 vec2 a=textureLod(heatmap,wp.xz/202.+.5,3.04).rg;
 float heat=clamp(.27+f.r*1.63+f.g*4.44+a.x*.83+a.y*4.75,0.,1.);
 float pulse=.963+.054*sin(clock*2.3+wp.x*.66+wp.z*.32);
 float edge=pow(max(0.,1.-abs(dot(n,look))),3.);
 float bounce=clamp(.42+.55*dot(n,normalize(vec3(.52,-.84,-.44))),0.,1.);
 float key=clamp(dot(n,normalize(vec3(.24,.76,-.58))),0.,1.);
 float polish=(1.-props.g)*(.33+.76*props.b);
 float spec=pow(max(0.,dot(n,normalize(look+vec3(.07,.78,-.56)))),mix(46.,9.,props.g));
 vec3 tint=al*mix(vec3(.63,.68,.89),vec3(1.02,.84,.72),heat)*(.61+.55*key);
 tint+=vec3(.91,.68,.47)*polish*(spec*.73+edge*.29);
 tint+=vec3(.92,.305,.062)*heat*(.16+.27*polish+.4*edge)*bounce*pulse;
 tint+=vec3(.063,.086,.142)*key*(1.-heat)*.78;
 tint*=mix(.4,1.,props.r)*(1.-.4*f.b*(1.-smoothstep(1.,2.75,wp.y)));
 tint*=.77+.25*dim;
 tint+=hot*vec3(1.26,1.07,.91)*pulse;
 tint*=1.-.43*seal;
 float dist=length(hero.xz-wp.xz);
 tint*=1.-smoothstep(7.,21.,dist)*.46;
 tint=mix(tint,vec3(.119,.073,.112),smoothstep(13.,29.,dist)*.8);
 ALBEDO=OUTPUT_IS_SRGB?tint:pow(tint,vec3(2.2));
}
