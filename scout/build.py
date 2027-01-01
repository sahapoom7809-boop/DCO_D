"""Blender 4.3 --background --python scout/build.py from project root."""
import bpy,math,os
from math import sin,cos,pi,exp,sqrt
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
root=os.path.abspath('scout')
image=bpy.data.images.load(os.path.abspath('art/Krit-reference.png'))
image.pack()
mat=bpy.data.materials.new('Krit_Field_Atlas')
mat.use_nodes=True
nt=mat.node_tree
bs=nt.nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value=.79
tex=nt.nodes.new('ShaderNodeTexImage')
tex.image=image
nt.links.new(tex.outputs[0],bs.inputs['Base Color'])
# Procedural weave and worn plate mask packed into the same atlas UV space.
import numpy as np
H,W=512,896
Y,X=np.mgrid[0:H,0:W]
u=X*720/W;v=(H-Y)*405/H
grain=np.random.default_rng(77).normal(size=(H,W))
weave=np.sin(X*2.6)*np.cos(Y*2.9)
height=grain*.075+.12*weave+.16*np.sin(X*.47+np.sin(Y*.14))
dy,dx=np.gradient(height)
def bitmap(title,arr):
 im=bpy.data.images.new(title,width=W,height=H,alpha=False)
 im.colorspace_settings.name='Non-Color'
 im.pixels.foreach_set(np.stack([*arr,np.ones_like(u)],axis=-1).astype('f').ravel())
 im.pack()
 n=nt.nodes.new('ShaderNodeTexImage');n.image=im
 return n.outputs[0]
