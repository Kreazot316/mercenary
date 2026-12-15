extends Node3D

const Operation = preload("res://world/operation.gd")
var mission
var arena
const Spacing = preload("res://combat/spacing.gd")
const Tracer = preload("res://world/tracer.gd")
const Arena = preload("res://world/arena.gd")
const MissionDefinition = preload("res://world/mission_definition.gd")
const Missions = preload("res://world/missions.gd")
const S = preload("res://world/shapes.gd")
const Fighter = preload("res://combat/fighter.tscn")
const HUD = preload("res://ui/hud.gd")
const Profile = preload("res://combat/mercenary.gd")
const MissionResult = preload("res://combat/mission_result.gd")
const InputActions = preload("res://combat/input_actions.gd")
const Factions = preload("res://combat/factions.gd")
const Civilian = preload("res://combat/civilian.gd")
const Drone = preload("res://world/drone.gd")
const WorldMap = preload("res://campaign/world_map.gd")
const RIFLE = preload("res://combat/rifle.tres")
const HEAVY = preload("res://combat/heavy.tres")
const LONG = preload("res://combat/long.tres")
const COLLECTIVE_GEAR = preload("res://combat/collective.tres")
const B = preload("res://combat/balance.gd")
const BASE_ENEMIES := 8

var handoff := 0.0
var origin := Vector3.ZERO
var speech := ""
var speaker
var speech_time := 0.0
var hold_labels := []
var hold_rings := []
var target_labels := []
var recipients := []
var navigation_ready := false
var formation_timer := 0.0
var formation_origin := Vector3.ZERO
var formation_basis := Basis.IDENTITY
var hud := HUD.new()
var units := []
var squad := []
var active
var driver := preload("res://combat/player.gd").new()
# All live combatants hostile to the player, including a third-party raiding force.
var enemies := 0
var finished := false
var paused := false
var retreated := false
var result_recorded := false
var mission_result = null
var mission_used_index := 0
var result_summary := ""
var squad_kills := 0
var elapsed := 0.0
var retreat_hinted := false
var drone = null
var menu := false
var pending := -1
var block_fire := false
var marker := Node3D.new()
var notice := ""
var notice_time := 0.0

func _ready():
	InputActions.register_all()
	# Keep the layout usable if an open editor saves old window defaults.
	var window := get_window()
	if window.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED:
		window.content_scale_size = Vector2i(1280,720)
		window.content_scale_factor = 1.0
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if "--smoke" in OS.get_cmdline_user_args():
		Campaign.reset_campaign()
	mission_used_index = Campaign.battle_mission_index()
	mission = Operation.new(Campaign.current_definition())
	var defender := Factions.from_campaign_faction(mission.definition.target_faction)
	var map_seed := 57007 if "--smoke" in OS.get_cmdline_user_args() else int(Time.get_ticks_usec())
	arena = Arena.new()
	arena.configure(mission.definition,map_seed)
	add_child(arena)
	add_child(mission)
	var deployed: Array = Campaign.deployed_squad()
	for i in range(deployed.size()):
		var profile: Resource = deployed[i]
		var u = Fighter.instantiate()
		add_child(u)
		units.append(u)
		u.position = Arena.PLAYER_SPAWNS[i]
		squad.append(u)
		u.profile = profile
		u.role = profile.role
		u.max_hp = profile.effective_max_hp()
		u.hp = profile.deployment_hp()
		u.speed = profile.speed
		u.accent = profile.accent
		var tag := Label3D.new()
		tag.text = "◇  "+profile.display_name
		tag.modulate = u.accent
		prepare_label(tag)
		hold_labels.append(tag)
		u.setup(self,i,profile.display_name,Factions.PLAYER,profile.weapon_res)
	var sabotage: bool = mission.definition.mission_id == "sabotage12"
	var elimination: bool = mission.definition.objective_type == MissionDefinition.TYPE_ELIMINATE
	var enemy_prefix := "Союз"
	if defender == Factions.COLLECTIVE:
		enemy_prefix = "Коллектив"
	elif defender == Factions.HEIR:
		enemy_prefix = "Наследник"
	for j in range(BASE_ENEMIES):
		var foe = Fighter.instantiate()
		add_child(foe)
		units.append(foe)
		foe.position = mission.definition.objective_point if elimination and j == 0 else arena.enemy_spawns[j]
		var foe_gear: Resource = RIFLE
		var foe_role := "Командир" if elimination and j == 0 else "Штурмовик"
		if defender == Factions.COLLECTIVE:
			foe_gear = COLLECTIVE_GEAR
			foe_role = "Энергоотряд"
		elif defender == Factions.HEIR and j < 2:
			foe_gear = LONG
			foe_role = "Снайпер"
		if sabotage and j >= 5:
			foe_gear = HEAVY
			foe_role = "Пулемётчик"
		if elimination and j == 0:
			foe_role = "Командир"
		foe.accent = Factions.accent_color(defender)
		foe.role = foe_role
		foe.setup(self,4+j,"%s %02d" % [enemy_prefix,j+1],defender,foe_gear)
		if sabotage and j >= 5:
			foe.max_hp = 130
			foe.hp = foe.max_hp
		if elimination and j == 0:
			foe.max_hp = 180
			foe.hp = foe.max_hp
			mission.register_objective_target(foe)
		foe.rotation.y = PI
		foe.bot.configure_patrol(foe.position,j,arena.patrol_points)
		enemies += 1
	# Саботаж: в северных подходах появляется отдельный отряд снайперов.
	# Если сама цель — Наследники, перехватчиками становятся бойцы Коллектива.
	if sabotage:
		var raider_faction := Factions.HEIR if defender != Factions.HEIR else Factions.COLLECTIVE
		var raider_prefix := "Наследник" if raider_faction == Factions.HEIR else "Коллектив"
		var raider_weapon: Resource = LONG if raider_faction == Factions.HEIR else COLLECTIVE_GEAR
		for h in range(2):
			var raider = Fighter.instantiate()
			add_child(raider)
			units.append(raider)
			raider.position = arena.enemy_spawns[BASE_ENEMIES+h]
			raider.accent = Factions.accent_color(raider_faction)
			raider.role = "Снайпер" if raider_faction == Factions.HEIR else "Разведчик"
			raider.max_hp = B.HEIR_HP if raider_faction == Factions.HEIR else 100
			raider.speed = B.HEIR_SPEED if raider_faction == Factions.HEIR else 5.0
			raider.setup(self,30+h,"%s %02d" % [raider_prefix,h+1],raider_faction,raider_weapon)
			raider.hp = raider.max_hp
			raider.bot.home = raider.position
			raider.bot.group = 3
			raider.bot.number = h
			raider.bot.patrol.assign([raider.position, raider.position])
			raider.rotation.y = PI
			enemies += 1
	# Гражданские некомбатанты: не цели, при тревоге бегут к эвакуации.
	for c in range(2):
		var civ = Fighter.instantiate()
		add_child(civ)
		units.append(civ)
		civ.position = arena.civilian_spawns[c]
		civ.accent = Color("d8e6ee")
		civ.noncombatant = true
		civ.speed = 3.4
		civ.setup(self,20+c,"Гражданин",Factions.NEUTRAL,null)
		civ.controller = Civilian.new()
		civ.controller.home = civ.position
		civ.rotation.y = PI
	mission.spawn_rescue_target()
	# Дрон-разведчик принадлежит Эхо; если разведчика в отряде нет — дрона нет.
	for member in squad:
		if member.role == "Разведчик":
			drone = Drone.new()
			add_child(drone)
			drone.setup(self,member)
			break
	select_unit(squad[0])
	add_child(marker)
	for i in range(12):
		var angle := TAU*i/12
		var piece := S.box(marker,Vector3(sin(angle),0.05,cos(angle))*0.7,Vector3(0.28,0.04,0.09),Color("49fff2"),true)
		piece.rotation.y = angle
	S.box(marker,Vector3(0,0.55,0),Vector3(0.055,1.1,0.055),Color("49fff2"),true)
	marker.hide()
	for member in squad:
		var ring := marker.duplicate() as Node3D
		ring.scale = Vector3(0.85,0.12,0.85)
		add_child(ring)
		hold_rings.append(ring)
		var target_label := Label3D.new()
		target_label.text = "▽  ЦЕЛЬ"
		target_label.modulate = Color("ff8264")
		prepare_label(target_label)
		target_labels.append(target_label)
	add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "--smoke" in OS.get_cmdline_user_args():
		smoke_test()

