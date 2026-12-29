shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
uniform sampler2D faces : source_color, filter_linear_mipmap;
void vertex(){ local = VERTEX; }
void fragment(){
	vec3 p = local*170.;
	float thread = sin(p.y*1.9+sin(p.x*.49))*cos((p.z+p.x)*1.7);
	float wear = sin(p.x*.31+p.z*.25)*cos(p.y*.39+sin(p.z*.2));
	float lightness = dot(COLOR.rgb,vec3(.3,.56,.14));
	ALBEDO = mix(vec3(lightness),COLOR.rgb,.68)*(.78+thread*.016+wear*.059);
	EMISSION = vec3(0.);
	if (UV2.x > .001){
		vec3 cloth = texture(faces,UV).rgb;
		ALBEDO = mix(ALBEDO,cloth*.78,UV2.x);
		EMISSION = cloth*.17*UV2.x;
	}
	SPECULAR = .18;
	ROUGHNESS = .92;
	EMISSION += ALBEDO * (.18 + .24 * pow(1. - clamp(dot(NORMAL,VIEW),0.,1.),2.));
}
