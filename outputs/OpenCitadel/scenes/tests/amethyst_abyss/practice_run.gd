extends "res://scripts/run/hero.gd"
## A volatile hero sheet. The adventure manager, user profile and save slot
## deliberately never exist in the training process.
func _init():
	d = {"floor":2, "run_id":"abyss_practice", "nightmare":false, "locked":false, "flawless":true, "roll_cd":0.,
		"combat":{"period":1., "hit":{}, "charged":false, "swing":-1., "next":0., "knock":Vector3.ZERO}}
	_create_hero("warrior")
var settings={}
