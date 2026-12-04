extends Node
## Graba una demo del sonido del motor a WAV con la simulación real:
## arranque, ralentí, acelerones en punto muerto, salida a fondo con cambios, retención con
## freno de escape y frenada. Uso: godot --headless --fixed-fps 120 -- --audio-demo --plano
var m
var rec: EngineAudio
var t := 0.0
var total := 0.0
var step := 0
var samples := PackedFloat32Array()
var frac := 0.0
var throttle := 0.0
var brake := false

func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		rec = EngineAudio.new()
		m.truck.shifted.connect(func(_g): rec.gear_shift())
		m.truck.air_purged.connect(func(): rec.air_hiss(0.5))
		m.truck.brake_released.connect(rec.air_hiss)
		m.sys.blink_tick.connect(rec.click)
		m.sys.coolant = 80.0
		return
	t += delta
	total += delta
	var tr = m.truck
	var kmh: float = absf(tr.speed()) / TruckSystems.PX_PER_KMH
	throttle = 0.0
	match step:
		0:
			if t > 0.5: m.sys.ignition(); step = 1; t = 0
		1:
			if t > 2.6: m.sys.ignition(); step = 2; t = 0       # arrancar
		2:
			if t > 4.0: step = 3; t = 0                          # ralentí
		3:
			throttle = 1.0 if (t < 0.7 or (t > 2.0 and t < 2.5)) else 0.0   # acelerones en N
			if t > 4.0:
				tr.air = [9.5, 9.5]
				m.handbrake = false; tr.selector_up(); tr.selector_up(); step = 4; t = 0
		4:
			throttle = 1.0                                       # salida a fondo
			if kmh > 62.0 or t > 26.0: step = 5; t = 0
		5:
			if t > 3.0: tr.retarder = 1; step = 6; t = 0        # retención y freno de escape
		6:
			if t > 4.0: tr.retarder = 0; step = 7; t = 0
		7:
			brake = true
			if kmh < 0.5 and t > 1.0: brake = false; step = 8; t = 0
		8:
			if t > 3.5: _save(); get_tree().quit()
	if step >= 3:
		if throttle > 0.0: Input.action_press("accelerate")
		else: Input.action_release("accelerate")
		if brake: Input.action_press("brake")
		else: Input.action_release("brake")
	var a = m.audio
	for p in ["rpm", "engine_load", "load_signal", "boost", "exhaust_brake", "retarder_on", "speed_kmh", "gear_ratio", "bump", "compressor", "running", "cranking", "horn", "air_horn", "rain", "warning"]:
		rec.set(p, a.get(p))
	rec.volume = 0.9
	frac += EngineAudio.RATE * delta
	var n := int(frac)
	frac -= n
	for v in rec.fill(n, delta):
		samples.append(v.x)

func _save():
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(EngineAudio.RATE)
	wav.stereo = false
	wav.data = data
	var path := "user://demo_motor.wav"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wav="): path = arg.substr(6)
	wav.save_to_wav(path)
	print("WAV guardado: %s (%.1f s)" % [path, samples.size() / EngineAudio.RATE])
