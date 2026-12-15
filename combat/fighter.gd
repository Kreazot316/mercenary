extends CharacterBody3D

const S = preload("res://world/shapes.gd")
const Weapon = preload("res://combat/weapon.gd")
const Bot = preload("res://combat/bot.gd")
const B = preload("res://combat/balance.gd")
const Factions = preload("res://combat/factions.gd")
enum Order { FOLLOW, HOLD, MOVE, ATTACK }
const ORDERS = ["Следовать", "Удерживать", "Перейти", "Атаковать"]

var uid: String
# Постоянный профиль из кампании (MercenaryProfile) у наёмников игрока; null у врагов.
var profile = null
var shots_fired := 0
var stim_charges := 1
var heat := 0.0
var overheated := false
var callsign: String
var role := ""
var accent := Color("ff4434")
var bloom := 0.0
var recovery_delay := 0.0
var lost_time := 0.0
var speech_delay := 0.0
var faction: int
# Некомбатант (гражданский): не цель, урона не получает и не наносит.
var noncombatant := false
var max_hp := 100
var hp := 100
var speed := 5.2
var weapon: Weapon
var ammo: int
var reserve: int
var order := Order.FOLLOW
var destination := Vector3.ZERO
@export_range(0.5, 4.0, 0.1) var hold_radius := 2.0
var follow_point := Vector3.ZERO
var marked: Node3D
# Сенсорная метка оружия с effect_id=mark: до этого времени (по battle.elapsed) цель приоритетна для союзников.
var sensor_mark_until := -1.0
var disrupted_until := -1.0
var disruption_visual: Node3D
var alive := true
# Боец игрока без сознания: жив, но не действует и не является целью.
var downed := false
var bleed_out := 0.0
var stabilize_progress := 0.0
var bot := Bot.new()
var controller: RefCounted
var battle: Node
var cooldown := 0.0
var reload_left := 0.0
var aiming := false
var crouched := false
var kick := 0.0
var hurt := 0.0
var confirm := 0.0
var wish := Vector3.ZERO
var flash: MeshInstance3D
@onready var eyes := $Eyes
@onready var camera := $Eyes/Camera
@onready var model := $Eyes/Camera/ViewModel
@onready var agent := $Agent

