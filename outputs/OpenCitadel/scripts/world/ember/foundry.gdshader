shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform sampler2D seam_map: filter_linear_mipmap, repeat_enable;
uniform sampler2D heatmap: filter_linear_mipmap, repeat_disable;
uniform vec2 at_foundry;
uniform vec2 at_forge;
uniform vec2 at_altar;
uniform vec2 at_master;
uniform vec2 at_shop;
uniform vec2 at_cache_a;
uniform vec2 at_cache_c;
uniform vec2 at_depot;
uniform vec2 at_quay;
uniform float sealed=0.;
uniform float furnace=0.;
uniform float strike=0.;
uniform bool plan_view = false;
uniform float elapsed;
uniform int quality = 2;
uniform vec3 player;
varying vec3 pos;
varying vec3 face;
varying vec3 edge;

float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
	vec2 cell=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),f.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),f.x),f.y);
}
void vertex() {
	pos=VERTEX;
	face=NORMAL;
	edge=COLOR.gba;
	if(pos.y>5.95 && !plan_view) {
		float front=dot(pos.xz-player.xz,normalize(INV_VIEW_MATRIX[2].xz));
		float cap=max(max(UV.x,.56),player.y+.64+max(0.,front*.135));
		VERTEX.y=mix(pos.y,min(pos.y,cap),smoothstep(-.8,1.,front));
	}
}
// Streamlines on the channel axis, seeded with a drifting raft of cooled
// plates. Wrap two fields half a cycle apart so turns never shear the crust.
vec3 melt(vec2 q, float t, float shore, vec2 stream) {
	// Warp along the channel first. Folded red iron, pale liquid centres
	// and plates of cooling glass move together rather than sliding apart.
	vec2 s=vec2(dot(q,stream),dot(q,vec2(-stream.y,stream.x)));
	vec2 uv=vec2(s.x*.094,s.y*.117);
	vec4 a=texture(seam_map,uv);
	vec4 b=texture(seam_map,uv*vec2(1.72,2.88)+.051*a.rg+vec2(.018*t,.2));
	float roll=.28*a.r+.52*a.g+.2*b.g;
	float peak=1.-smoothstep(.007,.076,abs(roll-.647));
	float dust=smoothstep(.42,.77,b.g);
	float molten=smoothstep(.275,.706,roll+.048*b.r);
	vec3 c=mix(vec3(.48,.018,.042),vec3(1.13,.326,.014),molten);
	c+=vec3(.13,.267,.044)*smoothstep(.54,.77,roll);
	c+=vec3(.4,.412,.109)*peak*(.68+.47*dust);
	c+=vec3(.23,.237,.136)*(1.-smoothstep(.002,.022,abs(roll-.641)));
	float crust=.28*(1.-a.r)+.24*(1.-a.g)+.22*b.r+.15*b.b+.62*shore;
	float plate=smoothstep(.795,.842,crust);
	float glow=1.-smoothstep(.003,.043,abs(crust-.777));
	vec3 clinker=mix(vec3(.103,.055,.102),vec3(.317,.041,.043),b.a);
	c=mix(c,clinker,plate)+vec3(.54,.137,.025)*glow;
	return c*(1.-.27*shore);
}
vec3 magma(vec2 p,vec2 uv,float mask,float neighborhood){
	float t=elapsed*.62;
	float shore=clamp(.94*(1.-mask)+.45*(1.-neighborhood),0.,1.);
	// Radial chart for the channel around the original phoenix seal.
	float radius=length(p);
	vec3 arc=vec3(.0);
	float w=smoothstep(.0,.93,p.x)*(1.-smoothstep(6.4,7.72,radius))*(1.-smoothstep(3.55,5.41,abs(p.y)));
	if(w>.0){
		vec2 u=vec2(6.*atan(p.y,p.x)-t*.74,radius-.23*sin(1.42*p.y+.32*t));
		arc=melt(u,t,shore,vec2(1.,0.));
		if(w>.997)return arc;
	}
	if(quality==0)return mix(melt(p-vec2(.42*t,0.),t,shore,vec2(1.,0.)),arc,w);
	vec2 dx=vec2(1.36/202.,0.);
	float width=textureLod(heatmap,uv+dx,1.).r+textureLod(heatmap,uv-dx,1.).r;
	float height=textureLod(heatmap,uv+dx.yx,1.).r+textureLod(heatmap,uv-dx.yx,1.).r;
	vec2 flow=normalize(mix(vec2(1.,.045),vec2(.08,1.),smoothstep(-.54,.54,height-width)));
	float cycle=fract(t*.24);
	p+=.109*(texture(seam_map,p*.119-vec2(.01*t,0.)).gr-.5);
	vec3 a=melt(p-flow*(cycle-.5)*2.8,t,shore,vec2(1.,0.));
	vec3 b=melt(p-flow*(fract(cycle+.5)-.5)*2.8+vec2(7.,19.),t,shore,vec2(1.,0.));
	return mix(mix(b,a,smoothstep(.055,.445,.5-abs(cycle-.5))),arc,w);
}
void fragment() {
	vec2 p=pos.xz;
	vec2 uv=p/202.+.5;
	vec3 field=textureLod(heatmap,uv,0.).rgb;
	vec3 blur=textureLod(heatmap,uv,1.55).rgb;
	vec3 broad=textureLod(heatmap,uv,2.8).rgb;
	float glow=clamp(.58*field.r+.93*blur.r+.76*broad.r,0.,1.);
	float torch=clamp(field.g*.4+blur.g*3.6+broad.g*3.,0.,1.);
	float dist=plan_view?6.:length(p-player.xz);
	vec3 col;
	if(face.y>.9 && pos.y<-.69) {
		col=magma(p,uv,field.r,blur.r);
		col*=1.-.18*sealed-.16*smoothstep(9.,20.,dist);
		col*=1.-.26*max(0.,-furnace)*(1.-smoothstep(8.,20.,length(p-at_foundry)));
	} else {
		bool top=face.y>.9;
		vec2 surface=top?p:vec2(dot(p,vec2(.87)),pos.y*1.5);
		vec2 grain=floor(surface*12.)/12.;
		float chip=hash(grain);
		if(!top && glow>.16 && quality>0){
			float wav=texture(seam_map,surface*.237+vec2(.0,-elapsed*.19)).g;
			surface.x+=.051*glow*(wav-.49);
		}
		vec2 wear=texture(seam_map,grain*.091).rg;
		float variation=wear.r;
		float flake=quality>0?texture(seam_map,grain*.62).r:chip;
		float forge=1.-smoothstep(8.,21.,min(length(p-at_forge),length(p-at_cache_a)));
		float shrine=1.-smoothstep(6.,18.,length(p-at_altar));
		float town=1.-smoothstep(7.,19.,min(length(p-at_shop),length(p-at_quay)));
		float dark=1.-smoothstep(8.,24.,min(length(p-at_cache_c),length(p-at_depot)));
		float rails=1.-smoothstep(8.,17.,length(p-at_master));
		float court=1.-smoothstep(8.9,9.6,length(p-at_foundry));
		vec2 tile=surface;
		if(shrine>.45)tile=vec2(dot(surface,vec2(.5,-.5)),dot(surface,vec2(.5)));
		if(rails>.51)tile=surface*vec2(.71,1.66);
		if(town>.53)tile=surface*vec2(.77,1.42);
		if(court>.1)tile=surface*.78;
		tile+=vec2(variation-.5,flake-.5)*.052;
		tile.x+=mod(floor(tile.y),2.)*.45;
		float hue=hash(floor(tile));
		vec2 f=fract(tile);
		vec2 seam=min(f,1.-f);
		float cut=min(min(seam.x,seam.y),(seam.x+seam.y-.062)*.71);
		float crack=1.-smoothstep(.002,.035,cut);
		float bevel=(1.-smoothstep(.02,.083,cut))*(1.-crack);
		float bright=step(.5,f.x+1.-f.y);
		float grain_level=.30*hue+.45*variation+.18*flake+.07*chip;
		float paving=smoothstep(.21,.72,edge.x);
		col=mix(vec3(.137,.101,.114),vec3(.389,.316,.30),grain_level);
		col+=vec3(.080,.057,.045)*paving;
		col*=1.-.55*crack-.29*edge.z-.37*edge.y;
		col+=vec3(.137,.091,.056)*bevel*(bright+.23);
		if(!top) {
			col*=.59+.19*face.x-.10*face.z;
			col+=vec3(.12,.068,.039)*(1.-smoothstep(.01,.095,UV.y));
			glow+=.96*(1.-smoothstep(-.75,.61,pos.y));
			// Narrow hot openings in the old casting wall.
			if((abs(pos.z-10.)<.025 && pos.x>4. && pos.x<14.) || (pos.y<4.1 && pos.y>-.75 && field.r>.19 && edge.y>.21 && fract(floor(p.y)*.373)<.29)) {
				float slit=abs(fract(pos.x*.53)-.5);
				float slot=(1.-smoothstep(.065,.107,slit))*(1.-smoothstep(3.3,3.52,pos.y));
				glow+=.74*(1.-smoothstep(.08,.41,slit))*(1.-smoothstep(2.,5.,pos.y));
				col+=slot*vec3(.71,.133,.015)*(.8+.16*sin(elapsed*2.1+pos.y*1.68));
			}
		}
		if(edge.x>.97 && top) {
			float rivet=1.-smoothstep(.06,.09,length(abs(f-.5)-.34));
			col=mix(col,vec3(.24,.174,.144)+.13*grain_level,.68)+rivet*vec3(.18,.107,.046);
		}
		col=mix(col,col*vec3(.81,.97,1.35)+vec3(.02,.028,.035),rails*.66);
		col=mix(col,col*vec3(1.14,.87,.78),forge*.89);
		col=mix(col,col*vec3(1.07,1.04,.98)+vec3(.11,.076,.05),shrine);
		col=mix(col,col*vec3(.94,.89,1.07)+vec3(.047,.045,.067),town);
		col=mix(col,col*vec3(.8,.72,.9),court);
		// Angular cooling joints and fine bright faults near the channels.
		float baked=glow*smoothstep(8.,17.,length(p));
		if(quality>0 && top && pos.y<5. && (baked>.04 || dark>.05 || (edge.x<.27 && length(p)>17.))){
			vec2 q=p*1.44+(variation-.5)*.54;
			vec2 mineral=texture(seam_map,q/12.).ba;
			float tone=mineral.y;
			float fault=1.-smoothstep(.005,.114,mineral.x);
			float cracked=1.-smoothstep(.004,.048,mineral.x);
			float mixin=clamp(.86*dark+baked*.94+.62*(1.-paving)*smoothstep(.32,.63,variation),0.,1.);
			vec3 basalt=mix(vec3(.10,.077,.12),vec3(.36,.32,.396),.69*tone+.2*flake+.11*chip);
			basalt+=vec3(.02,.019,.064)*dark;
			basalt*=1.-.51*fault-.41*edge.z;
			basalt+=vec3(.98,.32,.05)*cracked*smoothstep(.21,.76,baked)*smoothstep(.34,.71,variation+.11*chip);
			col=mix(col,basalt,mixin*(1.-.81*step(.94,edge.x))*(1.-court));
		}
		if(pos.y>5.5 || (!top && pos.y>2.9)){
			float ridges=smoothstep(3.1,6.2,pos.y);
			float bands=noise2(floor(p*1.8)+floor(pos.y*.68)*.21);
			col=mix(col,(.42+bands*.56)*vec3(.23,.18,.235)+vec3(.062,.042,.061)*flake,ridges*.81);
		}
		// Cool iron shadows in the streets; highlights belong to active furnaces.
		float cold=1.-smoothstep(.04,.84,glow+.78*torch);
		float blue=clamp(.21+.27*cold+.2*dark+.14*town,0.,1.);
		col=mix(col,col*vec3(.68,.81,1.11)+vec3(.005,.017,.041),blue);
		if(top){
			// Wind-blown ash collects in recessed joints and along ruins.
			float ash=smoothstep(.47,.79,variation+.16*flake+.091*chip);
			float drift=ash*(.12+.25*town+.13*dark)*cold*(1.-court);
			col=mix(col,vec3(.38,.345,.408)+vec3(chip-.5)*.082,drift);
			vec2 ore=p-at_forge;
			float hot=1.-smoothstep(.6,5.8,length(ore-vec2(-3.42,3.56)));
			col+=vec3(.33,.108,.022)*hot*(.31+.69*strike);
			// Cool periphery and warm recessed joints at the furnace seal.
			float arena=length(p-at_foundry);
			float band=1.-smoothstep(.01,.16,abs(arena-7.94));
			col+=vec3(.68,.213,.025)*band*max(0.,furnace);
			col*=1.-.28*sealed*court;
		}
		col*=.45+.51*(1.-smoothstep(3.,17.,dist));
		float pulse=.94+.047*sin(elapsed*2.4+surface.x*1.7)+.04*cos(elapsed*4.68+p.y);
		float fire=(pow(max(glow,.0),1.26)*.69+torch*.95)*pulse*(.62+.53*grain_level);
		fire*=1.-.43*sealed*court;
		if (top&&quality>0) {
			float highlight=pow(max(0.,1.-abs(dot(normalize(p-player.xz+vec2(.001)),vec2(.71,.71)))),4.);
			col+=vec3(.19,.074,.022)*glow*highlight*bevel;
		}
		col+=vec3(.87,.271,.041)*fire*(1.-.26*crack)*(1.-smoothstep(1.7,6.7,pos.y)*.72);
		float slope=smoothstep(.11,.8,glow);
		vec3 ember=vec3(.96,.242,.038);
		col+=ember*(.112*torch+.18*slope)*(.72+.28*wear.y)*(top?.65:1.42);
		col+=vec3(.082,.045,.025)*pulse*clamp(2.06*broad.r+.19,0.,1.)*(1.-court);
		col+=vec3(.094,.066,.071)*(1.-smoothstep(.0,4.7,dist));
		col*=1.-clamp(field.b*.66,0.,.7);
		col*=1.-smoothstep(4.,8.,pos.y)*.43;
		if(!top && pos.y>2.4){
			vec2 facets=texture(seam_map,surface*.065).ba;
			float level=smoothstep(2.4,4.71,pos.y);
			col*=mix(1.,.64+.58*facets.g,level);
			col+=vec3(.136,.062,.051)*level*glow*(1.-smoothstep(.017,.12,facets.r));
		}
		if(plan_view)col*=1.23;
		else if(pos.y>5.9)col*=.82;
	}
	ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
}