func prepare_label(tag: Label3D):
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.fixed_size = true
	tag.pixel_size = 0.0015
	tag.font_size = 28
	tag.hide()
	add_child(tag)

func say(u, line: String, important := false):
	if u.faction != Factions.PLAYER or (important and speech_time > 2.25):
		return
	if !important and (u.speech_delay > 0 or speech_time > 0.75):
		return
	u.speech_delay = 4
	speech_time = 2.6
	speaker = u
	speech = line

func end_attack(u):
	u.order = u.Order.FOLLOW
	u.marked = null
	u.lost_time = 0
	notice = "Атака завершена · Следовать"
	notice_time = 1.4

func select_unit(u):
	if !u.alive or u.downed or active == u or finished or paused:
		return
	if active:
		origin = active.position
		handoff = 1.6
		active.possess(active.bot)
		say(u,["Беру командование.","Прикрою группу.","Держу дальний сектор.","Иду первым."][squad.find(u)],true)
	active = u
	formation_timer = 0
	formation_basis = u.basis
	formation_origin = u.position
	active.possess(driver)
	pending = -1
	menu = false

func casualty(unit):
	recipients.erase(unit)
	if unit.profile != null:
		unit.profile.status = Profile.STATUS_DEAD
	if Factions.hostile(unit.faction,Factions.PLAYER):
		enemies = maxi(0,enemies-1)
		var survivors := []
		for other in units:
			if other.alive and other.faction == unit.faction and other.bot.group == unit.bot.group:
				survivors.append(other)
		if survivors.size()==1:
			survivors[0].bot.fallback = 3.5
		for member in squad:
			if member.alive and member.marked == unit:
				end_attack(member)
	elif unit == active:
		for member in squad:
			if member.alive and !member.downed:
				select_unit(member)
				return
	if !active.alive or active.downed:
		finished = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Боец без сознания: приказ с него снят, управление уходит сознательному товарищу.
# Если сознательных не осталось — операция проиграна (finalize решит судьбу лежащих).
func downed(unit):
	recipients.erase(unit)
	if unit == active:
		for member in squad:
			if member.alive and !member.downed:
				select_unit(member)
				break
	if !active.alive or active.downed:
		finished = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_paused(value: bool):
	if finished:
		return
	paused = value
	if paused:
		menu = false
		pending = -1
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		block_fire = true

func retreat():
	if finished or paused or !mission.can_retreat():
		return
	retreated = true
	finished = true
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	notice = "Отступление к точке эвакуации"
	notice_time = 2.0

