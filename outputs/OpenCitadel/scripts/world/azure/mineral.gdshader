shader_type spatial;
render_mode cull_back;
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D luminescence : source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 sanctuary=vec3(1000.);
uniform float battle=0.;
uniform sampler2D relief : filter_linear_mipmap,repeat_disable;
uniform sampler2D orm : filter_linear_mipmap,repeat_disable;
uniform sampler2D lightmap : filter_linear,repeat_disable,hint_default_black;
uniform float inv_size;
uniform vec3 hero;
uniform int quality=2;
uniform float elapsed;
varying vec3 pos;
varying vec3 object;
varying vec3 occult;
varying float key;
varying float dim;
varying float variety;
varying float haze;
varying vec2 face_uv;
varying vec3 tint;
varying float phase;
varying vec3 bounce;
float noise(vec2 x){
	vec3 h=fract(x.xyx*vec3(.1031,.1151,.0913));
	h+=dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
void vertex(){
	object=VERTEX;
	vec2 p=vec2(UV.x,1.-UV.y)*vec2(4.,2.);
	key=floor(p.x)+4.*floor(p.y);
	face_uv=(fract(p)-.052)/.896;
	tint=COLOR.rgb;
	phase=dot(MODEL_MATRIX[3].xz,vec2(.35,.79));
	variety=fract(phase*3.711);
	dim=1.;
	// World-anchored light. Recess the background monument on reverse angles.
	if(INSTANCE_CUSTOM.b>.5){
		vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
		vec2 axis=MODEL_MATRIX[3].xz-sanctuary.xz;
		float front=dot(normalize(axis),eye);
		float support=1.-smoothstep(-.21,.40,front);
		VERTEX.y=VERTEX.y*support-1.8*(1.-support);
		dim=mix(1.,.62,battle);
	}
	if(key==3.||key==2.)VERTEX.x+=sin(phase+elapsed*1.16+VERTEX.y*.48)*.012*max(0.,VERTEX.y);
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(INSTANCE_CUSTOM.r>.5){
		vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
		float d=dot(pos.xz-hero.xz,eye);
		float roof=max(hero.y+.43+max(.28*d,-.88*d),1.15);
		float foot=MODEL_MATRIX[3].y;
		float ht=INSTANCE_CUSTOM.g*length(MODEL_MATRIX[1].xyz);
		float k=clamp((roof-foot)/max(.01,ht),0.,1.);
		VERTEX.y*=k;
		pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	}
	occult=mat3(VIEW_MATRIX)*(pos-hero-vec3(0.,.89,0.));
	haze=smoothstep(8.,32.,length(pos.xz-hero.xz));
	bounce=textureLod(lightmap,pos.xz*inv_size+.5,0.).rgb;
}
void fragment(){
	if(occult.z>.45 && occult.z<16.){
		float f=1.-smoothstep(.59,1.02,length(occult.xy*vec2(1.,.72)));
		if(fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))))<f*.93)discard;
	}
	vec3 n=normalize(NORMAL);
	vec3 m=texture(orm,UV).rgb;
	vec3 paint=texture(pigment,UV).rgb;
	if(!OUTPUT_IS_SRGB)paint=pow(paint,vec3(.45455));
	if(quality>0){
		vec3 q=texture(relief,UV).rgb*2.-1.;
		n=normalize(n+.59*(TANGENT*q.x+BINORMAL*q.y));
	}
	vec3 L=normalize(mat3(VIEW_MATRIX)*vec3(.54,.82,-.23));
	vec3 h=normalize(L+VIEW);
	float fres=pow(1.-clamp(dot(VIEW,n),0.,1.),3.);
	float spec=pow(max(dot(n,h),0.),mix(56.,6.,m.g));
	float glow=.92+.08*sin(elapsed*1.47+phase);
	vec3 vein=texture(luminescence,UV).rgb;
	if(!OUTPUT_IS_SRGB)vein=pow(vein,vec3(.45455));
	float lambert=max(0.,dot(n,L));
	vec3 rgb=tint*paint*(.49+.85*lambert)*(.6+.4*m.r);
	rgb+=vec3(.31,.56,.87)*(fres*.113+spec*(1.-m.g)*.67)*(1.+m.b);
	rgb+=bounce*(.056+.21*tint)*glow;
	if(key<.5){
		// Refract a ray through a second, offset cleavage plane in the same
		// trim island. No scene copy, transparent sorting or back-face pass.
		vec2 p=clamp(face_uv,vec2(.0),vec2(1.));
		vec2 ray=vec2(dot(VIEW,TANGENT),dot(VIEW,BINORMAL));
		vec2 inside=p+ray*(.142+.115*fres);
		vec2 back=abs(fract(inside*.5+.5)-.5)*2.;
		vec2 uv2=vec2((.052+back.x*.896)*.25,1.-(.052+.896*back.y)*.5);
		float seam=vein.b;
		float depth=.3;
		if(quality>0){
			float fissure=texture(luminescence,uv2).b;
			depth=OUTPUT_IS_SRGB?fissure:pow(fissure,.45455);
		}
		float edge=min(p.x,1.-p.x);
		float rim=1.-smoothstep(.001,.014+min(.026,fwidth(p.x)*.64),edge);
		float face=clamp(.45+.39*n.x+.28*n.y-.1*n.z,.03,.96);
		float crown=smoothstep(.73,.91,p.y);
		float heart=1.-smoothstep(.0,.38,abs(inside.x-.5+inside.y*.29-.09));
		float plum=smoothstep(.062,.23,tint.r-tint.g);
		vec3 light=mix(vec3(.17,.53,1.),vec3(.70,.27,1.),plum);
		float veil=step(.51,fract(dot(inside,vec2(.72,1.32))+.21*phase));
		float broken=.68+.23*face+.19*heart+.083*veil;
		float base=.21+.79*smoothstep(.0,.25,p.y);
		vec3 glass=tint*paint*(.46+1.05*face+.19*veil)*1.16;
		glass+=light*(.085+.26*depth+.24*heart*heart+.04*veil)*broken*glow;
		glass+=vec3(.31,.52,.87)*(.12+.15*face)*pow(1.-p.y,2.);
		vec3 ice=mix(vec3(.66,.84,1.),vec3(.92,.69,1.),plum);
		glass+=ice*(.24*seam+.061*veil+.185*crown+.265*fres+.32*spec);
		glass+=ice*rim*(.12+.32*face+.06*glow);
		float flake=noise(floor(object.xz*43.+object.y*vec2(9.,31.)));
		glass+=ice*step(.995,flake)*.29*heart;
		rgb=glass*(.78+.22*base);
		rgb=mix(rgb,rgb*vec3(.94,.87,.99),variety*.44);
	} else if(abs(key-2.)<.5){
		float gill=.5+.5*sin(face_uv.x*94.24);
		float sky=clamp(n.y*.62+.47,.0,1.);
		vec3 light=mix(vec3(.06,.59,.76),vec3(.15,1.,.69),variety);
		rgb=tint*paint*(.6+.38*lambert+.15*gill)+light*(.15+.24*vein.b+.06*gill)*glow;
		rgb*=mix(vec3(.68,.79,.94),vec3(.98,1.,.87),variety);
		rgb+=vec3(.49,.88,.84)*pow(vein.g,2.)*(.39+.14*glow);
		rgb+=vec3(.41,.79,.77)*fres*.29;
	} else if(abs(key-3.)<.5){
		rgb=tint*paint*(.7+.65*lambert)+tint*(.13+.31*vein.g);
		rgb+=bounce*.13+vec3(.065,.13,.17)*fres;
	} else if(abs(key-1.)<.5){
		float wet=(.41+.42*m.r+.27*abs(n.z));
		rgb*=vec3(.76,.86,.97)*wet;
		rgb+=vec3(.042,.107,.17)*fres+vein.b*(bounce+.12)*.56;
		if(pos.y<.1)rgb=rgb*vec3(.47,.75,.81)+vec3(.015,.10,.14);
	} else if(abs(key-6.)<.5){
		rgb=tint*(.64+.54*vein.g*glow)+.24*pow(tint,vec3(4.));
	} else {
		rgb+=vec3(.16,.11,.057)*spec+vec3(.04,.09,.15)*fres;
	}
	rgb*=dim*(.72+.28*smoothstep(-.08,.26,object.y));
	// Preserve colour above the shoulder of the brightest edges.
	vec3 hot=max(rgb-.79,vec3(0.));
	rgb=min(rgb,vec3(.79))+.21*hot/(.21+hot);
	rgb=mix(rgb,vec3(.038,.115,.197),haze*.86);
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	NORMAL=n;
	vec3 painted = OUTPUT_IS_SRGB?rgb:pow(max(rgb,vec3(.0)),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(mix(.49,.77,float(key<.5)),.89,radiance_keep);
	ROUGHNESS=clamp(m.g,.24,.96);
	METALLIC=.63*m.b;
	AO=mix(.72,1.,m.r);
	SPECULAR=.26;
}
