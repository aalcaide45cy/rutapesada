extends Node
## Prueba de la conducción asistida: desde frío, solo manteniendo el acelerador, el camión tiene
## que arrancar y ponerse en marcha. Uso: -- --assist-test --plano
var m
var t := 0.0
func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		Settings.assist = true
		return
	t += delta
	Input.action_press("accelerate")
	var kmh: float = absf(m.truck.speed()) / TruckSystems.PX_PER_KMH
	if kmh > 10.0 or t > 60.0:
		print("ASISTIDA %s: t=%.1f s, %d km/h, motor=%s marcha=%s aire=%.1f" % ["OK" if kmh > 10.0 else "FALLO", t, int(kmh), m.truck.engine_running, m.truck.gear_name(), m.truck.air_min()])
		Input.action_release("accelerate")
		get_tree().quit()
