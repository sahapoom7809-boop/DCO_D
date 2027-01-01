shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic;
uniform float damage=0.;
uniform bool skin=false;
varying vec3 model;
void vertex(){model=VERTEX;}
void fragment(){
 vec3 c=texture(atlas,UV).rgb;
 float dirt=1.-smoothstep(.04,.46,model.y);
 float wound=damage*smoothstep(.02,.19,sin(model.x*41.+model.z*16.)*.09+sin(model.y*93.)*.105+.02);
 ALBEDO=mix(c*1.32,vec3(.14,.081,.045),dirt*.29);
 ALBEDO=mix(ALBEDO,vec3(.16,.016,.008),wound);
 ROUGHNESS=skin?.61:.83;
}