func setup(game, index: int, title: String, team: int, gear):
	battle = game
	uid = "unit_%02d" % index
	name = uid
	callsign = title
	faction = team
	weapon = gear
	ammo = gear.capacity if gear != null else 0
	reserve = gear.reserve if gear != null else 0
	controller = bot
	var paint := accent
	var black := Color("192534")
	var armor_trim := Color("40515d")
	S.box($Armor,Vector3(0,1.08,0),Vector3(0.6,0.64,0.42),paint)
	if Factions.is_combatant(faction):
		# Layered chest plates, utility belt and hip pouches break up the flat color blocks.
		S.box($Armor,Vector3(0,1.08,-0.238),Vector3(0.47,0.46,0.06),Color("263746"))
		S.box($Armor,Vector3(0,1.08,-0.276),Vector3(0.35,0.34,0.025),Color("334955"))
		S.box($Armor,Vector3(0,0.81,-0.23),Vector3(0.52,0.12,0.07),black)
		for pouch_side in [-1,1]:
			S.box($Armor,Vector3(pouch_side*0.28,0.84,-0.18),Vector3(0.13,0.18,0.22),armor_trim)
			S.box($Armor,Vector3(pouch_side*0.28,0.84,-0.294),Vector3(0.09,0.08,0.025),paint,true)
	S.box($Armor,Vector3(0,1.61,0),Vector3(0.43,0.43,0.42),black)
	S.box($Armor,Vector3(0,1.65,0),Vector3(0.45,0.12,0.44),paint,true)
	S.box($Armor,Vector3(0,1.66,-0.22),Vector3(0.27,0.075,0.035),Color("c6f5f2"),true)
	S.box($Armor,Vector3(0,1.2,-0.305),Vector3(0.23,0.1,0.025),paint,true)
	S.box($Armor,Vector3(0,0.91,-0.272),Vector3(0.34,0.045,0.025),Color("607989"))
	match faction:
		Factions.ENEMY:
			S.box($Armor,Vector3(0,0.99,-0.305),Vector3(0.26,0.055,0.035),paint,true)
		Factions.COLLECTIVE:
			for stripe in [-1,1]:
				S.box($Armor,Vector3(stripe*0.09,1.03,-0.305),Vector3(0.045,0.22,0.035),paint,true)
		Factions.HEIR:
			var crest_left := S.box($Armor,Vector3(-0.06,1.03,-0.305),Vector3(0.05,0.25,0.035),paint,true)
			var crest_right := S.box($Armor,Vector3(0.06,1.03,-0.305),Vector3(0.05,0.25,0.035),paint,true)
			crest_left.rotation.z = -0.38
			crest_right.rotation.z = 0.38
	for side in [-1,1]:
		S.box($Armor,Vector3(side*0.17,0.4,0),Vector3(0.24,0.8,0.29),black)
		S.box($Armor,Vector3(side*0.17,0.43,-0.18),Vector3(0.17,0.18,0.07),armor_trim)
		S.box($Armor,Vector3(side*0.17,0.43,-0.22),Vector3(0.08,0.045,0.025),paint,true)
		S.box($Armor,Vector3(side*0.17,0.07,-0.03),Vector3(0.29,0.14,0.37),Color("101a23"))
		S.box($Armor,Vector3(side*0.35,1.19,-0.13),Vector3(0.16,0.25,0.52),paint)
		S.box($Armor,Vector3(side*0.32,1.39,-0.06),Vector3(0.23,0.16,0.34),armor_trim)
		S.box($Armor,Vector3(side*0.32,1.4,-0.245),Vector3(0.12,0.045,0.035),paint,true)
	if Factions.is_combatant(faction):
		# A compact radio pack gives the blocky silhouette a readable rear profile.
		S.box($Armor,Vector3(0,1.13,0.245),Vector3(0.38,0.48,0.18),black)
		S.box($Armor,Vector3(0,1.16,0.35),Vector3(0.22,0.30,0.045),armor_trim)
		for pack_side in [-1,1]:
			S.box($Armor,Vector3(pack_side*0.24,1.12,0.24),Vector3(0.12,0.31,0.16),Color("344652"))
		S.box($Armor,Vector3(0.16,1.51,0.3),Vector3(0.025,0.35,0.025),paint)
		S.box($Armor,Vector3(0.16,1.7,0.3),Vector3(0.07,0.07,0.07),paint,true)
	S.box($Armor,Vector3(0.18,1.29,-0.52),Vector3(0.16,0.18,0.78),black)
	S.box(model,Vector3.ZERO,Vector3(0.15,0.16,0.52),black)
	S.box(model,Vector3(0,0.02,-0.34),Vector3(0.085,0.08,0.28),Color("435767"))
	S.box(model,Vector3(0,0.035,0.11),Vector3(0.153,0.025,0.11),paint,true)
	if gear != null and gear.zoom_fov < 30:
		S.box(model,Vector3(0,0.13,0),Vector3(0.09,0.1,0.29),black)
	elif gear != null and gear.capacity > 50:
		S.box(model,Vector3(-0.09,-0.08,0),Vector3(0.19,0.18,0.23),Color("435767"))
	var muzzle_tint := Color("71f3ff") if gear != null and gear.ammo_type == "energy" else Color("ffd466")
	if gear != null and gear.ammo_type == "energy":
		S.box(model,Vector3(0,0.08,-0.34),Vector3(0.05,0.045,0.28),Color("71f3ff"),true)
	flash = S.box(model.get_node("Muzzle"),Vector3(0,0,-0.04),Vector3(0.09,0.09,0.14),muzzle_tint,true)
	flash.hide()
	disruption_visual = Node3D.new()
	disruption_visual.name = "DisruptionFlash"
	$Armor.add_child(disruption_visual)
	S.box(disruption_visual,Vector3(0,1.12,-0.245),Vector3(0.44,0.075,0.035),Color("8afaff"),true)
	S.box(disruption_visual,Vector3(-0.24,1.2,-0.13),Vector3(0.055,0.25,0.04),Color("58eaff"),true)
	S.box(disruption_visual,Vector3(0.24,1.2,-0.13),Vector3(0.055,0.25,0.04),Color("58eaff"),true)
	disruption_visual.hide()
	model.hide()
	model.position = Vector3(0.26,-0.23,-0.5)

