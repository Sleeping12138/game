shader_type spatial;
render_mode cull_disabled;
uniform sampler2D seam_map:filter_linear_mipmap,repeat_enable;
uniform sampler2D mineral:filter_linear_mipmap,repeat_enable;
uniform bool fine=true;
uniform float clock;
uniform sampler2D heatmap:filter_linear_mipmap,repeat_disable;
uniform vec3 observer;
uniform vec2 arena;
uniform float arena_radius=8.1;
uniform bool plan_view = false;
uniform float focus = 0.;
uniform float furnace=0.;
uniform float press=0.;
uniform float impact_time=0.;
uniform float strike=0.;
varying vec3 p;
varying vec3 normal_ws;
varying vec3 eye;
varying vec3 forging;
float h(vec3 a) {
	a=fract(a*vec3(.1031,.1030,.0973)); a+=dot(a,a.yxz+33.3);
	return fract((a.x+a.y)*a.z);
}
void vertex(){
	forging=VERTEX;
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
	// The crown of the blast furnace can project across the adjacent
	// bastion when seen from the back. Cull the distant building as a unit.
	if(!plan_view && distance(MODEL_MATRIX[3].xz,arena)<.1 && distance(observer.xz,arena)>24.
			&& dot(arena-observer.xz,normalize(INV_VIEW_MATRIX[2].xz))>9.)VERTEX=vec3(0.);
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
		if(left<1.28+along*.094)discard;
		// Open the entire combat disk on reverse views, including off-centre
		// safe pockets. This affects the backdrop only, never the warning mesh.
		if(focus>.12 && distance(p.xz,arena)>arena_radius+.03 && p.y>observer.y+.38 &&
				dot(p.xz-arena,normalize(ray.xz))>1.89)discard;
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
	vec2 plane=vec2(forging.x+forging.z*.49,forging.y+.714*forging.z);
	vec4 wear=fine?texture(mineral,plane*.294):vec4(.46,.54,0.,.5);
	vec3 tint=ink*(.36+.55*key+.09*grain+.08*fleck+.081*alloy.x);
	tint*=.69+.44*wear.r+.17*wear.g-.25*wear.b;
	tint+=vec3(.132,.09,.061)*gloss*smoothstep(.7,.84,wear.g);
	tint+=vec3(.211,.051,.016)*gloss*(1.-key)*alloy.y;
	tint+=gloss*vec3(.9,.68,.51)*(.21*rim+.69*spec+.05*fleck);
	vec2 hearth=textureLod(heatmap,p.xz/202.+.5,1.85).rg;
	float hot=clamp(.18+hearth.x*1.62+hearth.y*5.8,0.,1.);
	tint*=mix(vec3(.72,.79,1.04),vec3(1.04,.90,.81),hot);
	tint+=vec3(.48,.107,.013)*bounce*(.36+.34*grain+.25*gloss)*(.28+hot);
	tint+=vec3(.28,.091,.015)*hot*(.21+rim+gloss*.2);
	tint+=vec3(.014,.024,.055)*max(0.,-n.x);
	if(gloss>.68 && gloss<.71 && ink.b>ink.r*1.13){
		tint*=vec3(.58,.62,.76);
	}
	if(gloss>.275 && gloss<.295 && ink.b>ink.r*1.16){
		tint*=vec3(.47,.53,.61);
		tint+=vec3(.084,.054,.061)*rim;
	}
	if(gloss>.95){
		float f=.92+.065*sin(clock*3.+p.y*1.9)+.08*fleck;
		tint=ink*f*(.85+.19*alloy.x)+vec3(.056,.017,0.);
		if(fine)tint+=vec3(.077,.034,.014)*sin(4.*p.y+3.5*clock);
	} else if(gloss>.8){
		float across=forging.x;
		vec2 st=vec2((forging.y+clock*1.71)*.129,across*.242);
		bool sheet=UV2.x>6.5;
		if(sheet){
			float u=UV.x+.052*sin(UV.y*7.-clock*3.+p.x);
			// Distance along the lip is squared at construction time. Sample
			// elapsed fall time along the sheet to accelerate the filaments.
			st=vec2(.358*clock-.77*sqrt(max(0.,UV.y)),u*.345);
		}
		vec2 d=texture(seam_map,st).rg;
		float stream=texture(seam_map,st*vec2(1.52,2.35)+d*.039+.018*clock).g;
		float rope=.39*d.g+.28*d.r+.33*stream;
		float strand=1.-smoothstep(.011,.086,abs(rope-.57));
		float heat=.57+.28*sin(47.*st.y+2.6*d.g)+.27*rope;
		tint=mix(vec3(.54,.057,.027),vec3(1.,.484,.021),smoothstep(.31,.71,rope+.119*heat));
		tint+=vec3(.18,.351,.154)*strand*heat;
		if(sheet)tint+=vec3(.028,.275,.141)*smoothstep(.84,1.02,UV.y);
	}
	float high=smoothstep(.24,6.88,p.y);
	float soot=(1.-.49*wear.r)*smoothstep(.45,.97,wear.a);
	if(gloss<=.8){
		tint*=1.-.16*soot;
		tint+=vec3(.64,.201,.043)*hot*(.93-high)*(.23+.14*gloss+.39*bounce);
	}
	tint=mix(tint,vec3(.126,.078,.102),smoothstep(11.,26.,length(observer.xz-p.xz))*.72);
	// Lower only the furnace backdrop while the combat ring is sealed.
	if(UV2.x>4.5&&UV2.x<5.5) tint+=vec3(.46,.114,.009)*max(0.,furnace);
	if(UV2.x>1.5&&UV2.x<2.5)tint+=vec3(.81,.28,.047)*strike*max(0.,-n.y+.33);
	tint*=1.-.42*focus;
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	vec3 painted = OUTPUT_IS_SRGB?tint:pow(max(tint,vec3(0)),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.74*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.49,.89,radiance_keep);
	ROUGHNESS=.68;
	METALLIC=.39;
	AO=1.;
	SPECULAR=.26;
}
