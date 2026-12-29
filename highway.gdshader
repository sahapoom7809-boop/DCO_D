shader_type spatial;
render_mode cull_disabled;
uniform float rain;
uniform float drops;
uniform vec4 beam;
uniform float headlights;
float hash(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
 q+=dot(q,q.yzx+19.19);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
varying vec2 ground;
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 p=vec2((UV.x-.5)*6.3,UV.y);
 float x=abs(p.x);
 float grit=noise(p*29.);
 float dirt=.45*noise(p*.59)+.34*noise(p*3.9)+.21*grit;
 float edge=x+dirt*.55;
 if(edge>3.23)discard;
 vec3 road=mix(vec3(.078,.089,.089),vec3(.26,.195,.112),smoothstep(2.38,3.24,edge));
 float seam=abs(noise(p*1.59+dirt*.67)-.54);
 float track=abs(abs(x-1.29)-.46);
 road*=.44+.72*dirt+.36*grit-.19*(1.-smoothstep(.018,.175,track));
 road*=1.-.7*(1.-smoothstep(.002,.033,seam))*smoothstep(.41,.62,dirt);
 if((abs(x-.079)<.039 && mod(p.y,3.)<2.)||abs(x-2.35)<.054)road=mix(road,vec3(.88,.598,.203),smoothstep(.21,.58,grit)*.77);
 float pool=smoothstep(.53,.61,noise(p*vec2(1.8,.39))*.7+dirt*.3)*rain;
 ALBEDO=mix(road,vec3(.133,.174,.201)+grit*.031,pool*.67)*(1.-rain*.21);
 ROUGHNESS=.86-.64*pool;
 if(rain>.01){
  vec2 cell=p*2.4;
  float seed=hash(floor(cell));
  float age=fract(TIME*1.78+seed);
  float radius=length(fract(cell)-.5+.18*vec2(seed-.5,fract(seed*41.)-.5));
  float ring=(1.-smoothstep(.004,.024,abs(radius-age*.226)))*(1.-age);
  float water=pool*rain;
  
  ALBEDO=mix(ALBEDO,vec3(.213,.295,.356),water*.34);
  ROUGHNESS=mix(ROUGHNESS,.18,water);
  ALBEDO+=vec3(.27,.34,.39)*drops*ring*water*step(.27,seed);
 }
 EMISSION = ALBEDO * vec3(.17,.22,.28);
 if(headlights>.01){
  float reach=max(.01,length(beam.zw));
  vec2 dir=beam.zw/reach;
  vec2 delta=ground-beam.xy;
  float along=dot(delta,dir);
  float side=abs(dot(delta,vec2(dir.y,-dir.x)));
  float width=.32+max(0.,along)*.26;
  float fade=smoothstep(.0,.61,along)*(1.-smoothstep(.18*reach,reach,along));
  float light=1.-smoothstep(.06,width,abs(side-.51-.034*along));
  EMISSION+=vec3(1.,.855,.589)*(.21+.69*ALBEDO)*light*fade*headlights;
 }
}
