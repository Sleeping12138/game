shader_type spatial;
render_mode unshaded, cull_disabled;
// Shared relief atlas. Tile number doubles as a material mask, leaving all
// vertex channels free for pigment. No light or shadow passes per lamp.
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D grain_normal : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D orm : filter_linear_mipmap,repeat_disable;
uniform float elapsed=0.;
uniform float swing=0.;
uniform float purity=0.;
uniform float urgency=0.;
uniform bool small=false;
uniform vec3 player;
uniform sampler2D districts : filter_linear,repeat_disable;
varying vec3 sight;
varying vec3 sample_at;
varying float cut;
varying float color_id;
varying vec3 dye;
varying float height_at;
void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	vec3 local=VERTEX;
	float id=dot(floor(vec2(UV.x,1.-UV.y)*4.),vec2(1.,4.));
	color_id=id;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float t=elapsed+dot(p.xz,vec2(.52,.27));
	if (id==8. || id==9.){
		float blade=smoothstep(.025,.79,local.y);
		VERTEX.xz+=vec2(.076,.039)*blade*(sin(t)+.26*cos(t*3.));
	}
	if (id==0. && local.y<2.4){
		VERTEX.y+=.035*sin(1.87*elapsed-length(local.xz)*1.66+local.x)*smoothstep(.0,.96,local.y)*(1.-purity);
	}
	if (id==10. || id==11.) VERTEX.z+=.038*sin(t*1.25+VERTEX.y*3.42)*(fract(UV.y*4.)-.12);
	if (id==14. && local.y>1.41)VERTEX.x+=.008*sin(elapsed*4.+local.y*3.);
	sample_at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	sight=mat3(VIEW_MATRIX)*(sample_at-player-vec3(0.,.96,0.));
	vec3 pos=mat3(VIEW_MATRIX)*((origin-player)*vec3(1.,0.,1.));
	float front=smoothstep(.13,1.34,pos.z);
	float width=mix(14.63,7.74,smoothstep(15.,27.,length(player.xz)));
	cut=front*smoothstep(1.19,2.14,local.y)*smoothstep(1.955,3.46,local.y+max(0.,6.25-abs(pos.x)))*(1.-smoothstep(width,width+1.86,abs(pos.x)));
	height_at=local.y;
	dye=pow(max(COLOR.rgb,vec3(.0001)),vec3(.46));
	dye*=1.-.36*front*smoothstep(2.,5.,local.y);
	if (id==8.) {
		vec4 zone=textureLod(districts,origin.xz/vec2(textureSize(districts,0))+.5,0.);
		dye*=vec3(1.)+zone.r*vec3(-.04,.38,.68)+zone.g*vec3(.12,.51,-.25)+zone.b*vec3(-.47,.56,.52);
	}
}
void fragment(){
	if (sight.z>.12) {
		float focus=(1.-smoothstep(.73,2.03,length(sight.xy*vec2(1.,.83))))*smoothstep(.12,.72,sight.z);
		if (max(focus,cut)>fract(dot(floor(FRAGCOORD.xy),vec2(.75487767,.56984029))))discard;
	}
	int id=int(color_id+.5);
	vec3 a=texture(pigment,UV).rgb;
	if(!OUTPUT_IS_SRGB)a=pow(a,vec3(.4545));
	a*=dye;
	vec3 prop=texture(orm,UV).rgb;
	vec3 nm=vec3(0.,0.,1.);
	if(!small){
		nm.xy=texture(grain_normal,UV).xy*2.-1.;
		nm.xy*=.68;
		nm.z=sqrt(max(.01,1.-dot(nm.xy,nm.xy)));
	}
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*(mat3(TANGENT,BINORMAL,NORMAL)*nm));
	vec3 view=normalize(INV_VIEW_MATRIX[3].xyz-sample_at);
	if(dot(n,view)<0.) n=-n;
	vec3 l=normalize(vec3(-.59,.82,-.56));
	float d=dot(n,l);
	float wrap=smoothstep(-.51,.91,d);
	float glint=max(0.,dot(n,normalize(l+view)));
	float shine=pow(glint,mix(48.,6.,prop.g));
	float rim=1.-max(0.,dot(n,view));
	float ao=mix(.71,1.,prop.r);
	float spot=length(sample_at.xz-player.xz);
	float fill=.97-.42*smoothstep(8.,28.,spot);
	float band=sin(sample_at.x*1.17+sin(sample_at.z*1.4))*.075+.074*cos(sample_at.z*.84);
	vec3 cold=vec3(.317,.29,.383);
	vec3 moon=mix(vec3(.787,.634,.599),vec3(.54,.79,.93),purity);
	vec3 tone=cold+wrap*moon*(.88+.27*max(0.,n.y));
	tone+=band+rim*rim*vec3(.23,.074,.132);
	vec3 hue=a*tone*ao;
	vec3 spec=mix(vec3(.094,.071,.083),a*1.14,prop.b);
	hue+=spec*shine*(1.-prop.g*.73)*(.45+.78*wrap);
	if (id==2 || id==3)hue+=a*(.17+.24*rim);
	if(id==1)hue*=vec3(.695,.733,.705);
	if(id==0){
		float bark=sin(UV.x*300.+3.1*sin(UV.y*51.)+4.75*nm.x);
		float streaks=sin(UV.x*164.+sin(UV.y*28.)*4.6+sin(UV.y*63.)*1.81+nm.x*3.);
		hue*=vec3(.925,.925,.904)*(.93+.047*bark+.085*streaks);
		if(!small){
			float edge=smoothstep(.61,.96,streaks+bark*.22);
			hue+=vec3(.103,.066,.041)*edge*(.17+wrap*.83)*smoothstep(.03,.49,n.y+.21);
		}
		hue+=vec3(.125,.024,.023)*(1.-purity)*(1.-smoothstep(.24,1.84,height_at))*rim;
	}
	if(id==12)hue=mix(hue,hue.b*vec3(.69,.756,.94),.54);
	if(id==4||id==5||id==7||id==12||id==2){
		vec3 q=floor(sample_at*12.);
		float stain=fract(dot(fract(q*.133),fract(q.yzx*.241)*21.3));
		float age=smoothstep(.58,.9,.24*stain+.37*sin(dot(q,vec3(.372,.18,.2)))+.39*cos(dot(q,vec3(.2,.059,.148))));
		hue*=.92+.139*stain;
		hue=mix(hue,vec3(.166,.215,.162)*(.77+wrap*.52),age*(id==5?.52:.29));
	}
	if(id==1){
		vec3 cell=floor(sample_at*10.75);
		vec3 noise=fract(cell*vec3(.12891,.17231,.10501));
		noise+=dot(noise,noise.zyx+31.7);
		float fleck=fract((noise.x+noise.y)*noise.z);
		float weather=.5+.24*sin(dot(cell,vec3(.74,-.045,.13)))+.24*cos(dot(cell,vec3(.14,.445,.51)));
		hue*=.774+.096*prop.r+.052*nm.x+.081*weather+.121*fleck;
		hue+=vec3(.095,.074,.06)*smoothstep(.719,.917,fleck*.54+weather*.46)*wrap;
		hue+=vec3(.096,.019,.012)*(1.-purity)*max(-n.y,0.);
	}
	if (id==9 && height_at<1.46)hue+=vec3(.019,.079,.067);
	if(id==9 && height_at<1.28)hue*=vec3(1.15,1.18,1.01);
	if(id==8){
		hue*=mix(vec3(.824,.89,.96),vec3(.72,.88,.94),purity);
		hue=mix(hue,vec3(.21,.46,.497)*hue.r,purity*.34);
	}
	if(id==2 || id==3)hue*=vec3(.817,.773,.741);
	if(id==4)hue+=vec3(.072,.081,.092)*wrap*.91;
	if(id==14 && height_at<2.4 && height_at>0.)hue*=.89;
	if(id==15) hue=mix(vec3(1.,.435,.137),vec3(1.,.91,.49),.67+.19*sin(elapsed*3.+sample_at.x));
	if(id==14){
		float drip=fract(height_at*.48+elapsed*.799);
		hue=vec3(.87,.012,.101)+vec3(.31,.26,.21)*smoothstep(.66,.98,drip)+vec3(.43,.51,.43)*shine;
		hue+=vec3(.26,.096,.054)*rim*rim;
		if(distance(sample_at.xz,vec2(1.5,9.5))<4.75){
			if(purity>.35)discard;
		}else{
			hue=mix(hue*vec3(.79,.79,.87)+.16*a,vec3(.18,.68,.71),purity);
		}
	}
	float flame=(1.-smoothstep(0.,3.21,spot))*.142;
	float flood=1.-smoothstep(.05,1.65,sample_at.y);
	hue+=a*(.07+.12*urgency)*vec3(.72,.11,.21);
	hue+=a*flame*vec3(1.,.61,.39);
	hue+=mix(vec3(.058,.002,.018),vec3(.004,.069,.076),purity)*flood;
	hue*=fill;
	hue=mix(hue,mix(vec3(.154,.045,.111),vec3(.071,.139,.174),purity),smoothstep(7.5,29.,-sight.z)*.69);
	ALBEDO=OUTPUT_IS_SRGB?hue:pow(max(hue,vec3(.001)),vec3(2.2));
}
