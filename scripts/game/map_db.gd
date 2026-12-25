class_name MapDB
extends RefCounted
## Zonas de trabajo. Cada mapa cambia el relieve, el paisaje (bosque / desierto), los obstáculos
## (montículos que piden suspensión alta, puentes bajos que piden bajarla), el firme (asfalto, tierra, arena, nieve, barro), los requisitos (tracción, neumáticos, potencia
## por tonelada) y lo que se paga. Se desbloquean por nivel.
##
## theme: "forest" = Valle (bosque), "desert" = Cañón (desierto), "mixed" = empieza en bosque y
## acaba en desierto (la ruta original), "snow" = puerto nevado, "mud" = marismas.

const MAPS := [
	{
		"id": "valle", "ref_kmh": 42, "tacho_s": 420, "vlim": 80, "name": "Valle Verde", "level": 1, "theme": "forest",
		"desc": "Carretera asfaltada entre pinares y lomas suaves. Ideal para aprender a cargar, conducir y bascular.",
		"length": 148000.0, "grade": 7, "hills": 0.6, "rough": 0.5,
		"style": {"llano": 3, "lomas": 4, "subida": 1, "bajada": 1},
		"mounds": [], "bridges": [], "pay": 1.0, "rain": 0.15,
		"surface": "asfalto", "min_hp_t": 7.0, "tyre_rec": "carretera", "tyres_req": [],
	},
	{
		"id": "travesia", "ref_kmh": 18, "tacho_s": 800, "vlim": 70, "name": "Travesía del Cañón", "level": 3, "theme": "mixed",
		"desc": "Larga pista de tierra del bosque al desierto, con montículos que obligan a subir la suspensión y puentes bajos.",
		"length": 204000.0, "grade": 10, "hills": 0.8, "rough": 1.0,
		"style": {"llano": 2, "lomas": 3, "subida": 2, "bajada": 2, "rampa": 1},
		"mounds": [1060.0], "bridges": [8040.0], "obst_every": 26000.0, "pay": 1.8, "rain": 0.25,
		"surface": "tierra", "surface_b": "arena", "min_hp_t": 8.0, "tyre_rec": "mixto", "tyres_req": [],
	},
	{
		"id": "canon", "ref_kmh": 18, "tacho_s": 820, "vlim": 70, "name": "Cañón Rojo", "level": 6, "theme": "desert",
		"desc": "Arena suelta, mesetas escalonadas y calor. Montículos y puentes bajos: hace falta un camión versátil.",
		"length": 212000.0, "grade": 14, "hills": 1.0, "rough": 0.8,
		"style": {"llano": 1, "meseta": 4, "lomas": 2, "subida": 1, "bajada": 2},
		"mounds": [2600.0, 6900.0], "bridges": [4700.0], "obst_every": 22000.0, "pay": 2.6, "rain": 0.05,
		"surface": "arena", "min_hp_t": 9.0, "tyre_rec": "todoterreno", "tyres_req": [],
	},
	{
		"id": "sierra", "ref_kmh": 17, "tacho_s": 860, "vlim": 60, "name": "Puerto de Sierra Blanca", "level": 8, "theme": "snow",
		"desc": "Puerto de montaña nevado y helado. Obligatorio llevar neumáticos de invierno o cadenas; con tracción total se sube mucho mejor.",
		"length": 196000.0, "grade": 12, "hills": 0.7, "rough": 0.6,
		"style": {"puerto": 4, "llano": 1, "lomas": 1, "bajada": 2},
		"mounds": [], "bridges": [5400.0], "obst_every": 30000.0, "pay": 3.0, "rain": 0.0, "snow": true,
		"surface": "nieve", "min_hp_t": 10.0, "tyre_rec": "invierno", "tyres_req": ["invierno", "cadenas"],
	},
	{
		"id": "cantera", "ref_kmh": 12, "tacho_s": 1050, "vlim": 60, "name": "Cantera del Norte", "level": 11, "theme": "forest",
		"desc": "Pistas de grava rotas, con rampas cortas brutales y muchos montículos. Solo para camiones con tracción total.",
		"length": 184000.0, "grade": 18, "hills": 1.0, "rough": 1.6,
		"style": {"rampa": 4, "lomas": 2, "llano": 1, "subida": 1, "bajada": 1},
		"mounds": [1700.0, 4300.0, 6600.0], "bridges": [], "obst_every": 16000.0, "pay": 3.4, "rain": 0.45,
		"surface": "tierra", "min_hp_t": 11.0, "tyre_rec": "todoterreno", "tyres_req": [], "awd_only": true,
	},
	{
		"id": "ribera", "ref_kmh": 13, "tacho_s": 700, "vlim": 50, "name": "Marismas del Lodo", "level": 14, "theme": "mud",
		"desc": "Barro profundo junto al río: el camión se hunde y patina. Tracción total y neumáticos de tacos obligatorios.",
		"length": 176000.0, "grade": 8, "hills": 0.5, "rough": 1.4,
		"style": {"charcas": 4, "llano": 2, "lomas": 1, "subida": 1, "bajada": 1},
		"mounds": [2700.0, 6000.0], "bridges": [], "obst_every": 20000.0, "pay": 3.9, "rain": 0.6,
		"surface": "barro", "min_hp_t": 11.0, "tyre_rec": "todoterreno", "tyres_req": ["todoterreno"], "awd_only": true,
	},
]

