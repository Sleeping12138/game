shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float purity = 0.0;
uniform float elapsed;
uniform sampler2D wash : filter_linear, repeat_disable;
uniform int style;
uniform vec3 center;
uniform bool detailed=true;
float speck(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yxz+33.33);
	return fract((v.x+v.y)*v.z);
}
varying vec2 stream;
varying float spray_light;
void vertex() {
	stream=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	spray_light=0.;
	if(style==7){
		float k=float(INSTANCE_ID);
		float t=elapsed*.31+k*8.6;
		vec3 q=vec3(mod(k*17.257+cos(t)-center.x,26.)-13.,
			1.25+sin(t)*.57+mod(k*9.25,2.7),
			mod(k*10.97+sin(t*.8)-center.z,26.)-13.);
		VERTEX=VERTEX*(.11+.13*smoothstep(.08,.95,sin(t*3.4)))+transpose(mat3(MODEL_MATRIX))*q;
		stream=(center+q).xz;
	}
	if(style==4) {
		vec2 at=MODEL_MATRIX[3].xz;
		float seed=speck(at*19.);
		float scale=speck(at.yx*51.);
		float age=fract(elapsed*(1.6+.95*seed)+scale);
		float arc=age*(1.-age);
		float size=(.026+.058*seed)*(1.-age*.47);
		vec3 offset=vec3((seed-.5)*age*.97,arc*(.44+1.56*scale),(.5-scale)*age*.9);
		vec2 shape=VERTEX.xy*vec2(size,size*(2.-3.5*arc));
		VERTEX=offset+transpose(mat3(MODELVIEW_MATRIX))*vec3(shape,0.)*float(detailed);
		spray_light=.39*seed+arc*2.4;
	}
}
void fragment() {
	vec2 uv=UV;
	float t=elapsed;
	vec3 color;
	float a=0.;
	if(style==0) {
		// The lip catches the light, then the ribbon thins into uneven
		// streaks. Use world position to vary neighbouring cascades.
		float u=dot(stream,vec2(1.,.23));
		float drop=uv.y*(1.32-.36*uv.y)-t*.94;
		float x=u+.026*sin(drop*6.+u*17.);
		float strand=floor(x*13.);
		float band=speck(vec2(strand,1.));
		float foam=speck(vec2(strand,floor(drop*4.+band)));
		float tip=fract(drop*4.+band);
		float gleam=(1.-smoothstep(.03,.63,tip))*smoothstep(.49,.92,foam);
		float lip=1.-smoothstep(.02,.18,uv.y+.052*band);
		float foot=smoothstep(.79,.99,uv.y+.12*foam);
		color=mix(vec3(.247,.018,.079),vec3(.721,.061,.138),band*.78+foam*.29);
		float thread=.5+.5*sin(17.2*drop+25.7*x+5.1*band);
		color+=vec3(.174,.061,.047)*thread*thread;
		color+=vec3(.59,.274,.213)*(gleam+.85*lip+.65*foot);
		color+=vec3(.50,.57,.45)*foam*(foot+lip);
		float spray=speck(floor(vec2(uv.x,drop)*33.));
		color+=vec3(.7,.46,.42)*foot*smoothstep(.77,.94,spray);
		a=(1.-smoothstep(.39,.5,abs(uv.x-.5)))*(.65+.32*band);
	} else if(style==1) {
		vec2 local=(uv-vec2(.5,.375))*vec2(2.,1.91);
		float r=length(local);
		float fleck=speck(floor(stream*21.));
		float froth=speck(floor(stream*16.)+floor(t*6.));
		float wave=fract(r*2.73-t*1.07+.083*fleck);
		float rim=1.-smoothstep(.01,.136,abs(wave-.28));
		float fringe=(1.-smoothstep(.49,1.,r))*smoothstep(.0,.09,uv.y);
		float splash=1.-smoothstep(.09,.5,r-.13*froth);
		a=fringe*(.09+.94*splash+rim*(.24+.84*fleck));
		color=mix(vec3(.611,.049,.119),vec3(1.,.52,.48),splash*froth+.37*rim);
		color+=vec3(.16,.3,.24)*splash*step(.75,froth);
	} else if(style==7) {
		vec3 hue=texture(wash,stream/vec2(textureSize(wash,0))+.5).rgb;
		float tilt=sin(.97*elapsed+stream.x*1.25+stream.y*1.07);
		vec2 petal=uv-.5;
		petal.x+=petal.y*tilt*.72;
		petal.y*=1.3+tilt*.33;
		float r=length(petal);
		float motes=1.-smoothstep(.02,.47,r);
		a=mix(motes,.87*(1.-smoothstep(.08,.32,r)),smoothstep(.44,.75,hue.b));
		color=mix(hue*1.3,vec3(1.,.79,.38),.24)+.19*motes;
		color=mix(color,vec3(.61,.91,1.),purity*.8);
	} else if(style==6) {
		float w=sin(stream.x*.97+stream.y*.39-t*.48)+.58*sin(stream.x*2.64+t*.71);
		float h=.22+.069*w;
		float density=(1.-smoothstep(0.,.38,abs(uv.y-h)))*smoothstep(.01,.24,uv.y);
		a=(detailed?.224:.0)*density*(1.-smoothstep(.16,.5,abs(uv.x-.5)))*(.75+.21*w);
		color=mix(vec3(.729,.427,.547),vec3(.32,.79,.83),max(purity,1.-smoothstep(-12.,-8.,stream.y)));
	} else if(style==2) {
		float x=uv.x+.008*sin(.43*t);
		float ray=.54*sin(x*27.-t*.15)+.36*cos(x*52.+t*.13);
		if(detailed)ray+=.164*cos(x*159.-t*.283+sin(4.32*x))+.097*sin(x*273.+t*.5);
		float gap=smoothstep(-.36,.89,ray);
		float core=1.-smoothstep(.0,.5,abs(x-.5));
		color=mix(vec3(.532,.031,.083),vec3(.994,.105,.157),core*(.79+.21*ray));
		float branch=gap*.214;
		color+=vec3(.06,.047,.057)*branch;
		a=(.275+branch)*core*core*(.79+.277*ray)*smoothstep(.0,.21,uv.y)*(1.-smoothstep(.79,1.,uv.y));
	} else if(style==4) {
		color=mix(vec3(.71,.065,.148),vec3(1.,.67,.61),spray_light);
		a=1.-smoothstep(.25,.5,length(uv-.5));
	} else {
		color=style==5 ? vec3(.24,.83,.94) : vec3(1.,.68,.26);
		a=(1.-smoothstep(.0,.5,length(uv-.5)))*.88;
	}
	if (style==0 || style==1 || style==2 || style==4) {
		vec3 silver=style==2 ? vec3(.84,.91,1.) : vec3(.29,.64,.73)*color.r + vec3(.65,.54,.57)*color.g;
		color=mix(color,silver,purity);
	}
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	ALPHA=clamp(a,0.,1.);
}