# Один раз за бой: собираем MissionResult и отдаём его кампании (деньги, раны, пополнение, сейв).
func finalize_result():
	if result_recorded:
		return
	result_recorded = true
	paused = false
	var result = MissionResult.new()
	if mission.won:
		result.outcome = MissionResult.OUTCOME_VICTORY
	elif retreated:
		result.outcome = MissionResult.OUTCOME_RETREAT
	else:
		result.outcome = MissionResult.OUTCOME_DEFEAT
	result.enemies_killed = squad_kills
	result.duration = elapsed
	result.mission_index_used = mission_used_index
	result.territory_id = int(mission.definition.territory_id)
	result.intel_recovered = mission.intel_recovered
	result.bonus_reward = int(mission.definition.intel_reward)
	result.contractor_faction = int(mission.definition.contractor_faction)
	result.contract_reward = int(mission.definition.contract_reward)
	if result.territory_id >= 0 and result.territory_id < WorldMap.COUNT:
		result.target_faction = int(mission.definition.target_faction)
	for member in squad:
		var stable_id: String = member.profile.stable_id if member.profile != null else member.uid
		result.participant_ids.append(stable_id)
		result.shots_by_id[stable_id] = member.shots_fired
		if !member.alive:
			result.squad_lost.append(stable_id)
		elif member.downed and result.outcome != MissionResult.OUTCOME_DEFEAT:
			result.squad_wounded.append(stable_id)
			if member.profile != null:
				member.profile.status = Profile.STATUS_WOUNDED
		elif member.downed:
			result.squad_lost.append(stable_id)
		elif member.profile != null and member.hp <= member.max_hp * 0.3:
			result.squad_wounded.append(stable_id)
			member.profile.status = Profile.STATUS_WOUNDED
		elif member.profile != null:
			member.profile.status = Profile.STATUS_FIT
	var reward: int = Campaign.record_result(result)
	mission_result = result
	var headline := "Победа" if result.is_victory() else ("Отступление" if retreated else "Отряд погиб")
	var lost_names: Array[String] = []
	for lost_id in result.squad_lost:
		var lost_profile: Resource = Campaign.profile_by_id(lost_id)
		lost_names.append(lost_profile.display_name if lost_profile != null else lost_id)
	var wounded_names: Array[String] = []
	for wounded_id in result.squad_wounded:
		var wounded_profile: Resource = Campaign.profile_by_id(wounded_id)
		wounded_names.append(wounded_profile.display_name if wounded_profile != null else wounded_id)
	var detail := ""
	if !lost_names.is_empty():
		detail += " · Потери: " + ", ".join(PackedStringArray(lost_names))
	if !wounded_names.is_empty():
		detail += " · Раненые: " + ", ".join(PackedStringArray(wounded_names))
	if result.contract_paid > 0:
		detail += " · Контракт: +%d кр." % result.contract_paid
	if result.intel_recovered and result.outcome != MissionResult.OUTCOME_DEFEAT:
		detail += " · Разведданные: +%d кр." % result.bonus_reward
	for faction_id in result.reputation_changes:
		var delta: int = int(result.reputation_changes[faction_id])
		var sign: String = "+" if delta > 0 else ""
		detail += " · %s %s%d" % [Campaign.faction_name(int(faction_id)), sign, delta]
	result_summary = "%s · Врагов уничтожено: %d · Награда: %d кр. · Казна: %d кр.%s" % [headline, result.enemies_killed, reward, Campaign.credits, detail]

func choose_group(include_active: bool):
	recipients.clear()
	for member in squad:
		if member.alive and !member.downed and (include_active or member != active):
			recipients.append(member)

func _input(event):
	if event is InputEventKey and event.pressed and !event.echo:
		if event.is_action_pressed("fullscreen"):
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
			return
		if finished:
			if event.is_action_pressed("confirm") or event.is_action_pressed("reload"):
				get_tree().change_scene_to_file("res://briefing.tscn")
			return
		if event.is_action_pressed("pause"):
			if paused:
				set_paused(false)
			else:
				set_paused(true)
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		var switch_idx := -1
		for i in range(4):
			if event.is_action_pressed("switch_%d" % (i + 1)):
				switch_idx = i
		if event.is_action_pressed("stim") and !menu and pending < 0:
			active.use_stim()
		elif event.is_action_pressed("retreat") and !menu and pending < 0:
			retreat()
		elif event.is_action_pressed("interact") and !menu and pending < 0:
			mission.interact()
		elif event.is_action_pressed("orders"):
			menu = !menu and pending == -1
			pending = -1
			if menu:
				choose_group(false)
		elif menu and event.is_action_pressed("select_all"):
			choose_group(true)
		elif switch_idx >= 0:
			if switch_idx >= squad.size():
				return
			if menu and event.shift_pressed:
				var member = squad[switch_idx]
				if member in recipients:
					recipients.erase(member)
				elif member.alive and !member.downed:
					recipients.append(member)
			elif menu:
				if recipients.is_empty():
					return
				menu = false
				if switch_idx < 2:
					issue(switch_idx)
				else:
					pending = switch_idx
			else:
				select_unit(squad[switch_idx])
	if finished:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and !menu:
		driver.look(active,event.relative)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if !event.pressed:
			block_fire = false
		elif paused:
			set_paused(false)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			block_fire = true
		elif pending >= 0:
			block_fire = true
			pick_target()

func pick_target():
	var hit: Dictionary = active.trace(active.sight_origin()+active.sight_direction()*110,active.sight_origin())
	if hit:
		if pending == active.Order.MOVE and hit.normal.y > 0.78:
			issue(pending,hit.position)
			return
		if pending == active.Order.ATTACK and hit.collider is CharacterBody3D and active.is_hostile_to(hit.collider):
			issue(pending,hit.collider.position,hit.collider)
			return
	notice = "Цель недоступна"
	notice_time = 1

func issue(order: int, point := Vector3.ZERO, target = null):
	pending = -1
	if !navigation_ready:
		notice = "Подготовка маршрутов"
		notice_time = 1
		return
	if recipients.is_empty():
		notice = "Нет живых получателей"
		notice_time = 1
		return
	if order in [active.Order.HOLD,active.Order.MOVE]:
		Spacing.assign(recipients,point,order == active.Order.HOLD,active.basis)
	var acknowledged := false
	for u in recipients:
		u.order = order
		u.marked = target
		u.lost_time = 0
		if order == active.Order.ATTACK:
			u.destination = point
		if !acknowledged and u != active:
			acknowledged = true
			say(u,active.callsign+", "+["иду за тобой.","держим позицию.","выдвигаемся.","цель принята."][order],true)
		u.bot.reset()
	formation_timer = 0
	notice = "%s   /   Бойцов: %d" % [active.ORDERS[order],recipients.size()]
	notice_time = 1.6

func _process(dt):
	if finished and !result_recorded:
		finalize_result()
	notice_time -= dt
	handoff = maxf(0,handoff-dt)
	speech_time -= dt
	for i in range(squad.size()):
		var member = squad[i]
		var tag = hold_labels[i]
		tag.visible = member.alive and member.order in [member.Order.HOLD,member.Order.MOVE]
		hold_rings[i].visible = tag.visible
		if tag.visible:
			var symbol := "◇ " if member.order == member.Order.HOLD else "↓ "
			tag.text = symbol+member.callsign
			hold_rings[i].position = member.destination
			tag.position = member.destination + Vector3.UP*2.15

