extends Node
## Prueba (--features, con --plano): repostar con el motor apagado hasta el 100 %, freno de
## estacionamiento automático, limitador (toque ±1, mantener de 5 en 5, límite de la vía, automático)
## y ordenador de a bordo.
var m
var t := 0.0
var step := 0
var ok := true

func _check(cond: bool, what: String) -> void:
	print(("OK    " if cond else "FALLO ") + what)
	if not cond:
		ok = false

func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		return
	t += delta
	var tr = m.truck
	var sy = m.sys
	match step:
		0:
			if t > 0.2: sy.ignition(); step = 1; t = 0
		1:
			if t > 3.0: sy.ignition(); step = 2; t = 0
		2:
			if tr.engine_running and tr.air_min() > Truck.AIR_SPRING + 0.3:
				m.handbrake = false
				tr.selector_up(); tr.selector_up()
				step = 3; t = 0
		3:
			# Avanzar hasta el surtidor de la base
			var x: float = tr.chassis.global_position.x
			if x < 600.0:
				Input.action_press("accelerate")
			else:
				Input.action_release("accelerate")
				Input.action_press("brake")
				if absf(tr.speed()) < 2.0:
					Input.action_release("brake")
					m.money = 100000
					sy.fuel = sy.fuel_max * 0.4
					sy.adblue = TruckSystems.ADBLUE_MAX * 0.7
					step = 4; t = 0
		4:
			# Con el motor en marcha, F no reposta
			Input.action_press("refuel")
			if t > 1.0:
				_check(not m.rules.pumping and sy.fuel < sy.fuel_max * 0.41, "con el motor en marcha no reposta")
				Input.action_release("refuel")
				sy.ignition()            # apagar
				m._engine_off_park()
				step = 5; t = 0
		5:
			if t > 0.3:
				_check(not tr.engine_running and m.handbrake, "motor apagado y freno de estacionamiento echado solo")
				print(m._guide_text())
				Input.action_press("refuel")
				step = 6; t = 0
		6:
			if t > 25.0:
				Input.action_release("refuel")
				_check(sy.fuel == sy.fuel_max, "gasóleo al 100 %% (%.3f / %.3f)" % [sy.fuel, sy.fuel_max])
				_check(sy.adblue == TruckSystems.ADBLUE_MAX, "AdBlue al 100 %% (%.3f)" % sy.adblue)
				_check(RouteRules._pct(sy.fuel, sy.fuel_max) == 100, "el surtidor marca 100 %")
				print(m._guide_text())
				step = 7; t = 0
		7:
			# Limitador
			sy.limiter_max = 90.0
			sy.limiter_kmh = 80.0
			sy.cruise_on = false
			sy.cruise_adjust(1)
			_check(sy.limiter_kmh == 81.0, "toque + sube 1 (81)")
			sy.cruise_adjust(-1); sy.cruise_adjust(-1)
			_check(sy.limiter_kmh == 79.0, "toque − baja 1 (79)")
			sy.cruise_adjust(1, true)
			_check(sy.limiter_kmh == 80.0, "mantener + va al siguiente múltiplo de 5 (80)")
			sy.cruise_adjust(1, true)
			_check(sy.limiter_kmh == 85.0, "mantener + de 5 en 5 (85)")
			sy.cruise_adjust(-1, true); sy.cruise_adjust(-1, true)
			_check(sy.limiter_kmh == 75.0, "mantener − de 5 en 5 (75)")
			sy.road_limit = 60
			sy.limiter_to_road()
			_check(sy.limiter_kmh == 60.0 and not sy.limiter_auto, "fijar al límite de la vía (60)")
			sy.toggle_limiter_auto()
			sy.road_limit = 50; sy.road_limit_ahead = 50
			sy.update(0.016, 0.0, false)
			_check(sy.limiter_auto and sy.limiter_kmh == 50.0, "automático sigue la vía (50)")
			sy.road_limit = 90; sy.road_limit_ahead = 90
			sy.update(0.016, 0.0, false)
			_check(sy.limiter_kmh == 90.0, "automático sube con la vía y respeta el tope del camión")
			# Mantener + de verdad (por el bucle de main)
			sy.limiter_auto = false
			sy.limiter_kmh = 62.0
			m._adj_hold = 0.0
			Input.action_press("cruise_up")
			step = 8; t = 0
		8:
			if t > 0.9:
				Input.action_release("cruise_up")
				_check(sy.limiter_kmh == 70.0, "mantener + 0,9 s desde 62 (+1 al pulsar fuera del bucle): 65 y 70 (%d)" % int(sy.limiter_kmh))
				m.trip_pc.page = 0
				for i in TripComputer.PAGES.size() - 1:
					m.trip_pc.next_page()
					var rows: Array = m.trip_pc.rows()
					_check(rows.size() == 7, "ordenador página %d (%s): %d datos" % [m.trip_pc.page, TripComputer.PAGES[m.trip_pc.page], rows.size()])
					for r in rows:
						_check(String(r[0]).length() <= 14 and String(r[1]).length() <= 16, "  cabe en la pantalla: %s = %s" % [r[0], r[1]])
				m.trip_pc.next_page()
				_check(m.trip_pc.page == 0, "tras la última página vuelve al resumen")
				print("FEATURES " + ("OK" if ok else "FALLO"))
				get_tree().quit()
