shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, world_vertex_coords, depth_draw_opaque;
uniform sampler2D vertex_noise_big : filter_linear,repeat_enable;
uniform sampler2D vertex_noise_big2 : filter_linear,repeat_enable;
uniform sampler2D radiance_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D current_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D reflection_map : filter_linear,repeat_disable,hint_default_black;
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
	float depth=max(.01,UV.x+(v-.5)*.18);
	vec3 col=mix(vec3(.061,.42,.59),vec3(.012,.246,.34),smoothstep(.1,1.4,depth));
	col=mix(col,vec3(.004,.026,.098),smoothstep(.84,2.44,depth));
	float ripple=1.-smoothstep(.008,.054,abs(v-t-.025));
	float rim=1.-smoothstep(.01,.29,edge);
	float shallow=1.-smoothstep(.6,2.65,depth);
	float shelf=fract((depth+.043*sin(7.*t+6.*v))*2.12);
	col*=.79+.21*smoothstep(.05,.57,shelf);
	col+=vec3(.065,.18,.22)*(1.-smoothstep(.0,.105,shelf))*shallow;
	col+=vec3(.25,.54,.55)*ripple*(.036+.23*shallow)*smoothstep(.28,.77,t);
	col+=vec3(.13,.43,.49)*rim*(.27+.58*v);
	float g=fract(depth*1.32+.06*sin(sync_time*.49+pos.x*1.5+v*3.));
	float wet=(1.-smoothstep(.05,.24,depth));
	float shelf_edge=(1.-smoothstep(.028,.092,min(g,1.-g)))*(1.-wet);
	col+=vec3(.08,.41,.53)*shelf_edge*shallow*(.36+.46*t);
	col+=vec3(.26,.72,.73)*(1.-smoothstep(.015,.056,edge+.027*(v-.5)))*(.28+.63*t);
	if(quality>0){
		vec2 sparkle=pos*vec2(1.52,2.5);
		float floss=sin(sparkle.y+v*6.+sync_time*.63)+cos(sparkle.x+t*5.-sync_time*.52);
		col+=vec3(.22,.49,.46)*(1.-smoothstep(.0,.092,abs(floss)))*shallow*.27;
		vec2 horizon=normalize(INV_VIEW_MATRIX[2].xz);
		vec2 sample_pos=pos-horizon*(1.35+v*1.42)+(vec2(t,v)-.5)*1.45;
		vec3 reflection=texture(radiance_field,sample_pos*field_scale+.5).rgb;
		col+=reflection*(.16+.28*ripple+.17*smoothstep(.48,.62,v))*(.31+.69*shallow);
		vec2 drifted=point+vec2(v-.5,t-.5)*.77;
		// A short ray in the projected height field reflects the *actual*
		// nearby source class. No viewport readback or second render pass.
		float slope=abs(INV_VIEW_MATRIX[2].y)/max(.25,length(INV_VIEW_MATRIX[2].xz));
		vec3 reflected=vec3(0.);
		float coverage=0.;
		for (int j=1;j<=5;j++){
			if(quality<2 && j>2)break;
			float travel_d=float(j)*1.07;
			vec2 surface=(drifted-horizon*travel_d)*field_scale+.5;
			vec2 feature=texture(reflection_map,surface).rg;
			float visibility=smoothstep(.01,.63,feature.g*8.-travel_d*slope)*(1.-coverage);
			vec3 tone=feature.r>.84?vec3(.61,.21,1.):(feature.r>.56?vec3(.26,.47,1.):(feature.r>.34?vec3(.11,.96,.79):(feature.r>.2?vec3(.22,.84,1.):vec3(.016,.068,.19))));
			reflected+=tone*visibility;
			coverage+=visibility;
		}
		col=mix(col,reflected,.32*coverage);
		col+=reflected*(.25*ripple+.24*smoothstep(.26,.6,v));
		vec2 facets=point*vec2(2.46,3.46)+.83*vec2(v,t);
		float phase_r=sync_time*.56;
		float lace=abs(sin(facets.x+sin(facets.y+phase_r))+.75*cos(facets.y+cos(facets.x-phase_r))+.19*sin(dot(facets,vec2(1.44,1.31))+phase_r));
		col+=vec3(.14,.47,.62)*(1.-smoothstep(.016,.134,lace))*shallow*(.22+.67*v);
		col+=vec3(.16,.4,.45)*smoothstep(.89,.99,cos(4.*point.x+7.*point.y+t*6.))*smoothstep(.43,.72,v)*shallow*.33;
		col+=vec3(.43,.76,.81)*river.z*smoothstep(.58,.76,v)*(.33+.36*ripple)*shallow;
		// Sparse curved streaks over the dark centre of the downstream pool.
		vec2 delta=pos-sink_center;
		float dist=length(delta);
		if(dist<8. && dist>.01){
			float arc=atan(delta.y,delta.x)*3.+dist*2.78-sync_time*.91;
			float streak=1.-smoothstep(.02,.17,abs(sin(arc)+.55*(t-.5)));
			float band=smoothstep(1.,4.1,dist)*(1.-smoothstep(4.4,7.75,dist));
			col+=vec3(.065,.36,.49)*band*streak*smoothstep(.37,.66,v);
			col+=vec3(.015,.095,.18)*band*(.34+.35*cos(arc));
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
	ALPHA=mix(.64,.985,smoothstep(.08,2.04,depth));
}