func _physics_process(dt):
	if finished or paused:
		return
	elapsed += dt
	mission.tick(dt)
	if mission.can_retreat() and !retreat_hinted:
		retreat_hinted = true
		notice = "[ T ]  Отступить с имеющимися бойцами"
		notice_time = 2.5
	elif !mission.can_retreat():
		retreat_hinted = false
	formation_timer -= dt
	if !navigation_ready:
		var map: RID = active.agent.get_navigation_map()
		navigation_ready = NavigationServer3D.map_get_iteration_id(map)>0 and NavigationServer3D.map_get_closest_point_owner(map,active.position).is_valid()
		if !navigation_ready:
			return
	if formation_timer <= 0:
		formation_timer = 0.45
		if formation_origin.distance_to(active.position)>1.1:
			formation_origin = active.position
			formation_basis = active.basis
		Spacing.follow(squad,active,formation_basis)
	var shown := []
	for i in range(squad.size()):
		var member = squad[i]
		var label = target_labels[i]
		label.hide()
		if !member.alive or member.downed or member.order != member.Order.ATTACK:
			continue
		if !is_instance_valid(member.marked) or !member.marked.alive:
			end_attack(member)
			continue
		if member.marked in shown:
			continue
		shown.append(member.marked)
		var hit: Dictionary = active.trace(member.marked.eyes.global_position)
		if hit.get("collider") == member.marked:
			label.position = member.marked.position+Vector3.UP*2.2
			label.show()

func effect(muzzle: Marker3D, end: Vector3, impact: bool, ammo_type: String = "ballistic", effect_id: String = ""):
	var beam_tint := Color("ffc35e")
	if ammo_type == "energy":
		beam_tint = Color("71f3ff")
	var line := Tracer.new()
	add_child(line)
	line.setup(muzzle,end,beam_tint)
	if impact:
		var spark_size := 0.17 if effect_id == "disrupt" else 0.12
		var spark := S.box(self,end,Vector3.ONE*spark_size,Color("b8ffff") if effect_id == "disrupt" else Color("ffea92"),true)
		create_tween().tween_property(spark,"scale",Vector3.ZERO,0.15).finished.connect(spark.queue_free)
		if effect_id == "disrupt":
			for i in range(4):
				var angle := TAU*float(i)/4.0
				var offset := Vector3(cos(angle)*0.12,sin(angle)*0.12,0)
				var arc := S.box(self,end+offset,Vector3(0.025,0.025,0.18),Color("73efff"),true)
				arc.rotation = Vector3(angle*0.5,angle,angle*0.7)
				create_tween().tween_property(arc,"scale",Vector3(0.15,0.15,0.15),0.12).finished.connect(arc.queue_free)
	get_tree().create_timer(0.055).timeout.connect(line.queue_free)

func _smoke_combatants(faction := -1) -> Array:
	var result: Array = []
	for unit in units:
		if !unit.alive or unit.noncombatant or unit.faction == Factions.PLAYER or !Factions.is_combatant(unit.faction):
			continue
		if faction >= 0 and unit.faction != faction:
			continue
		result.append(unit)
	return result

func _smoke_find_combatant(faction := -1, bot_group := -1):
	for unit in _smoke_combatants(faction):
		if bot_group >= 0 and unit.bot.group != bot_group:
			continue
		return unit
	return null

func _smoke_find_noncombatant():
	for unit in units:
		if unit.noncombatant and unit.alive:
			return unit
	return null

func _smoke_mark_operator():
	for member in squad:
		if member.weapon != null and member.weapon.effect_id == "mark":
			return member
	return null

func _smoke_live_squad_member():
	for member in squad:
		if member.alive and !member.downed:
			return member
	return null

func _smoke_patroller(nav_map: RID):
	var selected = null
	var longest_route := -1.0
	for enemy in _smoke_combatants():
		if enemy.bot.patrol.is_empty():
			continue
		var target: Vector3 = enemy.bot._reachable_route_target(enemy,nav_map,enemy.bot.patrol[0])
		var path := NavigationServer3D.map_get_path(nav_map,enemy.global_position,target,true)
		if path.is_empty() or path[-1].distance_to(target)>=0.5:
			continue
		var length := 0.0
		for index in range(1,path.size()):
			length += path[index-1].distance_to(path[index])
		if length<=0.8:
			continue
		if length > longest_route:
			longest_route = length
			selected = enemy
	return selected

func _smoke_check_generated_layouts() -> void:
	var seeds := [17,57007,314159]
	for mission_index in range(Missions.all().size()):
		for seed in seeds:
			var test_arena = Arena.new()
			test_arena.configure(Missions.by_index(mission_index),seed)
			test_arena._ready()
			assert(test_arena.platforms.size()==2)
			assert(test_arena.enemy_spawns.size()==12)
			for spawn in test_arena.enemy_spawns:
				assert(test_arena._spawn_hidden_from_initial_squad(spawn))
			if test_arena.definition.objective_type == MissionDefinition.TYPE_ELIMINATE:
				assert(test_arena._spawn_hidden_from_initial_squad(test_arena.definition.objective_point))
			assert(test_arena.civilian_spawns.size()==2)
			assert(test_arena._critical_routes_connected())
			test_arena.free()

