shader_type spatial;
render_mode cull_disabled;
varying vec2 ground;
uniform bool coastal=false;
uniform sampler2D profile : filter_nearest, repeat_disable;
uniform float rain;
uniform float drops;
uniform vec4 beam;
uniform float headlights;
uniform vec4 torch_cone;
uniform float torch_power;
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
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
void fragment(){
 vec2 p=ground;
 vec2 d=min(abs(p),min(abs(abs(p)-11.),abs(abs(p)-20.)));
 float edge=min(d.x,d.y), side=max(d.x,d.y);
 vec2 local=d.x<d.y?vec2(d.x,p.y):vec2(d.y,p.x);
 float grain=noise(p*32.);
 float dirt=noise(p*.84)*.5+noise(p*4.)*.33+grain*.17;
 vec3 col=vec3(.085,.103,.102)*(.38+dirt);
 float crack=abs(noise(p*1.7+noise(p*7.)*.22)-.52);
 col*=1.-.58*(1.-smoothstep(.002,.022,crack))*step(.49,dirt);
 float paint=step(.30,dirt)*smoothstep(.15,.55,grain);
 if(side>2.3){
  if((abs(edge-.085)<.033 && mod(local.y,2.)<1.44)||abs(edge-1.91)<.037)
   col=mix(col,vec3(.85,.59,.21),paint*.78);
  if(side>2.47 && side<3.04 && edge<1.74 && mod(edge,.44)<.26)
   col=mix(col,vec3(.69,.65,.50),paint);
  col*=1.-.20*(1.-smoothstep(.02,.15,abs(abs(edge-1.)-.46)));
 }
 if(edge>2.06){
  col=vec3(.24,.237,.19)*(.54+dirt);
  if(fract(local.y*.92)<.025||abs(edge-2.21)<.025) col*=.45;
  if(edge<2.18) col*=1.38;
 }
 if(edge>2.68+(dirt-.5)*.68)col=vec3(.145,.173,.073)*(.18+dirt*1.4);
 if(edge<2.06)col*=1.-.45*smoothstep(1.75,2.07,edge);
 float pond=smoothstep(.63-rain*.163,.695-rain*.163,dirt-.07*grain)*(1.-step(1.93,edge));
 col=mix(col,vec3(.123,.166,.17),pond*.83);
 ROUGHNESS=mix(.93,.22,pond);
 float tracks=abs(abs(edge-1.05)-.37);
 float stain=noise(p*.31)+.20*noise(p*2.);
 col*=1.-.23*(1.-smoothstep(.04,.175,tracks))*smoothstep(.35,.7,stain);
 col=mix(col,vec3(.17,.127,.065),.42*smoothstep(.69,.86,stain)*smoothstep(1.56,2.34,edge));
 ALBEDO=col*(.74+.47*grain);
 NORMAL=normalize(NORMAL+vec3(dFdx(grain),dFdy(grain),0.)*.13*(1.-pond));
 if(max(abs(p.x),abs(p.y))>22.0){
  float a=atan(p.y,p.x);
  float coast=301.+31.*cos(4.*a)+13.*sin(a*3.+.7)+8.*sin(a*7.)+5.*cos(a*11.)-length(p);
  if(coastal){
   float slot=fract(a/6.28318530718)*240.0;
   int idx=int(floor(slot))%240;
   vec2 rg=mix(texelFetch(profile,ivec2(idx,0),0).rg,
               texelFetch(profile,ivec2((idx+1)%240,0),0).rg,fract(slot));
   coast=dot(rg,vec2(256.0,1.0))*(255.0/128.0)-length(p);
  }
  coast=max(coast,37.-length(vec2(abs(p.x)-158.,p.y+321.)));
  float climate=noise(p*.037)*.75+noise(p*.21)*.25;
  vec3 grass=mix(vec3(.047,.092,.059),vec3(.27,.249,.114),smoothstep(.19,.89,climate));
  grass*=.45+dirt*.71+grain*.19+noise(p*1.7)*.19;
  vec3 sand=vec3(.69,.54,.30)*(.68+.45*dirt);
  col=mix(sand,grass,smoothstep(2.,7.,coast+noise(p*.65)*2.));
  vec2 d0=p-vec2(-88.,-70.);
  vec2 d1=p-vec2(32.,-116.);
  vec2 d2=p-vec2(105.,-38.);
  vec2 d3=p-vec2(83.,81.);
  vec2 d4=p-vec2(-41.,111.);
  vec2 d5=p-vec2(-119.,28.);
  float blend=(dirt-.5)*5.;
  vec3 paving=vec3(.39,.40,.37)*(.54+.71*dirt);
  if(min(fract(p.x*.6),fract(p.y*.6))<.026)paving*=.63;
  float tracks=abs(abs(mod(p.x*.46,2.)-1.)-.53);
  vec3 stone=vec3(.26,.219,.17)*(.35+1.13*dirt);
  stone*=1.-.24*(1.-smoothstep(.0,.18,tracks));
  vec3 garden=mix(vec3(.137,.147,.042),vec3(.37,.246,.082),smoothstep(.31,.75,noise(p*vec2(1.2,.13))));
  vec3 dock=vec3(.165,.19,.19)*(.58+.74*dirt);
  if(fract(p.x*.32)<.02||fract(p.y*.24)<.017)dock*=.47;
  if(abs(d5.x+6.)<.06&&d5.y>1.0)dock=mix(dock,vec3(.94,.58,.1),paint);
  col=mix(col,vec3(.076,.103,.049)*(.19+dirt*1.63),1.-smoothstep(13.,22.,length(d0)+blend));
  col=mix(col,paving,1.-smoothstep(13.,20.,length(d1)+blend));
  col=mix(col,stone,1.-smoothstep(14.,24.,length(d2)+blend));
  col=mix(col,sand*.78,1.-smoothstep(13.,22.,length(d3)+blend));
  col=mix(col,garden,1.-smoothstep(14.,23.,length(d4)+blend));
  col=mix(col,dock,1.-smoothstep(15.,23.,length(d5)+blend));
  vec2 town=min(abs(abs(p)-vec2(0.,196.)),abs(abs(p)-vec2(196.,0.)));
  float curb=max(town.x-41.,town.y-31.);
  col=mix(col,paving*(.85+.15*grain),1.-smoothstep(.0,3.,curb+blend*.15));
  if(coast<0.){
   float ripple=sin(coast*4.+TIME*1.5+noise(p*.7)*4.);
   col=mix(vec3(.026,.123,.164),vec3(.075,.46,.45),smoothstep(-10.,0.,coast));
   col+=vec3(.56,.75,.69)*smoothstep(.72,1.,ripple)*smoothstep(-4.,0.,coast)*.6;
   col+=.032*noise(p*vec2(.8,4.)+TIME*.25);
  }
  ALBEDO=col*(1.-rain*.14);
  ROUGHNESS=.86;
 }
 if(rain>.01){
  vec2 cell=ground*2.4;
  float seed=hash(floor(cell));
  float age=fract(TIME*1.78+seed);
  float radius=length(fract(cell)-.5+.18*vec2(seed-.5,fract(seed*41.)-.5));
  float ring=(1.-smoothstep(.004,.024,abs(radius-age*.226)))*(1.-age);
  float water=pond*rain;
  if(max(abs(p.x),abs(p.y))>22.) water=rain*step(1.5,min(abs(p.x),abs(p.y)))*smoothstep(.58,.72,dirt)*step(length(p),242.)*.47;
  ALBEDO=mix(ALBEDO,vec3(.213,.295,.356),water*.34);
  ROUGHNESS=mix(ROUGHNESS,.18,water);
  ALBEDO+=vec3(.27,.34,.39)*drops*ring*water*step(.27,seed);
 }
 EMISSION = ALBEDO * vec3(.17,.22,.28);
 if(torch_power>.01){
  float size_m=max(.1,length(torch_cone.zw));
  vec2 line=torch_cone.zw/size_m;
  vec2 local=ground-torch_cone.xy;
  float d=dot(local,line);
  float cross_dist=abs(dot(local,vec2(line.y,-line.x)));
  float spread=.32+.32*max(0.,d);
  float edge=1.-smoothstep(.13,1.,cross_dist/spread);
  float core=1.-smoothstep(0.,.58,cross_dist/spread);
  float power=smoothstep(.05,1.,d)*(1.-smoothstep(.32*size_m,size_m,d));
  EMISSION+=vec3(1.,.89,.69)*(.22+.72*ALBEDO)*power*(edge+.51*core)*torch_power;
 }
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
