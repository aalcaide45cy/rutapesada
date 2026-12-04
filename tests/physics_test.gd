extends Node
## Prueba de física: arranque a fondo (tiempos 0-30/50/70 km/h, cabeceo), frenada fuerte
## (distancia y cabeceo) y altura de la suspensión parado. Uso: godot --headless -- --phys [--cargado]
var m
var t := 0.0
var step := 0
var rec := {}
var pitch_min := 0.0
var pitch_max := 0.0
var x0 := 0.0
var loaded := false
var last_gear := ""
var shifts: PackedStringArray = []

func _pitch() -> float:
	return rad_to_deg(m.truck.chassis.rotation)

func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		loaded = "--cargado" in OS.get_cmdline_user_args()
		return
	t += delta
	var tr = m.truck
	var kmh: float = absf(tr.speed()) / TruckSystems.PX_PER_KMH
	match step:
		0:
			if t > 0.2:
				m.sys.contact = true; m.sys.preheat = 1.0; m.sys.coolant = 80.0
				tr.air = [9.0, 9.0]
				m.sys.ignition(); step = 1; t = 0
		1:
			if tr.engine_running and t > 2.5:
				if loaded: m.load_cargo()
				step = 2; t = 0
		2:
			if t > 2.0:
				var l = tr.axle_loads()
				print("PARADO susp_len=%.1f rpm=%d eje1=%.1ft eje2=%.1ft pitch=%.2f" % [tr.susp_len, tr.rpm, l[1], l[0], _pitch()])
				for i in tr.springs.size():
					var a = tr.chassis.to_global(tr.spring_anchors[i])
					print("  muelle %d long=%.1f rest=%.1f k=%.0f c=%.1f" % [i, a.distance_to(tr.wheels[i].global_position), tr.springs[i].rest_length, tr.springs[i].stiffness, tr.springs[i].damping])
				m.handbrake = false; tr.selector_up(); tr.selector_up()
				rec["p0"] = _pitch()
				step = 3; t = 0; pitch_min = 0; pitch_max = 0
		3:
			Input.action_press("accelerate")
			var p: float = _pitch() - rec["p0"]
			pitch_min = minf(pitch_min, p)
			if tr.gear_name() != last_gear:
				last_gear = tr.gear_name()
				shifts.append("%s@%.1fs/%dkm/h/%drpm" % [last_gear, t, int(kmh), int(tr.rpm)])
			for k in [30, 50, 70]:
				if kmh >= k and not rec.has(k): rec[k] = t
			if int(t * 10) % 10 == 0 and absf(t - roundf(t)) < delta:
				print("  t=%.0f kmh=%.1f gear=%s rpm=%d load=%.2f boost=%.2f" % [t, kmh, tr.gear_name(), tr.rpm, tr.engine_load, tr.get("boost") if tr.get("boost") != null else -1.0])
			if kmh >= 70 or t > 70 or tr.chassis.global_position.x > 7600.0:
				Input.action_release("accelerate")
				print("ACELERACION 0-30 %.1fs  0-50 %.1fs  0-70 %.1fs  cabeceo max (morro arriba) %.2f°" % [rec.get(30, -1), rec.get(50, -1), rec.get(70, -1), pitch_min])
				print("  cambios: ", " ".join(shifts))
				step = 4; t = 0; x0 = tr.chassis.global_position.x; pitch_max = 0
				rec["v_brake"] = kmh
		4:
			Input.action_press("brake")
			var p: float = _pitch() - rec["p0"]
			pitch_max = maxf(pitch_max, p)
			if kmh < 0.5 and t > 0.5:
				Input.action_release("brake")
				print("FRENADA desde %d km/h: %.1f m en %.1fs, cabeceo max (morro abajo) %.2f°" % [rec["v_brake"], (tr.chassis.global_position.x - x0) / 40.0, t, pitch_max])
				step = 5; t = 0
		5:
			if t > 1.0: get_tree().quit()
