extends "res://scripts/juego_base.gd"
## Pantalla principal: elegir a qué jugar.
## Para sumar un juego: agregarlo a JUEGOS y dibujar su ícono en _icono().

const JUEGOS := [
	{"id": "piano", "nombre": "Piano", "sub": "Tocá las teclas negras", "escena": "res://scenes/piano.tscn", "color": Color("#8b5cf6")},
	{"id": "bloques", "nombre": "Bloques", "sub": "Armá líneas completas", "escena": "res://scenes/bloques.tscn", "color": Color("#f97316")},
	{"id": "memoria", "nombre": "Memoria", "sub": "Encontrá las parejas", "escena": "res://scenes/memoria.tscn", "color": Color("#10b981")},
]

var _tocado := -1


func atras() -> void:
	get_tree().quit()


func _carta(i: int) -> Rect2:
	var arriba := 250.0
	var alto := minf(260.0, (S.y - arriba - 60 - 30 * (JUEGOS.size() - 1)) / JUEGOS.size())
	return Rect2(36, arriba + i * (alto + 30), S.x - 72, alto)


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		for i in JUEGOS.size():
			if _carta(i).has_point(ev.position):
				if ev.pressed:
					_tocado = i
				elif _tocado == i:
					get_tree().change_scene_to_file.call_deferred(JUEGOS[i].escena)
				break
		if not ev.pressed:
			_tocado = -1


func _draw() -> void:
	fondo(Color("#4f46e5"), Color("#db2777"))
	for k in 12:
		var x := fposmod(k * 131.0 + t_global * 10.0 * (1 + k % 3), S.x + 80) - 40
		var y := fposmod(k * 211.0 - t_global * 25.0 * (1 + k % 2), S.y + 100) - 50
		estrella(Vector2(x, y), 10 + (k % 3) * 6, Color(1, 1, 1, 0.13))
	texto_centro("Juegos Mágicos", 140, 76, Color.WHITE, true)
	texto_centro("¿A qué jugamos?", 200, 34, Color(1, 1, 1, 0.85))
	for i in JUEGOS.size():
		var j: Dictionary = JUEGOS[i]
		var r := _carta(i)
		var baja := 6.0 if _tocado == i else 0.0
		caja(Rect2(r.position + Vector2(0, 10), r.size), Color(0, 0, 0, 0.2), 36)
		caja(Rect2(r.position + Vector2(0, baja), r.size), Color.WHITE, 36)
		var icono := Rect2(r.position + Vector2(24, 24 + baja), Vector2(r.size.y - 48, r.size.y - 48))
		caja(icono, j.color, 28)
		_icono(str(j.id), icono)
		var x := icono.end.x + 30
		texto(str(j.nombre), Vector2(x, r.get_center().y - 4 + baja), 52, Color("#1f1f2e"))
		texto(str(j.sub), Vector2(x, r.get_center().y + 46 + baja), 28, Color("#6b6b80"))
	texto("v" + str(ProjectSettings.get_setting("application/config/version", "")), Vector2(16, S.y - 16), 20, Color(1, 1, 1, 0.5))


func _icono(id: String, r: Rect2) -> void:
	var c := r.get_center()
	var u := r.size.x / 10.0
	match id:
		"piano":
			var cuerpo := r.grow(-u * 1.2)
			caja(cuerpo, Color.WHITE, int(u))
			var w := cuerpo.size.x / 4
			for k in range(1, 4):
				draw_line(Vector2(cuerpo.position.x + k * w, cuerpo.position.y), Vector2(cuerpo.position.x + k * w, cuerpo.end.y), Color(0, 0, 0, 0.15), 2)
			for par in [[0, 0.05], [2, 0.35], [1, 0.62]]:
				caja(Rect2(cuerpo.position.x + par[0] * w + 3, cuerpo.position.y + cuerpo.size.y * par[1], w - 6, cuerpo.size.y * 0.33), Color("#1b1b2b"), int(u * 0.5))
		"bloques":
			var cel := u * 1.9
			var origen := c - Vector2(cel * 1.5, cel * 1.0)
			var piezas := [
				[Vector2(0, 0), Color("#facc15")], [Vector2(1, 0), Color("#facc15")], [Vector2(2, 0), Color("#facc15")], [Vector2(1, 1), Color("#facc15")],
				[Vector2(0, 1), Color("#38bdf8")], [Vector2(0, 2), Color("#38bdf8")], [Vector2(1, 2), Color("#38bdf8")], [Vector2(2, 2), Color("#a3e635")], [Vector2(2, 1), Color("#a3e635")],
			]
			for p in piezas:
				var q := Rect2(origen + p[0] * cel, Vector2(cel, cel)).grow(-2)
				caja(q, p[1], int(u * 0.4))
				draw_rect(Rect2(q.position + Vector2(4, 4), Vector2(q.size.x - 8, 4)), Color(1, 1, 1, 0.5))
		"memoria":
			var tw := u * 3.6
			var th := u * 5.0
			var a := Rect2(c + Vector2(-tw - u * 0.3, -th / 2 + u * 0.4), Vector2(tw, th))
			var b := Rect2(c + Vector2(u * 0.3, -th / 2 - u * 0.4), Vector2(tw, th))
			caja(a, Color("#6d28d9"), int(u * 0.7), Color.WHITE, 4)
			texto_en("?", a, int(u * 3.5), Color.WHITE)
			caja(b, Color.WHITE, int(u * 0.7))
			estrella(b.get_center(), u * 1.5, Color("#facc15"))
