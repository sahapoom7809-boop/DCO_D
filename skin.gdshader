shader_type spatial;
render_mode cull_disabled;
uniform sampler2D faces : source_color, filter_linear_mipmap;
void fragment(){
	vec3 pigment = mix(COLOR.rgb,texture(faces,UV).rgb,COLOR.a);
	vec3 ash = vec3(.67,.69,.54)*dot(pigment,vec3(.3,.6,.1));
	// The source already contains soft key lighting. Retain dynamic shadows
	// and a little fill without doubling the key in direct sunlight.
	vec3 skin = mix(ash,pigment,UV2.x);
	ALBEDO = skin*.73;
	EMISSION = skin*.22;
	ROUGHNESS = .9;
	SPECULAR = .08;
}
