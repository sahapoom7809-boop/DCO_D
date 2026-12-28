shader_type spatial;
uniform vec4 tint : source_color;
uniform bool leaf=false;
uniform bool yard=false;
varying vec3 wp;
varying vec3 wn;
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
void vertex(){
 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 if(leaf){
  VERTEX*=.85+.41*hash(floor(VERTEX.xz*14.)+VERTEX.y);
  VERTEX.x+=sin(wp.z*2.+TIME)*.024;
 }
}
void fragment(){
 vec3 a=abs(wn);
 vec2 p=a.y>max(a.x,a.z)?wp.xz:vec2(a.x>a.z?wp.z:wp.x,wp.y);
 float grain=noise(p*57.);
 float chips=noise(p*16.)*.37+grain*.22+noise(p*3.)*.41;
 float wear=noise(p*vec2(4.,.67))*.6+chips*.4;
 vec3 c=tint.rgb;
 float relief=chips;
 if(leaf){
  float v=noise(p*9.+noise(p*28.)*.8);
  c*=mix(.18,1.8,v)*(.8+.42*wn.y);
  c+=vec3(.073,.064,.008)*smoothstep(.54,.79,v);
  relief=v;
 }else if(yard){
  vec2 seam=abs(fract(p*.34+.003*chips)-.5);
  float joint=smoothstep(.487,.5,max(seam.x,seam.y));
  float crack=1.-smoothstep(.002,.019,abs(noise(p*1.34+chips*.33)-.47));
  c*= (.37+chips*.9+noise(p*.4)*.31)*(1.-.47*joint)*(1.-.51*crack);
  c=mix(c,vec3(.09,.105,.084),smoothstep(.52,.76,wear));
  relief-=joint*.39;
 }else{
  c*=.52+.68*chips+.28*wear;
  c=mix(c,vec3(.18,.076,.031),smoothstep(.67,.8,wear)*.67);
  c*=.54+.46*smoothstep(.0,.86,wp.y+chips*.23);
  c+=vec3(.04)*smoothstep(.65,.83,chips);
 }
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec3 rx=cross(dy,NORMAL),ry=cross(NORMAL,dx);
 float det=dot(dx,rx);
 vec3 grad=sign(det)*(dFdx(relief)*rx+dFdy(relief)*ry);
 NORMAL=normalize(max(abs(det),.000001)*NORMAL-grad*(leaf?.036:.009));
 ALBEDO=c;
 ROUGHNESS=.57+.39*wear;
}
