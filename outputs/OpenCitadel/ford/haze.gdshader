shader_type spatial;
render_mode blend_add,cull_disabled,unshaded,depth_draw_never,shadows_disabled,fog_disabled;
uniform int kind=0;
uniform float elapsed;
varying float id;
void vertex(){
	vec3 pos=MODEL_MATRIX[3].xyz;
	id=pos.x*3.14+pos.z*1.2;
	vec2 extent=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	if(kind==0){
		float height=(VERTEX.y+.5)*extent.y;
		pos+=vec3(-.196,1.,-.706)*height;
		pos+=normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z))*((1.08-height*.039)*VERTEX.x*extent.x+.068*sin(elapsed*.28+id));
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
	} else {
		if(kind==2)pos+=vec3(.131,.218,.237)*sin(vec3(.37,.67,1.)*elapsed+id);
		POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(pos,1.)+vec4(VERTEX.xy*extent,0.,0.));
	}
}
void fragment(){
	float a=UV.x;
	if(kind==0){
		float h=1.-UV.y;
		float wisps=(1.-smoothstep(.02,.41,abs(a-.5)))*.32;
		wisps+=smoothstep(.12,.24,a)*(1.-smoothstep(.27,.515,a))*.29;
		wisps+=(1.-smoothstep(.031,.094,abs(a-.685)))*.27;
		wisps+=(1.-smoothstep(.0,.023,abs(a-.39)))*.113;
		float fill=smoothstep(.0,.36,h)*(1.-smoothstep(.74,1.,h));
		ALBEDO=vec3(.288,.706,1.);
		ALPHA=fill*wisps*(.268+.04*sin(elapsed*.6+id));
	}else{
		float r=length(UV-.5)*2.;
		float halo=(1.-smoothstep(.0,.94,r));
		if(kind==1){
			ALBEDO=vec3(1.,.403,.057);
			ALPHA=.36*halo*halo*(.94+.06*sin(elapsed*6.+id));
		} else {
			ALBEDO=vec3(1.,.968,.356);
			ALPHA=(.56+.44*sin(elapsed*1.4+id))*(halo*halo*.36+1.-smoothstep(.047,.196,r));
		}
	}
}
