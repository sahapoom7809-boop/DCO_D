extends RefCounted

# Literal tables only. No dependencies on world, saves or bag logic.
const BOOKS = ["AimBook","SearchBook","RunBook","FightBook","WorkBook"]
const ELECTIVES = ["DriverBook","StealthBook"]
const ALL_MANUALS = ["AimBook","SearchBook","RunBook","FightBook","WorkBook","DriverBook","StealthBook"]
const ADDITIONAL_SLOTS = ["SMG","DMR","Cure","AimBook","SearchBook","RunBook","FightBook","WorkBook","DriverBook","StealthBook","",""]
const Outfit=preload("res://outfitter86.gd")
const EXTRA = ["Machete","Hammer","Pipe","Spade","Revolver","Shotgun","Shells","Bandage","Water","Coffee","Snack","Alarm","SMG","DMR","Cure","AimBook","SearchBook","RunBook","FightBook","WorkBook","DriverBook","StealthBook","",""]+Outfit.MELEE+Outfit.ITEMS
const STACK = ["Shells","Bandage","Water","Coffee","Snack","Alarm","Cure","AimBook","SearchBook","RunBook","FightBook","WorkBook","DriverBook","StealthBook"]+Outfit.ITEMS
const GUNS = ["Pistol","Rifle","Revolver","Shotgun","SMG","DMR"]
const CAP = [12,20,6,5,30,8]

func empty_counts():
	var result={}
	for key in STACK: result[key]=0
	return result
