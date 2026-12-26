shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, world_vertex_coords, depth_draw_opaque;
// Matches WaterWaves sample positions, including the seams between parcels.
uniform sampler2D riverbanks : filter_linear_mipmap, repeat_disable;
uniform sampler2D canopy : filter_linear_mipmap, repeat_disable;
uniform float purity = 0.0;
uniform sampler2D vertex_noise_big : filter_linear,repeat_enable;
uniform sampler2D vertex_noise_big2 : filter_linear,repeat_enable;
uniform float scroll;
uniform float height_scale=.065;
uniform float v_noise_tile=9.;
uniform float wave_speed=.042;
uniform float sync_time=0.;
uniform vec3 wake=vec3(0.,0.,-3.);
uniform vec3 trail=vec3(0.,0.,-3.);
uniform int quality=2;
uniform vec2 lotus[6];
uniform vec3 crossings[4];
varying vec3 point;
float ring(vec3 source) {
	float age=sync_time-source.z;
	float d=length(source.xy-point.xz);
	return (1.-smoothstep(.02,.094,abs(d-age*1.86)))*(1.-smoothstep(.08,.96,age));
}
void vertex() {
	point=VERTEX;
	vec2 a=point.xz/v_noise_tile+vec2(scroll,0.);
	vec2 b=(point.xz+vec2(.3,.476))/v_noise_tile-vec2(0.,scroll);
	VERTEX.y+=(1.5*textureLod(vertex_noise_big,a,0.).r+.5*textureLod(vertex_noise_big2,b,0.).r-1.)*height_scale;
}
// Compress and bend the current around the upstream side of each exposed rock.
// Downstream, the two edges of the wake separate with distance.
vec3 eddy_at(vec2 p,vec2 rock,vec2 flow,float radius) {
	vec2 q=p-rock;
	float along=dot(q,flow);
	float across=dot(q,vec2(-flow.y,flow.x));
	float rad=length(q);
	float influence=1.-smoothstep(radius,1.64,rad);
	float fan=abs(across)-radius-.22*max(along,0.);
	float bow=1.-smoothstep(.018,.094,abs(rad-radius-.091));
	float wake_line=(1.-smoothstep(.018,.104,abs(fan)))*smoothstep(.1,.31,along);
	return vec3(vec2(-flow.y,flow.x)*across*influence*.69,influence*max(bow,wake_line));
}
void fragment() {
	vec2 pos=point.xz;
	vec4 border=mix(vec4(1.),vec4(UV2.x,1.-UV2.x,UV2.y,1.-UV2.y),COLOR);
	float shore=min(min(border.x,border.y),min(border.z,border.w));
	vec2 dir=normalize(vec2(smoothstep(.25,6.,pos.y)*1.8-smoothstep(.3,7.,-pos.y)*1.27,-1.));
	vec3 turn=vec3(0.);
	if(quality>0 && abs(pos.x)<10. && abs(pos.y)<11.) {
		if(pos.y< -6.) {
			turn=eddy_at(pos,vec2(-1.5,-8.5),dir,.55)+eddy_at(pos,vec2(1.5,-8.5),dir,.59)
				+eddy_at(pos,vec2(4.5,-8.5),dir,.47);
		} else if(pos.y<0.) turn=eddy_at(pos,vec2(7.5,-3.5),dir,.52);
		else turn=eddy_at(pos,vec2(4.5,6.5),dir,.46);
	}
	// Crossfade two advected phases. Both meet at the wrapped water clock.
	vec2 current=dir*.925+turn.xy;
	float f=fract(scroll*6.);
	float g=fract(f+.5);
	vec2 drift=pos-turn.xy;
	float a=texture(vertex_noise_big,(drift-2.16*current*f)*.108).r;
	float b=texture(vertex_noise_big,(drift-2.16*current*g)*.108+.41).r;
	float swell=mix(b,a,1.-abs(f*2.-1.));
	float silt=texture(vertex_noise_big2,pos*.072+vec2(0.,scroll)).r;
	vec2 along=normalize(INV_VIEW_MATRIX[2].xz+vec2(.00001));
	vec2 side=vec2(along.y,-along.x);
	vec2 cell=vec2(dot(drift,side),dot(drift,along))+.81*(vec2(swell,silt)-.5);
	float ripple=texture(vertex_noise_big2,cell*vec2(.091,.405)+vec2(scroll,-scroll)).r;
	float wave=mix(swell,ripple,.64);
	if(quality>0) {
		float chop=texture(vertex_noise_big,cell*vec2(.117,.732)+vec2(-scroll,2.*scroll)).r;
		wave+=.188*(chop-.5);
	}
	float depth=max(.01,UV.x+(silt-.5)*.61);
	float bank=(1.-smoothstep(.018,.47,shore))*(.63+.32*silt);
	float pool=smoothstep(.83,2.27,depth);
	float shallow=1.-smoothstep(.042,1.127,depth);
	vec3 dark=mix(vec3(.164,.016,.067),vec3(.039,.119,.174),purity);
	vec3 red=mix(vec3(.334,.031,.081),vec3(.197,.434,.457),purity);
	vec3 col=mix(dark,red,shallow*.72+.18*swell);
	col=mix(col,mix(vec3(.074,.024,.081),vec3(.037,.098,.156),purity),pool*.88);
	col*=.64+.51*silt+.19*swell;
	// A single reusable overhead projection for crowns, gate, cliff and bridge.
	vec2 size=vec2(textureSize(canopy,0));
	vec2 ref=(pos+vec2(wave-.5,swell-.5)*1.82)/size+.5;
	vec3 trees=textureLod(canopy,ref-along*3.99/size,.89).rgb;
	float rock=textureLod(riverbanks,ref-along*.64/size,.2).b;
	if(quality>0)trees=max(trees,textureLod(canopy,ref-along*1.82/size,.42).rgb);
	float bridge=(1.-smoothstep(2.64,3.61,abs(pos.x-8.)))*(1.-smoothstep(1.62,3.12,abs(pos.y)+.41*(wave-.5)));
	float occlusion=clamp(max(max(trees.r,trees.b),bridge)*.79+rock*.34+trees.g*.53,0.,1.);
	float sky=1.-occlusion;
	col*=1.-.41*occlusion-.27*bank;
	col+=vec3(.022,.029,.059)*sky*(.5+.5*swell);
	float facet=smoothstep(.439,.591,wave);
	float lane=1.-smoothstep(.15,2.96,abs(dot(pos-vec2(2.85,-7.94),side)+.83*(swell-.5)));
	float light=lane*(.212+.788*sky)*(.33+.67*smoothstep(.29,.69,silt));
	float span=clamp(fwidth(wave)*.69,.026,.128);
	float edge=(1.-smoothstep(.001,span,abs(wave-.632)))*min(1.,.046/span);
	float sparkle=edge*smoothstep(.486,.697,swell*.61+silt*.39);
	float brush=smoothstep(.565,.708,wave)*smoothstep(.39,.718,silt*.76+ripple*.24);
	float glimmer=brush*smoothstep(.28,.76,swell*.41+ripple*.59);
	vec3 moon=mix(vec3(.66,.095,.124),vec3(.393,.563,.64),purity);
	vec3 silver=mix(vec3(.92,.526,.417),vec3(.736,.82,.86),purity);
	col+=moon*(.062+.476*light)*facet*(1.-.65*pool);
	col+=moon*glimmer*(.512+.582*light+.168*sky)*(1.-.54*pool);
	col+=moon*trees.b*facet*.178;
	col+=silver*sparkle*(.086+.75*light+.2*sky)*(1.-.58*pool);
	float seam=1.-smoothstep(.014,.069,abs(shore-.118-.142*ripple));
	float scum=smoothstep(.293,.711,wave)*(.39*turn.z+.211*seam);
	col+=silver*scum+moon*bank*facet*.182;
	float ring_light=ring(wake)+ring(trail);
	for(int i=0;i<4;i++)ring_light+=ring(crossings[i]);
	col+=mix(moon,silver,.67)*ring_light*.726;
	float lantern=0.;
	for(int i=0;i<6;i++) {
		vec2 v=pos-lotus[i];
		vec2 path=vec2(dot(v,side)+.55*(wave-.5),dot(v,along)-.29);
		lantern+=(1.-smoothstep(.05,.98,length(path*vec2(2.45,.87))))*(.096+.34*facet+.46*edge);
	}
	col+=vec3(.94,.458,.116)*lantern;
	ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(.0001)),vec3(2.2));
	ALPHA=mix(.788,.974,smoothstep(.04,1.46,depth))-purity*(.093+.087*sky);
}