func _smoke_check_operation_variants() -> void:
	var definitions: Array = Missions.all()
	var expected_types := [MissionDefinition.TYPE_HOLD,MissionDefinition.TYPE_SABOTAGE,MissionDefinition.TYPE_RECOVER,MissionDefinition.TYPE_RESCUE,MissionDefinition.TYPE_ELIMINATE]
	assert(definitions.size()==expected_types.size())
	var previous_selection := Campaign.selected_mission_index
	for index in range(definitions.size()):
		Campaign.selected_mission_index = index
		assert(Campaign.current_definition().objective_type==expected_types[index])
	Campaign.selected_mission_index = previous_selection
	var previous_mission = mission
	var previous_finished: bool = finished
	var previous_paused: bool = paused
	var previous_mouse_mode := Input.mouse_mode
	var previous_position: Vector3 = active.position
	var previous_squad_positions: Array[Vector3] = []
	for member in squad:
		previous_squad_positions.append(member.position)
		member.position = mission.definition.exit_point
	var defender_faction: int = Factions.from_campaign_faction(mission.definition.target_faction)
	var commander = _smoke_find_combatant(defender_faction)
	assert(commander != null)
	var commander_was_alive: bool = commander.alive
	for definition in definitions:
		var test_operation = Operation.new(definition)
		add_child(test_operation)
		mission = test_operation
		active.position = definition.objective_point
		var initial_hud: Dictionary = hud.objective_presentation(active)
		var expected_initial: String = definition.objective_goal if definition.objective_type == MissionDefinition.TYPE_ELIMINATE else "[ E ]   "+definition.objective_verb
		assert(initial_hud["text"]==expected_initial)
		match definition.objective_type:
			MissionDefinition.TYPE_HOLD:
				test_operation.interact()
				assert(test_operation.phase==test_operation.Phase.DEFEND and test_operation.alarm)
				test_operation.tick(0.01)
				var hold_defend_hud: Dictionary = hud.objective_presentation(active)
				assert(str(hold_defend_hud["text"]).begins_with("УДЕРЖИВАТЬ ЗОНУ"))
				test_operation.progress = definition.objective_time
				test_operation.tick(0.01)
				assert(test_operation.phase==test_operation.Phase.EXTRACT)
			MissionDefinition.TYPE_SABOTAGE:
				test_operation.interact()
				assert(test_operation.phase==test_operation.Phase.DEFEND and test_operation.alarm)
				test_operation.tick(0.01)
				var sabotage_defend_hud: Dictionary = hud.objective_presentation(active)
				assert(str(sabotage_defend_hud["text"]).begins_with("ЗАКРЕПИТЬ ЗАРЯД"))
				test_operation.progress = definition.objective_time
				test_operation.tick(0.01)
				assert(test_operation.phase==test_operation.Phase.EXTRACT)
				assert(test_operation.detonation_left>0.0 and test_operation.detonation_left<definition.detonation_time)
			MissionDefinition.TYPE_RECOVER:
				test_operation.interact()
				assert(test_operation.objective_recovered and test_operation.phase==test_operation.Phase.EXTRACT and test_operation.alarm)
			MissionDefinition.TYPE_RESCUE:
				test_operation.spawn_rescue_target()
				var hostage = test_operation.rescue_target
				var hostage_start: Vector3 = hostage.position
				hostage.controller.tick(hostage,0.1)
				assert(hostage.position==hostage_start and hostage.controller.target==hostage_start)
				test_operation.interact()
				assert(test_operation.rescue_released and test_operation.phase==test_operation.Phase.EXTRACT)
				var escort_hud: Dictionary = hud.objective_presentation(active)
				assert(escort_hud["text"]=="СОПРОВОЖДАЙТЕ СВЯЗИСТА" and escort_hud["point"]==hostage.position)
				hostage.controller.tick(hostage,0.1)
				assert(hostage.controller.fleeing)
				units.erase(hostage)
				hostage.queue_free()
			MissionDefinition.TYPE_ELIMINATE:
				test_operation.register_objective_target(commander)
				var target_hud: Dictionary = hud.objective_presentation(active)
				assert(target_hud["point"]==commander.position and target_hud["text"]==definition.objective_goal)
				commander.alive = false
				test_operation.tick(0.01)
				assert(test_operation.phase==test_operation.Phase.EXTRACT and test_operation.alarm)
				var eliminate_extraction_hud: Dictionary = hud.objective_presentation(active)
				assert(eliminate_extraction_hud["text"]=="ЭВАКУАЦИЯ ПОСЛЕ УСТРАНЕНИЯ")
				commander.alive = commander_was_alive
		if definition.objective_type == MissionDefinition.TYPE_HOLD:
			var hold_extraction_hud: Dictionary = hud.objective_presentation(active)
			assert(hold_extraction_hud["text"]=="ЭВАКУАЦИЯ")
		elif definition.objective_type == MissionDefinition.TYPE_RECOVER:
			var recover_extraction_hud: Dictionary = hud.objective_presentation(active)
			assert(recover_extraction_hud["text"]=="ЭВАКУАЦИЯ С НОСИТЕЛЕМ")
		elif definition.objective_type == MissionDefinition.TYPE_SABOTAGE:
			var sabotage_extraction_hud: Dictionary = hud.objective_presentation(active)
			assert(str(sabotage_extraction_hud["text"]).begins_with("ЭВАКУАЦИЯ  ·  ВЗРЫВ ЧЕРЕЗ "))
		for marker_label in [test_operation.objective_marker,test_operation.exit_marker,test_operation.panel_marker,test_operation.intel_marker]:
			marker_label.queue_free()
		test_operation.queue_free()
	mission = previous_mission
	active.position = previous_position
	for index in range(squad.size()):
		squad[index].position = previous_squad_positions[index]
	commander.alive = commander_was_alive
	finished = previous_finished
	paused = previous_paused
	Input.mouse_mode = previous_mouse_mode

