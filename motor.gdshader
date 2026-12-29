shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
uniform float wet;
void vertex(){local=VERTEX;}
void fragment(){
	vec3 c=COLOR.rgb;
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 r=reflect(-VIEW,NORMAL);
	vec3 sky=vec3(.5,.64,.72)*smoothstep(-.4,.9,r.y);
	float dirt=sin(27.*local.z+sin(local.x*12.))*sin(local.x*26.+local.y*14.);
	float grit=fract(sin(dot(floor(local*88.),vec3(3.39,11.1,7.62)))*1921.);
	float dust=(1.-smoothstep(.23,.82,local.y))*(.07+.12*grit+.041*dirt);
	ALBEDO=mix(c*(.96+.025*dirt+.037*grit),vec3(.43,.31,.19),dust);
	ROUGHNESS=.36-wet*.19;
	SPECULAR=.42;
	EMISSION=ALBEDO*.16+sky*(.06+.22*rim);
	if(UV.x>3.5){
		EMISSION=c*.63;
	}else if(UV.x>2.5){
		METALLIC=.59;
		EMISSION+=sky*.24;
	}else if(UV.x>1.5){
		ALBEDO=c*.51;
		EMISSION=c*.57+sky*(.28+.49*rim)+vec3(.093)*smoothstep(.76,.83,sin(7.*r.y+2.*r.x));
		ROUGHNESS=.13;
	}else if(UV.x>.5){
		ROUGHNESS=.82-wet*.2;
		EMISSION=c*.09;
	}
}