## Masa aproximada del remolque basculante vacío (t), para la relación potencia/peso.
const TRAILER_T := 7.0

## Relieve PROCEDIMENTAL: cada encargo genera su propia ruta a partir de una semilla y del estilo del
## mapa (tramos llanos, lomas, subidas, mesetas, puertos, rampas, charcas), respetando su rampa máxima.
## Encima se añaden baches pequeños (que no cuentan para la rampa). Bajo puentes y montículos la
## calzada es llana. `rise(m, x)` = altura (px, hacia arriba) sobre la llanura en x.
const STEP := 20.0
const X0 := -1000.0
const START_FLAT := 1300.0       # zona de carga y gasolinera
const END_FLAT := 2400.0         # zona de descarga (desde el final)
const OBST_HALF := 900.0         # tramo llano a cada lado del centro (cabe el conjunto entero antes del obstáculo)
const KM_PX := 20000.0          # 1 km del cuentakilómetros (40 px = 1 m, velocidad x2)
const FUEL_PRICE := 1.6         # $ por litro de gasóleo (precio base)
const H_MIN := -140.0
const H_MAX := 760.0
static var layout := {}

## Distancia del encargo: fracción de la longitud de la zona. Las rutas cortas son las habituales;
## las largas (con sus gasolineras y áreas de descanso) pagan más.
const DIST := {"corta": [0.3, "Ruta corta"], "media": [0.55, "Ruta media"], "larga": [1.0, "Ruta larga"]}
const MIN_LENGTH := 36000.0

## El mapa con la longitud de un encargo concreto (los encargos antiguos, sin distancia, usan la ruta entera).
static func for_job(job: Dictionary) -> Dictionary:
	return scaled(get_map(job.get("map", "")), float(job.get("len_k", 1.0)))

static func scaled(m: Dictionary, k: float) -> Dictionary:
	if k >= 0.999:
		return m
	var d := m.duplicate()
	d.length = snappedf(maxf(float(m.length) * k, MIN_LENGTH), 1000.0)
	return d

static func seed_for(m: Dictionary) -> int:
	return hash(m.id) & 0x7fffffff

