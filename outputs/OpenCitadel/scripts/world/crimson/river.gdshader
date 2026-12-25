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
void fragment() {
	// Sample in the river plane. The two axes line up with the long strokes
	// across the garden, independent of camera, parcels and view resolution.
	vec2 pos=point.xz;
	vec2 flow=vec2(dot(pos,vec2(-.707107)),dot(pos,vec2(-.707107,.707107)));
	vec4 border=mix(vec4(1.),vec4(UV2.x,1.-UV2.x,UV2.y,1.-UV2.y),COLOR);
	float shore=min(min(border.x,border.y),min(border.z,border.w));
	// Integer turns of the repeating textures keep motion continuous as the
	// wrapped WaterWaves clock crosses zero.
	float swell=texture(vertex_noise_big,pos*.071+vec2(0.,scroll)).r;
	float eddy=texture(vertex_noise_big2,pos*.098-vec2(scroll,0.)).r;
	float depth=max(.01,UV.x+(swell-.5)*.48);
	float pool=smoothstep(1.04,2.23,depth);
	float bank=(1.-smoothstep(.0,.37,shore))*(.39+.55*eddy);
	vec3 col=mix(vec3(.413,.029,.096),vec3(.191,.014,.091),smoothstep(.07,1.16,depth));
	col=mix(col,vec3(.052,.009,.069),pool);
	col*=.68+.45*eddy+.22*swell;

	// Long reflection cuts. Build up the lit faces in steps and save thin
	// highlights for the crests, with dark runs between them.
	vec2 st=flow+vec2(swell-.5,eddy-.5)*vec2(.81,.55);
	float fold=texture(vertex_noise_big,st*vec2(.057,.246)-vec2(scroll,scroll)).r;
	float ripple=fold;
	if(quality>0) {
		ripple=texture(vertex_noise_big2,st*vec2(.11,.47)+vec2(-scroll,scroll*2.)).r;
	}
	float wave=fold+.26*(ripple-.5);
	// The blood moon grazes the bend just above the eastern falls.
	float light=1.-smoothstep(.0,2.75,length((st-vec2(1.37,-7.76))*vec2(.94,1.19)));
	float lit=smoothstep(.36,.75,swell*.63+eddy*.37);
	float face=smoothstep(.39,.51,wave)*.18+smoothstep(.57,.61,wave)*.28;
	float width=max(.048,fwidth(wave));
	float crest=1.-smoothstep(.008,width,abs(wave-.625));
	float streak=crest*smoothstep(.45,.68,ripple)*(.048/width);
	col+=mix(vec3(.132,.013,.041),vec3(.53,.043,.069),lit)*face*(1.-.75*pool);
	col+=vec3(.67,.164,.166)*(.28+lit*.65)*streak*(1.-.88*pool);
	col+=vec3(.75,.093,.067)*light*(.06+face*1.34+.57*crest);
	col+=vec3(.42,.29,.25)*light*streak;
	col*=1.-bank;
	float line=1.-smoothstep(.004,.041,abs(shore-.045-.08*ripple));
	col+=vec3(.28,.042,.053)*line*smoothstep(.52,.77,fold);
	col+=vec3(.58,.201,.161)*(ring(wake)+ring(trail));
	// Tiny amber highlights break up into streaks on the same ripples
	// as the broad moonlit reflection. The pool has colder, deeper edges.
	float pollen=0.;
	for(int i=0;i<6;i++) {
		vec2 v=pos-lotus[i];
		vec2 shape=vec2(dot(v,vec2(.707107)),dot(v,vec2(.707107,-.707107)));
		shape.x+=(fold-.5)*.52;
		float path=length((shape-vec2(0.,.21))*vec2(2.11,.86));
		pollen+=(1.-smoothstep(.06,1.12,path))*(.22+.78*face+.57*crest);
	}
	col+=vec3(.46,.081,.112)*bank*smoothstep(.44,.82,swell*.39+ripple*.61);
	float bubbles=1.-smoothstep(.012,.067,abs(shore-.172-.128*fold));
	col+=vec3(.52,.179,.17)*bubbles*smoothstep(.49,.782,ripple);
	for(int i=0;i<4;i++)col+=vec3(.57,.297,.235)*ring(crossings[i]);
	// Project real bank, canopy and gate positions along the reflected sightline.
	// Distortion and filtering vary with ripple, depth and distance from shore.
	vec2 extent=vec2(textureSize(canopy,0));
	vec2 along=normalize(INV_VIEW_MATRIX[2].xz);
	vec2 facet=vec2(fold-.5,ripple-.5)*vec2(.95,1.1);
	vec2 ref=(pos+facet)/extent+.5;
	vec3 trees=textureLod(canopy,ref-along*4.05/extent,1.12).rgb;
	vec3 shade=trees;
	float rock=textureLod(riverbanks,ref-along*.6/extent,.1).b;
	if(quality>0){
		shade=max(shade,textureLod(canopy,ref-along*1.82/extent,.3).rgb);
		vec3 ridge=textureLod(canopy,ref-along*6.67/extent,1.47).rgb;
		shade.r=max(shade.r,ridge.r*.82);
	}
	float sky=clamp(1.-max(shade.r,shade.b)*.89-rock*.43,0.,1.);
	float scar=abs(sin(flow.y*9.+1.14*fold+3.24*eddy+sync_time*1.78));
	float ribbon=smoothstep(.86,1.,scar)*smoothstep(.52,.78,wave);
	col*=.76+sky*.24;
	col=mix(col,vec3(.102,.018,.064),min(.71,.48*shade.g+.38*rock));
	col+=vec3(.53,.098,.066)*shade.b*(.13+face);
	float glancing=smoothstep(.31,.71,.63*eddy+.37*ripple);
	col+=vec3(.73,.106,.094)*ribbon*(.086+.53*sky)*(.23+.77*glancing);
	if(quality>0){
		vec2 cs=st*vec2(.19,1.4)+vec2(scroll,-scroll*2.);
		float scratch=texture(vertex_noise_big2,cs).r;
		float spark=1.-smoothstep(.006,.055,abs(scratch*.64+wave*.36-.59));
		float glimmer=spark*smoothstep(.35,.77,glancing+light*.21)*(.15+.85*wave);
		col+=vec3(.433,.107,.087)*glimmer*(.68+.65*light)*(1.-.69*pool);
	}
	float vein=1.-smoothstep(.007,.057,abs(wave-.536));
	col+=vec3(.47,.071,.112)*vein*light;
	col+=vec3(.391,.085,.085)*min(1.,line+bubbles)*(.11+.62*eddy);
	vec3 clear_water=vec3(.045,.147,.21)+vec3(.21,.5,.56)*min(col.r,1.)+vec3(.44,.51,.57)*col.g;
	clear_water=mix(clear_water,vec3(.078,.279,.303)+.154*sky,bank*.38);
	col=mix(col,clear_water,purity);
	col+=vec3(.93,.419,.086)*pollen;
	col+=vec3(.034,.24,.264)*pool*face*smoothstep(.51,.83,swell);
	ALBEDO=OUTPUT_IS_SRGB?col:pow(col,vec3(2.2));
	ALPHA=mix(.83,.988,smoothstep(.0,1.8,depth))-purity*(.121+.073*sky);
}
