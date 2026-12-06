class_name Cheats
## Trucos para probar el juego (pestaña "Trucos" en la base y botón en la pausa).
## ANTES DE PUBLICAR: pon ENABLED = false y desaparecen todos los menús de trucos.
const ENABLED := true

const MAX_LEVEL := 30

static func money(v: int) -> void:
	Game.add_money(v)
	Game.save()

static func add_xp(v: int) -> void:
	Game.add_xp(v)
	Game.save()

static func add_levels(n: int) -> void:
	var target := mini(MAX_LEVEL, Game.level() + n)
	Game.data.xp = maxi(int(Game.data.get("xp", 0)), Game.xp_for_level(target))
	Game.changed.emit()
	Game.save()

## Nivel máximo: abre todas las zonas y deja comprar todos los camiones.
static func unlock_all() -> void:
	add_levels(MAX_LEVEL)

## Todos los camiones a la flota, sin pagar.
static func all_trucks() -> int:
	var n := 0
	for t in TruckDB.TRUCKS:
		if not Game.data.owned.has(t.id):
			Game.data.owned[t.id] = Game._new_truck_entry()
			n += 1
	Game.changed.emit()
	Game.save()
	return n

## Depósitos llenos y camión reparado (el activo), para el próximo encargo.
static func fill_and_repair() -> void:
	var t: Dictionary = Game.data.owned.get(Game.data.active, {})
	if t.is_empty():
		return
	t.fuel = 1.0
	t.adblue = 1.0
	t.damage = 0.0
	t.erase("dmg")
	Game.changed.emit()
	Game.save()

## En plena conducción (main.gd): llenar, reparar y poner el tacógrafo a cero al momento.
static func live_fill(main: Node) -> void:
	main.sys.fuel = main.sys.fuel_max
	main.sys.adblue = TruckSystems.ADBLUE_MAX

static func live_repair(main: Node) -> void:
	main.sys.repair_all()

static func live_tacho(main: Node) -> void:
	main.sys.drive_min = 0.0
	main.sys.break_min = 0.0
	main.rules._tacho_fines = 0
	main.rules._warned = 0
