extends Node3D

const S = preload("res://world/shapes.gd")
const SLATE = Color("44596a")
const PALE = Color("b2c5c6")
const GOLD = Color("ffac40")
const SPAWNS = [Vector3(0,0,20), Vector3(-3,0,21), Vector3(3,0,21), Vector3(5,0,19),
	Vector3(-8,0,9), Vector3(-3,0,8), Vector3(7,0,8),
	Vector3(-8,0,-2), Vector3(7,0,-3),
	Vector3(-6,0,-19), Vector3(0,0,-17), Vector3(7,0,-19)]
var blocked: Array[Rect2] = []

func solid(pos: Vector3, size: Vector3, tint: Color):
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	S.box(body, Vector3.ZERO, size, tint)
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = size
	body.add_child(collider)
	return body

func beacon_pylon(pos: Vector3, tint: Color) -> void:
	S.box(self,pos+Vector3.UP*1.7,Vector3(0.24,3.4,0.24),Color("263746"))
	S.box(self,pos+Vector3.UP*3.08,Vector3(0.72,0.12,0.55),Color("405767"))
	S.box(self,pos+Vector3.UP*3.18,Vector3(0.48,0.08,0.34),tint,true)
	S.box(self,pos+Vector3.UP*0.12,Vector3(0.82,0.24,0.82),Color("40515d"))
	for side in [-1,1]:
		S.box(self,pos+Vector3(side*0.25,0.55,-0.16),Vector3(0.08,0.62,0.035),tint,true)
	var light := OmniLight3D.new()
	light.position = pos+Vector3.UP*3.1
	light.light_color = tint
	light.light_energy = 1.1
	light.omni_range = 6.5
	light.shadow_enabled = false
	add_child(light)

func block(x: float, z: float, w: float, d: float, h: float):
	var extent := Vector2(w,d)
	blocked.append(Rect2(Vector2(x,z)-extent/2, extent).grow(0.45))
	var body = solid(Vector3(x,h/2,z), Vector3(w,h,d), SLATE if h < 2 else PALE)
	S.box(body,Vector3(0,h/2-0.18,0),Vector3(w+0.02,0.19,d+0.02),GOLD if h < 2 else SLATE)
	S.box(body,Vector3(0,0.12-h/2,0),Vector3(w+0.02,0.24,d+0.02),Color("263344"))
	return body

func relay_face(body: Node3D, side: int) -> void:
	var face_z := float(side)
	S.box(body,Vector3(0,0,face_z*2.56),Vector3(3.2,3.55,0.12),Color("263746"))
	S.box(body,Vector3(0,0,face_z*2.635),Vector3(2.76,3.1,0.04),Color("142733"))
	S.box(body,Vector3(0,0.06,face_z*2.67),Vector3(2.34,2.64,0.025),Color("0d202c"))
	for x in [-1.02,1.02]:
		S.box(body,Vector3(x,0,face_z*2.695),Vector3(0.045,2.12,0.025),Color("35515e"))
	for y in [-0.92,-0.82,0.84,0.94]:
		S.box(body,Vector3(0,y,face_z*2.695),Vector3(2.08,0.035,0.025),Color("35515e"))
	for edge in [-1,1]:
		S.box(body,Vector3(edge*1.39,0.15,face_z*2.68),Vector3(0.11,3.3,0.08),Color("ffac40"))
		S.box(body,Vector3(edge*1.39,0.15,face_z*2.73),Vector3(0.035,3.0,0.025),Color("ffd27b"),true)
	for i in range(3):
		var bar := S.box(body,Vector3(-0.58+i*0.58,-0.68,face_z*2.72),Vector3(0.28,0.075,0.035),Color("57f5d6"),true)
		bar.scale.x = 0.78 if i == 1 else 1.0
	var code := Label3D.new()
	code.text = "07"
	code.font_size = 104
	code.pixel_size = 0.0045
	code.modulate = Color("a8fff2")
	code.outline_size = 8
	code.outline_modulate = Color("10202a")
	code.position = Vector3(-0.48,0.22,face_z*2.72)
	code.rotation.y = PI if side > 0 else 0.0
	body.add_child(code)

func relay_tower() -> void:
	var body = block(0,0,5,5,4.5)
	for side in [-1,1]:
		S.box(body,Vector3(side*2.27,0,0),Vector3(0.16,4.22,5.05),Color("263746"))
		S.box(body,Vector3(side*2.38,0,0.12),Vector3(0.045,3.9,5.06),Color("405767"))
		relay_face(body,side)
	S.box(body,Vector3(0,2.35,0),Vector3(5.12,0.18,5.12),Color("263344"))
	S.box(body,Vector3(0,2.51,0),Vector3(1.85,0.18,1.85),Color("435767"))
	S.box(body,Vector3(0,2.98,0),Vector3(0.18,0.82,0.18),Color("263746"))
	S.box(body,Vector3(0,3.42,0),Vector3(0.84,0.12,0.84),GOLD,true)
	S.box(body,Vector3(0,3.66,0),Vector3(0.34,0.4,0.34),Color("57f5d6"),true)
	var relay_light := OmniLight3D.new()
	relay_light.position = Vector3(0,3.3,0)
	relay_light.light_color = Color("57f5d6")
	relay_light.light_energy = 1.25
	relay_light.omni_range = 10.0
	relay_light.shadow_enabled = false
	body.add_child(relay_light)

