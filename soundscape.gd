extends RefCounted

# This mixer never reports noise to AI. Hearing belongs to senses.gd.
# All positional voices share a listener at the screen centre. The player
# walks in metres and the mix is rotated with the isometric camera.
const BUSES = ["LF Output","LF Weather","LF Activity","LF Infected"]
const LABELS = ["เสียงรวม","บรรยากาศ","กิจกรรมและอาวุธ","ซอมบี้"]
const DEFAULTS = [90,75,80,90]
const LOOPS = ["night","rain","engine","tires","pier","works"]
const CUES = ["hinge","slam","bench","grab","reload","rustle","hurt","thunder","pound"]
var volumes = DEFAULTS.duplicate()
var settings_path = "user://sound36.cfg"
var samples = {}
var loops = {}
var voices = []
var preview
var rng = RandomNumberGenerator.new()
var shown = false
var focus = 0
var stride_m = 0.
var last_step = -1
var had_flash = false
var thunder = -1.
var last_snarl = 0.
var ready = false
var mix_age = 0.
var current_voice = 0
var suspended = false
var listener
var preview_left = 0.

func configure():
	for i in BUSES.size():
		var idx = AudioServer.get_bus_index(BUSES[i])
		if idx<0:
			AudioServer.add_bus()
			idx = AudioServer.bus_count-1
			AudioServer.set_bus_name(idx,BUSES[i])
		AudioServer.set_bus_send(idx,"Master" if i==0 else BUSES[0])
		AudioServer.set_bus_mute(idx,volumes[i]==0)
		AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(.001,volumes[i]*.01)))

	for i in [2,3]:
		var name=BUSES[i]+" Behind"
		var idx=AudioServer.get_bus_index(name)
		if idx<0:
			AudioServer.add_bus()
			idx=AudioServer.bus_count-1
			AudioServer.set_bus_name(idx,name)
			AudioServer.set_bus_send(idx,BUSES[i])
			var filter=AudioEffectLowPassFilter.new()
			filter.cutoff_hz=1220.
			filter.resonance=.28
			AudioServer.add_bus_effect(idx,filter)

func read_settings():
	var cfg = ConfigFile.new()
	if cfg.load(settings_path)==OK:
		captions=cfg.get_value("sound","captions",true)==true
		for i in 4:
			var level = cfg.get_value("sound",str(i),DEFAULTS[i])
			if level is int: volumes[i] = clampi(level,0,100)
	configure()

func save_settings():
	var cfg = ConfigFile.new()
	cfg.set_value("sound","captions",captions)
	for i in 4: cfg.set_value("sound",str(i),volumes[i])
	return cfg.save(settings_path)

func stream_for(key):
	var s = AudioStreamWAV.new()
	s.mix_rate = 24000
	s.stereo = key in ["night","pier","works"]
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.data = FileAccess.get_file_as_bytes("res://audio/"+key+".pcm")
	if key in LOOPS:
		s.loop_end = int(s.data.size()/(4 if s.stereo else 2))
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return s

func setup(w):
	if ready: return
	rng.randomize()
	read_settings()
	for old in w.sounds: old.bus = BUSES[2]
	samples.shot=w.sounds[0].stream
	samples.long_shot=w.sounds[1].stream
	samples.alarm=w.sounds[4].stream
	var keys = CUES+LOOPS
	for prefix in ["earth","pave","floor","snarl"]:
		for i in 3: keys.append(prefix+str(i))
	for key in keys: samples[key] = stream_for(key)
	for key in LOOPS:
		var node = AudioStreamPlayer.new()
		w.add_child(node)
		node.stream = samples[key]
		node.bus = BUSES[1 if key in ["rain","night","works","pier"] else 2]
		node.volume_db = -60.
		loops[key] = node
	preview = AudioStreamPlayer.new()
	w.add_child(preview)
	listener = AudioListener2D.new()
	w.add_child(listener)
	listener.make_current()
	for i in 12:
		var node = AudioStreamPlayer2D.new()
		w.add_child(node)
		node.panning_strength = 1.2
		node.attenuation = 1.3
		voices.append(node)
	ready = true

func suspend(w,on):
	if not ready or on==suspended: return
	suspended = on
	for node in loops.values(): node.stream_paused = on
	if delivery!=null: delivery.stream_paused=on
	if on:
		for node in voices+w.sounds: node.stop()
		preview.stop()

