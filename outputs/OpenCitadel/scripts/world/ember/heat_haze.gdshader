shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D convection: filter_linear_mipmap,repeat_enable;
uniform float clock;
uniform vec3 hero;
uniform float focus;
varying vec3 data;
void vertex(){
	vec3 o=MODEL_MATRIX[3].xyz;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	float kind=INSTANCE_CUSTOM.r;
	float rng=INSTANCE_CUSTOM.b;
	float size=INSTANCE_CUSTOM.g*5.;
	float radius=length(o.xz-hero.xz);
	float fade=smoothstep(1.24,3.43,radius)*(1.-smoothstep(11.,18.,radius))*(1.-.81*focus);
	float f=clock*(.152+.038*rng)+rng*43.1;
	data=vec3(kind,f,fade);
	vec2 xy=VERTEX.xy;
	if(kind>.72){
		float life=fract(f);
		data.b*=sin(3.14159*life);
		VERTEX=(right*xy.x+up*xy.y)*size*(1.14+life*1.23)+vec3(.34*life,2.19*life+.2,.21*sin(f));
	}else if(kind>.2){
		VERTEX=(right*xy.x+up*xy.y)*size*3.06+vec3(.0,.34*size,.0);
	}else{
		VERTEX=(right*xy.x*1.96+up*xy.y*1.39)*size+vec3(0.,.68,0.);
	}
}
void fragment(){
	vec2 uv=UV-.5;
	float f=data.g;
	vec2 a=texture(convection,vec2(uv.x*.39,uv.y*.32+f*.18)+f*.007).rg;
	uv.x+=.134*(a.r-.51);
	float disc=1.-smoothstep(.02,.48,length(uv)+.061*(a.g-.5));
	vec3 color=vec3(1.,.231,.027);
	float alpha=0.;
	if(data.x>.72){
		color=mix(vec3(.124,.068,.111),vec3(.49,.216,.085),a.r);
		alpha=disc*(.32+.51*a.g);
	}else if(data.x>.2){
		color=vec3(1.,.311+.108*a.g,.032);
		alpha=disc*disc*.52;
	}else{
		float streak=1.-smoothstep(.02,.107,abs(a.r-.56));
		color=mix(color,vec3(1.,.648,.184),streak);
		alpha=disc*(.162*a.g+.128*streak)*smoothstep(-.41,-.12,uv.y);
	}
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	ALPHA=alpha*data.z;
}
