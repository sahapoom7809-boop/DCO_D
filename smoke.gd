extends SceneTree

func _initialize():
	call_deferred("run_checks")

func run_checks():
	for suite in ["launcher51", "active52", "free53", "community54", "dispatch55", "interface56", "practice57", "forecast58", "radio59", "redirect60", "return61", "yard62", "region63", "coast64", "residents65", "roaming66", "outposts67", "drive68", "life69", "field70","search72","bases73","traverse74","motor75","climate76","community77","loft78","growth79","community80","watch81","paths82","operations83","maintenance84","perimeter85","outfit86"]:
		var logs = []
		var code = OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "tests/"+suite+".gd"], logs, true)
		var report = "\n".join(logs)
		print(report)
		if code != 0 or "SCRIPT ERROR" in report or "PASS" not in report:
			quit(1)
			return
	print("All checks passed")
	quit()