func loop(key,level,pitch,dt):
	var n=loops[key]
	var smooth=1.-exp(-dt*(6. if key in ["tires","engine"] else 2.5))
	var gain=lerpf(db_to_linear(n.volume_db),level,smooth)
	if level<=.0001 and gain<.002:
		if n.playing: n.stop()
		n.volume_db=-60.
		return
	if not n.playing:
		n.pitch_scale=pitch
		n.play()
	n.volume_db=linear_to_db(maxf(gain,.001))
	n.pitch_scale=lerpf(n.pitch_scale,pitch,smooth)

func offset(w,source):
	return (source-w.player).rotated(w.rig.yaw if w.shoulder else w.YAW)*66.

func play(w,key,source,db=-9.,reach=12.,rate=1.,channel=2):
	if not ready or suspended or w.waiting or not samples.has(key): return false
	var distance=w.player.distance_to(source)
	if distance>=reach: return false
	if captions and not (key=="pound" and channel==2): report(w,key,source,distance,reach)
	if volumes[0]==0 or volumes[channel]==0: return false
	var voice=null
	for n in voices.size():
		var j=(current_voice+n)%voices.size()
		if not voices[j].playing:
			voice=voices[j]
			current_voice=(j+1)%voices.size()
			break
	if voice==null: return false
	var blocked=channel in [2,3] and distance>.67 and key not in ["pound","hinge","slam"] and not w.clear_line(w.player,source)
	voice.bus=BUSES[channel]+(" Behind" if blocked else "")
	voice.stream=samples[key]
	voice.set_meta("source",source)
	voice.position=offset(w,source)
	voice.max_distance=reach*66.
	voice.pitch_scale=rate*rng.randf_range(.94,1.06)
	voice.volume_db=db-(9. if blocked else 0.)
	voice.play()
	return true

func surface(w,pt):
	if w.room_at(pt)!=null: return "floor"
	return "pave" if w.highway.has(Vector2i(pt.round())) else "earth"

func step(w,pt,db=-14.,pitch=1.):
	if pt.distance_squared_to(w.player)>64.: return
	last_step=posmod(last_step+rng.randi_range(1,2),3)
	play(w,surface(w,pt)+str(last_step),pt,db,8.,pitch)

func foot(w,meters):
	stride_m+=meters
	var len_m=.56 if w.senses.quiet else 1.07
	if stride_m<len_m: return
	stride_m=fmod(stride_m,len_m)
	step(w,w.player,-16. if w.senses.quiet else -9.,.85 if w.senses.quiet else 1.02)

func enemy(w,e,dt,seen):
	if w.player.distance_squared_to(e.p)>289.: return
	if not e.has("voice_time"): e.voice_time=rng.randf_range(.8,4.)
	e.voice_time-=dt
	var first=seen and not e.get("was_seen",false)
	e.was_seen=seen
	if e.voice_time>0. and not first: return
	if last_snarl>0:
		if first: e.voice_time=minf(.36,e.voice_time)
		return
	var call_id=0 if not seen or first else rng.randi_range(1,2)
	# Silence must not turn occasional sound captions into a tracking marker.
	play(w,"snarl"+str(call_id),e.p,-4. if seen else -8.,17.,[.97,.76,1.07][e.get("strain",0)]*(.81 if call_id!=0 else 1.),3)
	last_snarl=.57
	e.voice_time=rng.randf_range(2.1,4.) if seen else rng.randf_range(5.,10.)