## Prepara la ruta del mapa con una semilla (la misma semilla da siempre la misma ruta).
static func build_layout(m: Dictionary, seed_v: int) -> Dictionary:
	var key := "%s:%d:%d" % [m.id, seed_v, int(m.length)]
	if layout.get("key", "") == key:
		return layout
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var length: float = m.length
	var n := int((length + 200.0 - X0) / STEP) + 1
	var grade := float(m.get("grade", 12)) / 100.0
	var hills: float = m.get("hills", 0.7)
	var h := PackedFloat32Array()
	h.resize(n)
	var end_a := length - END_FLAT
	# 1) Tramos
	var x := START_FLAT
	var cur := 0.0
	var style: Dictionary = m.get("style", {"llano": 1, "lomas": 1})
	var total_w := 0.0
	for k in style:
		total_w += float(style[k])
	while x < end_a:
		var pick := rng.randf() * total_w
		var kind := "llano"
		for k in style:
			pick -= float(style[k])
			if pick <= 0.0:
				kind = k
				break
		var seg := _segment(kind, rng, grade, hills)
		var seg_len: float = seg[0]
		var dh: float = seg[1]
		if cur + dh > H_MAX or cur + dh < H_MIN:
			dh = -dh
		dh = clampf(cur + dh, H_MIN, H_MAX) - cur
		var wav: float = seg[2]
		var amp: float = seg[3]
		var flat_top: float = seg[4]
		var i0 := int((x - X0) / STEP)
		var i1 := mini(n - 1, int((x + seg_len - X0) / STEP))
		for i in range(i0, i1 + 1):
			var t := float(i - i0) / maxf(1.0, float(i1 - i0))
			var tt := clampf(t / maxf(0.05, 1.0 - flat_top), 0.0, 1.0)
			var y := cur + dh * tt * tt * (3.0 - 2.0 * tt)
			if amp != 0.0:
				y += sin(t * seg_len / wav * TAU) * amp * sin(PI * t)
			h[i] = y
		cur += dh
		x += seg_len
	# 2) Obstáculos (llanos fijos) repartidos por la ruta
	var mounds: Array = []
	var bridges: Array = []
	var every: float = m.get("obst_every", 0.0)
	var kinds: Array = []
	if not m.get("mounds", []).is_empty():
		kinds.append("m")
	if not m.get("bridges", []).is_empty():
		kinds.append("b")
	if every > 0.0 and not kinds.is_empty():
		var ox := 3800.0 + rng.randf_range(0.0, every * 0.4)
		var turn := rng.randi() % kinds.size()
		while ox < end_a - 2600.0:
			if kinds[turn % kinds.size()] == "m":
				mounds.append(snappedf(ox, STEP))
			else:
				bridges.append(snappedf(ox, STEP))
			turn += 1 if rng.randf() < 0.75 else 0
			ox += every * rng.randf_range(0.6, 1.4)
	# 2b) Áreas de servicio: gasolinera (también vale para descansar) cada 3-4 km y un área de descanso
	# entre medias. Llanas, como los obstáculos, y lejos de ellos.
	var stops: Array = []
	var sx := KM_PX * rng.randf_range(2.6, 3.4)
	var flip := rng.randf() < 0.5
	while sx < end_a - KM_PX * 1.2:
		var px := _clear_spot(sx, mounds + bridges, end_a)
		if px > 0.0:
			stops.append({"x": snappedf(px, STEP), "kind": "fuel",
				"price": snappedf(FUEL_PRICE * rng.randf_range(0.92, 1.12), 0.01)})
		var rx := sx + KM_PX * rng.randf_range(1.4, 1.9) * (1.0 if flip else 0.8)
		if rx < end_a - KM_PX * 1.0:
			var rp := _clear_spot(rx, mounds + bridges, end_a)
			if rp > 0.0:
				stops.append({"x": snappedf(rp, STEP), "kind": "rest"})
		flip = not flip
		sx += KM_PX * rng.randf_range(3.0, 4.0)
	stops.sort_custom(func(a, b): return a.x < b.x)
	var fixed := PackedByteArray()
	fixed.resize(n)
	var fv := PackedFloat32Array()
	fv.resize(n)
	for i in n:
		var xi := X0 + i * STEP
		if xi <= START_FLAT - 300.0 or xi >= end_a - 1200.0:      # llegada a la descarga en llano
			fixed[i] = 1
			fv[i] = 0.0
	var flat_xs: Array = mounds + bridges
	for st in stops:
		flat_xs.append(st.x)
	for ox in flat_xs:
		var level := clampf(h[int((ox - X0) / STEP)], H_MIN, H_MAX)
		for i in range(int((ox - OBST_HALF - X0) / STEP), int((ox + OBST_HALF - X0) / STEP) + 1):
			fixed[i] = 1
			fv[i] = level
	# 3) Rampa máxima: envolvente desde los tramos fijos y límite de pendiente entre muestras
	var d := grade * 0.9 * STEP
	var hi := PackedFloat32Array()
	var lo := PackedFloat32Array()
	hi.resize(n)
	lo.resize(n)
	var ch := 1.0e9
	var cl := -1.0e9
	for i in n:
		ch += d
		cl -= d
		if fixed[i]:
			ch = fv[i]
			cl = fv[i]
		hi[i] = ch
		lo[i] = cl
	ch = 1.0e9
	cl = -1.0e9
	for i in range(n - 1, -1, -1):
		ch += d
		cl -= d
		if fixed[i]:
			ch = fv[i]
			cl = fv[i]
		hi[i] = minf(hi[i], ch)
		lo[i] = maxf(lo[i], cl)
		h[i] = clampf(h[i], lo[i], hi[i])
	for i in range(1, n):
		h[i] = clampf(h[i], h[i - 1] - d, h[i - 1] + d)
	for i in range(n - 2, -1, -1):
		h[i] = clampf(h[i], h[i + 1] - d, h[i + 1] + d)
	# Suavizado (media móvil: nunca aumenta la pendiente)
	for _p in 3:
		var sm := h.duplicate()
		for i in range(2, n - 2):
			sm[i] = (h[i - 2] + h[i - 1] + h[i] + h[i + 1] + h[i + 2]) * 0.2
		h = sm
	# 4) Baches: hoyos, lomos y tramos de "tabla de lavar" (no en zonas fijas)
	var bump := PackedFloat32Array()
	bump.resize(n)
	var rough: float = 0.0 if "--sin-baches" in OS.get_cmdline_user_args() else float(m.get("rough", 1.0))
	var bx := START_FLAT + rng.randf_range(200.0, 600.0)
	while bx < end_a - 200.0 and rough > 0.0:
		var i := int((bx - X0) / STEP)
		var kind_r := rng.randf()
		var w := 0.0
		if not fixed[i]:
			if kind_r < 0.45:                       # hoyo
				w = rng.randf_range(60.0, 140.0)
				_add_bump(bump, bx, w, -rng.randf_range(2.5, 4.5 + rough))
			elif kind_r < 0.8:                      # lomo suave
				w = rng.randf_range(90.0, 220.0)
				_add_bump(bump, bx, w, rng.randf_range(2.0, 3.5 + rough))
			else:                                   # tabla de lavar
				w = rng.randf_range(400.0, 1100.0)
				var a := rng.randf_range(1.0, 1.5 + rough * 0.6)
				var k := 0.0
				while k < w:
					if not fixed[mini(n - 1, int((bx + k - X0) / STEP))]:
						_add_bump(bump, bx + k, 80.0, a)
					k += 90.0
		bx += w + rng.randf_range(250.0, 1100.0) / rough
	# 5) Obras con semáforo: un carril cortado cada 2-3 km, lejos de obstáculos, paradas, salida y llegada
	var works: Array = []
	var wx := KM_PX * rng.randf_range(1.1, 1.7)
	while wx < end_a - 3500.0:
		var okw := true
		for o in flat_xs:
			if absf(wx - float(o)) < 2400.0:
				okw = false
		if okw:
			works.append({"x": snappedf(wx, STEP), "phase": rng.randf_range(0.0, 18.0)})
		wx += KM_PX * rng.randf_range(2.0, 3.2)
	layout = {"key": key, "id": m.id, "seed": seed_v, "h": h, "bump": bump,
		"mounds": mounds, "bridges": bridges, "length": length, "stops": stops, "works": works}
	_road_rules(m, layout, rng)
	return layout

