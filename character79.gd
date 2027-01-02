extends RefCounted

# Keep identity stable when the leader and a follower exchange control.
static func nature(b):
	var t=posmod(int(b.roll/5)+b.perk,6)
	if t in [0,3] and b.get("weak",-1)==1: return 5
	if t==2 and b.get("weak",-1)==3: return 4
	if t==4 and b.get("keen",-1)==3: return 2
	return t

static func reconcile(b,founder):
	var strong=[2,1,3,3,0,2][b.perk] if founder else [0,2,3,2,1,4,4,3,0][b.perk]
	var blocked=[strong,b.keen]
	if b.job in [1,6,8]: blocked.append(4)
	if b.job==2: blocked.append(0)
	if b.weak in blocked:
		for offset in range(1,6):
			var candidate=(b.weak+offset)%5
			if candidate not in blocked:
				b.weak=candidate
				break

static func traits(b):
	var first=posmod(b.roll,6)
	var second=6+posmod(int(b.roll/6)+b.face,6)
	var t=nature(b)
	if first==5 and (t in [0,2] or second==6): first=4
	if first==3 and b.get("weak",-1)==3: first=1
	if first==0 and t==1: first=1
	if first==2 and t==2: first=3
	if second==8 and t in [1,4]: second=9
	if second==10 and first==0: second=11
	return [first,second]