func tick(w,dt):
	if not ready or suspended: return
	last_snarl=maxf(0.,last_snarl-dt)
	caption_time=maxf(0.,caption_time-dt)
	if thunder>=0:
		thunder-=dt
		if thunder<0: play(w,"thunder",w.player,-9. if w.current_room==null else -16.,1.,1.,1)
	var phase=fposmod(w.clock+float(w.run_seed%240),240.)
	var lightning=phase>=24. and phase<24.45
	if lightning and not had_flash: thunder=.85
	had_flash=lightning
	mix_age+=dt
	if mix_age<.046: return
	var delta=mix_age
	mix_age=0.
	truck_mix(w,delta)
	for n in voices:
		if n.playing and n.has_meta("source"): n.position=offset(w,n.get_meta("source"))
	var shelter=.31 if w.current_room!=null else .63 if w.driving else 1.
	var dark=1.-smoothstep(-.22,.22,-cos(w.clock*TAU/240.))
	loop("night",dark*.18*shelter*(1.-.87*w.rain),1.,delta)
	loop("rain",w.rain*.195*shelter,1.,delta)
	var pt=w.city.surface(w.player)
	var environment=shelter*(1.-.61*w.rain)*(1.-.23*dark)
	loop("pier",.17*environment*(1.-smoothstep(28.,72.,pt.distance_to(w.city.HUBS[3]))),1.,delta)
	loop("works",.136*environment*(1.-smoothstep(28.,76.,pt.distance_to(w.city.HUBS[1]))),1.,delta)
	var running=w.driving and w.fleet.hp>0
	var speed=clampf(w.velocity.length()/w.fleet.SPEED[w.fleet.kind],0.,1.) if running else 0.
	var revs=[.86,1.16,.74,.93,.78,1.23,.85,.66][w.fleet.kind]+speed*.84
	loop("engine",(.225+speed*.17) if running else 0.,revs,delta)
	loop("tires",speed*(.113+.089*w.rain),.81+.53*speed,delta)

func button(w):
	return Rect2(w.hud.size*.5+Vector2(-200,-246),Vector2(400,76))

func control(w,i):
	return Rect2(w.hud.size*.5+Vector2(-111,-166+83*i),Vector2(456,62))

func nav(w,i):
	return Rect2(w.hud.size*.5+Vector2(-438+296*i,199),Vector2(282,69))

func preview_tick(dt):
	preview_left-=dt
	if preview_left<=0. and preview.playing: preview.stop()

func audition():
	preview_left=1.9
	preview.stop()
	preview.stream=samples[["grab","rain","pave1","snarl0"][focus]]
	preview.bus=BUSES[focus]
	preview.volume_db=-11. if focus==1 else -7.
	preview.play()

func close(w):
	shown=false
	preview.stop()
	w.hud.queue_redraw()

func handle(w,e):
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	var tap=(e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT) and e.pressed
	if not shown:
		if key!=KEY_S and not (tap and button(w).has_point(e.position)): return false
		shown=true
		w.hud.queue_redraw()
		return true
	if key in [KEY_ESCAPE,KEY_S,KEY_ENTER] or tap and nav(w,2).has_point(e.position):
		close(w)
		return true
	if key==KEY_H or tap and caption_button(w).has_point(e.position):
		captions=not captions
		caption_time=0.
		if save_settings()!=OK: w.transfer.note="บันทึกการตั้งค่าไม่ได้"
		w.hud.queue_redraw()
		return true
	var changed=false
	if key in [KEY_UP,KEY_DOWN]: focus=posmod(focus+(-1 if key==KEY_UP else 1),4)
	if key in [KEY_LEFT,KEY_RIGHT]:
		volumes[focus]=clampi(volumes[focus]+(-10 if key==KEY_LEFT else 10),0,100)
		changed=true
	if tap:
		for i in 4:
			var r=control(w,i)
			if not r.has_point(e.position): continue
			focus=i
			volumes[i]=clampi(roundi((e.position.x-r.position.x-22.)/(r.size.x-44.)*10.)*10,0,100)
			changed=true
		if nav(w,0).has_point(e.position):
			volumes=DEFAULTS.duplicate()
			captions=true
			changed=true
	if changed:
		configure()
		if save_settings()!=OK: w.transfer.note="บันทึกระดับเสียงไม่ได้"
	if changed or key==KEY_SPACE or tap and nav(w,1).has_point(e.position): audition()
	w.hud.queue_redraw()
	return true

