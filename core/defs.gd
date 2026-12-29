class_name Defs
## Every shared constant and balance number. Units: metres, seconds. -Z is forward for all models.
const US := 0
const DE := 1
const SIDE_NAME := ["United States", "Germany"]
const SIDE_COLOR := [Color("7fb2dc"), Color("e0713f")]
const ROLES: Array[StringName] = [&"rifleman", &"lmg", &"grenadier", &"medic", &"sniper"]
const ROLE_NAME := {&"rifleman": "Rifleman", &"lmg": "LMG gunner", &"grenadier": "Grenadier", &"medic": "Medic", &"sniper": "Sniper"}
const ROLE_COST := {&"rifleman": 60, &"lmg": 110, &"grenadier": 100, &"medic": 80, &"sniper": 130}
const MAX_HP := 100.0
const REGEN_CAP := 0.4      ## slow regen only refills to 40 percent
const REGEN_DELAY := 6.0
const REGEN_RATE := 6.0
const MEN_CAP := 25
const MATCH_TIME := 1800.0
# layers (bit values)
const L_WORLD := 1
const L_SOLDIER := 2
const L_SOFT := 4
const L_GIB := 8
# movement, medium pace like The Division
const WALK := 2.6
const RUN := 4.4
const SPRINT := 6.4
const CROUCH := 1.9
const ADS_WALK := 2.0
const JUMP := 4.1
# Map: 500 x 500, centre at origin. x right, z toward the command camera (south).
const MAP_SIZE := 500.0
const BASE_POS := [Vector3(-185, 0, 185), Vector3(185, 0, -185)]
const LANE_NAME := ["North", "Center", "South"]
## Lane waypoints from US base to German base (reverse for DE)
const LANES := [
	[Vector3(-185,0,185), Vector3(-205,0,70), Vector3(-165,0,-60), Vector3(-90,0,-150), Vector3(40,0,-190), Vector3(185,0,-185)],
	[Vector3(-185,0,185), Vector3(-110,0,105), Vector3(-50,0,55), Vector3(0,0,0), Vector3(55,0,-50), Vector3(115,0,-110), Vector3(185,0,-185)],
	[Vector3(-185,0,185), Vector3(-60,0,195), Vector3(60,0,165), Vector3(150,0,85), Vector3(205,0,-50), Vector3(185,0,-185)],
]
## Cross paths for flanking
const CROSS := [
	[Vector3(-165,0,-60), Vector3(-80,0,-25), Vector3(0,0,0)],
	[Vector3(0,0,0), Vector3(70,0,55), Vector3(150,0,85)],
	[Vector3(-110,0,105), Vector3(-90,0,160), Vector3(-60,0,195)],
	[Vector3(115,0,-110), Vector3(85,0,-160), Vector3(40,0,-190)],
]
## id, name, position, lane, income per minute
const POINTS := [
	{"id": 0, "name": "Orchard Farm", "pos": Vector3(-165,0,-60), "lane": 0, "income": 38.0},
	{"id": 1, "name": "Fuel Dump", "pos": Vector3(40,0,-190), "lane": 0, "income": 38.0},
	{"id": 2, "name": "Village", "pos": Vector3(0,0,0), "lane": 1, "income": 75.0},
	{"id": 3, "name": "Mill", "pos": Vector3(-60,0,195), "lane": 2, "income": 38.0},
	{"id": 4, "name": "River Bridge", "pos": Vector3(150,0,85), "lane": 2, "income": 38.0},
]
const CAPTURE_RADIUS := 14.0
const START_SUPPLY := 300.0
const BASE_INCOME := 52.0   ## per minute
const UNDERDOG := 20.0      ## extra supply per minute for every point the enemy holds more, so an early lead does not decide the match
static func base_income(side: int) -> float:
	return BASE_INCOME + UNDERDOG * maxf(0.0, Match.points_held(1 - side) - Match.points_held(side))
