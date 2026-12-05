class_name Parade
extends Control
## Desfile de camiones de la pantalla de título y del menú: cada camión rueda por una carretera con
## baches suaves; las ruedas giran a la velocidad que toca (distancia / radio) y la carrocería va
## sobre una suspensión de muelle y amortiguador por eje, así se ve cómo trabaja en cada bache.

const SPEED := 72.0            # px/s en pantalla
const TRUCK_H := 150.0         # alto del camión en pantalla (con ruedas)
const ROAD_W := 120.0          # alto de la franja de carretera
const SURFACE := 0.375         # línea de apoyo en la textura de carretera (como en el juego)
const FREQ := 1.5              # Hz: frecuencia propia de la suspensión
const ZETA := 0.28             # amortiguación

var showcase: Array = []
var _i := 0
var _road: Line2D
var _truck: Node2D
var _body: Node2D
var _wheels: Array = []        # [Sprite2D, x local en el chasis, grupo (0 trasero / 1 delantero), radio]
var _x := 0.0
var _len := 0.0                # largo del camión en pantalla
var _wb := 0.0                 # batalla (eje trasero → delantero) en pantalla
var _rear_off := 0.0           # x del eje trasero respecto a la trasera del camión
var _k := 1.0
var _cy_off := 0.0             # y del centro de la rueda respecto al origen de la carrocería
var _susp := [[0.0, 0.0], [0.0, 0.0]]   # [desplazamiento, velocidad] trasero y delantero
var _spin := 0.0
var _t := 0.0
var _smoke: CPUParticles2D
var _ground_y := 0.0
var _seed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.full_rect(self)
	_seed = randf() * 100.0
	_road = Line2D.new()
	var rt := "res://art/themes/asphalt_road.webp"
	_road.texture = load(rt if ResourceLoader.exists(rt) else "res://art/road.png")
	_road.texture_mode = Line2D.LINE_TEXTURE_TILE
	_road.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_road.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_road.width = ROAD_W
	add_child(_road)
	_truck = Node2D.new()
	add_child(_truck)
	resized.connect(_build_road)
	_build_road.call_deferred()
	_next.call_deferred()

## Altura del firme (px hacia arriba) en la x de pantalla: ondulación larga + baches y juntas.
func ground_h(x: float) -> float:
	var h := 3.0 * sin((x + _seed * 50.0) * 0.006) + 1.5 * sin(x * 0.017 + _seed)
	# Baches cortos cada ~260 px (badenes de 60 px de largo)
	var p := fposmod(x + _seed * 13.0, 260.0)
	if p < 60.0:
		h += 5.0 * sin(PI * p / 60.0)
	# Junta de dilatación (escalón pequeño) cada ~420 px
	var q := fposmod(x + _seed * 7.0, 420.0)
	if q < 14.0:
		h -= 2.5 * sin(PI * q / 14.0)
	return h

func _build_road() -> void:
	_ground_y = size.y - 58.0
	var pts := PackedVector2Array()
	var x := -40.0
	while x <= size.x + 40.0:
		pts.append(Vector2(x, _ground_y - ground_h(x)))
		x += 6.0
	_road.points = pts
	_road.position.y = (0.5 - SURFACE) * ROAD_W

func _next() -> void:
	for c in _truck.get_children():
		c.queue_free()
	_wheels.clear()
	if showcase.is_empty():
		return
	var spec := TruckDB.get_spec(showcase[_i % showcase.size()])
	_i += 1
	if spec.is_empty():
		return
	var a: Dictionary = spec.art
	var tex := TruckDB.texture(spec)
	var r_tex: float = float(a.r) * TruckDB.WHEEL_FILL
	_k = TRUCK_H / (float(a.cy) + r_tex)
	_len = tex.get_width() * _k
	var rear_x: float = float(a.arches[0]) * _k
	var front_x: float = float(a.arches[a.arches.size() - 1]) * _k
	_rear_off = rear_x
	_wb = front_x - rear_x
	_cy_off = float(a.cy) * _k
	var wtex: Texture2D = load("res://art/wheel.png")
	var nfront := 2 if spec.axles == 4 else 1
	for i in a.arches.size():
		var ws := Sprite2D.new()
		ws.texture = wtex
		ws.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var rr := r_tex * _k
		ws.scale = Vector2.ONE * (2.0 * rr / wtex.get_width())
		_truck.add_child(ws)
		_wheels.append([ws, float(a.arches[i]) * _k, 1 if i >= a.arches.size() - nfront else 0, rr])
	_body = Node2D.new()
	_truck.add_child(_body)
	var bs := Sprite2D.new()
	bs.texture = tex
	bs.centered = false
	bs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bs.scale = Vector2(_k, _k)
	bs.position = Vector2(-rear_x, -_cy_off)     # origen de la carrocería = centro del paso de rueda trasero
	_body.add_child(bs)
	# Humo del escape
	_smoke = CPUParticles2D.new()
	var st = a.get("stack")
	_smoke.position = (Vector2(st[0], st[1]) * _k - Vector2(rear_x, _cy_off)) if st != null else Vector2(-rear_x * 0.6, -6.0)
	_smoke.texture = VehicleArt.smoke_texture()
	_smoke.amount = 24
	_smoke.lifetime = 1.6
	_smoke.direction = Vector2(-0.4, -1) if st != null else Vector2(-1, 0.1)
	_smoke.spread = 16
	_smoke.initial_velocity_min = 30
	_smoke.initial_velocity_max = 55
	_smoke.gravity = Vector2(-40, -15)
	_smoke.scale_amount_min = 0.25
	_smoke.scale_amount_max = 0.45
	var grad := Gradient.new()
	grad.set_color(0, Color(0.35, 0.35, 0.35, 0.35))
	grad.set_color(1, Color(0.7, 0.7, 0.7, 0.0))
	_smoke.color_ramp = grad
	_smoke.local_coords = false
	_body.add_child(_smoke)
	# El primero ya aparece en pantalla; los siguientes entran por la izquierda
	_x = 140.0 if _i == 1 else -_len - 30.0
	_susp = [[0.0, 0.0], [0.0, 0.0]]

func _process(delta: float) -> void:
	if _wheels.is_empty():
		return
	_t += delta
	var dt := minf(delta, 1.0 / 30.0)
	_x += SPEED * dt
	_spin += SPEED * dt
	var rear_x := _x + _rear_off
	# Centro de cada rueda sobre el firme (y de pantalla); media por grupo para la suspensión
	var grp_y := [0.0, 0.0]
	var grp_n := [0, 0]
	for w in _wheels:
		var wx: float = _x + w[1]
		var wy: float = _ground_y - ground_h(wx) - w[3]
		w[0].position = Vector2(wx, wy)
		w[0].rotation = _spin / w[3]               # sin patinar: giro = distancia / radio
		grp_y[w[2]] += wy
		grp_n[w[2]] += 1
	var om := TAU * FREQ
	for g in 2:
		var target: float = grp_y[g] / maxi(1, grp_n[g])
		var s: Array = _susp[g]
		if s[0] == 0.0 and s[1] == 0.0:
			s[0] = target
		var acc: float = -om * om * (s[0] - target) - 2.0 * ZETA * om * s[1]
		s[1] += acc * dt
		s[0] += s[1] * dt
	# Carrocería: apoyada en los dos ejes, con un temblor leve del motor
	var yr: float = _susp[0][0]
	var yf: float = _susp[1][0]
	var shake := sin(_t * 150.0) * 0.25
	_body.position = Vector2(rear_x, yr + shake)
	_body.rotation = atan2(yf - yr, _wb)
	if _x > size.x + 40.0:
		_next()
