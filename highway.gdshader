shader_type spatial;
render_mode cull_disabled;
void fragment(){
 float x=abs(UV.x-.5)*2.;
 float speck=fract(sin(dot(floor(UV*vec2(206.,32.)),vec2(12.9898,78.233)))*43758.54);
 if(x>.94+speck*.06)discard;
 vec3 col=mix(vec3(.095,.107,.106),vec3(.27,.214,.132),smoothstep(.77,.95,x));
 col*=.80+.3*speck+.06*sin(UV.y*1.4);
 if((abs(x-.025)<.011 && mod(UV.y,3.)<2.)||abs(x-.745)<.014)col=mix(col,vec3(.82,.61,.25),speck*.94);
 ALBEDO=col;
 ROUGHNESS=.87;
}