const PRODUCE_TIME := 15.0
## Damage: head / body / limb against 100 hp. M1 Garand is the yardstick: 1 / 2 / 3 shots.
const WEAPONS := {
	&"m1_garand": {"name":"M1 Garand","model":"rifle","head":150.0,"body":50.0,"limb":34.0,"rpm":300.0,"auto":false,"mag":8,"reserve":80,"reload":2.1,"hip":1.8,"ads":0.12,"kick":1.5,"range":300.0,"zoom":48.0,"vel":853.0,"ads_time":0.2,"ping":true},
	&"g43": {"name":"Gewehr 43","model":"rifle","head":150.0,"body":50.0,"limb":34.0,"rpm":270.0,"auto":false,"mag":10,"reserve":80,"reload":2.5,"hip":1.7,"ads":0.11,"kick":1.6,"range":300.0,"zoom":48.0,"vel":776.0,"ads_time":0.21},
	&"bar": {"name":"BAR M1918A2","model":"lmg","head":120.0,"body":42.0,"limb":28.0,"rpm":500.0,"auto":true,"mag":20,"reserve":240,"reload":2.8,"hip":2.4,"ads":0.35,"kick":0.95,"range":260.0,"zoom":52.0,"vel":853.0,"ads_time":0.3},
	&"mg42": {"name":"MG 42","model":"lmg","head":100.0,"body":26.0,"limb":18.0,"rpm":1100.0,"auto":true,"mag":50,"reserve":300,"reload":4.4,"hip":3.1,"ads":0.6,"kick":0.62,"range":260.0,"zoom":52.0,"vel":740.0,"ads_time":0.36},
	&"m1_carbine": {"name":"M1 Carbine","model":"rifle","head":110.0,"body":36.0,"limb":25.0,"rpm":420.0,"auto":false,"mag":15,"reserve":105,"reload":1.9,"hip":1.4,"ads":0.18,"kick":0.8,"range":200.0,"zoom":50.0,"vel":607.0,"ads_time":0.16},
	&"kar98k": {"name":"Karabiner 98k","model":"rifle","head":150.0,"body":75.0,"limb":50.0,"rpm":55.0,"auto":false,"mag":5,"reserve":50,"reload":2.6,"hip":1.9,"ads":0.06,"kick":2.2,"range":300.0,"zoom":46.0,"vel":760.0,"ads_time":0.22,"bolt":true},
	&"m3_grease": {"name":"M3 Grease Gun","model":"smg","head":90.0,"body":30.0,"limb":20.0,"rpm":450.0,"auto":true,"mag":30,"reserve":150,"reload":2.0,"hip":1.5,"ads":0.5,"kick":0.55,"range":110.0,"zoom":55.0,"vel":280.0,"ads_time":0.15},
	&"mp40": {"name":"MP 40","model":"smg","head":80.0,"body":27.0,"limb":18.0,"rpm":500.0,"auto":true,"mag":32,"reserve":160,"reload":2.1,"hip":1.4,"ads":0.45,"kick":0.5,"range":110.0,"zoom":55.0,"vel":400.0,"ads_time":0.15},
	&"m1911a1": {"name":"M1911A1","model":"pistol","head":110.0,"body":40.0,"limb":27.0,"rpm":330.0,"auto":false,"mag":7,"reserve":35,"reload":1.5,"hip":1.1,"ads":0.45,"kick":1.25,"range":90.0,"zoom":56.0,"vel":253.0,"ads_time":0.12},
	&"p38": {"name":"Walther P38","model":"pistol","head":100.0,"body":34.0,"limb":23.0,"rpm":390.0,"auto":false,"mag":8,"reserve":40,"reload":1.5,"hip":1.0,"ads":0.4,"kick":0.95,"range":90.0,"zoom":56.0,"vel":365.0,"ads_time":0.12},
	&"m1903a4": {"name":"Springfield M1903A4","model":"sniper","head":200.0,"body":100.0,"limb":60.0,"rpm":48.0,"auto":false,"mag":5,"reserve":40,"reload":2.9,"hip":3.1,"ads":0.0,"kick":2.6,"range":450.0,"zoom":20.0,"vel":853.0,"ads_time":0.32,"bolt":true,"scope":true},
	&"kar98k_zf": {"name":"Kar98k ZF39","model":"sniper","head":200.0,"body":100.0,"limb":60.0,"rpm":46.0,"auto":false,"mag":5,"reserve":40,"reload":2.8,"hip":3.1,"ads":0.0,"kick":2.6,"range":450.0,"zoom":19.0,"vel":760.0,"ads_time":0.32,"bolt":true,"scope":true},
}
const SIDEARM := [&"m1911a1", &"p38"]
const LOADOUT := [
	{&"rifleman": &"m1_garand", &"lmg": &"bar", &"grenadier": &"m1_carbine", &"medic": &"m3_grease", &"sniper": &"m1903a4"},
	{&"rifleman": &"g43", &"lmg": &"mg42", &"grenadier": &"kar98k", &"medic": &"mp40", &"sniper": &"kar98k_zf"},
]
## Skill on key 3 is real gear, key 4 is a short power.
const SKILLS := {
	&"rifleman": [{"id":&"frag","name":"Frag grenade","cd":18.0}, {"id":&"adrenaline","name":"Adrenaline","cd":40.0,"time":7.0}],
	&"lmg": [{"id":&"bipod","name":"Bipod","cd":1.0}, {"id":&"suppress","name":"Suppressing fire","cd":45.0,"time":7.0}],
	&"grenadier": [{"id":&"rifle_grenade","name":"Rifle grenade","cd":14.0}, {"id":&"barrage","name":"Barrage","cd":50.0}],
	&"medic": [{"id":&"bandage","name":"Bandage","cd":12.0}, {"id":&"rally","name":"Rally","cd":50.0,"time":6.0}],
	&"sniper": [{"id":&"smoke","name":"Smoke grenade","cd":25.0}, {"id":&"eagle_eye","name":"Eagle eye","cd":45.0,"time":8.0}],
}
const UPGRADES := {
	&"rifles": {"name":"Better rifles","desc":"All weapons do 15% more damage to body and limbs","cost":250},
	&"vests": {"name":"Armor vests","desc":"Soldiers have 20% more health","cost":250},
	&"trucks": {"name":"Faster trucks","desc":"Supply trucks drive 50% faster and carry 25% more","cost":200},
	&"fortify": {"name":"Stronger base","desc":"HQ gets machine gun nests and thicker walls","cost":300},
	&"drill": {"name":"Fast training","desc":"New soldiers arrive every 11 seconds instead of 15","cost":350},
	&"optics": {"name":"Field optics","desc":"Soldiers spot enemies 30% farther away","cost":200},
}
static func lane_path(lane: int, side: int) -> Array:
	var p: Array = LANES[lane].duplicate()
	if side == DE: p.reverse()
	return p
