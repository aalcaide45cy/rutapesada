extends Node
## Prueba de la economía: simula una carrera entera en memoria (no toca las partidas guardadas) haciendo
## siempre un encargo de la zona más alta desbloqueada, y comprueba el ritmo de niveles, los gastos fijos
## y la penalización por carga dañada. Uso: -- --eco-test --plano
func _ready() -> void:
	Game.slot = -1
	Game.data = {"version": 2, "company": "Prueba", "money": Game.START_MONEY, "xp": 0,
		"owned": {Game.START_TRUCK: Game._new_truck_entry()}, "active": Game.START_TRUCK,
		"jobs_done": 0, "earned": 0, "km": 0.0, "board": {}}
	var jobs := 0
	var marks := {}
	var ok := true
	while Game.level() < 20 and jobs < 1000:
		var lv := Game.level()
		var m: Dictionary = MapDB.MAPS[0]
		for mm in MapDB.MAPS:
			if int(mm.level) <= lv:
				m = mm
		var j := JobBoard.make_job(m, jobs)
		Game.start_job(j)
		var out := Game.finish_job({"delivered": 6, "lost": 0, "total": 6, "seconds": 1.0, "damage": 0.0,
			"km": 0.0, "route_km": float(j.km), "cargo": 100.0, "tyre_wear": float(j.km) * 0.8})
		jobs += 1
		if int(out.costs) <= 0 or int(out.net) >= int(out.pay):
			ok = false
		if Game.level() > lv:
			marks[Game.level()] = [jobs, int(Game.data.earned)]
	for l in [2, 3, 6, 10, 14, 20]:
		print("nivel %d: %s encargos, ganado %s" % [l, str(marks.get(l, ["-", 0])[0]), str(marks.get(l, [0, 0])[1])])
	# Carga frágil que llega a la mitad de estado: cobra bastante menos y pierde una estrella
	var fj := JobBoard.make_job(MapDB.MAPS[0], 0)
	fj.fragile = true
	fj.time_limit = 0.0
	Game.data.streak = 0
	Game.start_job(fj.duplicate(true))
	var a := Game.finish_job({"delivered": 6, "lost": 0, "total": 6, "seconds": 1.0, "route_km": 2.0, "cargo": 100.0})
	Game.data.streak = 0
	Game.start_job(fj.duplicate(true))
	var b := Game.finish_job({"delivered": 6, "lost": 0, "total": 6, "seconds": 1.0, "route_km": 2.0, "cargo": 50.0})
	print("frágil intacta: %d $ y %d estrellas · al 50 %%: %d $ y %d estrellas" % [a.net, a.stars, b.net, b.stars])
	if not (int(b.net) < int(a.net) * 0.8 and int(b.stars) == int(a.stars) - 1):
		ok = false
	var wear := Game.tyre_wear(Game.START_TRUCK)
	print("desgaste de neumáticos acumulado: %d %% · agarre %.2f" % [int(wear), Tyres.wear_grip(wear)])
	if jobs < 60 or jobs > 160 or wear < 50.0:
		ok = false
	print("ECONOMIA %s: nivel 20 en %d encargos" % ["OK" if ok else "FALLO", jobs])
	get_tree().quit()
