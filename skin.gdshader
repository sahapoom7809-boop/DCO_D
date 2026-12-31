shader_type spatial;
render_mode cull_disabled;
uniform sampler2D faces : source_color, filter_linear_mipmap;
uniform float injury = 0.;
varying vec3 face;
void vertex(){face=VERTEX;}
void fragment(){
	vec3 pigment = mix(COLOR.rgb,texture(faces,UV).rgb,COLOR.a);
	vec3 ash = vec3(.67,.69,.54)*dot(pigment,vec3(.3,.6,.1));
	// The source already contains soft key lighting. Retain dynamic shadows
	// and a little fill without doubling the key in direct sunlight.
	vec3 skin = mix(ash,pigment,UV2.x);
	vec2 q=face.xy-vec2(.051,-.034);
	q.x+=q.y*.61;
	float cut=1.-smoothstep(.001,.004,abs(q.x+.0016*sin(q.y*326.)));
	float bruise=1.-smoothstep(.003,.024,length(q));
	float wound=max(cut*(1.-smoothstep(.011,.024,abs(q.y))),.37*bruise);
	skin=mix(skin,vec3(.35,.035,.026),wound*smoothstep(.23,.72,injury)*step(face.z,-.032));
	float wrap = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO = skin*.79+vec3(.04,.014,.009)*wrap*UV2.x;
	EMISSION = skin*.256;
	ROUGHNESS = mix(.87,.61,COLOR.a);
	SPECULAR = .135;
}
