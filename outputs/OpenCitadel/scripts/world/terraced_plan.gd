@abstract
extends "res://scripts/world/terraced_generator.gd"
## Original 25 x 25 parcel grid for the furnace and blood river.
const PARCEL_RADIUS:=12
const HALF:=PARCEL_RADIUS*TILE+BORDER
const N:=HALF*2
const DIR:=[1,-1,N,-N]

func _parcel_radius()->int:return PARCEL_RADIUS

static func cell(x:int,z:int)->int:
	return (z+HALF)*N+x+HALF

static func index(p:Vector2)->int:
	return cell(floori(p.x),floori(p.y))

@warning_ignore("integer_division")
static func point(i:int)->Vector2:
	return Vector2(i%N-HALF+.5,i/N-HALF+.5)
