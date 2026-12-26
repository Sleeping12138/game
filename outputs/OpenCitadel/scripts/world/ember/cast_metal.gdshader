shader_type spatial;
render_mode cull_back;
uniform sampler2D pigment : filter_linear_mipmap, repeat_disable;
uniform sampler2D pore : filter_linear_mipmap, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap, repeat_disable;
uniform sampler2D ember : filter_linear_mipmap, repeat_disable;
uniform sampler2D heatmap : filter_linear_mipmap, repeat_disable;
uniform sampler2D mineral:filter_linear_mipmap,repeat_enable;
uniform float clock;
uniform vec3 hero;
uniform vec2 arena;
uniform int grade=2;
uniform float seal;
uniform float stage;
varying vec3 wp;
varying vec3 n0;
varying vec3 t0;
varying vec3 b0;
varying float cut;
varying float dim;
varying float finish;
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
 finish=INSTANCE_CUSTOM.a;
 if(cut>.3 && cut<.66){
  // Distant and reverse shots must retire hanging chains with their supports.
  if((distance(hero.xz,arena)>24. && dot(arena-hero.xz,normalize(cam.xz))>9.) ||
    (seal>.12 && dot(root.xz-arena,normalize(cam.xz))>1.89))VERTEX=vec3(0.);
 }
 if(finish>.36 && finish<.7 && distance(root.xz,hero.xz)<1.24)VERTEX=vec3(0.);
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
 vec3 n=normalize(n0*nn.z+.52*t0*nn.x+.52*b0*nn.y);
 vec4 damage=grade>0?texture(mineral,vec2(wp.x+.57*wp.z,wp.y+.41*wp.z)*.231):vec4(.5,.5,0.,.5);
 al*=.83+.34*damage.r-.29*damage.b*(1.-props.b);
 vec3 half_sun=normalize(vec3(.53,.68,-.51));
 vec3 look=normalize(INV_VIEW_MATRIX[3].xyz-wp);
 vec3 f=textureLod(heatmap,wp.xz/202.+.5,1.7).rgb;
 vec2 a=textureLod(heatmap,wp.xz/202.+.5,3.04).rg;
 float heat=clamp(.12+f.r*1.36+f.g*3.28+a.x*.54+a.y*3.48,0.,1.);
 float under=1.-smoothstep(-.68,2.64,wp.y);
 float hot_lip=clamp(under*(.88*f.r+.35*a.x)+f.g*.55,0.,1.);
 float pulse=.963+.054*sin(clock*2.3+wp.x*.66+wp.z*.32);
 float edge=pow(max(0.,1.-abs(dot(n,look))),3.);
 float bounce=clamp(.42+.55*dot(n,normalize(vec3(.52,-.84,-.44))),0.,1.);
 float key=clamp(dot(n,normalize(vec3(.24,.76,-.58))),0.,1.);
 float polish=(1.-props.g)*(.33+.76*props.b);
 float spec=pow(max(0.,dot(n,normalize(look+vec3(.07,.78,-.56)))),mix(46.,9.,props.g));
 vec3 tint=al*mix(vec3(.63,.68,.84),vec3(1.02,.84,.72),heat)*(.41+.64*key);
 float striking=abs(dot(n,half_sun));
 float notch=pow(1.-striking,4.)*props.b*smoothstep(.25,.72,damage.g);
 tint+=vec3(.765,.494,.221)*(.46*notch+.081*edge);
 tint+=vec3(.91,.68,.47)*polish*(spec*.73+edge*.29);
 tint+=vec3(.92,.305,.062)*heat*(.19+.36*polish+.5*edge)*bounce*pulse;
 tint+=vec3(1.,.276,.034)*hot_lip*pulse*(.36+.39*bounce+.42*edge)*(.63+.55*damage.g);
 tint+=vec3(.79,.38,.128)*max(0.,n.y)*heat*spec*.47;
 tint+=vec3(.063,.086,.142)*key*(1.-heat)*.78;
 tint*=mix(.4,1.,props.r)*(1.-.4*f.b*(1.-smoothstep(1.,2.75,wp.y)));
 if(finish<.36){
  tint*=vec3(.64,.61,.63);
  tint+=vec3(.64,.291,.106)*(.24*edge+.49*spec+.24*hot_lip);
 }else if(finish<.7){
  tint+=vec3(.35,.161,.047)*edge*(.26+heat*.56);
 }
 tint*=.77+.25*dim;
 tint+=hot*vec3(1.02,.915,.81)*pulse*(.78+.28*damage.r);
 tint*=mix(.53,1.,smoothstep(.0,.16,dim));
 tint*=mix(.67,1.,smoothstep(.43,.96,dim));
 tint*=1.-.43*seal;
 float dist=length(hero.xz-wp.xz);
 tint*=1.-smoothstep(7.,21.,dist)*.46;
 tint=mix(tint,vec3(.137,.087,.129),smoothstep(11.,28.,dist)*.82);
 tint=mix(tint,vec3(.121,.074,.114),smoothstep(5.,14.,wp.y)*smoothstep(7.,19.,dist)*.46);
 // Local bounce, lamp colors and animated heat remain visible in shadow.
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	vec3 painted = OUTPUT_IS_SRGB?tint:pow(tint,vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=clamp(props.g,.24,.96);
	METALLIC=.63*props.b;
	AO=mix(.72,1.,props.r);
	SPECULAR=.26;
}
