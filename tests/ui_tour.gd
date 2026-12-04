extends Node
## Recorrido automático por las pantallas (para capturas): --tour[=dir]
## carga → título → menú → nueva partida → base (pestañas) → encargo con piloto automático → resultado.
var t := 0.0
var step := 0
var dir := "user://tour"
var truck_id := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tour="):
			dir = a.substr(7)
		if a.begins_with("--tour-truck="):
			truck_id = a.substr(13)
	DirAccess.make_dir_recursive_absolute(dir)

func shot(name_: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("SHOT (sin pantalla) ", name_)
		return
	# Sin esperar: la imagen es el último fotograma dibujado (antes del cambio que sigue a la captura)
	get_viewport().get_texture().get_image().save_png(dir + "/" + name_ + ".png")
	print("SHOT ", name_)

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)

func _process(delta: float) -> void:
	t += delta
	var sc := get_tree().current_scene
	match step:
		0:
			if t > 0.4: shot("01_carga"); step += 1
		1:
			if sc and sc.get("state") == "title" and t > 3.0: shot("02_titulo"); key(KEY_SPACE); step += 1; t = 0
		2:
			if t > 1.5: shot("03_menu"); step += 1; t = 0
		3:
			sc._show_slots("new"); step += 1; t = 0
		4:
			if t > 0.8: shot("04_ranuras"); step += 1; t = 0
		5:
			Game.new_game(2, "Transportes Prueba")
			if truck_id != "":
				Game.data.owned[truck_id] = {"up": {}, "km": 0.0, "damage": 0.0}
				Game.data.active = truck_id
				Game.data.xp = 99999
				Game.data.money = 200000
				Game.buy_tyre(truck_id, "invierno")
			get_tree().change_scene_to_file("res://hub.tscn"); step += 1; t = 0
		6:
			if t > 1.2: shot("05_base_bienvenida"); step += 1; t = 0
		7:
			for c in sc.get_children():
				if c is ColorRect and c.get_child_count() > 0: c.queue_free()
			if truck_id != "":
				sc._sel_map = "sierra"
				sc._show_tab("jobs")
			step += 1; t = 0
		8:
			if t > 0.6: shot("06_encargos"); sc._show_tab("dealer"); step += 1; t = 0
		9:
			if t > 0.8: shot("07_concesionario"); sc._dealer_class = "especial"; sc._sel_truck = "atlas_titan780"; sc._show_tab("dealer"); step += 1; t = 0
		10:
			if t > 0.8: shot("08_concesionario_pesados"); sc._show_tab("shop"); step += 1; t = 0
		11:
			if t > 0.8:
				shot("09_taller")
				for sv in sc.find_children("*", "ScrollContainer", true, false):
					if sv.is_visible_in_tree(): sv.scroll_vertical = 100000
				step = 30; t = 0
		30:
			if t > 0.6:
				shot("09b_neumaticos")
				if "--tour-hasta-taller" in OS.get_cmdline_user_args(): get_tree().quit(); return
				sc._show_tab("garage"); step = 12; t = 0
		12:
			if t > 0.8:
				shot("10_garaje")
				var opts := OptionsMenu.new(); opts.from_main_menu = true; sc.add_child(opts)
				step += 1; t = 0
		13:
			if t > 0.8:
				shot("11_opciones")
				for c in sc.get_children():
					if c is OptionsMenu: c.queue_free()
				# Primer encargo que pueda hacer el camión activo
				var m: String = "valle" if truck_id == "" else "sierra"
				for j in Game.data.board[m]:
					if JobBoard.failed_reqs(j, Game.active_spec(), Game.active_upgrades(), Game.active_tyres()).is_empty():
						sc._accept(j)
						break
				step += 1; t = 0
		14:
			if t > 2.0 and sc.has_method("_close_job"):
				shot("12_conduccion_inicio")
				sc.sys.contact = true
				sc.truck.engine_running = true
				sc.truck.gear = sc.truck.start_gear()
				sc.handbrake = false
				sc.autopilot = true
				step += 1; t = 0
		15:
			if int(t * 10.0) % 50 == 0 and int((t - delta) * 10.0) % 50 != 0:
				print("TOUR conduciendo x=%d v=%d estado=%s cajas=%d entregadas=%d" % [sc.truck.chassis.global_position.x, sc.truck.speed(), sc.ap_state, sc.crates.size(), sc.delivered])
			if t > 25.0: shot("13_conduccion"); step += 1; t = 0
		16:
			if sc and sc.has_method("_close_job") and int(t * 10.0) % 100 == 0 and int((t - delta) * 10.0) % 100 != 0:
				print("TOUR conduciendo x=%d v=%d estado=%s cajas=%d entregadas=%d" % [sc.truck.chassis.global_position.x, sc.truck.speed(), sc.ap_state, sc.crates.size(), sc.delivered])
			if sc and sc.name == "Hub" and t > 1.5:
				shot("14_resultado")
				print("TOUR resultado: ", Game.last_result if not Game.last_result.is_empty() else "(mostrado)", " dinero=", Game.money(), " xp=", Game.data.xp, " encargos=", Game.data.jobs_done)
				step += 1
			elif t > 240.0: print("TOUR: el encargo no terminó"); get_tree().quit()
		17:
			print("TOUR OK"); get_tree().quit()