func smoke_test():
	while !navigation_ready:
		await get_tree().physics_frame
	_smoke_check_generated_layouts()
	_smoke_check_operation_variants()
	assert(arena.platforms.size() == 2)
	assert(arena.ground_route_exists(mission.definition.exit_point,mission.definition.objective_point))
	var nav_map: RID = active.agent.get_navigation_map()
	var defender_faction: int = Factions.from_campaign_faction(mission.definition.target_faction)
	var defender = _smoke_find_combatant(defender_faction)
	assert(defender != null)
	for spawn in arena.enemy_spawns:
		var spawn_path := NavigationServer3D.map_get_path(nav_map,active.global_position,spawn,true)
		assert(!spawn_path.is_empty() and spawn_path[-1].distance_to(spawn)<0.5)
	for spawn in arena.civilian_spawns:
		var civilian_path := NavigationServer3D.map_get_path(nav_map,active.global_position,spawn,true)
		assert(!civilian_path.is_empty() and civilian_path[-1].distance_to(spawn)<0.5)
	var objective_path := NavigationServer3D.map_get_path(nav_map,active.global_position,mission.definition.objective_point,true)
	var exit_path := NavigationServer3D.map_get_path(nav_map,active.global_position,mission.definition.exit_point,true)
	assert(!objective_path.is_empty() and objective_path[-1].distance_to(mission.definition.objective_point)<0.5)
	assert(!exit_path.is_empty() and exit_path[-1].distance_to(mission.definition.exit_point)<0.5)
	if mission.definition.panel_enabled:
		var panel_path := NavigationServer3D.map_get_path(nav_map,active.global_position,mission.definition.panel_point,true)
		assert(!panel_path.is_empty() and panel_path[-1].distance_to(mission.definition.panel_point)<0.5)
	var intel_path := NavigationServer3D.map_get_path(nav_map,active.global_position,mission.definition.intel_point,true)
	assert(!intel_path.is_empty() and intel_path[-1].distance_to(mission.definition.intel_point)<0.5)
	for platform in arena.platforms:
		var deck_point: Vector3 = platform["top_point"]
		var deck_path := NavigationServer3D.map_get_path(nav_map,active.global_position,deck_point,true)
		var return_path := NavigationServer3D.map_get_path(nav_map,deck_point,active.global_position,true)
		assert(!deck_path.is_empty() and deck_path[-1].distance_to(deck_point)<0.5)
		assert(!return_path.is_empty() and return_path[-1].distance_to(active.global_position)<0.5)
		var includes_upper_level := false
		for path_point in deck_path:
			if path_point.y>0.5:
				includes_upper_level = true
				break
		assert(includes_upper_level)
		var bot_target: Vector3 = defender.bot._reachable_route_target(defender,nav_map,deck_point)
		var bot_path := NavigationServer3D.map_get_path(nav_map,defender.global_position,bot_target,true)
		assert(!bot_path.is_empty() and bot_path[-1].distance_to(bot_target)<0.5)
	assert(enemies == BASE_ENEMIES)
	assert(defender.faction == defender_faction)
	for action_name in ["move_forward", "fire", "aim", "pause", "orders", "switch_1", "switch_4", "retreat"]:
		assert(InputMap.has_action(action_name) and not InputMap.action_get_events(action_name).is_empty())
	for enemy in _smoke_combatants():
		assert(enemy.bot.visible_target(enemy)==null)
	assert(!mission.alarm and !mission.local)
	var first = active
	for u in squad:
		select_unit(u)
		assert(active == u and u.controller == driver,"Unable to possess %s for camera smoke: alive=%s downed=%s finished=%s paused=%s" % [u.callsign,str(u.alive),str(u.downed),str(finished),str(paused)])
		for zoom in [false,true]:
			u.aiming = zoom
			u.camera.fov = u.weapon.zoom_fov if zoom else 78.0
			u.model.position = Vector3(0,-0.17,-0.44) if zoom else Vector3(0.26,-0.23,-0.5)
			var center: Vector3 = u.sight_direction()
			var start: Vector3 = u.sight_origin()
			assert(center.angle_to(-u.camera.global_basis.z)<0.001)
			assert(u.camera.unproject_position(start+center*10).distance_to(hud.size/2)<0.1)
			var cone := deg_to_rad(u.spread_degrees())
			var index := get_child_count()
			var fired: bool = u.fire()
			assert(fired)
			var line = get_child(index)
			assert(line.muzzle == u.muzzle())
			assert((line.global_transform*Vector3(0,0,0.5)).distance_to(u.muzzle().global_position)<0.001)
			assert((line.global_transform*Vector3(0,0,-0.5)).distance_to(line.endpoint)<0.001)
			var shot_angle := center.angle_to((line.endpoint-start).normalized())
			assert(shot_angle<=cone+0.001,"Shot spread exceeded cone: angle=%f cone=%f unit=%s zoom=%s start=%s center=%s endpoint=%s active=%s human=%s" % [shot_angle,cone,u.callsign,str(zoom),str(start),str(center),str(line.endpoint),str(active==u),str(u.controller==driver)])
			u.cooldown = 0
			u.eyes.rotation.x = 0
	select_unit(first)
	choose_group(false)
	assert(recipients.size()==3 and first not in recipients)
	choose_group(true)
	issue(first.Order.MOVE,Vector3(0,0,18))
	var places := []
	for u in squad:
		assert(Spacing.available(u.destination,places))
		places.append(u.destination)
	issue(first.Order.HOLD)
	places.clear()
	var hold_destinations: Dictionary = {}
	for u in squad:
		assert(Spacing.available(u.destination,places))
		places.append(u.destination)
		hold_destinations[u] = u.destination
	for u in squad:
		select_unit(u)
		assert(active.order == first.Order.HOLD and active.destination == hold_destinations[u])
	var expected_orders: Dictionary = {}
	var move_order_unit = null
	for i in range(squad.size()):
		var member = squad[i]
		recipients.assign([member])
		issue(i,Vector3(0,0,18),defender if i==3 else null)
		expected_orders[member] = i
		if i == member.Order.MOVE:
			move_order_unit = member
	for member in squad:
		assert(member.order == expected_orders[member])
	assert(move_order_unit != null and move_order_unit.destination.distance_to(Vector3(0,0,18))<0.01)
	choose_group(true)
	issue(first.Order.HOLD)
	var guard = null
	for member in squad:
		if member != first and member.order == member.Order.HOLD:
			guard = member
			break
	assert(guard != null)
	# Simulate lost contact while leaving paths, environment and movement active.
	for unit in units:
		unit.collision_layer = 0
		if unit.faction != Factions.PLAYER and Factions.is_combatant(unit.faction):
			unit.bot.reset()
			unit.bot.patrol_index = 0
	guard.position += Vector3(0,0,guard.hold_radius+1.0)
	guard.bot.state = guard.bot.State.ENGAGE
	guard.bot.memory = 0.1
	guard.bot.last_seen = guard.position + Vector3.FORWARD*5
	var patrol_test = _smoke_patroller(nav_map)
	assert(patrol_test != null)
	var patrol_start: Vector3 = patrol_test.position
	var hold_return_tolerance: float = maxf(0.6,guard.agent.target_desired_distance*2.0)
	assert(guard.order == guard.Order.HOLD)
	assert(guard.position.distance_to(guard.destination)>guard.hold_radius)
	for i in range(90):
		await get_tree().physics_frame
	for unit in units:
		unit.collision_layer = 2
	assert(guard.position.distance_to(guard.destination)<hold_return_tolerance)
	assert(patrol_test.bot.state == patrol_test.bot.State.PATROL)
	assert(patrol_test.position.distance_to(patrol_start)>0.6)
	print("SMOKE OK / 8 camera shots, orders, spacing, guard return, patrol")
	# Heat weapons: crossing 100 locks fire until cooled.
	var heat_test_unit = null
	for member in squad:
		if member.weapon != null and member.weapon.heat_per_shot > 0:
			heat_test_unit = member
			break
	if heat_test_unit != null:
		heat_test_unit.heat = 99.0
		heat_test_unit.cooldown = 0
		heat_test_unit.reload_left = 0
		assert(heat_test_unit.fire())
		assert(heat_test_unit.overheated)
		heat_test_unit.cooldown = 0
		assert(!heat_test_unit.fire())
		heat_test_unit.overheated = false
		heat_test_unit.heat = 0
	# Real pause: fighters, AI and mission freeze until resumed.
	set_paused(true)
	var frozen: Vector3 = active.position
	for i in range(6):
		await get_tree().physics_frame
	assert(paused and active.position == frozen)
	set_paused(false)
	assert(!paused)
	issue(first.Order.FOLLOW)
	first.hp = 73
	first.ammo -= 2
	first.reload_weapon()
	var before := [first.position,first.hp,first.weapon,first.ammo,first.reserve,first.reload_left]
	for member in squad:
		if member == first:
			continue
		select_unit(member)
		assert(active == member and active.camera.current and active.controller == driver)
		assert(first.controller == first.bot and active.camera.current)
	select_unit(first)
	assert(active == first and active.controller == driver and active.camera.current)
	assert(before == [first.position,first.hp,first.weapon,first.ammo,first.reserve,first.reload_left])
	first.take_damage(100)
	select_unit(first)
	assert(active != first and active in squad and active.alive and !active.downed and !finished)
	# Downed: cannot be possessed; a teammate stabilizes; a second fall without help bleeds out.
	assert(first.downed and first.alive)
	var stabilizer = active
	select_unit(first)
	assert(active == stabilizer)
	stabilizer.position = first.position + Vector3(1,0,0)
	first.tick_downed(3.5)
	assert(!first.downed and first.alive and first.hp > 0)
	first.take_damage(1000)
	assert(first.downed)
	stabilizer.position = first.position + Vector3(3,0,0)
	first.bleed_out = 0.01
	first.tick_downed(0.02)
	assert(!first.alive and !first.downed)
	for i in range(8):
		await get_tree().physics_frame
	var navigation_survivor = null
	for member in squad:
		if member.alive:
			navigation_survivor = member
			break
	assert(navigation_survivor != null and navigation_survivor.agent.is_target_reachable())
	var window := get_window()
	var original := window.content_scale_size
	assert(window.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	assert(window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	for requested in [Vector2i(1024,768),Vector2i(1600,720)]:
		window.size = requested
		await get_tree().process_frame
		if window.size != requested:
			# The dummy display can ignore native resize requests.
			window.content_scale_size = requested
			await get_tree().process_frame
		var viewport_size := window.get_visible_rect().size
		print("RESIZE requested=", requested, " native=",window.size," viewport=",viewport_size," HUD=",hud.size)
		assert(hud.size.distance_to(viewport_size) < 1.5)
		if window.size == requested:
			assert(absf(hud.size.aspect()-Vector2(requested).aspect()) < 0.01)
	window.content_scale_size = original
	print("SMOKE OK / rapid possession, inventory, death, navigation, HUD")
	defender = _smoke_find_combatant(defender_faction,0)
	var quiet_enemy = null
	assert(defender != null)
	for enemy in _smoke_combatants(defender_faction):
		enemy.bot.reset()
		enemy.position = mission.exit_point
		if quiet_enemy == null and enemy != defender and enemy.bot.group == defender.bot.group:
			quiet_enemy = enemy
	assert(quiet_enemy != null)
	# Mission points are protected from generated cover: these are stable test locations.
	assert(arena._cell_is_clear(floori(mission.panel_point.x),floori(mission.panel_point.z)))
	assert(arena._cell_is_clear(floori(mission.objective_point.x),floori(mission.objective_point.z)))
	assert(arena._cell_is_clear(floori(mission.exit_point.x),floori(mission.exit_point.z)))
	active.position = mission.panel_point
	defender.position = mission.objective_point
	mission.noise(active)
	assert(defender.bot.memory>0 and quiet_enemy.bot.memory<=0)
	mission.report(defender,active.position)
	assert(!mission.alarm and mission.runner == defender and quiet_enemy.bot.memory<=0)
	defender.position = mission.panel_point
	mission.tick(2.1)
	assert(mission.alarm)
	# A direct hit alerts the victim even if the shooter was never seen.
	defender.bot.reset()
	active.position = mission.exit_point
	defender.take_damage(1,active)
	assert(defender.bot.recognition>=1 and defender.bot.memory>0)
	# Sensor mark (Вектор): marked target is priority for allies at extended range.
	var mark_operator = _smoke_mark_operator()
	var sensor_operator = _smoke_live_squad_member()
	assert(mark_operator != null and sensor_operator != null)
	var saved_collision_layers: Dictionary = {}
	var was_paused: bool = paused
	paused = true
	for unit in units:
		saved_collision_layers[unit] = unit.collision_layer
		if unit != sensor_operator and unit != defender:
			unit.collision_layer = 0
	defender.position = Vector3(0,0,-1)
	sensor_operator.position = Vector3(0,0,2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	defender.sensor_mark_until = elapsed + 6.0
	var sensor_hit: Dictionary = sensor_operator.trace(defender.eyes.global_position)
	var marked_target = sensor_operator.bot.visible_target(sensor_operator)
	assert(marked_target == defender,"Sensor mark visibility failed: distance=%f target_alive=%s downed=%s hostile=%s layer=%d mark_until=%f elapsed=%f hit=%s" % [sensor_operator.global_position.distance_to(defender.global_position),str(defender.alive),str(defender.downed),str(sensor_operator.is_hostile_to(defender)),defender.collision_layer,defender.sensor_mark_until,elapsed,str(sensor_hit.get("collider"))])
	defender.sensor_mark_until = -1.0
	assert(drone != null)
	drone.global_position = defender.position + Vector3(0,4,0)
	drone.scan()
	assert(defender.sensor_mark_until > elapsed)
	defender.sensor_mark_until = -1.0
	for unit in units:
		unit.collision_layer = saved_collision_layers[unit]
	paused = was_paused
	for enemy in _smoke_combatants():
		enemy.take_damage(999)
	assert(enemies==0 and !finished)
	mission.alarm = false
	for member in squad:
		member.position = mission.exit_point
	active.position = mission.exit_point
	assert(mission.can_retreat())
	active.position = mission.objective_point
	mission.interact()
	assert(mission.alarm and mission.phase==mission.Phase.DEFEND)
	mission.tick(10)
	active.position = mission.exit_point
	mission.tick(30)
	assert(mission.progress==10)
	for member in squad:
		member.position = mission.objective_point
	active.position = mission.objective_point
	mission.tick(20)
	assert(mission.phase==mission.Phase.EXTRACT and !finished)
	active.position = mission.exit_point
	mission.tick(0.1)
	assert(finished and mission.won)
	# Campaign result: dead stay dead, a replacement is recruited, reward is paid.
	finalize_result()
	assert(result_recorded and mission_result != null and mission_result.is_victory())
	assert("vega" in mission_result.squad_lost)
	var vega = Campaign.profile_by_id("vega")
	assert(vega != null and vega.status == Profile.STATUS_DEAD)
	assert(Campaign.deployable().size() >= 4)
	assert(Campaign.mission_index == 1)
	assert("Вега" in result_summary)
	Campaign.selected_mission_index = 0
	assert(Campaign.battle_mission_index() == 0)
	Campaign.selected_mission_index = -1
	assert(Campaign.battle_mission_index() == 1)
	var next_def: RefCounted = Campaign.current_definition()
	assert(next_def.mission_id == "sabotage12" and next_def.objective_point == Vector3(0,0,-17))
	# Faction matrix: civilians are nobody's target and take no damage.
	var civ = _smoke_find_noncombatant()
	assert(civ != null)
	assert(civ.noncombatant and !civ.is_hostile_to(active) and !active.is_hostile_to(civ))
	assert(Factions.hostile(Factions.HEIR, Factions.ENEMY) and Factions.hostile(Factions.HEIR, Factions.COLLECTIVE) and Factions.hostile(Factions.HEIR, Factions.PLAYER))
	assert(Factions.hostile(Factions.COLLECTIVE, Factions.ENEMY) and !Factions.hostile(Factions.COLLECTIVE, Factions.COLLECTIVE))
	assert(Factions.from_campaign_faction(WorldMap.IND) == Factions.ENEMY)
	assert(Factions.from_campaign_faction(WorldMap.COLLECTIVE) == Factions.COLLECTIVE)
	assert(Factions.from_campaign_faction(WorldMap.HEIR) == Factions.HEIR)
	assert(civ.bot.visible_target(civ) == null)
	civ.take_damage(999,active)
	assert(civ.alive)
	var sim_map = WorldMap.new()
	assert(sim_map.territories.size() == 12)
	var sim_captures := 0
	for w in range(12):
		sim_captures += sim_map.tick_week().size()
	assert(sim_captures > 0 and sim_map.week == 12)
	assert(Campaign.world_map.week >= 1)
	var op_map = WorldMap.new()
	var target_before: int = op_map.strength_of(5)
	op_map.apply_operation(5, MissionResult.OUTCOME_VICTORY)
	assert(op_map.controller_of(5) == 0 and op_map.strength_of(5) > target_before)
	assert(not op_map.contracts().is_empty())
	var contract_map = WorldMap.new()
	var open_offers: Array = contract_map.contracts(0)
	assert(open_offers.size() == 3)
	var offered_contractors: Dictionary = {}
	for offer in open_offers:
		assert(int(offer["operation_index"]) == 0)
		assert(int(offer["target_faction"]) != int(offer["contractor_faction"]))
		assert(int(offer["contract_reward"]) == WorldMap.contract_reward_for_strength(int(offer["target_strength"])))
		offered_contractors[int(offer["contractor_faction"])] = true
	assert(offered_contractors.has(WorldMap.IND) and offered_contractors.has(WorldMap.COLLECTIVE) and offered_contractors.has(WorldMap.HEIR))
	var advanced_offers: Array = contract_map.contracts(4)
	var has_new_operation := false
	for offer in advanced_offers:
		if int(offer["operation_index"])>=2:
			has_new_operation = true
	assert(has_new_operation)
	var previous_map = Campaign.world_map
	Campaign.world_map = contract_map
	var selected_offer: Dictionary = open_offers[0]
	Campaign.selected_contract_territory = int(selected_offer["territory_id"])
	Campaign.selected_contractor_faction = int(selected_offer["contractor_faction"])
	Campaign.selected_mission_index = int(selected_offer["operation_index"])
	var contract_definition: RefCounted = Campaign.current_definition()
	assert(contract_definition.territory_id == int(selected_offer["territory_id"]))
	assert(contract_definition.contractor_faction == int(selected_offer["contractor_faction"]))
	assert(contract_definition.target_faction == int(selected_offer["target_faction"]))
	assert(contract_definition.contract_reward == int(selected_offer["contract_reward"]))
	Campaign.selected_contract_territory = -1
	Campaign.selected_contractor_faction = -1
	Campaign.selected_mission_index = -1
	Campaign.world_map = previous_map
	assert(Campaign.world_map.controller_of(5) == 0)
	var patient: Resource = Campaign.roster[1]
	patient.status = Profile.STATUS_WOUNDED
	Campaign.credits = 1000
	assert(Campaign.buy_heal(patient.stable_id))
	assert(patient.status == Profile.STATUS_FIT and Campaign.credits == 850)
	Campaign.credits = 1000
	var roster_before: int = Campaign.roster.size()
	assert(Campaign.buy_recruit())
	assert(Campaign.roster.size() == roster_before + 1 and Campaign.credits == 700)
	var stim_user = active
	assert(stim_user != null and stim_user.alive and !stim_user.downed)
	stim_user.hp = 40
	stim_user.stim_charges = 1
	assert(stim_user.use_stim() and stim_user.hp == 75 and stim_user.stim_charges == 0)
	assert(!stim_user.use_stim())
	var payout_test = MissionResult.new()
	payout_test.outcome = MissionResult.OUTCOME_RETREAT
	payout_test.contractor_faction = WorldMap.IND
	payout_test.target_faction = WorldMap.HEIR
	payout_test.contract_reward = 240
	var credits_before_contract := Campaign.credits
	var retreat_pay: int = Campaign.record_result(payout_test)
	assert(payout_test.contract_paid > 0 and payout_test.contract_paid < payout_test.contract_reward)
	assert(Campaign.credits == credits_before_contract + retreat_pay)
	var defeat_test = MissionResult.new()
	defeat_test.outcome = MissionResult.OUTCOME_DEFEAT
	defeat_test.contractor_faction = WorldMap.IND
	defeat_test.target_faction = WorldMap.HEIR
	defeat_test.contract_reward = 240
	assert(Campaign.record_result(defeat_test) == 0 and defeat_test.contract_paid == 0)
	print("SMOKE OK / detection, noise, local report, alarm panel, hold, extraction, campaign result, civilians, world map, contracts and payouts, shop, drone, stim")
	get_tree().quit()
