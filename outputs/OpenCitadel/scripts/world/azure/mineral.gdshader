shader_type spatial;
render_mode unshaded,cull_back,shadows_disabled;
uniform sampler2D pigment : source_color,filter_linear_mipmap,repeat_disable;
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
	vec3 L=normalize(vec3(.48,.88,.25));
	vec3 h=normalize(L+VIEW);
	float fres=pow(1.-clamp(dot(VIEW,n),0.,1.),3.);
	float spec=pow(max(dot(n,h),0.),mix(56.,6.,m.g));
	float glow=.86+.14*sin(elapsed*1.65+phase);
	float lambert=max(0.,dot(n,L));
	vec3 rgb=tint*paint*(.49+.85*lambert)*(.6+.4*m.r);
	rgb+=vec3(.31,.56,.87)*(fres*.113+spec*(1.-m.g)*.67)*(1.+m.b);
	rgb+=bounce*(.09+.25*tint)*glow;
	if(key<.5){
		// View-dependent interior planes under the outer facet. The depth buffer
		// stays opaque, so intersections and rings retain a single depth order.
		vec2 p=face_uv;
		float rim=1.-smoothstep(.001,.036,min(p.x,1.-p.x));
		vec2 ray=vec2(dot(VIEW,TANGENT),dot(VIEW,BINORMAL));
		vec2 j=p+ray*(.16+.16*fres);
		float keel=abs(j.x-.48+.09*sin(8.*j.y+phase));
		float core=1.-smoothstep(.0,.48,keel);
		float flake=fract(j.y*1.84+j.x*.44+.09*sin(elapsed*.51+phase));
		float chip=abs(fract(j.y*2.7-j.x*.64+.041*phase)-.5);
		float caustic=(1.-smoothstep(.0,.024,chip))*(.22+.78*core);
		float glitter=noise(floor(object.xz*37.+object.y*vec2(11.,37.)));
		float band=smoothstep(.64,.98,flake);
		vec3 cold=mix(vec3(.14,.66,1.),vec3(1.,.34,.95),smoothstep(.12,.42,tint.r-tint.g));
		float facet=clamp(.48+.49*n.x+.28*n.y,.03,1.);
		rgb=tint*paint*(.48+.79*facet+.14*band)+vec3(.032,.008,.14);
		rgb+=cold*(.44*core*core+.18*band+.14*paint.r)*(.69+.31*facet)*glow;
		rgb+=vec3(.68,.91,1.)*(rim*(.18+.46*facet)+fres*.51+caustic*.29+spec*.53);
		rgb+=vec3(.69,.66,1.)*(.30*step(.992,glitter)+.048*core);
	} else if(abs(key-2.)<.5){
		float spots=noise(floor(face_uv*15.));
		vec2 cell=fract(face_uv*15.)-.5;
		float star=(1.-smoothstep(.1,.255,length(cell)))*step(.71,spots);
		rgb=tint*paint*(.85+.47*lambert)+vec3(.32,.73,.67)*(.21+.78*star+.49*fres)*glow;
	} else if(abs(key-3.)<.5){
		rgb=tint*paint*(.86+.62*lambert)+vec3(.024,.12,.13)*smoothstep(.16,.54,tint.g);
	} else if(abs(key-6.)<.5){
		rgb=tint*(.86+.34*glow)+.24*pow(tint,vec3(4.));
	}
	rgb=mix(rgb,vec3(.028,.09,.18),haze*.79);
	ALBEDO=OUTPUT_IS_SRGB?rgb:pow(max(rgb,vec3(.0)),vec3(2.2));
}
