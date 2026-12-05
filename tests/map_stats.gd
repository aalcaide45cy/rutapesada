extends SceneTree
## Estadísticas de las rutas procedimentales: godot --headless --script res://tests/map_stats.gd
func _init() -> void:
	for m in MapDB.MAPS:
		for sd in [1, 2, 3]:
			var t0 := Time.get_ticks_msec()
			var lay := MapDB.build_layout(m, sd * 7919)
			var ms := Time.get_ticks_msec() - t0
			var best := 0.0
			var lo := 1e9
			var hi := -1e9
			var x := 0.0
			var climb := 0.0
			var prev := MapDB.rise(m, 0.0)
			while x < float(m.length):
				var g: float = (lay.h[int((x + 200.0 - MapDB.X0) / MapDB.STEP)] - lay.h[int((x - MapDB.X0) / MapDB.STEP)]) / 200.0
				best = maxf(best, absf(g))
				var r := MapDB.rise(m, x)
				lo = minf(lo, r)
				hi = maxf(hi, r)
				climb += maxf(0.0, r - prev)
				prev = r
				x += 20.0
			print("%-9s seed%d  %.1f km  rampa máx %.1f%% (límite %d)  alt %d..%d px  subida total %d px  montículos %d puentes %d  (%d ms)" % [m.id, sd, MapDB.route_km(m), best * 100.0, MapDB.max_grade(m), lo, hi, climb, lay.mounds.size(), lay.bridges.size(), ms])
			var st := PackedStringArray()
			for o in lay.stops:
				st.append("%s@%.1f" % [o.kind, o.x / MapDB.KM_PX])
			var li := PackedStringArray()
			for z in lay.limits:
				li.append("%d(%.1f-%.1f)" % [z[2], z[0] / MapDB.KM_PX, z[1] / MapDB.KM_PX])
			var ra := PackedStringArray()
			for r in lay.radars:
				ra.append("%d@%.1f%s" % [r.kmh, r.x / MapDB.KM_PX, "?" if r.hidden else ""])
			print("    paradas: ", ", ".join(st), "\n    límites: ", " ".join(li), "\n    radares: ", ", ".join(ra), "  cuestas: ", lay.climbs.size())
	quit()