func draw(w):
	var mid=w.hud.size*.5
	w.hud.draw_rect(Rect2(mid-Vector2(485,308),Vector2(970,616)),Color("13252afa"))
	w.chip(caption_button(w),"ทิศทางเสียง  "+("เปิด" if captions else "ปิด")+"  [H]")
	w.label_at(mid+Vector2(-435,-238),"ปรับเสียง",35,Color("ffcd76"))
	w.label_at(mid+Vector2(-435,-196),"แตะแถบหรือใช้ปุ่มลูกศร  •  เลือก 0 เพื่อปิดเสียง",20,Color("b7cfc8"))
	for i in 4:
		var r=control(w,i)
		var color=Color("ffcc7d") if i==focus else Color("79c6b5")
		w.label_at(r.position+Vector2(-316,39),LABELS[i],23,color)
		w.hud.draw_rect(r,Color("20373e"))
		for j in 10:
			w.hud.draw_rect(Rect2(r.position+Vector2(22+j*41.2,18),Vector2(36,26)),color if volumes[i]>=10*(j+1) else Color("435258"))
		w.label_at(r.position+Vector2(475,39),str(volumes[i])+"%",21,color)
	for i in 3: w.chip(nav(w,i),["คืนค่าเริ่มต้น","ลองฟัง","กลับ  [Esc]"][i])

# The closest moving supply truck has its own engine voice. It cannot
# silence a warning, and it fades out of earshot even while reversing.
var delivery
var last_delivery=Vector2.INF
func truck_mix(w,dt):
	var driver=null
	var best=24.*24.
	for g in w.townsfolk.people:
		if not g.in_car or g.hp<=0: continue
		var d=g.p.distance_squared_to(w.player)
		if d<best:
			driver=g
			best=d
	if driver==null:
		if delivery!=null and delivery.playing: delivery.stop()
		last_delivery=Vector2.INF
		return
	if delivery==null:
		delivery=AudioStreamPlayer2D.new()
		w.add_child(delivery)
		delivery.bus=BUSES[2]
		delivery.stream=samples.engine
		delivery.max_distance=24.*66.
		delivery.attenuation=1.45
		delivery.panning_strength=1.12
	var moving=last_delivery!=Vector2.INF and driver.p.distance_to(last_delivery)>.08
	last_delivery=driver.p
	delivery.position=offset(w,driver.p)
	delivery.volume_db=-10. if w.current_room==null else -18.
	delivery.pitch_scale=lerpf(delivery.pitch_scale,1.35 if moving else .86,minf(dt*7.,1.))
	if not delivery.playing: delivery.play()

# Captions are transient sound events, never live positions of enemies.
# Muting playback does not disable this accessibility option.
const WORDS={"shot":"เสียงปืน","long_shot":"เสียงปืนยาว","pound":"ทุบประตู","alarm":"เสียงเตือน","snarl0":"เสียงคำราม","snarl1":"เสียงคำราม","snarl2":"เสียงคำราม","hinge":"เปิดประตู","slam":"แรงกระแทก"}
const DIRS=["ขวา","ขวาล่าง","ล่าง","ซ้ายล่าง","ซ้าย","ซ้ายบน","บน","ขวาบน"]
var captions=true
var caption_time=0.
var caption_text=""
var caption_priority=0
var caption_vector=Vector2.ZERO

func caption_button(w):
	return Rect2(w.hud.size*.5+Vector2(124,-288),Vector2(316,65))

func report(w,key,source,distance,reach):
	if not WORDS.has(key) or distance<.68 or distance>reach*.88: return
	var priority=3 if key=="pound" else 2 if key.begins_with("snarl") or key=="alarm" else 1
	if caption_time>.29 and priority<caption_priority: return
	if priority==1 and key in ["hinge","slam"] and distance<1.85: return
	var v=offset(w,source)
	v.y*=.72
	caption_vector=v.normalized()
	caption_text=WORDS[key]+"  •  "+DIRS[posmod(roundi(v.angle()/(PI/4.)),8)]
	caption_priority=priority
	caption_time=1.35 if priority==3 else 1.05

func draw_caption(w):
	if not captions or caption_time<=0.: return
	var tint=Color("ffba77" if caption_priority>=2 else "beded9")
	var pos=Vector2(w.hud.size.x*.5,172.)
	var rect=Rect2(pos-Vector2(137,19),Vector2(274,38))
	w.hud.draw_rect(rect,Color("081417e6"))
	var centre=pos-Vector2(112,0)
	var v=caption_vector
	var side=v.orthogonal()
	w.hud.draw_colored_polygon(PackedVector2Array([centre+v*12.,centre-v*8.+side*8.,centre-v*4.,centre-v*8.-side*8.]),tint)
	w.hud.draw_string(w.ui_font,pos+Vector2(-89,7),caption_text,HORIZONTAL_ALIGNMENT_LEFT,222,19,tint)
