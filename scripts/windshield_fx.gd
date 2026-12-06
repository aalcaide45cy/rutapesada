class_name WindshieldFx
extends Control
## Parabrisas mojado: la lluvia va dejando agua en "la luna" (la pantalla), que emborrona y
## deforma la vista; los limpiaparabrisas (dos escobillas que se ven barriendo desde abajo)
## la despejan a su paso. Sin limpias, con lluvia fuerte acaba casi sin verse nada.
##
## El agua es una rejilla de baja resolución (GRID) que se sube como textura a un shader: más agua
## = más desenfoque (mipmaps de la pantalla) + refracción con el relieve del agua.

const GRID := Vector2i(112, 63)
const STROKE := 0.62            # s que tarda una pasada (ida o vuelta)
const PAUSE_INT := 2.6          # s de pausa en intermitente

var env: WorldEnv
var sys: TruckSystems
var truck: Truck
var water := PackedFloat32Array()
var drops: Array = []           # gotas recientes (brillos): [pos, radio, vida]
var phase := -1.0               # 0..2 durante un ciclo (0→1 sube, 1→2 baja); -1 = parado abajo
var _pause := 0.0
var _img: Image
var _tex: ImageTexture
var _rect: ColorRect
var _rng := RandomNumberGenerator.new()
var _prev_ang := [0.0, 0.0]

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D water_tex : filter_linear;
uniform vec2 texel;
void fragment() {
	float w = texture(water_tex, UV).r;
	float gx = texture(water_tex, UV + vec2(texel.x, 0.0)).r - texture(water_tex, UV - vec2(texel.x, 0.0)).r;
	float gy = texture(water_tex, UV + vec2(0.0, texel.y)).r - texture(water_tex, UV - vec2(0.0, texel.y)).r;
	vec2 uv = SCREEN_UV + vec2(gx, gy) * 0.018;
	vec3 c = textureLod(screen_tex, uv, w * 4.0).rgb;
	c = mix(c, c * 0.88 + vec3(0.06, 0.07, 0.08), w * 0.55);
	COLOR = vec4(c, smoothstep(0.02, 0.35, w));
}
"""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	water.resize(GRID.x * GRID.y)
	_img = Image.create(GRID.x, GRID.y, false, Image.FORMAT_RF)
	_tex = ImageTexture.create_from_image(_img)
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	mat.set_shader_parameter("water_tex", _tex)
	mat.set_shader_parameter("texel", Vector2(1.0 / GRID.x, 1.0 / GRID.y))
	_rect.material = mat
	add_child(_rect)

## Posición de la escobilla (0 = abajo en reposo, 1 = arriba del todo) para animar también los
## limpias dibujados en la cabina del camión.
func wiper_pos() -> float:
	if phase < 0.0:
		return 0.0
	return sin(clampf(phase * 0.5, 0.0, 1.0) * PI)

func _pivots() -> Array:
	var base := size.y - 238.0
	return [Vector2(size.x * 0.24, base), Vector2(size.x * 0.62, base)]

func _blade_len() -> float:
	return size.y * 0.58

func _ang(p: float) -> float:
	# Reposo tumbada hacia la izquierda (PI); arriba del todo pasa la vertical (≈ 1,8·PI)
	return PI + p * PI * 0.82

func _process(delta: float) -> void:
	if env == null:
		return
	delta = minf(delta, 0.1)
	var rain := env.rain
	var v := absf(truck.speed()) / TruckSystems.PX_PER_KMH if truck else 0.0
	# Lluvia que golpea la luna (más cuanto más rápido vas)
	if rain > 0.03:
		var n := int(rain * (140.0 + v * 3.0) * delta + _rng.randf())
		for i in n:
			var c := Vector2i(_rng.randi_range(0, GRID.x - 1), _rng.randi_range(0, GRID.y - 1))
			var amt := _rng.randf_range(0.25, 0.7)
			_add(c, amt)
			if _rng.randf() < 0.5:
				_add(c + Vector2i(1, 0), amt * 0.5)
				_add(c + Vector2i(0, 1), amt * 0.5)
				_add(c + Vector2i(1, 1), amt * 0.35)
			if drops.size() < 180:
				drops.append([Vector2((c.x + 0.5) * size.x / GRID.x, (c.y + 0.5) * size.y / GRID.y), _rng.randf_range(2.5, 6.0), 1.0])
	# El agua se escurre hacia abajo (y hacia atrás con la velocidad) y se seca sin lluvia
	var dry := (0.25 if rain < 0.03 else 0.0) * delta
	var mist := rain * 0.02 * delta          # película fina de agua que empaña poco a poco
	var flow := clampf((0.6 + v * 0.02) * delta, 0.0, 0.5)
	for y in range(GRID.y - 2, -1, -1):
		for x in GRID.x:
			var i := y * GRID.x + x
			var w := water[i] + mist
			water[i] = minf(1.0, w)
			if w <= 0.0:
				continue
			if w > 0.45:
				var mv := (w - 0.45) * flow
				water[i] -= mv
				water[i + GRID.x] = minf(1.0, water[i + GRID.x] + mv)
			water[i] = maxf(0.0, water[i] - dry)
	_update_wipers(delta)
	# Brillos de gotas (se borran al pasar la escobilla o se apagan solos)
	for d in drops:
		d[2] -= delta * 0.15
		d[0].y += delta * 4.0 * d[1]
	drops = drops.filter(func(d): return d[2] > 0.0 and d[0].y < size.y - 230.0)
	# Subir el agua al shader
	_img.set_data(GRID.x, GRID.y, false, Image.FORMAT_RF, water.to_byte_array())
	_tex.update(_img)
	queue_redraw()

func _add(c: Vector2i, amt: float) -> void:
	if c.x < 0 or c.y < 0 or c.x >= GRID.x or c.y >= GRID.y:
		return
	var i := c.y * GRID.x + c.x
	water[i] = minf(1.0, water[i] + amt)

func _update_wipers(delta: float) -> void:
	var mode := sys.wipers if sys else 0
	if phase >= 0.0:
		phase += delta / STROKE
		if phase >= 2.0:
			phase = -1.0
			_pause = PAUSE_INT if mode == 1 else 0.0
	elif mode > 0:
		_pause -= delta
		if mode >= 2:
			_pause = 0.0                    # al pasar a rápido no espera la pausa del intermitente
		if _pause <= 0.0:
			phase = 0.0
	# Barrido: limpia las celdas entre el ángulo anterior y el actual de cada escobilla
	var a := _ang(wiper_pos())
	var piv := _pivots()
	var L := _blade_len()
	for k in 2:
		var a0: float = _prev_ang[k]
		if absf(a - a0) > 0.0001:
			var lo := minf(a, a0) - 0.04
			var hi := maxf(a, a0) + 0.04
			var p: Vector2 = piv[k]
			var cell := Vector2(size.x / GRID.x, size.y / GRID.y)
			for y in GRID.y:
				for x in GRID.x:
					var c := Vector2((x + 0.5) * cell.x, (y + 0.5) * cell.y) - p
					var r := c.length()
					if r < L * 0.18 or r > L:
						continue
					var ang := fposmod(c.angle() - PI, TAU) + PI
					if ang >= lo and ang <= hi:
						water[y * GRID.x + x] *= 0.08
			for d in drops:
				var dc: Vector2 = d[0] - p
				var da := fposmod(dc.angle() - PI, TAU) + PI
				if dc.length() < L and da >= lo and da <= hi:
					d[2] = 0.0
		_prev_ang[k] = a

func _draw() -> void:
	for d in drops:
		var al: float = clampf(d[2], 0.0, 1.0) * 0.55
		draw_circle(d[0], d[1], Color(0.8, 0.86, 0.95, al * 0.5))
		draw_circle(d[0] + Vector2(-d[1] * 0.35, -d[1] * 0.35), d[1] * 0.35, Color(1, 1, 1, al))
	# Escobillas: brazo fino + goma, vistas desde dentro (siluetas)
	if phase >= 0.0 or (sys and sys.wipers > 0):
		var a := _ang(wiper_pos())
		var dir := Vector2.from_angle(a)
		var nrm := dir.orthogonal()
		var L := _blade_len()
		for p in _pivots():
			draw_line(p, p + dir * L * 0.55, Color(0.04, 0.04, 0.05, 0.92), 6.0)
			var b0: Vector2 = p + dir * L * 0.2 + nrm * 5.0
			var b1: Vector2 = p + dir * L + nrm * 5.0
			draw_line(b0, b1, Color(0.03, 0.03, 0.04, 0.95), 9.0)
			draw_line(b0 + nrm * 3.0, b1 + nrm * 3.0, Color(0.2, 0.2, 0.22, 0.6), 2.0)
			draw_circle(p, 9.0, Color(0.05, 0.05, 0.06, 0.95))
