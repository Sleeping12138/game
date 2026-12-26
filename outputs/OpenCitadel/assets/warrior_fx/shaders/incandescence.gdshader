shader_type spatial;
render_mode blend_add,unshaded,depth_draw_never,cull_disabled,shadows_disabled,fog_disabled;
uniform float shine;
uniform float moment;
uniform float scorch;
uniform float reveal;
uniform float erosion;
uniform float salt;
uniform float blade_type;
uniform float width;
uniform float rough;
uniform vec3 origin;
varying vec2 projected;
void vertex(){
	float u=UV.x;
	float v=UV.y;
	float belly=sin(3.1415926*u);
	float flow=u*14.0-11.0*moment+salt;
	float wave=.33*sin(flow)+.18*sin(2.7*flow+2.6*v);
	float curl=belly*(1.0-v);
	if(blade_type<1.5){
		VERTEX.y+=curl*(wave*rough+.81*(width-1.0));
		VERTEX.xz*=1.0+curl*(.28*(1.0-width)+.078*wave);
		if(blade_type>.5){
			VERTEX.y+=.27*sin(flow*.52)*belly+.17*sin(4.4*moment+salt)*u;
		}
	}
	if(blade_type>2.5){
		float side=atan(VERTEX.z,VERTEX.x);
		float tooth=sin(9.*side+1.3)+.54*sin(17.*side);
		VERTEX.y*=.79+.26*sin(4.0*side+salt)+.13*tooth;
		float bend=(1.-u)*(.12*tooth+.21*(.5-v));
		VERTEX.xz=mat2(vec2(cos(bend),sin(bend)),vec2(-sin(bend),cos(bend)))*VERTEX.xz;
		VERTEX.xz*=1.0-.14*erosion*belly;
	}
	float d=(v-.68)*belly;
	if(blade_type<.5){
		VERTEX.xz+=normalize(VERTEX.xz)*d*2.02;
		VERTEX.y+=.14*d;
	}else if(blade_type<1.5){
		VERTEX.y+=d*2.4;
		VERTEX.xz+=normalize(VERTEX.xz)*d*1.85;
	}else{
		VERTEX.xz+=normalize(VERTEX.xz)*d*2.;
		VERTEX.y+=d*.46;
	}
	projected=(MODELVIEW_MATRIX*vec4(VERTEX,1.)-VIEW_MATRIX*vec4(origin,1.)).xy;
}
void fragment(){
	float d=abs(UV.y-.74);
	float flare=pow(1.-smoothstep(.0,.263,d),2.);
	float gleam=smoothstep(.14,.86,sin(17.*UV.x-17.*moment+salt));
	float spike=1.-smoothstep(.003,.012,abs(UV.y-.935+sin(22.*UV.x-18.*moment)*.012));
	float a=smoothstep(.05,.4,UV.x-.75*erosion)*(1.-smoothstep(reveal-.11,reveal,UV.x));
	float guard=smoothstep(.95,2.33,length(projected));
	ALBEDO=mix(vec3(1.,.172,.009),vec3(1.,.71,.24),spike);
	ALPHA=min(1.,(flare*(.48+gleam*.47)+spike*gleam)*shine*guard*a*(1.-erosion));
}