## Un punto cerca de `x` sin obstáculos a menos de 2,2 km de pantalla (0 si no hay sitio).
static func _clear_spot(x: float, obst: Array, end_a: float) -> float:
	for k in 12:
		var cx := x + (k / 2) * 1200.0 * (1.0 if k % 2 == 0 else -1.0)
		var ok := cx > START_FLAT + 2500.0 and cx < end_a - 3000.0
		for o in obst:
			if absf(cx - float(o)) < 2600.0:
				ok = false
		if ok:
			return cx
	return 0.0

## Agrupa valores iguales seguidos en tramos [x0, x1, valor].
static func _runs(vals: Array, ch: float) -> Array:
	var out: Array = []
	for i in vals.size():
		if not out.is_empty() and out[-1][2] == vals[i]:
			out[-1][1] = (i + 1) * ch
		else:
			out.append([i * ch, (i + 1) * ch, vals[i]])
	return out

## Pendiente media (positiva = sube) entre x y x + span.
static func _grade_at(lay: Dictionary, x: float, span: float) -> float:
	var h: PackedFloat32Array = lay.h
	var i0 := clampi(int((x - X0) / STEP), 0, h.size() - 1)
	var i1 := clampi(int((x + span - X0) / STEP), 0, h.size() - 1)
	return (h[i1] - h[i0]) / maxf(span, 1.0)

