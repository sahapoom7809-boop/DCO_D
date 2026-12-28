shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
void vertex(){ local = VERTEX; }
void fragment(){
	vec3 p = local*170.;
	float thread = sin(p.y*1.9+sin(p.x*.49))*cos((p.z+p.x)*1.7);
	float wear = sin(p.x*.31+p.z*.25)*cos(p.y*.39+sin(p.z*.2));
	float lightness = dot(COLOR.rgb,vec3(.3,.56,.14));
	ALBEDO = mix(vec3(lightness),COLOR.rgb,.68)*(.78+thread*.016+wear*.059);
	SPECULAR = .18;
	ROUGHNESS = .92;
}
