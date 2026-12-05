extends Node
## Prueba de rearranque: acelera a ~30 km/h, frena hasta parar, suelta y vuelve a acelerar.
## Mide cuánto tarda en volver a moverse. Uso: -- --restart-test --plano
var m
var t := 0.0
var step := 0
var t_go := 0.0
func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		return
	t += delta
	var tr = m.truck
	var kmh: float = absf(tr.speed()) / TruckSystems.PX_PER_KMH
	match step:
		0:
			if t > 0.2:
				m.sys.contact = true; m.sys.preheat = 1.0; m.sys.coolant = 80.0
				tr.air = [9.0, 9.0]; m.sys.ignition(); step = 1; t = 0
		1:
			if tr.engine_running and t > 2.0:
				m.handbrake = false; tr.selector_up(); tr.selector_up(); step = 2; t = 0
		2:
			Input.action_press("accelerate")
			if kmh > 30 or t > 30:
				Input.action_release("accelerate"); step = 3; t = 0
		3:
			Input.action_press("brake")
			if kmh < 0.3 and t > 0.5:
				step = 4; t = 0
		4:
			if t > 1.0:
				Input.action_release("brake"); step = 5; t = 0
		5:
			Input.action_press("accelerate")
			if kmh > 1.0 and t_go == 0.0:
				t_go = t
			if kmh > 10 or t > 15:
				print("REARRANQUE: se mueve a %.2fs, 10 km/h a %.2fs, marcha %s hold=%.2f" % [t_go, t, tr.gear_name(), tr.hill_hold])
				Input.action_release("accelerate")
				get_tree().quit()
