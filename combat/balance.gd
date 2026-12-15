extends RefCounted

# Perception, in metres, degrees and seconds.
const SIGHT := 17.0
const FOV := 112.0
const RECOGNITION := 0.78
const RADIO := 10.0
const HEARING := 11.0
const MEMORY := 7.0
const ALLY_SIGHT := 13.0
# Союзники тоже смотрят сектором (шире вражеского) и замечают не мгновенно.
const ALLY_FOV := 160.0
const ALLY_RECOGNITION := 0.30
# При общей тревоге враги распознают быстрее обычного патруля.
const ALARM_RECOGNITION := 0.35
# Как часто бот реально сканирует видимость (в остальных кадрах — кэш).
const SCAN_INTERVAL := 0.12
const REACTION := 0.43
const ALLY_REACTION := 0.72
const ENEMY_ERROR := 1.65
const ALLY_ERROR := 1.5
const DISTANCE_ERROR := 0.065
const MOVE_ERROR := 0.7
const SNIPER_FACTOR := 0.45
const BURST := 3
const HEAVY_BURST := 5
const PAUSE := 0.86
const HEAVY_PAUSE := 1.05
const TERMINAL_TIME := 30.0
const USE_RADIUS := 2.4
const DEFENSE_RADIUS := 5.0
const EXIT_RADIUS := 2.8
const PANEL_TIME := 2.0
# Дрон-разведчик Эхо: радиус подсветки, длительность метки, период сканирования.
const DRONE_SIGHT := 20.0
const DRONE_MARK_TIME := 3.0
const DRONE_SCAN := 0.4
# Машины Наследников в саботаже: медленные, бронированные, бьют точно.
const HEIR_HP := 160
const HEIR_SPEED := 3.8
# Без сознания: таймер кровопотери и стабилизация товарищем рядом.
const DOWNED_TIME := 60.0
const STABILIZE_RADIUS := 2.2
const STABILIZE_TIME := 3.0
# Полевой стимулятор: разовый подъём здоровья на бойца за операцию.
const STIM_HEAL := 35
# Энергетический «Импульс» на долю секунды сбивает цель с готовности к выстрелу.
const DISRUPT_TIME := 0.42
