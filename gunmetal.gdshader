shader_type spatial;
render_mode cull_disabled;
uniform vec4 tone:source_color;
uniform bool timber;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
 vec3 v=local;
 float fleck=fract(sin(dot(floor(v*630.),vec3(56.32,14.19,77.88)))*625.23);
 float grain=sin(v.y*460.+sin(v.z*39.+v.x*32.)+sin(v.x*79.));
 float scuff=step(.94,fleck)*step(.69,grain);
 ALBEDO=tone.rgb*(.86+.19*fleck+grain*(timber?.14:.025))+vec3(scuff*.057);
 METALLIC=timber?0.:.53;
 ROUGHNESS=timber?.64:.33+fleck*.19;
}
