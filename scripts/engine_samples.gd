class_name EngineSamples
extends Node
## Motor con sonido grabado: bucles de un diésel de 6 cilindros a rpm fijas (generados con Higgsfield)
## que se mezclan y se afinan en tiempo real según las rpm y la carga, como en los simuladores.
##
## Rejilla de capas:
##            600     900      1300      1800 rpm
##   gas:    idle    on_lo    on_mid    on_hi
##   sin gas: idle   off_lo   off_mid   off_hi
## Cada capa suena a su velocidad natural en su rpm y se acelera o frena (pitch) al alejarse.
## El volumen de cada capa sale de un fundido triangular entre rpm vecinas y de la carga.
## EngineAudio (sintetizado) sigue poniendo turbo, aire, frenos, caja, rodadura, etc.

const DIR := "res://audio/engine/"
const RPM_POINTS := [600.0, 900.0, 1300.0, 1800.0]
const ON := ["idle", "on_lo", "on_mid", "on_hi"]
const OFF := ["idle", "off_lo", "off_mid", "off_hi"]

var rpm := 0.0
var load_signal := 0.0
var running := false
var volume := 0.8                # 0..1 (lo multiplica el bus "Motor")

var _players := {}               # nombre -> AudioStreamPlayer
var _load_s := 0.0
var _rpm_s := 0.0
var _life := 0.0                 # 0 = parado, 1 = en marcha (fundido al arrancar/parar)

func _ready() -> void:
	for n in ["idle", "on_lo", "on_mid", "on_hi", "off_lo", "off_mid", "off_hi"]:
		var st: AudioStream = load(DIR + n + ".ogg")
		if st is AudioStreamOggVorbis:
			st.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = Settings.BUS_ENGINE if AudioServer.get_bus_index(Settings.BUS_ENGINE) >= 0 else "Master"
		p.volume_db = -80.0
		add_child(p)
		# Cada bucle empieza en un punto distinto para que no "laten" a la vez
		p.play(randf() * 2.0)
		_players[n] = p

static func available() -> bool:
	return ResourceLoader.exists(DIR + "idle.ogg")

func _process(delta: float) -> void:
	_life = move_toward(_life, 1.0 if running else 0.0, delta * (3.0 if running else 1.6))
	var r_target := rpm if running else rpm * 0.9
	_rpm_s = lerpf(_rpm_s, r_target, clampf(delta * 18.0, 0.0, 1.0))
	_load_s = lerpf(_load_s, clampf(load_signal, -1.0, 1.0) if running else -1.0, clampf(delta * 8.0, 0.0, 1.0))
	var r := maxf(_rpm_s, 250.0)
	var on_w := clampf(0.15 + _load_s * 1.1, 0.0, 1.0)
	var gains := {}
	for k in RPM_POINTS.size():
		var w := _tri(r, k)
		gains[ON[k]] = gains.get(ON[k], 0.0) + w * on_w
		gains[OFF[k]] = gains.get(OFF[k], 0.0) + w * (1.0 - on_w)
	# Más fuerza con carga; al retener suena más apagado
	var level := volume * _life * (0.75 + 0.35 * maxf(_load_s, 0.0))
	for n in _players:
		var p: AudioStreamPlayer = _players[n]
		var g: float = gains.get(n, 0.0) * level
		p.volume_db = linear_to_db(g) if g > 0.0005 else -80.0
		var native: float = RPM_POINTS[_index_of(n)]
		p.pitch_scale = clampf(r / native, 0.45, 1.8)

## Fundido triangular (de potencia constante) entre los puntos de rpm vecinos.
func _tri(r: float, k: int) -> float:
	var pts := RPM_POINTS
	var c: float = pts[k]
	if r <= c:
		if k == 0:
			return 1.0
		var a: float = pts[k - 1]
		return sin(clampf((r - a) / (c - a), 0.0, 1.0) * PI * 0.5) if r > a else 0.0
	if k == pts.size() - 1:
		return 1.0
	var b: float = pts[k + 1]
	return cos(clampf((r - c) / (b - c), 0.0, 1.0) * PI * 0.5) if r < b else 0.0

func _index_of(n: String) -> int:
	var i := ON.find(n)
	return i if i >= 0 else OFF.find(n)
