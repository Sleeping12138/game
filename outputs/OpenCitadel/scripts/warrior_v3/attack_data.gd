extends Resource
## Times are normalized except duration, buffer, stop and airborne parameters (seconds).
@export var title:String
@export var clip:StringName
@export var duration:=.5
@export var speed:=1.
@export var multiplier:=1.
@export var reach:=1.85
@export var arc:=136.
@export var active:=Vector2(.3,.62)
@export var chain:=Vector2(.41,.73)
@export var buffer:=.25
@export var lock_turn:=.14
@export var unlock_move:=.63
@export var cancel_time:=.33
@export var advance:=.21
@export var knock:=1.35
@export var lift:=0.
@export var stop:=.03
@export var shake:=.026
@export var tint:=Color("ff922d")
@export var width:=.20
@export var life:=.20
@export var effect:="cut"
@export var sound:AudioStream
@export var next:=0
@export var cancel_jump:=false
@export var hit_limit:=1
@export_group("Charge")
@export var threshold:=.35
@export var full:=1.5
@export var maximum:=2.2
@export var exponent:=1.
@export var radiance:=1.
@export var shock_phases:=Vector2(.51,.64)
@export var basic_link:=.84
@export_group("Wheel")
@export var degrees_per_second:=2057.143
@export var max_turns:=4
@export var radius:=1.36
@export var drift:=.58
@export var landing:=.135
@export_enum("instance","damage_budget") var hit_policy:="instance"

func ratio(seconds:float)->float:
	return pow(clampf((seconds-threshold)/(full-threshold),0.,1.),exponent)

func power(amount:float)->float:
	return lerpf(multiplier,maximum,amount) if effect=="slam" else multiplier
