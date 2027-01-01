extends RefCounted

var fog=0.
var storm=0.
var phase=0.
var wet=0.
var flash=0.
var title="ฟ้าโปร่ง"

# All effects derive from the saved day, seed and clock.
func sample(w):
	var day=w.defense.day
	phase=fposmod(w.clock+float(w.run_seed%240)+float((day-1)*37%151),240.)
	var heavy=day>=2 and posmod(day+w.run_seed,3)!=0
	w.rain=smoothstep(0.,10.,phase)*(1.-smoothstep(38.,54.,phase))
	wet=smoothstep(1.,13.,phase)*(1.-smoothstep(40.,80.,phase))
	storm=smoothstep(10.,17.,phase)*(1.-smoothstep(32.,39.,phase)) if heavy else 0.
	var dawn=1.-smoothstep(3.,23.,absf(w.clock-61.))
	fog=maxf(.61*dawn,w.rain*.25+storm*.35)
	flash=0.
	for peak in [18.,25.,34.]:
		flash=maxf(flash,storm*(1.-smoothstep(.02,.42,absf(phase-peak))))
	title="พายุ" if storm>.35 else "ฝนตก" if w.rain>.22 else "หมอก" if fog>.25 else "ฟ้าโปร่ง"

func sound(radius):
	# Close sounds are masked by rain. Loud shots remain audible.
	return radius*(1.-storm*(.16 if radius>=18. else .42))

func engine(w):
	return clampf(10.+w.velocity.length()*1.38-w.people[0].get("driver",0)*2.,7.,34.)

func sight():
	return 1.-.57*fog

func neighbour(pool,sources):
	var best=null
	var dist=46.*46.
	for p in pool:
		for origin in sources:
			var d=p.distance_squared_to(origin)
			if d<dist:
				dist=d
				best=p
	return best
