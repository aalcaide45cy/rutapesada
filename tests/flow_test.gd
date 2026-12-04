extends Node
## Prueba: arranque, D, conducir, desenganchar, alejarse, volver marcha atrás y re-enganchar.
var m
var t := 0.0
var step := 0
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
			if tr.engine_running and t > 4.0:
				print("ARRANCADO rpm=%d air=%.1f" % [tr.rpm, tr.air_min()])
				m.handbrake = false; print(tr.selector_up()); print(tr.selector_up()); step = 3; t = 0
		3:
			Input.action_press("accelerate")
			if t > 2.5: Input.action_release("accelerate"); step = 4; t = 0
		4:
			Input.action_press("brake")
			if absf(tr.speed()) < 5 and t > 1.0:
				Input.action_release("brake"); m.toggle_hitch(); print("SUELTO hitched=", is_instance_valid(m.hitch_joint)); step = 5; t = 0
		5:
			Input.action_press("accelerate")
			if t > 1.5: Input.action_release("accelerate"); step = 6; t = 0
		6:
			Input.action_press("brake")
			if absf(tr.speed()) < 5 and t > 1.0:
				Input.action_release("brake")
				print("dist enganches=%.0f" % tr.hitch_global().distance_to(m.trailer.hitch_global()))
				print(tr.selector_down()); print(tr.selector_down()); step = 7; t = 0
		7:
			if t < 0.2: return
			Input.action_press("accelerate")
			var d = tr.hitch_global().distance_to(m.trailer.hitch_global())
			if is_instance_valid(m.hitch_joint) or t > 12:
				Input.action_release("accelerate")
				print("REENGANCHADO=", is_instance_valid(m.hitch_joint), " t=%.1f d=%.0f gear=%s" % [t, d, tr.gear_name()])
				step = 8; t = 0
		8:
			if t > 1: get_tree().quit()
