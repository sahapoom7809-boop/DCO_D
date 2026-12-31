shader_type spatial;
uniform vec4 tint : source_color;
uniform bool leaf=false;
uniform bool yard=false;
uniform int surface_kind=0;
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
 float gloss=0.;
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
  if(surface_kind==1 && a.y<.48){
   // Weatherboards have a beveled lower edge and staggered end joints.
   vec2 board=vec2(p.x*.34,p.y*5.15);
   float course=floor(board.y);
   float line=fract(board.y);
   float seam=fract(board.x+hash(vec2(course,1.)));
   float fade=1.-smoothstep(.16,.62,fwidth(board.y));
   float groove=smoothstep(.89,1.,line)+.51*smoothstep(.995,1.,seam);
   float grainband=noise(p*vec2(1.87,43.));
   c*=1.+fade*(.134*(grainband-.5)+.104*(hash(vec2(course,2.))-.5)-.49*groove);
   relief+=fade*(.32*line-.47*groove);
  }else if(surface_kind==2 && a.y<.52){
   vec2 tile=p*vec2(2.61,6.41);
   tile.x+=.5*mod(floor(tile.y),2.);
   vec2 edge=abs(fract(tile)-.5);
   float joint=smoothstep(.427,.49,max(edge.x,edge.y));
   float diff=hash(floor(tile));
   float fade=1.-smoothstep(.21,.73,fwidth(tile.y));
   c=mix(c,c*(.81+diff*.35),fade);
   c=mix(c,vec3(.26,.24,.21),fade*joint*.54);
   relief-=fade*joint*.44;
  }else if(surface_kind==3 && a.y<.57){
   float rib=cos(p.x*36.);
   c*=.89+.105*rib;
   relief+=rib*.245;
   gloss=.21;
  }else if(surface_kind==4 && a.y>.68){
   float joint=fract(p.y*3.4);
   float stripe=smoothstep(.87,1.,joint);
   c*=1.-.29*stripe;
   relief+=.27*joint-.29*stripe;
  }else if(surface_kind==5){
   // Cool upper panes, warm sill reflections and streaks on the glass.
   float sky=clamp(wn.y+.65*fract((wp.y-.76)/2.88)+.23*wear,0.,1.);
   float curtain=.5+.5*cos(p.x*13.+wear);
   c=mix(c,vec3(.142,.244,.287),sky*.78)+vec3(.039,.031,.019)*curtain;
   gloss=.46;
   relief*=.16;
  }
 }
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec3 rx=cross(dy,NORMAL),ry=cross(NORMAL,dx);
 float det=dot(dx,rx);
 vec3 grad=sign(det)*(dFdx(relief)*rx+dFdy(relief)*ry);
 NORMAL=normalize(max(abs(det),.000001)*NORMAL-grad*(leaf?.036:.009));
 ALBEDO=c;
 ROUGHNESS=clamp(.57+.39*wear-gloss,.14,.97);
}
