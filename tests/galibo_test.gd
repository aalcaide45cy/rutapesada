extends Node
## Prueba (--galibo, con --plano): altura de la cabina (dibujo y colisión) y del remolque sobre el suelo.
var m
var t := 0.0
func _physics_process(delta):
	if m == null:
		m = get_tree().current_scene
		return
	t += delta
	if t < 4.0:
		return
	var tr = m.truck
	var gx: float = tr.chassis.global_position.x
	var gy: float = m.height_at(gx)
	var top := 1.0e9
	for c in tr.chassis.get_children():
		if c is CollisionShape2D and not c.disabled and c.shape is RectangleShape2D:
			top = minf(top, (tr.chassis.to_global(c.position - Vector2(0, c.shape.size.y * 0.5))).y)
		elif c is CollisionPolygon2D:
			for p in c.polygon:
				top = minf(top, tr.chassis.to_global(p).y)
	if m.spec.is_empty():
		print("GALIBO hace falta --truck=<id>")
		get_tree().quit()
		return
	var roof: Vector2 = tr.chassis.to_global(m._light_pos.markers[1] - Vector2(0, 6.0 * TruckDB.scale_of(m.spec)))
	var bed_top: float = m.trailer.bed.to_global(Vector2(Trailer.BED_LEN * 0.5, -81.0)).y
	print("GALIBO susp=%.0f cabina_colision=%.1f luces_techo=%.1f remolque=%.1f" % [tr.susp_len, gy - top, gy - roof.y, m.height_at(m.trailer.bed.global_position.x) - bed_top])
	get_tree().quit()