## Límites de velocidad por tramos, radares (fijos señalizados y uno móvil sin avisar) y
## avisos de cuestas para la línea de ruta.
static func _road_rules(m: Dictionary, lay: Dictionary, rng: RandomNumberGenerator) -> void:
	var length: float = lay.length
	var end_x := length - END_FLAT
	var base: int = int(m.get("vlim", 80))
	var obst: Array = lay.mounds + lay.bridges
	var CH := 1000.0
	var nch := int(ceil(length / CH))
	# 1) Fondo según el terreno: límite base o +10 en rectas llanas largas
	var terr: Array = []
	for i in nch:
		var x := i * CH
		var flat := base >= 70
		var k := -2000.0
		while k <= 3000.0 and flat:
			if absf(_grade_at(lay, x + k, 600.0)) > 0.03:
				flat = false
			k += 500.0
		terr.append(mini(90, base + 10) if flat else base)
	var zones := _runs(terr, CH)
	var changed := true
	while changed:                           # tramos de fondo cortos (< 0,5 km) toman el valor del vecino más largo
		changed = false
		for i in zones.size():
			if zones[i][1] - zones[i][0] < 10.0 * CH and zones.size() > 1:
				var j := i - 1
				if i == 0 or (i < zones.size() - 1 and zones[i + 1][1] - zones[i + 1][0] > zones[i - 1][1] - zones[i - 1][0]):
					j = i + 1
				zones[j][0] = minf(zones[i][0], zones[j][0])
				zones[j][1] = maxf(zones[i][1], zones[j][1])
				zones.remove_at(i)
				changed = true
				break
	var val: Array = []
	val.resize(nch)
	for z in zones:
		for i in range(int(z[0] / CH), mini(nch, int(z[1] / CH))):
			val[i] = z[2]
	# 2) Encima, los tramos que mandan: bajadas fuertes, áreas de servicio, obstáculos, salida y llegada
	for i in nch:
		var x := i * CH + CH * 0.5
		var lim: int = val[i]
		var steep := 0.0
		var k := -1500.0
		while k <= 2500.0:
			steep = minf(steep, _grade_at(lay, x + k, 800.0))
			k += 500.0
		if steep < -0.09:
			lim = mini(lim, base - 20)
		elif steep < -0.06:
			lim = mini(lim, base - 10)
		for st in lay.stops:
			if absf(x - float(st.x)) < 1500.0:
				lim = mini(lim, 50)
		for o in obst:
			if x > float(o) - 1800.0 and x < float(o) + 1000.0:
				lim = mini(lim, 40)
		if x < START_FLAT + 1200.0 or x > end_x - 2500.0:
			lim = mini(lim, 40)
		val[i] = maxi(40, lim)
	var limits := _runs(val, CH)
	# Tramos cortos (< 400 m) que no son una restricción puntual (obstáculo, área): se funden con el
	# vecino de límite más parecido, para que no haya una señal cada 100 m
	changed = true
	while changed:
		changed = false
		for i in limits.size():
			if limits[i][1] - limits[i][0] >= 8.0 * CH:
				continue
			var lv: int = limits[i - 1][2] if i > 0 else 999
			var rv: int = limits[i + 1][2] if i < limits.size() - 1 else 999
			if limits[i][2] < lv and limits[i][2] < rv:
				continue                      # restricción corta: se respeta
			var j := i - 1 if absi(lv - limits[i][2]) <= absi(rv - limits[i][2]) else i + 1
			if j < 0 or j >= limits.size():
				j = i + 1 if j < 0 else i - 1
			limits[j][0] = minf(limits[i][0], limits[j][0])
			limits[j][1] = maxf(limits[i][1], limits[j][1])
			limits.remove_at(i)
			changed = true
			break
	for i in range(limits.size() - 2, -1, -1):
		if limits[i][2] == limits[i + 1][2]:
			limits[i][1] = limits[i + 1][1]
			limits.remove_at(i + 1)
	lay["limits"] = limits
	# Radares: en tramos largos, a 2-3 km de pantalla del inicio del tramo; uno sin señalizar
	var radars: Array = []
	var cands: Array = []
	for z in limits:
		if z[1] - z[0] > 9000.0 and z[0] > START_FLAT + 3000.0 and z[1] < end_x - 2000.0:
			cands.append(z)
	cands.shuffle()
	var want := clampi(int(length / 60000.0), 2, 4)
	for z in cands:
		if radars.size() >= want:
			break
		radars.append({"x": snappedf(rng.randf_range(z[0] + 3500.0, z[1] - 1500.0), STEP), "kmh": z[2], "hidden": false})
	if not cands.is_empty():
		var z2: Array = cands[rng.randi() % cands.size()]
		var hx := snappedf(rng.randf_range(z2[0] + 2000.0, z2[1] - 800.0), STEP)
		var clash := false
		for r in radars:
			if absf(float(r.x) - hx) < 3000.0:
				clash = true
		if not clash:
			radars.append({"x": hx, "kmh": z2[2], "hidden": true})
	radars.sort_custom(func(a, b): return a.x < b.x)
	lay["radars"] = radars
	# Cuestas fuertes (para la línea de ruta): inicio de cada tramo empinado para la zona
	var climbs: Array = []
	var last := -1.0e9
	var thr := maxf(0.045, float(m.get("grade", 12)) * 0.006)
	var x := START_FLAT
	while x < end_x:
		var g2 := _grade_at(lay, x, 800.0)
		if absf(g2) > thr and x - last > 6000.0:
			var peak := 0.0
			var k2 := 0.0
			while k2 < 3000.0:
				var gg := _grade_at(lay, x + k2, 400.0)
				if signf(gg) == signf(g2) and absf(gg) > absf(peak):
					peak = gg
				k2 += 200.0
			climbs.append({"x": x, "pct": int(round(peak * 100.0))})
			last = x
		x += 200.0
	lay["climbs"] = climbs

