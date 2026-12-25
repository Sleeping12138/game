shader_type spatial;
render_mode unshaded, cull_back, world_vertex_coords;

uniform sampler2D radiance_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D reflection_map : filter_linear,repeat_disable,hint_default_black;
uniform sampler2D mineral_relief : filter_linear_mipmap,repeat_disable;
uniform sampler2D mineral_color : source_color,filter_linear_mipmap,repeat_disable;
uniform float field_scale=0.;
uniform float elapsed;
uniform vec3 arena=vec3(1000.,1000.,0.);
uniform vec2 seal=vec2(0.,-8.);
uniform vec4 impact=vec4(0.,0.,-8.,0.);
uniform vec3 player;
uniform int quality=2;
varying vec3 rock;
varying vec3 face;
varying vec2 occ;

float hash(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float fleck(vec2 p) {
	vec2 x=floor(p), t=fract(p);
	t=t*t*(3.-2.*t);
	return mix(mix(hash(x),hash(x+vec2(1.,0.)),t.x),
		mix(hash(x+vec2(0.,1.)),hash(x+1.),t.x),t.y);
}

void vertex(){
	rock=VERTEX;
	face=NORMAL;
	occ=COLOR.ba;
	// Cut only the high basalt mantle between lens and hero. The shelf,
	// actual collision and free-standing props stay at their original height.
	if(VERTEX.y>5.6){
		vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
		float front=dot(VERTEX.xz-player.xz,eye);
		// Slope-limit the reveal behind the hero. A steep smoothstep makes
		// neighbouring columns look like black needles at shallow angles.
		// UV.x encodes the highest adjacent shelf at this shared corner.
		float ceiling=player.y+.43+max(.28*front,-.88*front);
		float cap=max(max(ceiling,1.15),UV.x);
		VERTEX.y=min(rock.y,cap);
		rock.y=VERTEX.y;
	}
}

void fragment(){
	vec2 p=rock.xz;
	vec2 cell=floor(p-face.xz*.02);
	vec2 grid=floor(p*7.)/7.;
	float grain=hash(grid+floor(rock.y*7.)*.19);
	float zone=fleck(grid*.37);
	float tile=hash(cell);
	float well=1.-smoothstep(0.,6.,length(p-player.xz));
	float stream=sin(p.x*.37+sin(p.y*.59))*.32+.68;
	float falloff=1.-smoothstep(16.,34.,length(p-player.xz));
	float light=(.59+well*.39+.22*stream)*(.47+falloff*.53);
	vec4 local=vec4(0.);
	if(field_scale>0.)local=texture(radiance_field,grid*field_scale+.5);
	float height_fade=1.-smoothstep(1.3,6.8,rock.y);
	float beat=sin(elapsed*1.92-.09*length(grid))*0.08+.94;
	float refraction=sin(grid.x*1.96+.97*elapsed+sin(grid.y*3.4))
		+cos(grid.y*2.51+sin(grid.x*2.8+elapsed*.48)-.67*elapsed);
	float glint=1.-smoothstep(.015,.19,abs(refraction));
	float caustic=quality>0?glint:0.;
	float tide=local.a*height_fade;
	float patina=dot(local.rgb,vec3(.48,.42,.28));
	vec3 col;
	if(face.y>.9){
		float grit=.44*zone+.29*tile+.09*grain+.18*fleck(grid*1.2);
		vec3 basalt=mix(vec3(.037,.104,.187),vec3(.139,.319,.449),grit);
		float shore=1.-smoothstep(.13,2.6,rock.y);
		vec3 jade=mix(vec3(.045,.165,.28),vec3(.149,.413,.517),grit);
		col=mix(basalt,jade,shore*.86);
		float shadow=occ.x*.47+occ.y*.48;
		col*=1.-min(.79,shadow);
		// Small broken caustic bands over polished slate, running on the game clock.
		float t=elapsed*.48;
		vec2 flow=grid*2.5;
		float vein=abs(sin(flow.x+sin(flow.y+t))+.61*cos(flow.y*1.23+t)+.69*sin(flow.x*.67+flow.y-t));
		float sparkle=(1.-smoothstep(.04,.24,vein))*smoothstep(.31,.81,zone)*shore;
		if(quality>0)col+=sparkle*vec3(.064,.187,.185);
		col+=vec3(.021,.13,.132)*well;
		col*=mix(1.,.46,smoothstep(4.,7.,rock.y));
		col+=vec3(.011,.085,.132)*tide;
		col+=vec3(.09,.26,.28)*tide*caustic*(.29+.67*zone);
		if(quality>0 && rock.y>0.){
			// Fissures follow the grain. A wet fringe and patches of moss
			// break up the repeated one-metre facets away from the arena.
			float moss=smoothstep(.54,.72,zone)*smoothstep(.32,.62,grain)*max(tide,.33*occ.y)*height_fade;
			col=mix(col,vec3(.068,.36,.286)*(.6+.71*grain),moss*.74);
			float line=abs(fract(grid.x*.165+grid.y*.073+zone*.26+fleck(grid*.97)*.073)-.5);
			col*=1.-.37*(1.-smoothstep(.004,.023,line))*smoothstep(.29,.59,tile);
			float wet=(1.-smoothstep(.14,.47,zone))*tide;
			col+=vec3(.035,.105,.123)*wet*smoothstep(.25,.68,grain+beat-.87);
		}
		if(rock.y<0.) col*=max(.06,1.+rock.y*.7);
	}else{
		float pillar=hash(cell+17.);
		vec2 strata=vec2(dot(floor(p*5.),vec2(.12,.12)),floor(rock.y*4.)*.051);
		float marbling=fleck(strata);
		float side=.58+.25*face.x-.11*face.z;
		col=mix(vec3(.012,.047,.105),vec3(.155,.405,.659),.52*pillar+.31*marbling+.17*grain)*side;
		col*=.7+.29*smoothstep(0.,.4,UV.y)+.11*grain;
		col+=vec3(.014,.063,.096)*(1.-smoothstep(.0,.072,UV.y));
		col*=1.-.32*occ.y;
		if(quality>0){
			float layer=rock.y*.84+dot(p,vec2(.14,-.076))+.42*zone+.065*grain;
			float fault=fract(layer);
			float seam=(1.-smoothstep(.01,.083,fault));
			col*=.84+.23*hash(vec2(floor(layer),floor(zone*2.)))-.37*seam;
			col+=vec3(.047,.102,.125)*smoothstep(.9,.996,fault)*(.27+grain);
			float crack=abs(fract(dot(p,vec2(.26,.41))+rock.y*.063+.15*marbling+.04*grain)-.5);
			col*=1.-.6*(1.-smoothstep(.0,.028,crack))*(1.-smoothstep(.4,.83,zone));
		}
		col*=1.-smoothstep(4.,11.,rock.y)*.64;
		col+=tide*vec3(.02,.16,.205)*(.58+caustic*.69+.34*sin(rock.y*5.4+refraction+elapsed));
		if(rock.y<.175)col+=vec3(.023,.098,.122)*(1.-smoothstep(.14,.175,rock.y));
	}
	col*=light;
	// Most of the bounced light falls on the surrounding facets, leaving
	// darker seams between the blocks. The source itself stays readable.
	float material=clamp(.72+.44*grain+.25*zone-occ.y*.36-occ.x*.21,.18,1.18);
	col+=local.rgb*beat*material*height_fade*(.32+.09*patina)*falloff;
	col+=vec3(.009,.022,.048)*(1.-well)*falloff;
	float range_to_hero=length(rock.xz-player.xz);
	vec4 cast=texture(reflection_map,p*field_scale+.5);
	if(quality>0){
		vec2 planar=face.y>.9?vec2(p.x*.77+p.y*.38,p.y*.77-p.x*.38):vec2(p.x+p.y,rock.y);
		vec2 coord=planar*.214;
		vec2 swatch=vec2(.263,.526)+abs(fract(coord*.5)-.5)*vec2(.448,.896);
		vec3 cut=texture(mineral_relief,swatch).rgb*2.-1.;
		float mineral=texture(mineral_color,swatch).r;
		float edge=clamp(dot(cut.xy,vec2(.42,-.84)),-.46,.46);
		col*=clamp(.63+.41*mineral+.48*edge,.39,1.31);
		if(face.y>.9){
			float damp=(1.-smoothstep(.13,1.34,rock.y));
			float gloss=smoothstep(.15,.42,edge)*damp*min(1.,.27+well+tide*.79);
			col+=gloss*(vec3(.028,.063,.11)+.13*local.rgb);
			col*=1.-.49*cast.b-.26*cast.a;
			float spot=1.-smoothstep(0.,4.3,length((p-vec2(-1.8,1.25))*vec2(1.,1.45)));
			float rays=abs(sin(p.x*3.7+sin(p.y*3.2+elapsed*.67))+cos(p.y*3.6+sin(p.x*2.7+elapsed*.59)));
			col+=vec3(.059,.248,.272)*spot*(.66+.91*(1.-smoothstep(.0,.24,rays)));
		}else{
			col+=vec3(.04,.08,.15)*max(0.,edge);
			col*=.8+.18*zone;
		}
	}
	col+=local.rgb*(.04+.13*glint)*height_fade;
	col=mix(col,vec3(.018,.082,.165)+local.rgb*.072,smoothstep(10.,29.,range_to_hero)*.64);
	if(face.y>.9&&length(p-arena.xy)<10.78){
		vec2 q=p-arena.xy;
		float r=length(q);
		float marks=fract(atan(q.y,q.x)*3.81972+.08);
		float arc=1.-smoothstep(.0,.042,abs(fract(r*.77+.26)-.52));
		float seam=1.-smoothstep(.01,.039,min(marks,1.-marks)*max(.34,r));
		float path=smoothstep(3.8,4.2,r)*(1.-smoothstep(9.2,10.7,r));
		col=mix(col,col.bgr*vec3(.42,.66,1.33)+vec3(.06,.018,.23),path*.43);
		col*=1.-(.29*arc+.36*seam)*path;
		col+=vec3(.15,.063,.28)*path*smoothstep(.86,.99,cos(r*4.+elapsed*.37))*glint;
	}
	if(impact.w>0. && elapsed-impact.z<.56 && face.y>.9){
		float u=clamp((elapsed-impact.z)/.56,0.,1.);
		float ring=abs(length(p-impact.xy)-4.25*(1.-(1.-u)*(1.-u)));
		col+=vec3(.91,.38,1.)*(1.-smoothstep(.016,.22,ring))*(1.-u);
	}
	// Concentric light and three veins react to actual phase and elapsed
	// time. Keep the interior darker than hostile attack indicators.
	vec2 delta=p-arena.xy;
	float r=length(delta);
	if(seal.x>0. && r<17. && r>.01){
		float dt=max(0.,elapsed-seal.y);
		float end=seal.x>3.5?1.:0.;
		float pulse=.5+.5*cos((2.3+seal.x)*elapsed-.84*r);
		float onset=smoothstep(0.,.32,dt-.069*(11.-r));
		float rim=smoothstep(8.4,11.4,r)*(1.-smoothstep(12.,17.,r));
		float lit=1.-smoothstep(.1,1.75,dt)*end;
		float radial=abs(sin((atan(delta.x,delta.y)-.43)*1.5))*(r+.1);
		float path=1.-smoothstep(.05,.72,radial);
		float fracture=(1.-smoothstep(.028,.146,abs(sin(r*.87+5.*zone+tile*.08))))*smoothstep(2.,6.,r);
		float burst=(1.-smoothstep(.01,1.35,abs(r-dt*10.)))*(1.-smoothstep(.6,1.66,dt));
		vec3 hue=mix(vec3(.24,.19,.79),vec3(.71,.12,.91),smoothstep(1.,3.,seal.x));
		if(end>.5)hue=vec3(.29,.77,1.);
		float power=(.085+.123*pulse)*onset*rim;
		if(face.y>.9){
			power+=path*(.068+.096*pulse)*onset;
			if(seal.x>1.5)power+=fracture*rim*(.083+.042*seal.x)*onset;
		}
		col=col*(1.-.1*lit*(1.-rim))+hue*lit*(power+burst*(.128+.4*end));
	}
	ALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
}
