shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float wind=sin(p.x*1.16+p.z*.72+TIME*1.37)+.42*sin(p.z*2.6-TIME*3.1);
	VERTEX.xz+=vec2(.048,.021)*wind*COLOR.a;
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.87;
}
