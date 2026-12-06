extends Node
## Prueba (--resume-test): guarda a mitad de un encargo y comprueba que al cargar sigue en el mismo punto.
static var phase := 0
static var saved := {}
var m
var t := 0.0

func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		return
	t += delta
	match phase:
		0:   # partida de prueba en la ranura 3 y un encargo de Valle Verde
			Game.new_game(2, "Prueba guardado")
			var mp: Dictionary = MapDB.get_map("valle")
			Game.start_job(JobBoard.make_job(mp, 1))
			phase = 1
			get_tree().reload_current_scene()
		1:
			if t < 0.3:
				return
			if not m.autopilot:
				m.autopilot = true
				m.sys.contact = true
				m.truck.engine_running = true
				m.truck.gear = m.truck.start_gear()
				m.handbrake = false
			if t > 150.0:
				var snap: Dictionary = m.job_snapshot()
				saved = {"x": m.truck.chassis.global_position.x, "in_bed": m.crates_in_bed(), "fuel": m.sys.fuel,
					"job_time": m.job_time, "fines": m.rules.fines_total, "km": m.sys.trip_km}
				print("GUARDADO ", saved)
				Game.save_to_slot(2, snap)
				Game.load_slot(2)
				Game.start_job(Game.pending_job())
				phase = 2
				get_tree().change_scene_to_file("res://main.tscn")
		2:
			if t < 1.5:
				return
			var x: float = m.truck.chassis.global_position.x
			var ok: bool = absf(x - float(saved.x)) < 150.0 and m.crates_in_bed() == int(saved.in_bed) \
				and absf(m.sys.fuel - float(saved.fuel)) < 1.0 and absf(m.job_time - float(saved.job_time)) < 3.0 \
				and m.rules.fines_total == int(saved.fines) and absf(m.sys.trip_km - float(saved.km)) < 0.05
			print("RETOMADO x=%.0f cajas=%d gasoil=%.1f plazo=%.1f km=%.2f" % [x, m.crates_in_bed(), m.sys.fuel, m.job_time, m.sys.trip_km])
			print("RESUME OK" if ok else "RESUME FALLO")
			Game.delete_slot(2)
			get_tree().quit()
