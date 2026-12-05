extends Node
## Música de fondo (autoload "Music"). Va siempre por el bus "Musica", así que el control de
## Opciones → Sonido → Música la sube, la baja o la silencia sin tocar el motor ni los efectos.
##
## Temas en res://audio/music/ (ogg o mp3):
##   menu_*.ogg   → pantalla de título, menús y base
##   drive_*.ogg  → conduciendo
## Se mezclan al azar sin repetir el último, con fundido entre temas y, conduciendo, una pausa
## de silencio entre canciones para que no canse (como una radio que no está siempre sonando).

const DIR := "res://audio/music/"
const FADE := 2.5

var context := ""                       # "menu" o "drive"
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _tracks := {"menu": [], "drive": []}
var _last := ""
var _gap := 0.0                         # silencio restante antes del siguiente tema
var _tw: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # sigue sonando con el juego en pausa
	Settings.load_all()
	Settings.apply_audio()
	_a = _player()
	_b = _player()
	_scan()

func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = Settings.BUS_MUSIC
	p.volume_db = -80.0
	add_child(p)
	p.finished.connect(_on_finished.bind(p))
	return p

func _scan() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	var seen := {}
	for f in d.get_files():
		# En el juego exportado los ficheros aparecen como .import / .remap
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if seen.has(name) or not (name.ends_with(".ogg") or name.ends_with(".mp3")):
			continue
		seen[name] = true
		for k in _tracks:
			if name.begins_with(k + "_"):
				_tracks[k].append(DIR + name)

func has_music() -> bool:
	return not (_tracks.menu.is_empty() and _tracks.drive.is_empty())

## Cambia de ambiente musical ("menu" / "drive"). Si ya está en ese, no corta la canción.
func play_context(ctx: String) -> void:
	if ctx == context and (_a.playing or _b.playing or _gap > 0.0):
		return
	context = ctx
	_gap = 0.0
	next_track()

## Salta al siguiente tema (tecla F2 conduciendo).
func next_track() -> void:
	var list: Array = _tracks.get(context, [])
	if list.is_empty():
		list = _tracks.menu if context == "drive" else _tracks.drive
	if list.is_empty():
		return
	var pick: String = list[randi() % list.size()]
	if list.size() > 1:
		while pick == _last:
			pick = list[randi() % list.size()]
	_last = pick
	var st: AudioStream = load(pick)
	if st == null:
		return
	if st is AudioStreamOggVorbis or st is AudioStreamMP3:
		st.loop = false
	# Fundido cruzado: el que suena baja, el otro entra
	var old := _a if _a.playing else null
	var nw := _b if old == _a else _a
	nw.stream = st
	nw.volume_db = -40.0
	nw.play()
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel()
	_tw.tween_property(nw, "volume_db", 0.0, FADE)
	if old:
		_tw.tween_property(old, "volume_db", -60.0, FADE)
		_tw.chain().tween_callback(old.stop)

func stop(fade := FADE) -> void:
	context = ""
	_gap = 0.0
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel()
	for p in [_a, _b]:
		if p.playing:
			_tw.tween_property(p, "volume_db", -60.0, fade)
	_tw.chain().tween_callback(func():
		_a.stop()
		_b.stop())

func now_playing() -> String:
	return _last.get_file().get_basename()

func _on_finished(_p: AudioStreamPlayer) -> void:
	if context == "":
		return
	# En los menús enlaza enseguida; conduciendo deja un rato de silencio (solo motor y carretera)
	_gap = 2.0 if context == "menu" else randf_range(20.0, 45.0)

func _process(delta: float) -> void:
	if _gap > 0.0:
		_gap -= delta
		if _gap <= 0.0 and context != "":
			next_track()
