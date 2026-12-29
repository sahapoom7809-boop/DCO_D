shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float rain;
uniform float wind;
uniform float dusk;
uniform float flash;
uniform float shelter;
uniform float wound;
uniform float mist;
float hash(vec2 p){
	vec3 p3=fract(p.xyx*vec3(.1031,.1030,.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float curtain(vec2 p,float t){
	p.x-=p.y*wind;
	p*=vec2(144.,12.2);
	p.y-=t+hash(vec2(floor(p.x),1.))*13.;
	vec2 q=fract(p);
	float seed=hash(floor(p));
	float w=1.-smoothstep(.015,.106,abs(q.x-.49));
	return w*smoothstep(.7,.98,seed)*smoothstep(.21,.97,q.y);
}
float sheet(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void fragment(){
	vec2 p=SCREEN_UV;
	vec3 c=texture(screen_tex,p).rgb;
	float frame=dot(p-.5,p-.5);
	float l=dot(c,vec3(.2126,.7152,.0722));
	c=mix(c,vec3(l),rain*.24);
	c=mix(c,vec3(.072,.126,.127),.105*(1.-smoothstep(.04,.41,l)));
	c=mix(c,c*vec3(1.07,.979,.896),dusk*.64);
	c*=1.-.34*frame;
	float haze=max(.0,.61-p.y+.16*sin(p.x*7.+TIME*.23+p.y*9.)+.064*cos(31.*p.x-TIME*.34));
	if(mist>.001){
		float fog=sheet(p*vec2(4.3,5.7)+vec2(TIME*.078,.013*TIME));
		fog+=.36*sheet(p*vec2(7.1,16.)+TIME*.054+fog*.73);
		c=mix(c,vec3(.71,.766,.75),(.21+.65*haze)*mist*fog*(1.-shelter));
	}
	if(rain>.002){
		float drops=(curtain(p,TIME*15.)+.82*curtain(p*1.4+2.,TIME*21.))*rain;
		c+=vec3(.61,.78,.91)*drops*.39*(1.-shelter);
		c+=vec3(.7,.83,1.)*flash*.14;
	}
	c=mix(c,vec3(.51,.04,.019),wound*smoothstep(.115,.52,frame)*.64);
	COLOR=vec4(c,1.);
}
