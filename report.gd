extends Logger
var first=""
var lock=Mutex.new()
func _log_error(_fn:String,file:String,line:int,code:String,reason:String,_notify:bool,kind:int,_traces:Array[ScriptBacktrace])->void:
	if kind==1: return
	if file.ends_with(".gd") or kind==2:
		lock.lock()
		if first.is_empty(): first=file.get_file()+":"+str(line)+"   "+(reason if not reason.is_empty() else code).left(170)
		lock.unlock()

func read_first():
	lock.lock()
	var result=first
	lock.unlock()
	return result