func approach_markings() -> void:
	for z in range(8,20,3):
		for side in [-1,1]:
			S.box(self,Vector3(side*3.35,0.014,z),Vector3(0.08,0.018,1.15),Color("ad8950"))
	for z in [7,11,15]:
		S.box(self,Vector3(0,0.014,z),Vector3(1.15,0.018,0.085),Color("c49b59"))
	S.box(self,Vector3(0,0.014,9),Vector3(0.16,0.018,1.1),Color("57f5d6"),true)
	S.box(self,Vector3(-0.44,0.014,9.42),Vector3(0.88,0.018,0.16),Color("57f5d6"),true)
	S.box(self,Vector3(0.44,0.014,9.42),Vector3(0.88,0.018,0.16),Color("57f5d6"),true)

func _ready():
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-52,-32,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.25
	sun.light_color = Color("ffe1bd")
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("7699ae")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("b9d8e7")
	sky.environment.ambient_light_energy = 0.57
	sky.environment.fog_enabled = true
	sky.environment.fog_light_color = Color("9dbdca")
	sky.environment.fog_density = 0.003
	sky.environment.glow_enabled = true
	sky.environment.glow_intensity = 0.42
	sky.environment.glow_strength = 0.82
	sky.environment.glow_bloom = 0.035
	add_child(sky)
	solid(Vector3(0,-0.25,0),Vector3(42,0.5,50),Color("697d87"))
	# Subtle plate seams and route markings break up the broad concrete floor.
	for x in range(-18,19,6):
		S.box(self,Vector3(x,0.008,0),Vector3(0.018,0.012,48),Color("829198"))
	for z in range(-20,21,5):
		S.box(self,Vector3(0,0.008,z),Vector3(40,0.012,0.018),Color("829198"))
	approach_markings()
	S.box(self,Vector3(0,0.019,19.0),Vector3(4.2,0.014,0.09),Color("ffbf5b"),true)
	for entry in [[Vector3(-18,0,-21),Color("57f5d6")],[Vector3(18,0,-21),Color("ffac40")],[Vector3(-18,0,21),Color("ffac40")],[Vector3(18,0,21),Color("57f5d6")]]:
		beacon_pylon(entry[0],entry[1])
	for side in [-1,1]:
		block(side*20.5,0,1,50,5)
		block(0,side*24.5,40,1,5)
		block(side*12,side*5,2,17,3.8)
		# Leave room for several paths to turn into the terminal approach.
		if side > 0:
			block(7.25,10,4.5,2,2.9)
		else:
			block(-6,-11,7,2,2.9)
		block(side*5,-side*5,4,2,1.18)
		block(side*16,side*2,3,2,1.24)
		block(side*9,-side*17,4,2,1.2)
		block(side*17,-side*13,5,2,3)
		for n in range(-2,3):
			S.box(self,Vector3(side*23,0,n*12),Vector3(4,12+abs(n)*4,5),SLATE)
			S.box(self,Vector3(side*19.98,2,n*10),Vector3(0.08,3,0.25),GOLD,true)
		for x in [2,14]:
			S.box(self,Vector3(side*x,0.004,0),Vector3(0.08,0.008,48),GOLD)
		var sign := Label3D.new()
		sign.text = "07   /   RELAY"
		sign.font_size = 128
		sign.position = Vector3(0,2.5,side*23.96)
		sign.rotation.y = PI if side > 0 else 0
		sign.modulate = SLATE
		add_child(sign)
	block(-1.75,15,12.5,1,3.2)
	block(0,-13,8,1,3.2)
	relay_tower()
	build_navigation()

# Shared grid corners connect adjacent polygons. Obstacles have half a metre of clearance.
func build_navigation():
	var region := NavigationRegion3D.new()
	var nav := NavigationMesh.new()
	var points := PackedVector3Array()
	for z in range(-24,25):
		for x in range(-20,21):
			points.append(Vector3(x,0,z))
	nav.vertices = points
	for z in range(-23,23):
		for x in range(-19,19):
			var cell := Rect2(x,z,1,1)
			var free := true
			for rect in blocked:
				if rect.intersects(cell):
					free = false
					break
			if free:
				var i := (z+24)*41+x+20
				nav.add_polygon(PackedInt32Array([i,i+1,i+42,i+41]))
	region.navigation_mesh = nav
	add_child(region)
