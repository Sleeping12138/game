shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D seam_map: filter_linear_mipmap, repeat_enable;
uniform sampler2D heatmap: filter_linear_mipmap, repeat_disable;
uniform sampler2D current: filter_linear, repeat_disable;
uniform sampler2D inlet: filter_linear, repeat_disable;
uniform sampler2D mineral: filter_linear_mipmap, repeat_enable;
uniform vec2 at_foundry;
uniform float arena_radius=8.1;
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
// Smooth, independent surface and core advection. R/G carry folded filaments,
// BA carry the width and ID of drifting fragments of partially solidified slag.
vec3 liquid(vec2 st,float t,float shore,float middle,float fine) {
	vec4 slow=texture(seam_map,st*vec2(.066,.151));
	vec4 hot=texture(seam_map,st*vec2(.081,.169)+vec2(-.024*t,.091)+.059*(slow.gr-.5));
	float fold=.49*slow.r+.29*hot.r+.22*hot.g;
	float ribbon=1.-smoothstep(.004,.069,abs(.64*hot.g+.36*slow.g-.58));
	float contour=1.-smoothstep(.001,.036,abs(fold-.533));
	float stream=abs(2.*slow.g-1.);
	float core=clamp(.51*middle+.99*fold-.356+.285*(slow.g-.5)-.634*shore,0.,1.);
	vec3 color=mix(vec3(.245,.023,.039),vec3(.835,.108,.019),smoothstep(.025,.401,core));
	color=mix(color,vec3(1.,.318,.019),smoothstep(.23,.598,core));
	color=mix(color,vec3(1.,.633,.043),smoothstep(.55,.839,core));
	float vein=(.51*contour+.29*ribbon+.68*smoothstep(.66,.845,hot.g))*smoothstep(.21,.69,core+.061);
	vein+=.48*middle*(1.-smoothstep(.013,.067,abs(slow.g-.633)));
	color=mix(color,vec3(1.,.895,.36),clamp(vein+.53*smoothstep(.719,.89,core),0.,1.));
	float cool=shore*.63+.39*(1.-core)+.23*slow.a+.13*slow.b-.088*hot.g;
	float shell=smoothstep(.582,.709,cool);
	vec3 dark=mix(vec3(.055,.027,.041),vec3(.383,.037,.024),(.52*slow.r+.38*hot.g+.30*stream));
	float seam=(1.-smoothstep(.005,.104,slow.b))*smoothstep(.49,.6,cool)*(1.-smoothstep(.73,.876,cool));
	color=mix(color,dark,shell);
	color+=vec3(.5,.089,.007)*seam;
	color+=vec3(.26,.102,.012)*(1.-smoothstep(.002,.041,abs(cool-.561)));
	return color*(.952+.068*fine);
}
vec3 magma(vec2 p,vec2 uv,float mask,float neighbourhood) {
	float t=elapsed;
	vec3 field=texture(current,uv).rgb;
	float mid=smoothstep(.29,.97,field.b);
	float shore=clamp((1.-mask)*.89+.43*(1.-mid),0.,1.);
	float ripple=texture(seam_map,p*.146+vec2(.0,.028*t)).g;
	if(p.x>.0 && p.x<17.8 && p.y> -8. && p.y<10.1 && length(p)<17.57){
		// Station + lateral offset on two curves. Match velocity on the Y junction.
		vec4 lookup=texture(inlet,(p+vec2(1.,9.))*.05);
		vec2 main=vec2(lookup.r*20.,(lookup.g-.5)*6.);
		vec2 west=vec2(lookup.b*20.+10.7,(lookup.a-.5)*6.);
		float branch=smoothstep(5.64,7.45,p.x)*(1.-smoothstep(-1.5,-.65,p.y)+smoothstep(8.,11.,p.x));
		branch=clamp(branch,0.,1.);
		vec2 path=mix(main,west,branch);
		float eddy=path.y+.19*sin(2.47*path.x-.59*t)+.12*sin(path.x*4.07-.86*t)+.19*(ripple-.5);
		float heart=1.-smoothstep(.02,1.21,abs(eddy));
		float lip=clamp(.83*(1.-mask)+.121*(1.-mid)+.28*smoothstep(.71,1.43,abs(eddy)),0.,1.);
		if(length(p)<6.2)lip=max(lip,.56*(1.-smoothstep(4.99,5.35,length(p))));
		path.x-=.63*t+.22*sin(t*.93-path.x*1.6);
		path.y=eddy*.91;
		vec3 body=liquid(path,t,lip,heart,ripple);
		float ribbon=eddy+.132*sin(path.x*1.8+.29*t)+.139*(ripple-.5);
		float rim=abs(ribbon-.205-.09*sin(3.2*path.x+.051*t));
		float hot=.68*(1.-smoothstep(.014,.099,abs(ribbon+.097)))+.39*(1.-smoothstep(.007,.051,rim));
		return mix(body,vec3(1.,.844,.287),hot*(1.-smoothstep(.12,.48,lip)));
	}
	vec2 velocity=2.*(field.rg-.5);
	float radial=length(p-at_foundry);
	if(radial<arena_radius+5.)mid=mix(mid,1.-smoothstep(.23,2.5,abs(radial-arena_radius-1.78)),.51);
	float centre=clamp(.16+.61*mid+.29*(ripple-.5)+.11*neighbourhood,0.,1.);
	float phase=fract(.193*t);
	vec2 drift=vec2(velocity.x,velocity.y)*(2.52+.49*ripple);
	vec2 uv_a=p-(phase-.5)*drift;
	vec2 uv_b=p-(fract(phase+.5)-.5)*drift;
	// Both flows use a shared, stable basis. No sign flips on a rotating camera.
	vec3 first=liquid(uv_a,t,shore,centre,ripple);
	vec3 second=liquid(uv_b+vec2(3.89,-7.12),t,shore,centre,ripple);
	return mix(second,first,smoothstep(.046,.46,.5-abs(phase-.5)));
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
		col*=1.-.44*sealed-.24*smoothstep(9.,20.,dist);
		col*=1.-.26*max(0.,-furnace)*(1.-smoothstep(8.,20.,length(p-at_foundry)));
	} else {
		bool top=face.y>.9;
		vec2 surface=top?p:vec2(p.x+p.y,pos.y*1.3);
		vec4 mineral_a=texture(mineral,surface*.153);
		vec4 strokes=quality>0?texture(mineral,surface*vec2(.339,.483)+mineral_a.rg*.04):mineral_a;
		float fault_edge=mineral_a.b;
		float soot=smoothstep(.36,.76,strokes.r+.17*mineral_a.a);
		float brush=.58*mineral_a.r+.42*strokes.g;
		float battered=smoothstep(.51,.86,brush+.21*strokes.a);
		vec2 grain=floor(surface*12.)/12.;
		float chip=hash(grain);
		if(!top && glow>.16 && quality>0){
			float wav=texture(seam_map,surface*.237+vec2(.0,-elapsed*.19)).g;
			surface.x+=.051*glow*(wav-.49);
		}
		vec2 wear=vec2(mineral_a.r,strokes.g);
		float variation=wear.r;
		float flake=strokes.g;
		float forge=1.-smoothstep(8.,21.,min(length(p-at_forge),length(p-at_cache_a)));
		float shrine=1.-smoothstep(6.,18.,length(p-at_altar));
		float town=1.-smoothstep(7.,19.,min(length(p-at_shop),length(p-at_quay)));
		float dark=1.-smoothstep(8.,24.,min(length(p-at_cache_c),length(p-at_depot)));
		float rails=1.-smoothstep(8.,17.,length(p-at_master));
		float radial=length(p-at_foundry);
		float court=1.-smoothstep(arena_radius+.8,arena_radius+1.5,radial);
		vec2 tile=surface*vec2(.84,1.08);
		if(shrine>.45)tile=vec2(dot(surface,vec2(.5,-.5)),dot(surface,vec2(.5)));
		if(rails>.51)tile=surface*vec2(.71,1.66);
		if(town>.53)tile=surface*vec2(.77,1.42);
		if(court>.1)tile=surface*.78;
		tile+=vec2(variation-.5,flake-.5)*(.052+.112*battered);
		float shear=hash(vec2(floor(tile.y),4.));
		tile.x+=.18*shear;
		tile.x+=mod(floor(tile.y),2.)*.45;
		float hue=hash(floor(tile));
		vec2 f=fract(tile);
		vec2 seam=min(f,1.-f);
		float cut=min(min(seam.x,seam.y),(seam.x+seam.y-.062)*.71);
		float crack=1.-smoothstep(.001,.034,cut+.012*(strokes.g-.5));
		float bevel=(1.-smoothstep(.019,.073+.065*battered,cut))*(1.-crack);
		float bright=(seam.x<seam.y?1.-f.x:f.y)*(.7+.67*strokes.r);
		float grain_level=.30*hue+.45*variation+.18*flake+.07*chip;
		float paving=smoothstep(.21,.72,edge.x);
		col=mix(vec3(.113,.094,.137),vec3(.413,.334,.303),grain_level);
		col+=vec3(.080,.057,.045)*paving;
		col*=max(.18,1.-.46*crack-.45*edge.z-.47*edge.y);
		col*=.84+.32*strokes.r;
		col*=1.-.33*fault_edge*(.26+.74*battered)-.12*soot;
		col+=vec3(.044,.04,.043)*(mineral_a.a-.5);
		col+=vec3(.152,.123,.099)*bevel*(bright+.07)*(.44+strokes.a);
		if(!top) {
			col*=.59+.19*face.x-.10*face.z;
			col+=vec3(.12,.068,.039)*(1.-smoothstep(.01,.095,UV.y));
			glow+=.45*(1.-smoothstep(-.75,.07,pos.y));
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
			vec2 seam_field=texture(seam_map,q/12.).ba;
			float tone=seam_field.y;
			float fault=1.-smoothstep(.005,.114,seam_field.x);
			float cracked=1.-smoothstep(.004,.048,seam_field.x);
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
			float arena=radial*8.1/arena_radius;
			float band=1.-smoothstep(.01,.16,abs(arena-7.94));
			col+=vec3(.44,.133,.025)*band*max(0.,furnace)*(1.-sealed);
			float ray=atan(p.y-at_foundry.y,p.x-at_foundry.x+.0001);
			float lines=1.-smoothstep(.01,.079,abs(sin(16.*ray))*arena*.076);
			float floor_groove=(1.-smoothstep(.019,.058,abs(arena-7.02)))*.48;
			col*=1.-court*(floor_groove+.24*lines*smoothstep(5.38,5.59,arena))*(1.-.7*sealed);
			col*=1.-.28*sealed*court;
		}
		col*=.45+.51*(1.-smoothstep(3.,17.,dist));
		float pulse=.94+.047*sin(elapsed*2.4+surface.x*1.7)+.04*cos(elapsed*4.68+p.y);
		float falloff=(1.-smoothstep(-.77,2.4,pos.y));
		float tongues=glow*(.7+.39*brush+.09*sin(3.1*surface.x-1.6*elapsed));
		float fire=(min(tongues,1.36)*(.237+.33*falloff)+.78*torch)*pulse*(.45+.93*grain_level);
		if(!top)fire*=.39+1.08*falloff;
		if(top)fire*=.43+.57*falloff;
		fire*=1.-.43*sealed*court;
		if (top&&quality>0) {
			float highlight=pow(max(0.,1.-abs(dot(normalize(p-player.xz+vec2(.001)),vec2(.71,.71)))),4.);
			col+=vec3(.19,.074,.022)*glow*highlight*bevel;
		}
		col+=vec3(.87,.324,.057)*fire*(1.-.54*crack)*(1.-smoothstep(1.7,6.7,pos.y)*.72);
		float slope=smoothstep(.11,.8,glow);
		vec3 ember=vec3(.96,.242,.038);
		col+=ember*(.058*torch+.092*slope)*(.56+.69*wear.y)*(top?.55:1.28);
		col+=vec3(.063,.031,.013)*pulse*clamp(2.06*broad.r+.19,0.,1.)*(1.-court);
		col+=vec3(.094,.066,.071)*(1.-smoothstep(.0,4.7,dist));
		col*=1.-clamp(field.b*.66,0.,.7);
		col*=1.-smoothstep(4.,8.,pos.y)*.43;
		if(!top && pos.y>2.4){
			vec2 facets=texture(seam_map,surface*.065).ba;
			float level=smoothstep(2.4,4.71,pos.y);
			col*=mix(1.,.64+.58*facets.g,level);
			col+=vec3(.136,.062,.051)*level*glow*(1.-smoothstep(.017,.12,facets.r));
		}
		if(!top){
			float width=fract(surface.x+.084*(strokes.g-.5));
			float cleft=1.-smoothstep(.009,.089,min(width,1.-width));
			float stone_top=1.-smoothstep(.012,.119,UV.y);
			col*=1.-.36*cleft-.17*mineral_a.b;
			col+=vec3(.191,.114,.077)*stone_top*(.18+.92*brush);
			col+=vec3(1.,.291,.033)*glow*(1.-smoothstep(-.78,-.31,pos.y))*.62;
		}
		// Smudges at the gate, cast shadows beneath the original plinth and sockets.
		if(top && length(p)<17.5){
			float vault=1.-smoothstep(8.4,17.5,length(p));
			col*=mix(vec3(1.),vec3(1.115,1.007,.886),vault);
			col+=vec3(.067,.027,.005)*vault*(.35+brush)*(1.-crack);
			float soot_ring=1.-smoothstep(4.8,5.51,length(p));
			float stair=smoothstep(6.8,7.2,-p.x)*(1.-smoothstep(13.,14.6,-p.x));
			float trench=1.-smoothstep(.14,.38,abs(abs(p.x)-1.55));
			col*=1.-.47*soot_ring-.28*trench*smoothstep(4.55,5.3,-p.y);
			col+=vec3(.115,.067,.024)*stair*(1.-smoothstep(1.91,2.42,abs(p.y)));
		}
		col*=1.-.24*smoothstep(11.,21.,dist);
		col=mix(col,vec3(.097,.065,.096),smoothstep(16.,28.,dist)*.68);
		if(plan_view)col*=1.23;
		else if(pos.y>5.9)col*=.82;
	}
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.62*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.57,.89,radiance_keep);
	ROUGHNESS=.86;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
