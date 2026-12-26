shader_type spatial;
render_mode cull_disabled;
// Shared relief atlas. Tile number doubles as a material mask, leaving all
// vertex channels free for pigment. No light or shadow passes per lamp.
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D radiance : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D grain_normal : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D orm : filter_linear_mipmap,repeat_disable;
uniform float elapsed=0.;
uniform float swing=0.;
uniform float purity=0.;
uniform float urgency=0.;
uniform bool small=false;
uniform bool arena=false;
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
	// Primary bending continues from branch to leaf. Only the tips flutter.
	if ((id==0. || id==8.) && local.y>3.6) {
		float bend=smoothstep(3.6,10.8,local.y);
		float gust=sin(.82*elapsed+dot(origin.xz,vec2(.22,.16)))+.31*sin(.49*t);
		VERTEX.xz+=vec2(.121,.055)*bend*gust;
	}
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
	// The low, unoccluded masonry and its railings remain solid. Select a
	// whole foreground tree by anchor, rather than cutting a vertical slice.
	float width=arena ? 14. : mix(9.57,8.714,smoothstep(15.,27.,length(player.xz)));
	float tree=float(COLOR.a<.78);
	float anchor=abs(pos.x)+.081*max(0.,pos.z-3.);
	cut=tree*smoothstep(.15,1.31,pos.z)*smoothstep(.83,1.75,local.y)*(1.-smoothstep(width,width+.77,anchor));
	height_at=local.y;
	dye=pow(max(COLOR.rgb,vec3(.0001)),vec3(.46));
	dye*=1.-.48*front*smoothstep(2.,5.,local.y);
	if (id==8.) {
		vec4 zone=textureLod(districts,origin.xz/vec2(textureSize(districts,0))+.5,0.);
		dye*=vec3(1.)+zone.r*vec3(-.04,.38,.68)+zone.g*vec3(.12,.51,-.25)+zone.b*vec3(-.47,.56,.52);
	}
}
void fragment(){
	if (sight.z>.12) {
		float focus=(1.-smoothstep(.73,2.03,length(sight.xy*vec2(1.,.83))))*smoothstep(.12,.72,sight.z);
		float threshold=fract(dot(floor(FRAGCOORD.xy),vec2(.75487767,.56984029)));
		if (max(focus,smoothstep(.36,.64,cut))>threshold)discard;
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
	float fill=.985-.47*smoothstep(8.,28.,spot);
	float band=sin(sample_at.x*1.17+sin(sample_at.z*1.4))*.075+.074*cos(sample_at.z*.84);
	vec3 cold=vec3(.287,.286,.394);
	vec3 moon=mix(vec3(.804,.626,.594),vec3(.54,.79,.93),purity);
	vec3 tone=cold+wrap*moon*(.88+.27*max(0.,n.y));
	tone+=band+rim*rim*vec3(.23,.074,.132);
	vec3 hue=a*tone*ao;
	vec3 spec=mix(vec3(.094,.071,.083),a*1.14,prop.b);
	hue+=spec*shine*(1.-prop.g*.73)*(.45+.78*wrap);
	if (id==2 || id==3)hue+=a*(.17+.24*rim);
	if(id==1)hue*=vec3(.66,.719,.735);
	if(id==0){
		vec2 coarse=vec2(dot(sample_at.xz,vec2(.47,.52)),sample_at.y*.41);
		vec2 noise=fract((floor(coarse*14.)*.215+floor(sample_at.z*.9))*vec2(.353,.91));
		float spot_grain=fract(32.4*dot(noise.yx+.114,noise));
		float variation=.048*sin(dot(sample_at,vec3(6.,3.8,4.4))+nm.x*2.)+.092*(spot_grain-.5);
		hue=mix(hue,a*vec3(.42,.38,.52),.21);
		hue=hue*vec3(.82,.78,.85)+vec3(.032,.023,.027)+variation*vec3(.52,.41,.36);
		float ridge=smoothstep(-.28,.37,nm.x-.56*nm.y)*smoothstep(.02,.84,n.y+.4);
		hue*=vec3(.944,.92,.93)*(.81+.24*prop.r);
		hue+=vec3(.085,.061,.053)*ridge*(.11+.82*wrap);
		hue+=vec3(.115,.028,.024)*(1.-purity)*(1.-smoothstep(.24,1.84,height_at))*rim;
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
	if (id==9 && height_at<1.46)hue+=vec3(.018,.046,.049);
	if(id==9 && height_at<1.28)hue*=vec3(1.03,.956,.982);
	if(id==8){
		hue*=mix(vec3(.786,.91,.94),vec3(.72,.88,.94),purity);
		hue*=.892+.114*wrap+.101*smoothstep(.1,.95,fract(UV.y*4.));
		hue+=vec3(.048,.012,.011)*smoothstep(3.,9.,height_at)*wrap;
		hue=mix(hue,vec3(.21,.46,.497)*hue.r,purity*.34);
	}
	if(id==2 || id==3)hue*=vec3(.817,.773,.741);
	if(id==4)hue+=vec3(.072,.081,.092)*wrap*.91;
	if(id>=13){
		vec3 glow=texture(radiance,UV).rgb;
		if(!OUTPUT_IS_SRGB)glow=pow(glow,vec3(.4545));
		if(id==13)hue+=glow*(.24+.28*wrap);
		if(id==15){
			float flame=.72+.097*sin(elapsed*3.+sample_at.x)+.041*cos(elapsed*4.23+sample_at.z);
			hue=(hue*.17+glow*flame+vec3(.44,.283,.121))*(.48+.54*dye.g);
		}
		if(id==14){
			if(purity>=.35)discard;
			// Follow the falling thread, then the wider channel over the root.
			float run=height_at*1.14-.34*(1.-smoothstep(1.28,1.61,height_at))*distance(sample_at.xz,vec2(1.5,9.5));
			float drop=fract(run+elapsed*1.39);
			float bead=1.-smoothstep(.015,.199,abs(drop-.43));
			hue=vec3(.602,.014,.086)+.31*glow+vec3(.19,.097,.091)*bead;
			hue+=vec3(.34,.49,.461)*shine+vec3(.22,.096,.091)*rim*rim;
		}
	}
	float flame=(1.-smoothstep(0.,3.21,spot))*.142;
	float flood=1.-smoothstep(.05,1.65,sample_at.y);
	hue+=a*(.036+.031*urgency)*vec3(.72,.11,.21);
	hue+=a*flame*vec3(1.,.61,.39);
	hue+=mix(vec3(.058,.002,.018),vec3(.004,.069,.076),purity)*flood;
	hue*=fill;
	hue=mix(hue,mix(vec3(.139,.051,.119),vec3(.071,.139,.174),purity),smoothstep(7.5,29.,-sight.z)*.69);
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	vec3 painted = OUTPUT_IS_SRGB?hue:pow(max(hue,vec3(.001)),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=clamp(prop.g,.24,.96);
	METALLIC=.63*prop.b;
	AO=mix(.72,1.,prop.r);
	SPECULAR=.26;
}
