extends SceneTree
func _initialize(): call_deferred("go")
func go():
 var w=load("res://main.tscn").instantiate()
 w.auto_save=false
 w.run_seed=76
 root.add_child(w)
 w.set_physics_process(false)
 w.journey.choose(w,0)
 var t=w.traverse
 var tap=InputEventScreenTouch.new()
 tap.pressed=true
 tap.position=w.action_button().get_center()
 for p in w.SITES:
  for side in [-1,1]:
   var panel=w.gate(p)+Vector2(3*side,0)
   w.player=panel+Vector2(.65,-3.)
   print("Testing ",p,side," ",w.nearby_action())
   assert(w.nearby_action()=="ปีนขึ้นจุดยิง")
   w._input(tap)
   for j in 65:
    if not t.route.is_empty(): t.advance(w,.02)
   assert(t.elevation(w)>1.3 and t.route.is_empty())
   w.interact()
   for j in 65:
    if not t.route.is_empty(): t.advance(w,.02)
   assert(t.elevation(w)==0. and w.floor_clear(w.player))
 var key=InputEventKey.new()
 key.keycode=KEY_E
 key.pressed=true
 w.player=w.gate(w.SITES[8])+Vector2(3,-3.)
 w._input(key)
 assert(not t.route.is_empty())
 w._physics_process(.025)
 assert(w.player.y>w.gate(w.SITES[8]).y-3.)
 w._input(key)
 assert(t.route.is_empty())
 for i in 2:
  var btn=t.button(w,i)
  for other in [w.zoom_rect(0),w.zoom_rect(1),w.side_button(),w.frontier.push_button(w)]:
   assert(not btn.intersects(other))
 w.player=w.gate(w.SITES[8])+Vector2(3,-1.08)
 w.energy=90
 tap.position=t.button(w,0).get_center()
 w._input(tap)
 assert(w.openings.vault.has("wall"))
 for j in 60: w.openings.tick(w,.02)
 assert(w.player.y>w.gate(w.SITES[8]).y and w.floor_clear(w.player))
 for i in 2:
  tap.position=t.button(w,i).get_center()
  t.rest=0.
  w._input(tap)
  assert(t.burst>0.)
  for j in 30:
   if t.burst>0.: t.move(w,.02)
  assert(t.burst==0. and w.floor_clear(w.player))
 var changed=false
 for at in w.city.stairways:
  var f=w.city.stairways[at]
  var approach=at-Vector2(f.dir,0)
  if not w.floor_clear(approach) or w.city.stairs(approach)==null: continue
  w.player=approach
  assert(w.nearby_action().contains("ชั้น"))
  w.interact()
  for step in 105: w.traverse.stair_tick(w,.02)
  assert(w.city.room(w.player)==f.to)
  changed=true
  break
 assert(changed)
 w.senses.quiet=true
 var foe={"p":w.player+Vector2.UP,"body":w.hero}
 w.hero.rotation.y=0
 assert(t.behind(w,foe))
 w.hero.rotation.y=PI
 assert(not t.behind(w,foe))
 print("PASS 74 touch climb and descent on both sides of all 12 gates, wall vault, jump, dodge and stair prompt")
 w.free()
 quit()
