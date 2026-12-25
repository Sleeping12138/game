shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D seam_map:filter_linear_mipmap,repeat_enable;
uniform float clock;
uniform sampler2D heatmap:filter_linear_mipmap,repeat_disable;
uniform vec3 observer;
uniform bool plan_view = false;
uniform float focus = 0.;
uniform float furnace=0.;
uniform float press=0.;
uniform float impact_time=0.;
uniform float strike=0.;
varying vec3 p;
varying vec3 normal_ws;
varying vec3 eye;
float h(vec3 a) {
	a=fract(a*vec3(.1031,.1030,.0973)); a+=dot(a,a.yxz+33.3);
	return fract((a.x+a.y)*a.z);
}
void vertex(){
	int motion=int(UV2.x+.5);
	float rate=UV2.y;
	if(motion==1 || motion==5) {
		float turn=clock*rate;
		if(motion==5)turn+=rate*2.*furnace;
		vec2 axis=vec2(cos(turn),sin(turn));
		mat2 rotor=mat2(axis,vec2(-axis.y,axis.x));
		VERTEX.xy=UV+rotor*(VERTEX.xy-UV);
		NORMAL.xy=rotor*NORMAL.xy;
	} else if(motion==2) {
		VERTEX.y+=press;
	} else if(motion==3) {
		VERTEX.x+=rate*sin(clock*.46);
	} else if(motion==4) {
		float fall=clamp((UV.y-VERTEX.y)*.26,0.,1.);
		VERTEX.z+=fall*(.19*sin(clock*1.62+VERTEX.x*2.+fall*4.)+.1);
		VERTEX.x+=fall*.125*sin(clock*1.9+fall*4.);
	} else if(motion==6) {
		float j=fract(abs(rate)*5.796);
		float t=impact_time;
		float life=clamp(t/(.41+.45*j),0.,1.);
		VERTEX.x+=sign(rate)*(.29+life*(.71+j)*1.54);
		VERTEX.y+=t*(3.2+2.3*j)-8.5*t*t;
		VERTEX.z+=life*j*1.7;
		if(life>=1.)VERTEX.y-=100.;
	}
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_ws=normalize(mat3(MODEL_MATRIX)*NORMAL);
	eye=INV_VIEW_MATRIX[3].xyz-p;
}
void fragment(){
	// Clear only the portion actually between the lens and the walking knight.
	vec3 ray=normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 sep=p-observer-vec3(0.,1.,0.);
	float along=dot(sep,ray);
	if(!plan_view && p.y>observer.y+.16 && along>.35){
		float left=length(sep-ray*along);
		if(left<1.1+along*.058)discard;
	}
	vec3 ink=COLOR.rgb;
	float gloss=COLOR.a;
	vec3 n=normalize(normal_ws); vec3 v=normalize(eye);
	vec3 cut=floor(p*vec3(13.,11.,13.));
	float fleck=h(cut);
	float grain=h(floor(p*vec3(4.,5.,4.)));
	float key=clamp(dot(n,normalize(vec3(.18,.83,-.53))),0.,1.);
	float bounce=max(0.,dot(n,normalize(vec3(.6,-.76,-.2))));
	float rim=pow(max(0.,1.-abs(dot(v,n))),3.);
	float spec=pow(max(0.,dot(n,normalize(v+vec3(-.52,.85,-.12)))),18.);
	vec2 alloy=texture(seam_map,vec2(p.x-p.z,p.y+.4*p.x)*.256).rg;
	vec3 tint=ink*(.47+.55*key+.18*grain+.08*fleck+.124*alloy.x);
	tint+=vec3(.211,.051,.016)*gloss*(1.-key)*alloy.y;
	tint+=gloss*vec3(.9,.68,.51)*(.21*rim+.69*spec+.05*fleck);
	vec2 hearth=textureLod(heatmap,p.xz/202.+.5,1.85).rg;
	float hot=clamp(.18+hearth.x*1.62+hearth.y*5.8,0.,1.);
	tint*=mix(vec3(.72,.79,1.04),vec3(1.04,.90,.81),hot);
	tint+=vec3(.48,.107,.013)*bounce*(.36+.34*grain+.25*gloss)*(.28+hot);
	tint+=vec3(.28,.091,.015)*hot*(.21+rim+gloss*.2);
	tint+=vec3(.014,.024,.055)*max(0.,-n.x);
	if(gloss>.95){
		float f=.92+.065*sin(clock*3.+p.y*1.9)+.08*fleck;
		tint=ink*f+vec3(.08,.021,0.);
	} else if(gloss>.8){
		float a=dot(p.xz,vec2(.7071,.7071));
		vec2 st=vec2((p.y+clock*1.81)*.098,a*.208);
		vec2 d=texture(seam_map,st).rg;
		float stream=texture(seam_map,st*vec2(2.2,2.6)+d*.053+.011*clock).g;
		float rope=.57*d.g+.16*d.r+.27*stream;
		tint=mix(vec3(.65,.037,.017),vec3(1.16,.59,.028),smoothstep(.26,.67,rope));
		tint+=vec3(.12,.35,.28)*(1.-smoothstep(.006,.091,abs(rope-.636)));
	}
	// Lower only the furnace backdrop while the combat ring is sealed.
	if(UV2.x>4.5&&UV2.x<5.5) tint+=vec3(.46,.114,.009)*max(0.,furnace);
	if(UV2.x>1.5&&UV2.x<2.5)tint+=vec3(.81,.28,.047)*strike*max(0.,-n.y+.33);
	tint*=1.-.42*focus;
	ALBEDO=OUTPUT_IS_SRGB?tint:pow(max(tint,vec3(0)),vec3(2.2));
}