func is_hostile_to(other) -> bool:
	return other != null and !noncombatant and !other.noncombatant and Factions.hostile(faction, other.faction)

func possess(driver: RefCounted):
	controller = driver
	var human := driver != bot
	$Armor.visible = !human
	model.visible = human
	aiming = false
	camera.fov = 78
	bot.reset()
	if human:
		camera.make_current()

func _physics_process(dt):
	if !alive or battle.finished or battle.paused:
		return
	if disruption_visual != null:
		disruption_visual.visible = battle.elapsed < disrupted_until
	if downed:
		tick_downed(dt)
		wish = Vector3.ZERO
		velocity.x = 0
		velocity.z = 0
		velocity.y -= 22*dt
		move_and_slide()
		return
	speech_delay -= dt
	recovery_delay -= dt
	if recovery_delay <= 0 and weapon != null:
		bloom = move_toward(bloom,0,weapon.spread_recovery*dt)
	if weapon != null and weapon.heat_per_shot > 0:
		heat = maxf(0,heat-weapon.heat_recovery*dt)
		if overheated and heat <= 25.0:
			overheated = false
	hurt = maxf(0,hurt-dt)
	confirm = maxf(0,confirm-dt)
	kick = move_toward(kick,0,dt*6)
	flash.visible = kick > 0.72
	cooldown = maxf(0,cooldown-dt)
	if reload_left > 0:
		reload_left = maxf(0,reload_left-dt)
		if reload_left == 0:
			var amount := mini(weapon.capacity-ammo,reserve)
			ammo += amount
			reserve -= amount
	wish = Vector3.ZERO
	controller.tick(self,dt)
	velocity.x = wish.x
	velocity.z = wish.z
	velocity.y -= 22*dt
	move_and_slide()
	if controller != bot and weapon != null:
		var blend := 1-exp(-16*dt)
		camera.fov = lerpf(camera.fov,weapon.zoom_fov if aiming else 78.0,blend)
		var offset := Vector3(0,-0.17,-0.44) if aiming else Vector3(0.26,-0.23,-0.5)
		if weapon.zoom_fov < 30:
			offset.y -= 0.065
		offset.z += kick*0.07
		if reload_left > 0:
			offset.y -= 0.23
		model.position = model.position.lerp(offset,blend)

func crouch(value: bool):
	if value == crouched:
		return
	crouched = value
	var h := 1.24 if value else 1.86
	$Collider.shape.height = h
	$Collider.position.y = h/2
	eyes.position.y = h-0.28
	$Armor.scale.y = h/1.86

func use_stim() -> bool:
	if !alive or downed or stim_charges <= 0 or hp >= max_hp:
		if battle != null and battle.active == self and stim_charges <= 0:
			battle.notice = "Стимуляторов нет"
			battle.notice_time = 1.0
		return false
	stim_charges -= 1
	hp = mini(max_hp, hp + B.STIM_HEAL)
	battle.say(self,"Стимулятор. Держусь.",false)
	return true

func reload_weapon():
	if weapon == null:
		return
	if ammo < weapon.capacity and reserve > 0 and reload_left <= 0:
		reload_left = weapon.reload_seconds
		battle.say(self,"Меняю магазин!")

func muzzle() -> Marker3D:
	return $Armor/Muzzle if controller == bot else $Eyes/Camera/ViewModel/Muzzle

func sight_direction() -> Vector3:
	return camera.project_ray_normal(get_viewport().get_visible_rect().size*0.5)

func sight_origin() -> Vector3:
	return camera.project_ray_origin(get_viewport().get_visible_rect().size*0.5)

func trace(end: Vector3, start: Vector3 = eyes.global_position) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start,end,3,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func spread_degrees() -> float:
	if weapon == null:
		return 0.0
	var base := weapon.spread_aim if aiming else weapon.spread_hip
	var movement := clampf(wish.length()/speed*1.6,0,1.3)
	if !is_on_floor():
		movement = maxf(movement,1.0)
	return maxf(0.05,base + weapon.spread_movement*movement + bloom)

