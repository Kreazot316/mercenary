extends Control

const B = preload("res://combat/balance.gd")
const MissionDefinition = preload("res://world/mission_definition.gd")
const MINT = Color("57f5d6")
const RED = Color("ff715b")
const INK = Color("081622e8")
const MUTED = Color("9ab2c3")
@onready var game := get_parent()
var font := ThemeDB.fallback_font

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_dt):
	queue_redraw()

func label_at(x,y,value,px := 16,tint := Color.WHITE):
	draw_string(font,Vector2(x,y),str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func center(y,value,px := 18,tint := Color.WHITE):
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	label_at((size.x-width)/2,y,value,px,tint)

func panel(x,y,w,h,tint := INK):
	draw_rect(Rect2(x,y,w,h),tint)

func _draw():
	var u = game.active
	var c := size/2
	var bottom := size.y-26
	if game.handoff > 1.4:
		panel(0,0,size.x,size.y,Color(0.01,0.04,0.07,0.78*(game.handoff-1.4)/0.2))
	if u.hurt>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.12,0.07,u.hurt*0.7))
	panel(26,24,248,39)
	label_at(40,50,game.mission.title,17,MINT)
	var hostile_count := 0
	for unit in game.units:
		if unit.alive and u.is_hostile_to(unit):
			hostile_count += 1
	panel(size.x-202,24,176,39)
	label_at(size.x-185,50,"ПРОТИВНИКИ   %02d" % hostile_count,16,RED)
	for i in range(game.squad.size()):
		var member = game.squad[i]
		var y := 72+62*i
		var hue: Color = member.accent if member.alive else RED
		panel(26,y,248,57)
		if member == u:
			panel(26,y,5,57,hue)
			panel(31,y,243,57,Color(hue,0.09+0.28*game.handoff/1.6))
		label_at(40,y+21,"%d   %s" % [i+1,member.callsign],16,hue)
		label_at(252-font.get_string_size(str(member.hp),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x,y+21,member.hp,15,hue)
		label_at(40,y+40,member.role,13,MUTED)
		var status: String = ["Следует","Держит","К точке","Атака"][member.order]
		if member == u:
			label_at(157,y+21,"ВЫ",12,hue)
		label_at(178,y+40,"БЕЗ СОЗНАНИЯ" if member.downed else (status if member.alive else "ПОГИБ"),13,hue)
		panel(40,y+48,220,4,Color("374860"))
		panel(40,y+48,220.0*member.hp/member.max_hp,4,hue)
	if game.speech_time > 0:
		var speech_y: int = 72 + 62 * game.squad.size() + 11
		panel(26,speech_y,296,55)
		label_at(40,speech_y+21,game.speaker.callsign,14,game.speaker.accent)
		label_at(40,speech_y+43,game.speech,14)
	if game.handoff > 0 and !game.finished:
		panel(c.x-205,24,410,62)
		center(49,u.callsign+"   /   "+u.role,19,u.accent)
		center(72,u.weapon.title,15)
		var local: Vector3 = u.to_local(game.origin)
		var dir := Vector2(local.x,local.z).normalized()
		if dir.length_squared()>0.1:
			var tip := c+dir*72
			for side in [-1,1]:
				draw_line(tip,tip-dir*10+dir.orthogonal()*6*side,u.accent,3,true)
	if !game.finished:
		objective(u,c)
	panel(26,bottom-82,285,82)
	label_at(41,bottom-44,"+ %03d" % u.hp,30,RED if u.hp<=u.max_hp*0.3 else MINT)
	label_at(148,bottom-47,u.callsign,20)
	label_at(42,bottom-15,"Q   /   Приказ бойца · "+u.ORDERS[u.order]+("   ·   G / Стимулятор x%d" % u.stim_charges if u.stim_charges > 0 else ""),15,MUTED)
	panel(size.x-296,bottom-82,270,82)
	label_at(size.x-279,bottom-49,u.weapon.title,18,MINT)
	if u.weapon != null and u.weapon.effect_id == "disrupt":
		label_at(size.x-279,bottom-30,"ЭМП  /  СБОЙ ОРУЖИЯ",11,Color("8fffe9"))
	label_at(size.x-279,bottom-14,"%02d  /  %03d" % [u.ammo,u.reserve],26)
	if u.weapon != null and u.weapon.heat_per_shot > 0:
		panel(size.x-279,bottom-76,180,4,Color("374860"))
		panel(size.x-279,bottom-76,180.0*u.heat/100.0,4,RED if u.overheated else Color("ffac40"))
	if u.reload_left>0:
		center(c.y+78,"Перезарядка   %.1f" % u.reload_left,17)
	elif u.overheated:
		center(c.y+78,"Оружие перегрето",17,RED)
	elif u.ammo == 0:
		center(c.y+78,"R   /   Перезарядить" if u.reserve else "Нет патронов",17,RED)
	for i in range(4):
		var direction := Vector2.RIGHT.rotated(PI*i/2)
		var radius: float = c.y*tan(deg_to_rad(u.spread_degrees()))/tan(deg_to_rad(u.camera.fov/2))
		var gap := clampf(2.5+radius,4,65)
		draw_line(c+direction*gap,c+direction*(gap+7),INK,4)
		draw_line(c+direction*gap,c+direction*(gap+7),Color.WHITE,2)
		if u.confirm>0:
			direction = direction.rotated(PI/4)
			draw_line(c+direction*10,c+direction*17,RED,3)
	# Сенсорные метки «Вектора»: ромб над видимой помеченной целью.
	for foe in game.units:
		if !foe.alive or !u.is_hostile_to(foe) or foe.sensor_mark_until <= game.elapsed:
			continue
		var eye_pos: Vector3 = foe.eyes.global_position
		if !u.camera.is_position_in_frustum(eye_pos):
			continue
		if u.trace(eye_pos).get("collider") != foe:
			continue
		var screen_pos: Vector2 = u.camera.unproject_position(eye_pos + Vector3.UP * 0.45)
		if screen_pos.x < 0 or screen_pos.x > size.x or screen_pos.y < 0 or screen_pos.y > size.y:
			continue
		for side in [-1, 1]:
			draw_line(screen_pos + Vector2(0, -11), screen_pos + Vector2(8 * side, 0), RED, 2, true)
			draw_line(screen_pos + Vector2(8 * side, 0), screen_pos + Vector2(0, 11), RED, 2, true)
	if game.finished:
		panel(0,0,size.x,size.y,INK)
		center(c.y-42,game.mission.title,18,MUTED)
		var headline := "ПОБЕДА" if game.mission.won else ("ОТСТУПЛЕНИЕ" if game.retreated else "ОТРЯД ПОГИБ")
		center(c.y+18,headline,46,MINT if game.mission.won else RED)
		if game.result_summary != "":
			center(c.y+52,game.result_summary,16,MUTED)
		center(c.y+82,"Enter   /   Следующая операция")
	elif game.paused:
		center(c.y-62,"ПАУЗА",28,MINT)
		center(c.y-30,"Esc    /     ЛКМ   —   продолжить",18)
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		center(c.y-62,"ЛКМ   /   Вернуться в бой",22)
	elif game.menu:
		panel(c.x-305,c.y-173,610,346)
		center(c.y-133,"ПРИКАЗ   /   ВЫБРАНО %d" % game.recipients.size(),20,MINT)
		label_at(c.x-280,c.y-96,"ПОЛУЧАТЕЛИ",14,MUTED)
		label_at(c.x+12,c.y-96,"КОМАНДА",14,MUTED)
		for i in range(game.squad.size()):
			var member = game.squad[i]
			var y := c.y-57+i*39
			var selected: bool = member in game.recipients
			if selected:
				panel(c.x-287,y-23,264,32,Color(member.accent,0.16))
			var check := "[+]" if selected else "[  ]"
			var suffix := " · ВЫ" if member == u else ""
			if !member.alive:
				suffix = " · ПОГИБ"
			elif member.downed:
				suffix = " · ЛЕЖИТ"
			label_at(c.x-280,y,"%s  Shift+%d   %s%s" % [check,i+1,member.callsign,suffix],16,member.accent if selected else MUTED)
		for i in range(4):
			var y := c.y-57+i*39
			label_at(c.x+12,y,"%d    %s" % [i+1,["Следовать за мной","Удерживать позицию","Перейти к точке","Атаковать противника"][i]],17,Color.WHITE if !game.recipients.is_empty() else MUTED)
		label_at(c.x-280,c.y+106,"0    Весь отряд",17,MINT)
		center(c.y+146,"Выберите получателей" if game.recipients.is_empty() else "Q   /   Закрыть",15,MUTED)
	elif game.pending >= 0:
		center(c.y-55,"ЛКМ   /   " + ("Укажите точку на полу" if game.pending==2 else "Укажите противника")+"     Q   /   Отмена")
	if game.notice_time>0 and !game.finished:
		center(113,game.notice,18,MINT)

func objective_presentation(u: Node3D) -> Dictionary:
	var m = game.mission
	var mission_type: String = m.definition.objective_type
	var to_exit: bool = m.phase==m.Phase.EXTRACT
	var point: Vector3 = m.exit_point
	var text := "ЭВАКУАЦИЯ"
	if !to_exit:
		point = m.objective_point
		text = m.definition.objective_goal
		if mission_type == MissionDefinition.TYPE_ELIMINATE and m.objective_target != null and m.objective_target.alive:
			point = m.objective_target.position
	else:
		match mission_type:
			MissionDefinition.TYPE_SABOTAGE:
				text = "ЭВАКУАЦИЯ  ·  ВЗРЫВ ЧЕРЕЗ %02d с" % ceili(m.detonation_left)
			MissionDefinition.TYPE_RECOVER:
				text = "ЭВАКУАЦИЯ С НОСИТЕЛЕМ"
			MissionDefinition.TYPE_RESCUE:
				if m.rescue_target != null and m.rescue_target.position.distance_to(m.exit_point)>B.EXIT_RADIUS:
					point = m.rescue_target.position
					text = "СОПРОВОЖДАЙТЕ СВЯЗИСТА"
				else:
					text = "ЭВАКУАЦИЯ СВЯЗИСТА"
			MissionDefinition.TYPE_ELIMINATE:
				text = "ЭВАКУАЦИЯ ПОСЛЕ УСТРАНЕНИЯ"
	if m.phase==m.Phase.DEFEND:
		if mission_type == MissionDefinition.TYPE_SABOTAGE:
			text = ("ЗАКРЕПИТЬ ЗАРЯД" if m.defended else "ВЕРНУТЬСЯ К ЗАРЯДУ")+"   %02d с" % ceili(m.definition.objective_time-m.progress)
		else:
			text = ("УДЕРЖИВАТЬ ЗОНУ" if m.defended else "ВЕРНУТЬСЯ В ЗОНУ")+"   %02d с" % ceili(m.definition.objective_time-m.progress)
	var distance: float = point.distance_to(u.position)
	if !to_exit and m.phase==m.Phase.APPROACH and mission_type != MissionDefinition.TYPE_ELIMINATE and distance<=B.USE_RADIUS:
		text = "[ E ]   " + m.definition.objective_verb
	return {"point": point, "text": text, "distance": distance}

func objective(u, c: Vector2):
	var m = game.mission
	var presentation := objective_presentation(u)
	var point: Vector3 = presentation["point"]
	var text: String = presentation["text"]
	var distance: float = point.distance_to(u.position)
	var x := size.x-382
	panel(x,73,356,106)
	label_at(x+15,101,text,18,MINT)
	label_at(x+15,128,"До цели   %.1f м" % distance,16)
	var status := "ОБЩАЯ ТРЕВОГА" if m.alarm else ("ЛОКАЛЬНАЯ ТРЕВОГА" if m.local or m.runner else "ТИХО")
	label_at(x+15,155,status,15,RED if m.alarm else MUTED)
	label_at(x+262,155,"%d кр." % Campaign.credits,15,MINT)
	if m.phase==m.Phase.DEFEND and m.definition.objective_time>0.0:
		panel(x,174,356*m.progress/m.definition.objective_time,5,MINT)
	var intel_line := "ДАННЫЕ ИЗВЛЕЧЕНЫ  ·  +%d кр." % m.definition.intel_reward
	if !m.intel_recovered:
		var intel_distance: float = u.position.distance_to(m.definition.intel_point)
		if intel_distance <= B.USE_RADIUS:
			intel_line = "[ E ] ИЗЪЯТЬ ДАННЫЕ  ·  +%d кр." % m.definition.intel_reward
		else:
			intel_line = "ДАННЫЕ  ·  %.0f м  ·  +%d кр." % [intel_distance,m.definition.intel_reward]
	panel(x,184,356,32,Color("081622e8"))
	label_at(x+15,205,intel_line,14,Color("8fffe9"))
	if m.runner:
		panel(x,224,356,40)
		label_at(x+15,250,"Остановите вызов подкрепления",17,RED)
		panel(x,260,356*m.panel_time/B.PANEL_TIME,4,RED)
	if m.detection>0 and !game.menu:
		panel(c.x-75,c.y-107,150,6,INK)
		panel(c.x-75,c.y-107,150*m.detection,6,RED if m.detection>=1 else Color("ffc352"))
		center(c.y-117,"Обнаружен" if m.detection>=1 else "Вас замечают",16)
	if distance>2.4:
		var relative: Vector3 = u.to_local(point)
		var heading := Vector2(relative.x,relative.z).normalized()
		var tip := Vector2(x+318,128)+heading*15
		for side in [-1,1]:
			draw_line(tip,tip-heading*14+heading.orthogonal()*side*8,MINT,3,true)