## [longitud, desnivel, longitud de onda de las lomas, amplitud de las lomas, fracción final llana]
static func _segment(kind: String, rng: RandomNumberGenerator, grade: float, hills: float) -> Array:
	match kind:
		"lomas":
			# Longitud de onda larga: en las crestas cortas el camión "despegaba" a 70-80 km/h y caía de golpe
			return [rng.randf_range(3000.0, 8000.0), rng.randf_range(-60.0, 60.0), rng.randf_range(1800.0, 3200.0), rng.randf_range(30.0, 100.0) * hills, 0.0]
		"subida":
			var l := rng.randf_range(2000.0, 6000.0)
			return [l, l * grade * rng.randf_range(0.25, 0.55), 1400.0, rng.randf_range(0.0, 25.0) * hills, 0.0]
		"bajada":
			var l2 := rng.randf_range(2000.0, 6000.0)
			return [l2, -l2 * grade * rng.randf_range(0.25, 0.55), 1400.0, rng.randf_range(0.0, 25.0) * hills, 0.0]
		"rampa":
			var l3 := rng.randf_range(500.0, 1300.0)
			var up := 1.0 if rng.randf() < 0.55 else -1.0
			return [l3 + rng.randf_range(600.0, 1600.0), up * l3 * grade * rng.randf_range(0.55, 0.8), 1000.0, 0.0, 0.55]
		"meseta":
			var l4 := rng.randf_range(500.0, 1100.0)
			var up2 := 1.0 if rng.randf() < 0.5 else -1.0
			return [l4 + rng.randf_range(2000.0, 4500.0), up2 * l4 * grade * rng.randf_range(0.5, 0.75), 1000.0, 0.0, 0.7]
		"puerto":
			var l5 := rng.randf_range(8000.0, 15000.0)
			return [l5, l5 * grade * rng.randf_range(0.3, 0.45), rng.randf_range(2000.0, 3200.0), rng.randf_range(20.0, 45.0) * hills, 0.0]
		"charcas":
			return [rng.randf_range(2500.0, 6000.0), rng.randf_range(-20.0, 20.0), rng.randf_range(900.0, 1500.0), -rng.randf_range(12.0, 24.0), 0.0]
	return [rng.randf_range(1500.0, 5000.0), rng.randf_range(-30.0, 30.0), 1000.0, 0.0, 0.0]

