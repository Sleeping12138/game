shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, world_vertex_coords, depth_draw_opaque;
uniform sampler2D vertex_noise_big : filter_linear,repeat_enable;
uniform sampler2D vertex_noise_big2 : filter_linear,repeat_enable;
uniform sampler2D radiance_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D current_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D reflection_map : filter_linear,repeat_disable,hint_default_black;
uniform sampler2D optics : filter_linear_mipmap,repeat_enable;
uniform sampler2D floor_detail : source_color,filter_linear_mipmap,repeat_disable;
uniform float field_scale=0.;
uniform vec2 sink_center=vec2(1000.);
uniform float scroll;
uniform float height_scale=.065;
uniform float v_noise_tile=9.;
uniform float wave_speed=.042;
uniform float sync_time=0.;
uniform vec3 wake=vec3(0.,0.,-3.);
uniform vec3 trail=vec3(0.,0.,-3.);
uniform int quality=2;
uniform vec4 swimmer=vec4(0.);
uniform vec4 splash=vec4(0.,0.,-8.,0.);
varying vec2 point;
float circle(vec3 source){
	float elapsed=sync_time-source.z;
	float dist=length(source.xy-point);
	return (1.-smoothstep(.025,.12,abs(dist-elapsed*1.8)))*(1.-smoothstep(.08,.87,elapsed));
}
void vertex(){
	point=VERTEX.xz;
	vec2 a=point/v_noise_tile+vec2(scroll,0.);
	vec2 b=(point+vec2(.3,.476))/v_noise_tile-vec2(0.,scroll);
	VERTEX.y+=(1.5*textureLod(vertex_noise_big,a,0.).r+.5*textureLod(vertex_noise_big2,b,0.).r-1.)*height_scale;
}
void fragment(){
	vec2 pos=mix(point,floor(point*14.)/14.,.4);
	vec4 border=mix(vec4(1.),vec4(UV2.x,1.-UV2.x,UV2.y,1.-UV2.y),COLOR);
	float edge=min(min(border.x,border.y),min(border.z,border.w));
	vec2 map_uv=pos*field_scale+.5;
	vec3 river=texture(current_field,map_uv).rgb;
	vec2 drift=(river.xy*2.-1.)*river.z;
	float phase=fract(sync_time*.39);
	float phase2=fract(phase+.5);
	float blend=abs(phase*2.-1.);
	vec2 warped=pos*.205+vec2(scroll,0.);
	// Alternating phases reset each displaced noise sample at zero weight.
	float v=mix(texture(vertex_noise_big2,warped-phase*drift*.62).r,
		texture(vertex_noise_big2,warped-phase2*drift*.62).r,blend);
	float t=texture(vertex_noise_big,pos*.26+vec2(0.,-scroll)).r;
	// Wrapped movement, two scales of refracted light and a short projected
	// reflection. The original water mesh and CPU wave probes stay in sync.
	vec2 normal=vec2(v-.5,t-.5);
	vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
	vec2 shear=normal*.41+drift*(v-.5)*.074;
	float depth=max(.01,UV.x+shear.x*.46);
	float shallow=1.-smoothstep(.51,2.37,depth);
	float rim=1.-smoothstep(.014,.32,edge);
	float ripple=1.-smoothstep(.01,.062,abs(v-t-.03));
	float glint=smoothstep(.5,.71,t)*ripple;
	float lane=clamp(river.z*1.27,.0,1.);
	float surface=texture(optics,pos*.061+normal*.041).a;
	vec3 col=mix(vec3(.049,.411,.563),vec3(.017,.209,.351),smoothstep(.1,1.52,depth));
	col=mix(col,vec3(.005,.042,.125),smoothstep(.89,2.74,depth));
	col*=.72+.56*surface;
	// Two glacial shelves, then a quiet dark well. No repeated depth isolines.
	float terrace=1.-smoothstep(.037,.166,abs(depth-.56-.094*surface));
	float outer=1.-smoothstep(.06,.44,abs(depth-1.19-.17*surface));
	col+=vec3(.075,.228,.266)*terrace*(.49+.41*v);
	col+=vec3(.034,.096,.13)*outer;
	col+=vec3(.078,.274,.314)*rim*(.23+.72*v);
	col+=vec3(.25,.62,.61)*(1.-smoothstep(.015,.067,edge+shear.y*.35))*(.18+.76*t);
	if(quality>0){
		float u=sync_time;
		vec2 bed=pos+shear*(.23+.62*depth)-eye*.22*depth;
		vec2 swatch=vec2(.263,.526)+abs(fract(bed*.124)-.5)*vec2(.448,.896);
		float slab=texture(floor_detail,swatch).r;
		if(!OUTPUT_IS_SRGB)slab=pow(slab,.45455);
		col*=mix(1.,.49+.74*slab,shallow);
		vec2 flow=bed*.082+vec2(.013,.007)*u;
		vec2 net=texture(optics,flow+normal*.036).rg;
		vec2 net2=texture(optics,bed*.076+vec2(-.008,.013)*u-shear*.059).rg;
		float lace=net.x*(.24+.58*net2.y)+net2.y*(.21+.61*net.x);
		float luster=smoothstep(.37,.74,surface)*.82+.26;
		col+=vec3(.18,.61,.64)*lace*shallow*luster;
		col+=vec3(.18,.54,.62)*glint*(.12+.44*shallow);
		vec2 sample_pos=point-eye*(1.08+v*1.47)+shear*2.;
		vec3 reflection=texture(radiance_field,sample_pos*field_scale+.5).rgb;
		float slope=abs(INV_VIEW_MATRIX[2].y)/max(.25,length(INV_VIEW_MATRIX[2].xz));
		vec3 reflected=vec3(0.);
		float cover=0.;
		for(int j=1;j<=5;j++){
			if(quality<2 && j>2)break;
			float run=float(j)*1.07;
			vec2 q=point+shear*(.68+.43*run)-eye*run;
			vec2 sample_uv=q*field_scale+.5;
			vec2 mark=texture(reflection_map,sample_uv).rg;
			float hit=smoothstep(.0,.49,mark.g*8.-run*slope)*(1.-cover);
			vec3 ink=mark.r>.84?vec3(.58,.22,.96):(mark.r>.56?vec3(.23,.52,.95):(mark.r>.34?vec3(.09,.82,.74):(mark.r>.2?vec3(.19,.78,.96):vec3(.016,.068,.16))));
			reflected+=hit*ink;
			cover+=hit;
		}
		col+=reflection*(.17+.26*ripple+.14*smoothstep(.43,.68,v))*(.29+.71*shallow);
		col=mix(col,reflected,cover*(.24+.11*surface));
		col+=reflected*(.24*ripple+.22*smoothstep(.35,.61,v));
		// A few broken glints track the fast part of the underground river.
		float slope_light=texture(optics,vec2(dot(pos,vec2(.05,.115))+u*.036,pos.x*.13)+shear*.054).b;
		col+=vec3(.26,.55,.63)*smoothstep(.57,.74,slope_light)*shallow*(.23+.38*lane+.51*ripple);
		col+=vec3(.18,.38,.48)*lane*smoothstep(.57,.75,v)*shallow;
		vec2 delta=pos-sink_center+shear;
		float dist=length(delta);
		if(dist<8.7 && dist>.02){
			float spiral=atan(delta.y,delta.x)*2.+dist*1.95-u*.76;
			float band=smoothstep(1.,4.1,dist)*(1.-smoothstep(4.75,8.71,dist));
			float silk=smoothstep(.82,.994,sin(spiral+.61*surface));
			col+=vec3(.025,.139,.234)*band*silk*(.16+.71*surface);
			col+=vec3(.085,.53,.68)*smoothstep(.61,.8,v)*silk*band;
			col*=.71+.29*smoothstep(.0,6.,dist);
		}
	}
	// Short bow wave, then twin diverging wakes. Dot products keep turns
	// and backward strokes aligned to actual movement rather than facing.
	vec2 travel=swimmer.zw;
	float speed=length(travel);
	vec2 from_body=point-swimmer.xy;
	if(speed>.12 && dot(from_body,from_body)<14.){
		vec2 dir=travel/speed;
		float stern=dot(-dir,from_body);
		float side=abs(dot(vec2(dir.y,-dir.x),from_body));
		float fresh=smoothstep(.12,1.85,speed);
		float swell=side-.32-.397*stern-.061*sin(8.*stern-sync_time*7.7)-.13*(v-.5);
		float froth=(1.-smoothstep(.023,.16,abs(swell)))*smoothstep(-.44,.04,stern)*(1.-smoothstep(.22,2.95,stern));
		float bow=length(from_body);
		float front=(1.-smoothstep(.03,.14,abs(bow-.42)))*(1.-smoothstep(-.1,.22,stern));
		float bubble=smoothstep(.48,.68,v)*(1.-smoothstep(.02,.62,side))*smoothstep(0.,.59,stern)*(1.-smoothstep(.9,2.9,stern));
		col+=vec3(.55,.95,1.)*fresh*((.23+.93*t)*froth+.54*front+.27*bubble);
	}
	float age=sync_time-splash.z;
	if(age>=0. && age<1.35){
		float x=length(point-splash.xy)+.13*(v-.5);
		float wave=x-(.26+age*(2.94-.76*age))*splash.w;
		float pressure=1.-smoothstep(.028,.174,min(abs(wave),abs(wave+.38)));
		col+=vec3(.51,.93,1.)*pressure*(1.-smoothstep(.08,1.32,age))*(.38+.57*splash.w);
	}
	col+=vec3(.29,.54,.57)*(circle(wake)+circle(trail));
	ALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
	ALPHA=mix(.53,.977,smoothstep(.16,2.23,depth));
}
