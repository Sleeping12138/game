shader_type spatial;
render_mode cull_back, world_vertex_coords;
uniform float purity = 0.0;
uniform float elapsed;
uniform vec3 player;
uniform int quality = 2;
uniform vec2 gate;
uniform sampler2D canopy : filter_linear_mipmap,repeat_disable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D oxide : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D wash : filter_linear, repeat_disable;
uniform bool arena=false;
uniform float arena_radius=8.6;
uniform float urgency=0.;
uniform vec4 relic=vec4(0.,0.,-10.,0.);
uniform vec4 chamber=vec4(0.);
uniform vec2 belfry;
uniform sampler2D terrain : filter_linear_mipmap, repeat_disable;
uniform sampler2D districts : filter_linear, repeat_disable;
uniform sampler2D lamplight : filter_linear, repeat_disable;
varying vec3 point;
varying vec3 face;
varying vec3 stain;

float salt(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.11369,.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float cloudy(vec2 p) {
	vec2 c=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(salt(c),salt(c+vec2(1,0)),f.x),
		mix(salt(c+vec2(0,1)),salt(c+vec2(1,1)),f.x),f.y);
}
void vertex() {
	point=VERTEX;
	face=NORMAL;
	stain=COLOR.gba;
	if (point.y>5.6) {
		float front=dot(point.xz-player.xz,normalize(INV_VIEW_MATRIX[2].xz));
		float cap=max(max(.55,UV.x),max(0.,front*.127)+player.y+.17);
		VERTEX.y=mix(VERTEX.y,min(VERTEX.y,cap),smoothstep(-.94,.21,front));
	}
}
float lantern(vec2 p) {
	float d=length(vec2(abs(p.x)-2.6,p.y-1.45));
	return 1.-smoothstep(.19,2.7,d);
}

// Lay the stones in offset courses. A few fractured corners and thin,
// directional bevels pick up the light on just one side of each joint.
vec3 flagstones(vec2 p, vec2 grid, float mass, float mote, float grain, float road, float bank) {
	vec2 block=p*vec2(.89,1.29)+vec2(mass-.5,mote-.5)*.19;
	block+=vec2(grain-.5,salt(grid.yx)-.5)*.044;
	block.x+=salt(vec2(floor(block.y),2.))*1.73;
	vec2 id=floor(block);
	float hue=salt(id);
	vec2 f=fract(block);
	vec2 side=min(f,1.-f);
	float chip=.075+.086*hue+.091*(grain-.5);
	float cut=min(min(side.x,side.y),(side.x+side.y-chip)*.71);
	float joint=1.-smoothstep(.003,.045,cut);
	float bevel=(1.-joint)*(1.-smoothstep(.031,.102,cut));
	float light=side.x<side.y ? 1.-f.x : f.y;
	float slab=.36*hue+.29*mass+.27*mote+.08*grain;
	vec3 rock=mix(vec3(.114,.095,.172),vec3(.365,.358,.519),slab);
	vec3 stone=mix(vec3(.201,.181,.31),vec3(.546,.51,.64),slab);
	vec3 col=mix(rock,stone,road);
	if (quality>0) {
		vec2 chip_uv=vec2(.0198,.0198)+vec2(.0,.75)+f*.21;
		vec2 bevel_normal=texture(relief,chip_uv).xy*2.-1.;
		vec3 lichen=texture(oxide,chip_uv).rgb;
		float hue_variation=dot(lichen-vec3(.352,.319,.422),vec3(.23,.22,.16));
		col+=hue_variation+clamp(dot(bevel_normal,vec2(.21,-.15)),-.058,.063);
		col+=vec3(.085,.083,.088)*smoothstep(.49,.84,lichen.g)*bevel;
		float flake=cloudy(grid*vec2(3.65,4.09)+id*.52);
		// Break large flat faces into lightly coloured planes of slate.
		col+=vec3(.038,.042,.051)*(step(.63,flake)-step(flake,.26));
		float fissure=abs(f.x-hue+(.53-hue)*f.y+.14*(flake-.5));
		col*=1.-.34*(1.-smoothstep(.0,.034,fissure))*step(.69,hue)*smoothstep(.47,.94,f.y);
		float moss=smoothstep(.58,.83,.58*mass+.42*flake+.13*joint+.09*bank);
		col=mix(col,vec3(.30,.305,.214)*(.65+.66*grain),moss*(.94-.35*road));
	}
	col*=1.-joint*(.35+.19*grain)-.12*bevel;
	col+=vec3(.158,.146,.161)*bevel*light*(.18+.82*mote);
	return col;
}