static func _add_bump(arr: PackedFloat32Array, cx: float, w: float, a: float) -> void:
	var i0 := int((cx - w * 0.5 - X0) / STEP)
	var i1 := int((cx + w * 0.5 - X0) / STEP)
	for i in range(maxi(0, i0), mini(arr.size() - 1, i1) + 1):
		var t := ((X0 + i * STEP) - (cx - w * 0.5)) / w
		arr[i] += a * (0.5 - 0.5 * cos(t * TAU))

static func _lay(m: Dictionary) -> Dictionary:
	if layout.get("id", "") != m.id:
		build_layout(m, seed_for(m))
	return layout

static func rise(m: Dictionary, x: float) -> float:
	var lay := _lay(m)
	var h: PackedFloat32Array = lay.h
	var b: PackedFloat32Array = lay.bump
	var f := (x - X0) / STEP
	var i := clampi(int(floor(f)), 0, h.size() - 2)
	var t := clampf(f - i, 0.0, 1.0)
	return lerpf(h[i] + b[i], h[i + 1] + b[i + 1], t)

## Rampa máxima de la zona (%), garantizada por el generador.
static func max_grade(m: Dictionary) -> int:
	return int(m.get("grade", 12))

static func stops(m: Dictionary) -> Array:
	return _lay(m).get("stops", [])

static func limits(m: Dictionary) -> Array:
	return _lay(m).get("limits", [])

static func radars(m: Dictionary) -> Array:
	return _lay(m).get("radars", [])

static func works(m: Dictionary) -> Array:
	return _lay(m).get("works", [])

static func climbs(m: Dictionary) -> Array:
	return _lay(m).get("climbs", [])

## Límite de velocidad (km/h del velocímetro) en una x de la ruta.
static func limit_at(m: Dictionary, x: float) -> int:
	for z in limits(m):
		if x >= z[0] and x < z[1]:
			return int(z[2])
	return int(m.get("vlim", 80))

static func mounds(m: Dictionary) -> Array:
	return _lay(m).mounds

static func bridges(m: Dictionary) -> Array:
	return _lay(m).bridges

## Kilómetros del recorrido tal como los marca el cuentakilómetros del camión.
static func route_km(m: Dictionary) -> float:
	return float(m.length) / TruckSystems.PX_PER_KMH / 3600.0

## Firme en una x del mapa (los mapas mixtos cambian de firme al pasar al desierto).
static func surface_at(m: Dictionary, x: float) -> String:
	# Los montículos son de tierra y piedras compactadas (también en el barro, la nieve o la arena)
	if layout.get("id", "") == m.id:
		for mx in layout.mounds:
			if absf(x - float(mx)) < 420.0:
				return "tierra"
	if m.has("surface_b") and WorldArt.desert_k(x) > 0.5:
		return m.surface_b
	return m.get("surface", "asfalto")

## Texto de requisitos del mapa para el tablón.
static func req_text(m: Dictionary) -> String:
	var parts: PackedStringArray = []
	var surf: String = Tyres.SURFACES[m.surface].name
	if m.has("surface_b"):
		surf += " y " + Tyres.SURFACES[m.surface_b].name.to_lower()
	parts.append("Firme: " + surf)
	if not m.tyres_req.is_empty():
		var names: PackedStringArray = []
		for t in m.tyres_req:
			names.append("cadenas" if t == "cadenas" else "neumáticos " + Tyres.TYPES[t].name.to_lower())
		parts.append("Obligatorio: " + " o ".join(names))
	else:
		parts.append("Neumático recomendado: " + Tyres.TYPES[m.tyre_rec].name.to_lower())
	if m.get("awd_only", false):
		parts.append("Tracción total obligatoria")
	elif m.surface == "nieve":
		parts.append("Tracción total recomendada")
	parts.append("Rampa máxima del %d %%" % max_grade(m))
	parts.append("Potencia mínima %d CV por tonelada" % int(m.min_hp_t))
	return " · ".join(parts)

static func get_map(id: String) -> Dictionary:
	for m in MAPS:
		if m.id == id:
			return m
	return MAPS[0]

static func unlocked(m: Dictionary, level: int) -> bool:
	return level >= int(m.level)
