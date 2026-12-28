shader_type spatial;
render_mode cull_disabled;
uniform sampler2D faces : source_color, filter_linear_mipmap;
void fragment(){
	vec3 pigment = mix(COLOR.rgb,texture(faces,UV).rgb*1.13,COLOR.a);
	vec3 ash = vec3(.67,.69,.54)*dot(pigment,vec3(.3,.6,.1));
	ALBEDO = mix(ash,pigment,UV2.x);
	ROUGHNESS = .78;
	SPECULAR = .23;
}
