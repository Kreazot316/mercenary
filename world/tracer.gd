extends Node3D

const S = preload("res://world/shapes.gd")

var muzzle: Marker3D
var endpoint: Vector3
var tint := Color("ffc35e")
var lifetime := 0.055

func setup(source: Marker3D, end: Vector3, tint_in: Color):
	muzzle = source
	endpoint = end
	tint = tint_in
	S.box(self,Vector3.ZERO,Vector3(0.017,0.017,1),tint,true)
	update_line()

func _process(dt):
	lifetime -= dt
	if lifetime <= 0 or !muzzle.is_visible_in_tree():
		queue_free()
		return
	update_line()

func update_line():
	var start := muzzle.global_position
	var length := start.distance_to(endpoint)
	if length < 0.001:
		queue_free()
		return
	global_position = (start+endpoint)*0.5
	scale.z = length
	look_at(endpoint,Vector3.UP if absf(start.direction_to(endpoint).y)<0.999 else Vector3.RIGHT)