normal=nt.nodes.new('ShaderNodeNormalMap')
nt.links.new(bitmap('Krit-Normal',[.5-dx,.5-dy,np.sqrt(np.maximum(.1,1-dx*dx-dy*dy))]),normal.inputs['Color'])
nt.links.new(normal.outputs[0],bs.inputs['Normal'])
metal=((abs(u-279)<5)&(abs(v-157)<4))|((abs(u-39)<12)&(abs(v-314)<6))
orm=bitmap('Krit-ORM',[np.clip(.91+height*.29,.55,1),np.clip(.8+.1*weave+.043*grain-.35*metal,.25,.98),metal*.7])
split=nt.nodes.new('ShaderNodeSeparateColor')
nt.links.new(orm,split.inputs[0])
nt.links.new(split.outputs[1],bs.inputs['Roughness'])
nt.links.new(split.outputs[2],bs.inputs['Metallic'])
group=bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
group.interface.new_socket(name='Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
ao=nt.nodes.new('ShaderNodeGroup');ao.node_tree=group
nt.links.new(split.outputs[0],ao.inputs[0])

def xyz(x,y,z):return (x,-z,y)
rig=bpy.data.armatures.new('SurvivorRig')
ob=bpy.data.objects.new('Krit',rig)
bpy.context.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob
ob.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
def joint(n,a,b,parent=None):
 j=rig.edit_bones.new(n);j.head=xyz(*a);j.tail=xyz(*b)
 if parent:j.parent=rig.edit_bones[parent]
joint('Pelvis',(0,.89,0),(0,1.04,0))
joint('Chest',(0,1.04,0),(0,1.48,0),'Pelvis')
joint('Head',(0,1.48,0),(0,1.74,0),'Chest')
for s in [-1,1]:
 q='L' if s<0 else 'R'
 joint('Thigh'+q,(.096*s,.89,0),(.096*s,.477,-.025),'Pelvis')
 joint('Shin'+q,(.096*s,.477,-.025),(.096*s,.127,-.025),'Thigh'+q)
 joint('Boot'+q,(.096*s,.127,-.025),(.096*s,.06,-.18),'Shin'+q)
 joint('Upper'+q,(.201*s,1.362,-.006),(.265*s,1.065,0),'Chest')
 joint('Fore'+q,(.265*s,1.065,0),(.288*s,.814,-.034),'Upper'+q)
 joint('Hand'+q,(.288*s,.814,-.034),(.29*s,.66,-.053),'Fore'+q)
 joint('Lid'+q,(.031*s,1.635,-.135),(.031*s,1.643,-.135),'Head')
bpy.ops.object.mode_set(mode='OBJECT')
meshes=[]
def part(name):
 global vs,fs,uvs,weights,label
 label=name;vs=[];fs=[];uvs=[];weights=[]
def finish():
 me=bpy.data.meshes.new(label);me.from_pydata(vs,[],fs);me.update()
 m=bpy.data.objects.new(label,me);bpy.context.collection.objects.link(m)
 me.materials.append(mat);uv=me.uv_layers.new()
 for p,coords in zip(me.polygons,uvs):
  p.use_smooth=True
  for i,(u,v) in zip(p.loop_indices,coords):uv.data[i].uv=(u/720,1-v/405)
 for i,d in enumerate(weights):
  for key,value in d.items():
   if value>0:(m.vertex_groups.get(key) or m.vertex_groups.new(name=key)).add([i],value,'REPLACE')
 m.modifiers.new('Deform','ARMATURE').object=ob
 m.parent=ob;meshes.append(m)
def mix(a,b,y,h=.06):
 def f(x,t,z):
  u=min(1,max(0,(t-y+h)/(2*h)));return {a:1-u,b:u}
 return f
def sp(x,k):return math.copysign(abs(x)**k,x)
# Anatomical cross sections: height, transverse radius, sagittal radius, center depth, lateral axis.
def loft(rows,bone,project,n=20,k=1,carve=None):
 base=len(vs);pts=[]
 for j,(y,w,d,z,x) in enumerate(rows):
  for i in range(n):
   a=2*pi*i/n
   p=(x+w*sp(sin(a),k),y,z-d*sp(cos(a),k))
   if carve:p=carve(*p,a,j)
   pts.append((*p,sin(a),j/(len(rows)-1)))
   vs.append(xyz(*p));weights.append({bone:1} if isinstance(bone,str) else bone(*p))
 def poly(ids,back):
  fs.append([base+i for i in ids]);uvs.append([project(*pts[i],back) for i in ids])
 for j in range(len(rows)-1):
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n
   poly([a,a+n,b+n,b],cos((i+.5)*2*pi/n)<0)
 for j in (0,len(rows)-1):
  for i in range(1,n-1):
   poly([j*n+t for t in ([0,i,i+1] if j else [0,i+1,i])],False)
def patch(u,v,w,h):return lambda x,y,z,a,t,b:(u+a*w,v+(1-t*2)*h)
def sew(x,y,z,w,h,d,bone,uv,n=12,k=.5):
 loft([(y+h*t,w*f,d*f,z,x) for t,f in [(-1,.7),(-.83,.96),(0,1),(.86,.97),(1,.72)]],bone,uv,n,k)
def center(seq,x=0):return [(y,w,d,z,x) for y,w,d,z in seq]
def headuv(x,y,z,a,t,b):
 if b:return 651-a*10,6+(1.76-y)*161
 return 97+a*min(54,abs(x)*720/(abs(a)+.00001)),5+(1.76-y)*729
def face(x,y,z,a,j):
 f=max(0,cos(a))**3
 def bulge(h,u,sy,sx):return exp(-((y-h)/sy)**2-((abs(x)-u)/sx)**2)
 nose=.032*bulge(1.59,0,.023,.017)+.015*bulge(1.616,0,.043,.012)+.007*bulge(1.585,.014,.009,.008)
 lips=.009*bulge(1.562,0,.004,.028)+.008*bulge(1.551,0,.004,.024)
 arch=.009*bulge(1.651,.033,.011,.032)-.009*bulge(1.633,.032,.009,.024)+.006*bulge(1.608,.043,.016,.025)
 return x,y,z-f*(nose+lips+arch)
part('Face')
rows=[(1.512,.021,.03,-.093),(1.52,.042,.055,-.076),(1.535,.062,.071,-.061),(1.551,.07,.077,-.054),(1.557,.072,.077,-.053),(1.562,.073,.078,-.053),(1.57,.074,.079,-.051),(1.581,.076,.08,-.05),(1.588,.077,.08,-.05),(1.596,.078,.081,-.049),(1.61,.08,.084,-.047),(1.625,.08,.087,-.045),(1.633,.079,.088,-.044),(1.641,.078,.09,-.043),(1.652,.079,.092,-.042),(1.663,.08,.093,-.042),(1.691,.080,.095,-.04),(1.717,.07,.083,-.04),(1.735,.05,.06,-.04),(1.746,.018,.02,-.04)]
loft(center(rows),'Head',headuv,64,1,face)
for s,q in [(-1,'L'),(1,'R')]:
 loft([(y,w,d,z,s*x) for y,w,d,z,x in [(1.571,.005,.005,-.031,.08),(1.578,.011,.01,-.032,.081),(1.59,.014,.014,-.03,.081),(1.615,.015,.019,-.023,.082),(1.631,.012,.015,-.023,.082),(1.637,.007,.01,-.023,.082)]],'Head',patch(97+59*s,112,4,12),16)
 sew(s*.031,1.644,-.129,.015,.0055,.003,'Lid'+q,patch(97+s*22,106,9,2),12)
finish()
part('CrewCut')
def hair(x,y,z,a,j):
 edge=1.61+.096*max(0,cos(a))**.35+.0025*sin(10*a)
 return x*.963,edge+(y-1.6)/.16*(1.76-edge),z*.95
loft(center([(1.6,.08,.098,-.04),(1.616,.084,.101,-.04),(1.65,.085,.101,-.04),(1.69,.081,.094,-.04),(1.722,.068,.083,-.04),(1.748,.046,.06,-.04),(1.76,.012,.014,-.04)]),'Head',patch(98,29,30,12),40,1,hair)
finish()
part('Thorax')
loft(center([(1.392,.105,.086,-.02),(1.443,.081,.074,-.026),(1.491,.067,.069,-.033),(1.53,.067,.071,-.036),(1.57,.07,.067,-.036)]),mix('Chest','Head',1.5),patch(98,195,17,3),24)
loft(center([(.851,.154,.106,0),(.90,.178,.124,0),(.963,.17,.119,0),(1.042,.157,.112,0),(1.10,.165,.114,0),(1.17,.176,.126,0),(1.26,.196,.132,0),(1.34,.213,.134,0),(1.39,.219,.115,0),(1.425,.183,.099,0),(1.45,.093,.084,-.019)]),mix('Pelvis','Chest',1.02),lambda x,y,z,a,t,b:(278+a*26,max(89,375-y*213)),28,.84)
finish()
part('Carrier')
loft(center([(1.029,.167,.127,0),(1.046,.175,.134,0),(1.09,.174,.132,0),(1.2,.184,.138,0),(1.325,.197,.149,0),(1.38,.176,.13,0),(1.407,.151,.119,0)]),'Chest',lambda x,y,z,a,t,b:(280+a*27,max(90,364-y*205)),24,.66)
for i in range(-1,2):
 sew(.097*i,1.151,-.15+.014*abs(i),.046,.079,.032,'Chest',patch(280+i*16,127,7,14))
 sew(.097*i,1.19,-.178+.014*abs(i),.045,.036,.011,'Chest',patch(280+i*16,120,7,6))
for j in range(3):sew(0,1.253+j*.044,-.143,.141,.013,.011,'Chest',patch(129,325,45,7))
loft(center([(.99,.179,.126,0),(1.001,.182,.135,0),(1.049,.181,.131,0),(1.058,.17,.128,0)]),'Pelvis',patch(279,156,28,5),24,.74)
sew(0,1.026,-.136,.037,.027,.009,'Pelvis',patch(279,157,5,4))
finish()
part('Rucksack')
def packuv(x,y,z,a,t,b):return (651-22*a,355-197*y)
sew(0,1.228,.202,.144,.212,.083,'Chest',packuv,24)
sew(0,1.173,.278,.128,.126,.039,'Chest',patch(651,122,20,20),20)
sew(0,1.337,.266,.14,.078,.059,'Chest',patch(651,82,21,14),20)
for s in [-1,1]:
 sew(.098*s,1.203,.319,.013,.145,.009,'Chest',patch(651-16*s,114,2,23))
 sew(.098*s,1.26,.327,.018,.024,.009,'Chest',patch(651-16*s,101,3,4))
 loft([(y,.026,d,z,s*x) for y,d,z,x in [(1.12,.017,-.087,.16),(1.23,.019,-.127,.15),(1.34,.02,-.127,.137),(1.398,.023,-.104,.136),(1.429,.032,-.078,.131),(1.448,.057,-.032,.127),(1.451,.085,.026,.127),(1.442,.061,.093,.13),(1.416,.043,.137,.131)]],'Chest',patch(35,277,10,38),12,.6)
 sew(.142*s,1.31,-.147,.031,.019,.01,'Chest',patch(39,314,14,7))
finish()
for s,q in [(-1,'L'),(1,'R')]:
 up='Upper'+q;fore='Fore'+q;hand='Hand'+q
 part('Sleeve'+q)
 loft([(y,w*.92,d*.95,z,x*s) for y,w,d,z,x in [(1.186,.066,.073,0,.242),(1.198,.071,.077,0,.241),(1.205,.067,.076,0,.241),(1.217,.072,.079,0,.238),(1.28,.078,.087,0,.224),(1.314,.086,.092,0,.217),(1.363,.082,.088,0,.203),(1.391,.067,.076,0,.195),(1.413,.044,.055,0,.185),(1.42,.014,.018,0,.18)]],mix(up,'Chest',1.398,.04),patch(235,88,5,11),20)
 finish()
 part('Arm'+q)
 loft([(y,w,d,z,s*x) for y,w,d,z,x in [(.768,.03,.033,-.035,.289),(.82,.033,.035,-.032,.287),(.876,.035,.039,-.027,.282),(.925,.043,.048,-.018,.279),(.975,.053,.057,-.009,.273),(1.017,.054,.056,0,.27),(1.066,.045,.048,0,.265),(1.098,.049,.054,0,.257),(1.148,.059,.065,0,.251),(1.19,.061,.065,0,.241),(1.239,.061,.064,0,.232)]],mix(fore,up,1.064,.05),lambda x,y,z,a,t,b:(336-(y-.84)*26+4*a,362-y*205),20)
 finish()
 part('Glove'+q)
 loft([(y,w,d,z,.289*s) for y,w,d,z in [(.703,.025,.04,-.042),(.725,.029,.051,-.041),(.779,.03,.048,-.04),(.8,.029,.037,-.037),(.821,.039,.043,-.034),(.849,.038,.039,-.031)]],mix(hand,fore,.817,.03),patch(330,187,4,8),16)
 for j in range(4):
  z=-.078+j*.024
  loft([(.724-t*(.086-abs(1-j)*.008),r,r,z+.012*t,s*(.29-.022*t*t)) for t,r in [(1,.005),(.94,.01),(.67,.011),(.52,.012),(.25,.011),(0,.012)]],hand,lambda x,y,z,a,t,b:(231+a*2,146-t*12 if t<.46 else 190-t*4),10)
 loft([(.708+t*.07,.011+.007*t,.013+.006*t,-.109+.044*t,s*(.269+.008*t)) for t in [0,.12,.57,1]],hand,patch(330,187,3,7),10)
 finish()
 th='Thigh'+q;sh='Shin'+q;boot='Boot'+q
 part('Cargo'+q)
 rows=[(.218,.066,.072,0),(.239,.075,.08,0),(.253,.083,.086,-.008),(.263,.079,.085,0),(.279,.086,.093,.004),(.305,.077,.082,0),(.337,.084,.09,.007),(.369,.081,.082,0),(.393,.075,.083,-.009),(.416,.083,.086,-.019),(.438,.078,.083,-.022),(.468,.079,.086,-.024),(.494,.077,.087,-.024),(.515,.082,.091,-.018),(.548,.088,.093,-.018),(.565,.084,.093,-.014),(.58,.094,.095,-.013),(.606,.089,.088,-.006),(.668,.092,.103,.005),(.76,.101,.119,.007),(.842,.102,.131,0),(.878,.101,.128,0),(.925,.095,.125,0),(.968,.087,.12,0),(1.024,.081,.113,0)]
 def trouser(x,y,z,a,t,b):return (651-s*(31-13*y)-a*9 if b else 279+s*(32-14*y)+a*9,367-y*205)
 def crease(x,y,z,a,j):
  r=sin(3*a+j*2.31)*.005
  return x+sin(a)*r,y+.012*sin(j*1.16+2*a),z-r*cos(a)
 loft([(y,w,d,z,s*min(.096,.088+(1-y)*.092)) for y,w,d,z in rows],mix(sh,th,.477,.062),trouser,24,.94,crease)
 sew(.19*s,.731,.014,.026,.105,.079,th,patch(244,223,6,14))
 sew(.196*s,.799,.009,.028,.029,.08,th,patch(243,209,6,5))
 sew(.096*s,.484,-.106,.074,.096,.034,sh,patch(250,266,8,14),16,.76)
 sew(.096*s,.49,-.133,.058,.073,.013,sh,patch(250,266,7,11),16,.81)
 finish()
 part('Boots'+q)
 loft([ (y,w,d,z,.096*s) for y,w,d,z in [(.011,.071,.149,-.073),(.023,.074,.15,-.073),(.044,.073,.151,-.072),(.052,.071,.148,-.072),(.06,.067,.146,-.072),(.084,.065,.138,-.069),(.103,.062,.115,-.056),(.126,.06,.091,-.037),(.15,.059,.075,-.021),(.176,.058,.07,-.019),(.19,.062,.073,-.013),(.206,.058,.069,-.01),(.24,.064,.07,-.005),(.255,.067,.07,-.005),(.265,.064,.068,0)]],mix(boot,sh,.15,.05),lambda x,y,z,a,t,b:(242+6*a,373-y*188),20,.73)
 for i in range(5):sew(.096*s,.134+.021*i,-.116+.009*i,.04,.004,.006,boot if i<2 else sh,patch(247,345,4,2),8)
 finish()
for obj in bpy.context.selected_objects:obj.select_set(False)
bpy.context.view_layer.objects.active=ob
# Texture atlas packed into the portable binary. Keep editable weights in the blend.
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('art/Krit.blend'),compress=True)
for idx,target in enumerate([22500,7900,2280,690]):
 total=sum(sum(len(f.vertices)-2 for f in o.data.polygons) for o in meshes)
 for o in meshes:
  m=o.modifiers.get('Budget') or o.modifiers.new('Budget','DECIMATE')
  m.ratio=min(1,target/total)
 bpy.context.view_layer.update()
 bpy.ops.export_scene.gltf(filepath=os.path.join(root,'Krit%d.glb'%idx),export_format='GLB',export_image_format='JPEG',export_jpeg_quality=92,export_apply=True,export_animations=False,export_yup=True)
 print('BUDGET',total,target)