func fire(direction := Vector3.FORWARD, error := 0.0) -> bool:
	if weapon == null or cooldown > 0 or reload_left > 0 or ammo <= 0 or overheated:
		return false
	if battle.elapsed < disrupted_until:
		return false
	battle.mission.noise(self)
	ammo -= 1
	shots_fired += 1
	cooldown = 1.0/weapon.rounds_per_second
	kick = 1
	var radius := tan(deg_to_rad(spread_degrees()+error))*sqrt(randf())
	var angle := randf()*TAU
	var jitter := Vector3(cos(angle),sin(angle),0)*radius
	bloom = minf(weapon.spread_limit,bloom+weapon.spread_per_shot)
	if weapon.heat_per_shot > 0:
		heat += weapon.heat_per_shot
		if heat >= 100.0:
			heat = 100.0
			overheated = true
	recovery_delay = 0.18
	var start: Vector3 = eyes.global_position
	var axes: Basis = eyes.global_basis
	if controller != bot:
		start = sight_origin()
		direction = sight_direction()
		axes = camera.global_basis
	var end := start + (direction+axes*jitter).normalized()*weapon.reach
	var hit := trace(end,start)
	if hit:
		end = hit.position
		var victim = hit.collider
		if victim is CharacterBody3D and is_hostile_to(victim):
			confirm = 0.13
			victim.take_damage(weapon.damage,self)
			if weapon.effect_id == "mark" and faction == Factions.PLAYER:
				victim.sensor_mark_until = battle.elapsed + 6.0
			elif weapon.effect_id == "disrupt" and victim.has_method("apply_disruption"):
				victim.apply_disruption()
	if controller != bot:
		eyes.rotation.x = minf(1.48,eyes.rotation.x+deg_to_rad(weapon.kick_deg)*(0.55 if aiming else 1.0))
	battle.effect(muzzle(),end,!hit.is_empty(),weapon.ammo_type,weapon.effect_id)
	return true

func apply_disruption() -> void:
	if !alive or downed or noncombatant:
		return
	disrupted_until = maxf(disrupted_until, battle.elapsed + B.DISRUPT_TIME)
	if disruption_visual != null:
		disruption_visual.show()

func take_damage(amount: int, source = null):
	if !alive or downed or noncombatant:
		return
	var critical := max_hp*0.3
	var was_stable := hp > critical
	hp = maxi(0,hp-amount)
	if was_stable and hp > 0 and hp <= critical:
		battle.say(self,"Тяжело ранен! Прикройте!",true)
	hurt = 0.32
	if source != null and source != self and is_hostile_to(source):
		# Сразу известно направление обстрела: память боя и (для врагов) локальная тревога.
		bot.alert_damage(self,source)
	if hp == 0:
		if faction == Factions.PLAYER:
			go_downed()
		else:
			die(source)

func go_downed():
	downed = true
	bleed_out = B.DOWNED_TIME
	stabilize_progress = 0
	aiming = false
	crouch(false)
	$Armor.rotation.x = -PI/2
	battle.say(self,"Ранен! Нужна помощь!",true)
	battle.downed(self)

func die(source = null):
	downed = false
	alive = false
	collision_layer = 0
	$Collider.set_deferred("disabled",true)
	hide()
	if source != null and is_hostile_to(source):
		if source.profile != null:
			source.profile.kills += 1
		if source.faction == Factions.PLAYER:
			battle.squad_kills += 1
	battle.casualty(self)

# Вынесено отдельно, чтобы smoke-тест мог шагать детерминированно, без ожидания секунд.
func tick_downed(dt):
	bleed_out -= dt
	if bleed_out <= 0:
		die()
		return
	var helper_near := false
	for member in battle.squad:
		if member != self and member.alive and !member.downed and member.position.distance_to(position) < B.STABILIZE_RADIUS:
			helper_near = true
			break
	stabilize_progress = stabilize_progress + dt if helper_near else 0.0
	if stabilize_progress >= B.STABILIZE_TIME:
		revive()

func revive():
	downed = false
	bleed_out = 0
	stabilize_progress = 0
	hp = int(max_hp * 0.25)
	$Armor.rotation.x = 0
	order = Order.FOLLOW
	marked = null
	bot.reset()
	battle.say(self,"В строю. Спасибо.",true)
	battle.notice = callsign + " снова в строю"
	battle.notice_time = 1.6