// Segmented stone inlay at the spawn and the summit. Both use the same
// absolute world frame as the ordinary paving, even across parcel borders.
vec3 inlay(vec2 delta, vec3 col, float mote, float grain) {
	float radius=length(delta)+.024*(grain-.5)+.052*(mote-.5);
	// Eight interlocking lotus petals cut into the stone, inside the old rim.
	if(radius>1.16 && radius<3.92) {
		float angle=atan(delta.y,delta.x);
		float bloom=abs(sin(angle*4.));
		float offset=abs(radius-2.525);
		float groove=abs(offset+.73*bloom-1.089);
		float under=abs(offset+.5*abs(cos(angle*4.))-.894);
		float nick=min(groove,under);
		float edge=1.-smoothstep(.008,.044,nick);
		float cut=1.-smoothstep(.039,.091,nick);
		float leaf=1.-smoothstep(.47,.77,mote*.68+grain*.31);
		col*=1.-cut*(.15+.173*leaf);
		col+=vec3(.247,.197,.129)*edge*(.149+.84*leaf)*(arena?.54:1.);
	}
	float d=abs(radius-4.18);
	if (d<.32) {
		float key=atan(delta.y,delta.x)*5.092958;
		float seam=1.-smoothstep(.46,.496,abs(fract(key+.015*grain)-.5));
		float face_light=.41*mote+.46*salt(vec2(floor(key),2.))+.13*grain;
		vec3 stone=mix(vec3(.272,.233,.313),vec3(.622,.536,.48),face_light);
		stone+=vec3(.125,.099,.066)*(1.-smoothstep(.012,.045,abs(d-.172)));
		stone*=.57+.43*seam;
		col*=1.-.46*(1.-smoothstep(.212,.292,d));
		col=mix(col,stone,1.-smoothstep(.19,.226,d));
	}
	return col;
}
void fragment() {
	vec2 p=point.xz;
	vec2 grid=floor(p*13.)/13.;
	float grain=salt(grid+floor(point.y*9.)*.19);
	float mass=cloudy(grid*.47);
	float mote=cloudy(grid*1.21);
	float dist=length(p-player.xz);
	float shadow=1.-min(.79,stain.y*.65+stain.z*.42);
	vec2 uv=p/vec2(textureSize(terrain,0))+.5;
	vec4 field=textureLod(terrain,uv,0.);
	vec4 soft=textureLod(terrain,uv,1.32);
	float bank=clamp(field.g+.58*soft.g,0.,1.);
	vec3 col;
	vec4 light_pool = texture(lamplight,uv);
	float reflectivity=.63+.37*mote;
	if (face.y>.9) {
		bool bridge=p.x>=4. && p.x<12. && abs(p.y)<2.;
		float road=smoothstep(.19,.92,.74*field.a+.26*soft.a);
		col=flagstones(p,grid,mass,mote,grain,road,bank);
		vec4 zone=texture(districts,uv);
		// Mossy violet slate in the flower garden, fissured basalt in the
		// foundry, swept silt on the delta, ochre leaf mould in the west.
		vec3 shade_map=vec3(1.) + zone.r*vec3(-.04,.07,.19)
			+zone.g*vec3(.31,.024,-.26)+zone.b*vec3(-.32,.16,.12)
			+zone.a*vec3(-.16,.18,-.06);
		col*=shade_map;
		float layer=smoothstep(.27,.61,.63*mass+.32*mote+grain*.16+bank*.15-road*.36);
		float weave=(.25+.43*mote+.32*grain);
		vec3 silt=vec3(.118,.287,.315)*zone.b+vec3(.202,.304,.243)*zone.a
			+vec3(.186,.241,.344)*zone.r+vec3(.275,.145,.134)*zone.g;
		float fill=min(dot(zone,vec4(.91)),.89);
		col=mix(col,silt*weave,layer*fill);
		// Hot flecks in the cooled casting sand. Never on the walking line.
		float gold=step(.88,grain)*step(.57,mote)*zone.g*(1.-road);
		col+=vec3(.655,.213,.034)*gold*layer;
		vec2 summit=p-belfry-vec2(2.4749,-2.4749);
		col=inlay(dot(p,p)<dot(summit,summit)?p:summit,col,mote,grain);
		if(bridge)col*=vec3(1.29,1.18,1.06)*(1.-.47*smoothstep(1.21,1.79,abs(p.y)));
		// Six code values per stair. Half a step casts a short contact shadow.
		float diff=(field.r*255.-96.)*.04333333+.14-point.y;
		shadow*=1.-.48*smoothstep(.012,.144,diff);
		shadow*=1.-.54*field.b-.32*soft.b;
		col+=vec3(.083,.082,.101)*smoothstep(.032,.16,-diff)*(.23+.77*mote);
		if(point.y < -1.40) col*=.35;
		col=mix(col,vec3(.091,.064,.13)+mote*.085,smoothstep(4.,7.,point.y));
		reflectivity=.29+.41*mote+.13*grain+.54*smoothstep(.43,.72,.6*mote+.4*salt(floor(grid*1.68)));
	} else {
		float slope=.69+.13*face.x-.11*face.z;
		vec2 wall=vec2(dot(p,vec2(1.)),UV.y);
		float crack=cloudy(floor(wall*11.)*vec2(.26,.47));
		float chisel=salt(floor(wall+vec2(.03*grain,0.)));
		col=mix(vec3(.079,.058,.119),vec3(.348,.27,.417),chisel*.37+crack*.52+grain*.11)*slope;
		col+=vec3(.184,.15,.197)*(1.-smoothstep(.01,.09+.045*mote,UV.y));
		col*=1.-.78*smoothstep(3.,10.,point.y);
	}
	vec2 shadow_uv=uv+vec2(-1.42,-1.94)/vec2(textureSize(canopy,0));
	vec3 leaf=textureLod(canopy,shadow_uv,1.1).rgb;
	float cast=max(.93*leaf.r,leaf.b);
	float broken=quality>0?smoothstep(.24,.72,mote*.56+mass*.31+grain*.16+.082*sin(dot(p,vec2(2.34,1.69))+elapsed*.72)):.5;
	shadow*=1.-(.247+.281*broken)*cast-.24*leaf.g;
	float distance_fade=1.-smoothstep(9.,27.,dist);
	float shade=cloudy(grid*.27+vec2(33.,52.));
	col*=mix(.56,1.11,smoothstep(.26,.75,shade));
	col*=shadow*(.50+.47*distance_fade)*(.88+.22*mass);
	// Keep the light broken by leaves and preserve the red bounce at the shore.
	vec2 north=vec2(-.707107,.707107);
	vec2 delta=p-belfry;
	vec2 diagonal=vec2(dot(p,vec2(-.707107)),dot(p,north));
	float pool=1.-smoothstep(.34,3.83,length(diagonal*vec2(.81,1.38)));
	float shaft_halo=1.-smoothstep(2.26,6.41,length(diagonal*vec2(.73,1.27)));
	col*=vec3(.884,.931,1.031);
	col+=vec3(.091,.038,.047)*shaft_halo*(.55+.45*grain)*(1.-purity);
	float character=1.-smoothstep(.0,2.91,dist);
	float moon=max(pool*reflectivity,character*.37)*shadow;
	col*=mix(vec3(1.),mix(vec3(1.,.57,.52),vec3(.81,.93,1.),purity),moon);
	col+=moon*mix(vec3(.53,.029,.051),vec3(.34,.42,.49),purity)+moon*moon*vec3(.108,.108,.076);
	// A second, soft shadow extends beyond the boot contact in the shaft.
	// Suppress it as the character leaves the light or jumps.
	vec2 from_boot=p-player.xz;
	float umbra=length((from_boot-vec2(.58,.105))*vec2(1.04,2.21));
	float ground=1.-smoothstep(.09,.72,abs(player.y-point.y));
	col*=1.-.59*pool*ground*(1.-smoothstep(.46,1.09,umbra));
	float glow=max(lantern(vec2(dot(p-gate,vec2(-.279,-.960)),dot(p-gate,vec2(.960,-.279)))),lantern(vec2(dot(delta,vec2(-.707107)),dot(delta,-north))));
	col+=vec3(.56,.274,.089)*glow*reflectivity;
	col*=1.-.72*light_pool.a;
	col+=light_pool.rgb*(.28+.35*reflectivity)*(.89+.11*sin(elapsed*2.83+p.x+.72*p.y))*(1.-.66*light_pool.a);
	if(point.y>5.6) {
		// Keep the cutaway perimeter dark but lose the hard checkerboard
		// at the black void where the last parcel ends.
		float ahead=dot(p-player.xz,normalize(INV_VIEW_MATRIX[2].xz));
		float edge_fog=smoothstep(-.2,2.,ahead);
		vec3 twilight=mix(vec3(.059,.035,.082),vec3(.108,.063,.128),mass*mote);
		col=mix(col,twilight,edge_fog*.89);
	}
	// Low cool fill in the pool, fire bounce in the foundry, mottled
	// moonlight through the grove. All phases stop with the game clock.
	vec4 dye=texture(wash,uv);
	if (chamber.a>.5) {
		float rad=length(p-player.xz);
		float shaft=.57+.43*sin(elapsed*1.76+3.*p.x+sin(5.*p.y-elapsed));
		col*=mix(.92,.52,smoothstep(.3,4.2,rad));
		col+=chamber.rgb*(.09+.078*shaft+.16*(1.-smoothstep(.12,2.23,rad)));
	} else {
		float waver=.5+.5*sin(p.x*.79+p.y*.55+elapsed*.79+2.1*mass);
		float shade_band=smoothstep(.18,.92,shade*.74+waver*.47);
		col*=mix(vec3(1.),.77+.53*dye.rgb,dye.a);
		col+=dye.rgb*(.024+.062*shade_band)*dye.a*shadow;
		float roots=1.-smoothstep(1.,8.2,length(p-vec2(1.5,9.5)));
		float shaft=.5+.5*sin(elapsed*1.85-1.72*length(p-vec2(1.5,9.5)));
		col+=mix(vec3(.194,.017,.041),vec3(.058,.21,.23),purity)*roots*shaft;
		float lantern_moon=1.-smoothstep(1.,11.,length(delta));
		col+=lantern_moon*mix(vec3(.143+.048*urgency,.044,.099),vec3(.092,.167,.218),purity)*(.44+.55*shade_band);
	}
	float age=elapsed-relic.z;
	if(age>=0. && age<1.3) {
		float step_r=length(p-relic.xy);
		float rim=1.-smoothstep(.013,.119,abs(step_r-.11-age*2.68));
		float halo=1.-smoothstep(.046,.895,abs(step_r-.13-age*2.6));
		col+=mix(vec3(.97,.417,.076),vec3(.27,.97,.92),relic.w)*(.48*rim+.179*halo)*(1.-smoothstep(.03,1.26,age));
	}
	float pulse=quality>0 ? .78+.22*sin(elapsed*1.65+p.x*1.7) : .86;
	col+=mix(vec3(.111,.013,.044),vec3(.031,.146,.163),purity)*bank*pulse*(.46+.54*mote);
	if(arena) {
		float floor_mask=1.-smoothstep(arena_radius-3.,arena_radius+1.9,length(delta-vec2(2.4749,-2.4749)));
		col=mix(col,col*vec3(.724,.83,.92)+vec3(.011,.014,.024),floor_mask);
	}
	// Local bounce, lamp colors and animated heat remain visible in shadow.
	
	vec3 painted = OUTPUT_IS_SRGB?col:pow(max(vec3(0.),col),vec3(2.2));
	float radiance_keep = smoothstep(.58,1.04,max(painted.r,max(painted.g,painted.b)));
	ALBEDO=painted*.62*(1.-.51*radiance_keep);
	EMISSION=painted*mix(.57,.89,radiance_keep);
	ROUGHNESS=.86;
	METALLIC=0.;
	AO=1.;
	SPECULAR=.26;
}
