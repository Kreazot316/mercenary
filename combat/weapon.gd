extends Resource

@export var title: String
@export var damage: int
@export var rounds_per_second: float
@export var reach: float
@export var capacity: int
@export var reload_seconds: float
@export var spread_hip: float
@export var spread_aim: float
@export var spread_movement: float
@export var spread_per_shot: float
@export var spread_limit: float
@export var spread_recovery: float
@export var kick_deg: float
@export var reserve: int
@export var zoom_fov: float
# Фантастические параметры поверх hitscan-базы. Нули = обычное огнестрельное оружие:
# старые .tres без этих полей грузятся с дефолтами скрипта.
@export var heat_per_shot: float = 0.0
@export var heat_recovery: float = 0.0
@export var ammo_type: String = "ballistic"
@export var effect_id: String = ""
