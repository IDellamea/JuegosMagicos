extends "res://scripts/juego_base.gd"
## Memoria (juego 3): cartas dadas vuelta; se dan vuelta de a dos buscando parejas.
## Se elige con qué jugar (dibujos, números o letras) y cuántas cartas.

enum Estado { ELEGIR, JUGANDO, FIN }

const TIPOS := ["Dibujos", "Números", "Letras"]
const TAMANOS := [[3, 4], [4, 4], [4, 5]]   # columnas, filas
const DIBUJOS := ["estrella", "corazon", "circulo", "triangulo", "cuadrado", "rombo", "luna", "sol", "flor", "casa"]
const COLORES := [Color("#f59e0b"), Color("#ef4444"), Color("#3b82f6"), Color("#22c55e"), Color("#f97316"), Color("#a855f7"), Color("#0ea5e9"), Color("#eab308"), Color("#ec4899"), Color("#14b8a6")]

var estado := Estado.ELEGIR
var tipo := 0
var tamano := 0
var cartas: Array = []      # {valor, color, abierta, hecha, giro}
var abiertas: Array = []    # índices de las cartas dadas vuelta este turno
var espera := 0.0
var intentos := 0
var parejas := 0
var fin_en := -1.0
var record_nuevo := false
var botones_fin := {}
var chispas: Array = []     # {pos, t}
var parlantes: Array[AudioStreamPlayer] = []
var parlante_i := 0


func _ready() -> void:
	super()
	tipo = int(progreso.get_value("memoria", "tipo", 0))
	tamano = int(progreso.get_value("memoria", "tamano", 0))
	for i in 4:
		var a := AudioStreamPlayer.new()
		add_child(a)
		parlantes.append(a)


func atras() -> void:
	if estado == Estado.ELEGIR:
		ir_al_selector()
	else:
		estado = Estado.ELEGIR


func nota(midi: int) -> void:
	var p := "res://notas/%d.wav" % midi
	if ResourceLoader.exists(p):
		var a := parlantes[parlante_i]
		parlante_i = (parlante_i + 1) % parlantes.size()
		a.stream = load(p)
		a.play()


func empezar() -> void:
	progreso.set_value("memoria", "tipo", tipo)
	progreso.set_value("memoria", "tamano", tamano)
	guardar()
	var total: int = TAMANOS[tamano][0] * TAMANOS[tamano][1]
	parejas = total / 2
	var valores := []
	match tipo:
		0:
			valores = DIBUJOS.duplicate()
		1:
			for k in range(1, 11):
				valores.append(str(k))
		2:
			for k in "ABCDEFGHIJKLMNOPRSTUVZ":
				valores.append(k)
	valores.shuffle()
	var colores := COLORES.duplicate()
	colores.shuffle()
	cartas.clear()
	for k in parejas:
		for _v in 2:
			cartas.append({"valor": valores[k], "color": colores[k % colores.size()], "abierta": false, "hecha": false, "giro": 0.0})
	cartas.shuffle()
	abiertas.clear()
	intentos = 0
	espera = 0.0
	fin_en = -1.0
	chispas.clear()
	record_nuevo = false
	estado = Estado.JUGANDO


func hechas() -> int:
	return cartas.filter(func(c): return c.hecha).size() / 2


func estrellas() -> int:
	if intentos <= ceili(parejas * 1.5):
		return 3
	return 2 if intentos <= ceili(parejas * 2.2) else 1


func _process(delta: float) -> void:
	super(delta)
	for c in cartas:
		var meta := 1.0 if (c.abierta or c.hecha) else 0.0
		c.giro = move_toward(c.giro, meta, delta * 4.5)
	for ch in chispas:
		ch.t += delta
	chispas = chispas.filter(func(ch): return ch.t < 0.8)
	if estado != Estado.JUGANDO:
		return
	if espera > 0.0:
		espera -= delta
		if espera <= 0.0:
			for i in abiertas:
				cartas[i].abierta = false
			abiertas.clear()
	if fin_en >= 0.0:
		fin_en -= delta
		if fin_en < 0.0:
			terminar()


func tocar(i: int) -> void:
	var c: Dictionary = cartas[i]
	if c.hecha or c.abierta or espera > 0.0 or abiertas.size() >= 2:
		return
	c.abierta = true
	abiertas.append(i)
	nota(60 + abiertas.size() * 4)
	if abiertas.size() == 2:
		intentos += 1
		var a: Dictionary = cartas[abiertas[0]]
		var b: Dictionary = cartas[abiertas[1]]
		if a.valor == b.valor:
			a.hecha = true
			b.hecha = true
			for k in abiertas:
				chispas.append({"pos": rect_carta(k).get_center(), "t": 0.0})
			abiertas.clear()
			nota(72)
			nota(76)
			nota(79)
			if hechas() == parejas:
				fin_en = 0.9
		else:
			espera = 1.1


func terminar() -> void:
	estado = Estado.FIN
	var clave := "menos_intentos_%d" % parejas
	var mejor := int(progreso.get_value("memoria", clave, 0))
	record_nuevo = mejor == 0 or intentos < mejor
	if record_nuevo:
		progreso.set_value("memoria", clave, intentos)
	guardar()


# ------------------------------------------------------------------ pantalla

## Corrimiento extra arriba (por la X y la zona segura del teléfono).
func extra_arriba() -> float:
	return margen_arriba() - 18.0


func rect_carta(i: int) -> Rect2:
	var cols: int = TAMANOS[tamano][0]
	var filas: int = TAMANOS[tamano][1]
	var arriba := 190.0 + extra_arriba()
	var sep := 16.0
	var w := (S.x - 48 - sep * (cols - 1)) / cols
	var h := (S.y - arriba - 40 - sep * (filas - 1)) / filas
	h = minf(h, w * 1.35)
	w = minf(w, h / 1.1)
	var total := Vector2(w * cols + sep * (cols - 1), h * filas + sep * (filas - 1))
	var origen := Vector2((S.x - total.x) / 2, arriba + (S.y - arriba - 40 - total.y) / 2)
	return Rect2(origen + Vector2(i % cols, i / cols) * Vector2(w + sep, h + sep), Vector2(w, h))


func rect_opcion(fila: int, k: int) -> Rect2:
	var w := (S.x - 48 - 2 * 20) / 3
	var y := (380.0 if fila == 0 else 640.0) + extra_arriba()
	return Rect2(24 + k * (w + 20), y, w, 150)


func rect_jugar() -> Rect2:
	return Rect2(S.x / 2 - 220, 900 + extra_arriba(), 440, 150)


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventScreenTouch and ev.pressed):
		return
	var p: Vector2 = ev.position
	match estado:
		Estado.ELEGIR:
			if toca_volver(p):
				ir_al_selector()
			for k in 3:
				if rect_opcion(0, k).has_point(p):
					tipo = k
				if rect_opcion(1, k).has_point(p):
					tamano = k
			if rect_jugar().has_point(p):
				empezar()
		Estado.JUGANDO:
			if toca_salir(p):
				estado = Estado.ELEGIR
				return
			for i in cartas.size():
				if rect_carta(i).has_point(p):
					tocar(i)
					return
		Estado.FIN:
			if botones_fin.get("otra", Rect2()).has_point(p):
				empezar()
			elif botones_fin.get("menu", Rect2()).has_point(p):
				estado = Estado.ELEGIR


func _draw() -> void:
	fondo(Color("#065f46"), Color("#1e3a8a"))
	if estado == Estado.ELEGIR:
		_dibujar_elegir()
		return
	texto("Memoria", Vector2(28, 82 + extra_arriba()), 54, Color.WHITE)
	texto("Parejas: %d de %d    Intentos: %d" % [hechas(), parejas, intentos], Vector2(28, 150 + extra_arriba()), 30, Color(1, 1, 1, 0.85))
	dibujar_salir(Color.WHITE)
	for i in cartas.size():
		_dibujar_carta(i)
	for ch in chispas:
		var a: float = ch.t / 0.8
		for k in 8:
			var ang := TAU * k / 8.0 + a
			estrella(ch.pos + Vector2(cos(ang), sin(ang)) * (30 + 110 * a), 14 * (1.0 - a) + 2, Color(1, 0.85, 0.2, 1.0 - a))
	if estado == Estado.FIN:
		var frases := ["", "¡Muy bien!", "¡Genial!", "¡Qué memoria!"]
		var mejor := int(progreso.get_value("memoria", "menos_intentos_%d" % parejas, 0))
		botones_fin = ventana_fin(frases[estrellas()], "Intentos", estrellas(), str(intentos),
			"¡RÉCORD NUEVO!" if record_nuevo else "Mejor: %d intentos" % mejor, record_nuevo, Color("#10b981"))


func _dibujar_elegir() -> void:
	dibujar_volver()
	texto_centro("Memoria", 170 + extra_arriba(), 76, Color.WHITE, true)
	texto_centro("¿Con qué jugamos?", 340 + extra_arriba(), 36, Color.WHITE)
	texto_centro("¿Cuántas cartas?", 600 + extra_arriba(), 36, Color.WHITE)
	var nombres_t := ["12", "16", "20"]
	for k in 3:
		for fila in 2:
			var r := rect_opcion(fila, k)
			var elegido := (tipo if fila == 0 else tamano) == k
			caja(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.25), 26)
			caja(r, Color.WHITE if elegido else Color(1, 1, 1, 0.18), 26, Color("#facc15"), 6 if elegido else 0)
			var col := Color("#1f1f2e") if elegido else Color.WHITE
			if fila == 0:
				var icono := Rect2(r.position.x, r.get_center().y - 52, r.size.x, 60)
				match k:
					0:
						estrella(icono.get_center(), 28, Color("#f59e0b"))
					1:
						texto_en("123", icono, 40, col)
					2:
						texto_en("ABC", icono, 40, col)
				texto_en(TIPOS[k], Rect2(r.position + Vector2(0, 80), Vector2(r.size.x, 60)), 30, col)
			else:
				texto_en(nombres_t[k], r, 60, col)
	boton(rect_jugar(), Color("#facc15"), "¡Jugar!", 60, 40)


func _dibujar_carta(i: int) -> void:
	var c: Dictionary = cartas[i]
	var r := rect_carta(i)
	var g: float = c.giro
	var escala := absf(cos(g * PI))
	var w := r.size.x * maxf(escala, 0.02)
	var rr := Rect2(r.get_center().x - w / 2, r.position.y, w, r.size.y)
	var radio := int(minf(18.0, w / 2))
	caja(Rect2(rr.position + Vector2(0, 6), rr.size), Color(0, 0, 0, 0.25), radio)
	if g < 0.5:
		# dorso
		caja(rr, Color("#6d28d9"), radio, Color.WHITE, 4)
		if escala > 0.3:
			texto_en("?", rr, int(r.size.y * 0.4), Color(1, 1, 1, 0.9))
	else:
		caja(rr, Color("#fffbeb") if c.hecha else Color.WHITE, radio, Color("#facc15") if c.hecha else Color.TRANSPARENT, 5 if c.hecha else 0)
		if escala > 0.3:
			var cara := Rect2(rr.get_center() - Vector2(r.size.x, r.size.x) * 0.36 * Vector2(escala, 1), Vector2(r.size.x, r.size.x) * 0.72 * Vector2(escala, 1))
			if tipo == 0:
				_dibujo(str(c.valor), cara, c.color)
			else:
				texto_en(str(c.valor), Rect2(rr.position.x, rr.position.y, rr.size.x, rr.size.y), int(r.size.x * 0.55), c.color)


func _dibujo(nombre: String, r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var t := minf(r.size.x, r.size.y) / 2
	match nombre:
		"estrella":
			estrella(c, t, Color("#f59e0b"))
		"corazon":
			corazon(c + Vector2(0, t * 0.1), t * 1.9, Color("#ef4444"))
		"circulo":
			draw_circle(c, t * 0.85, Color("#3b82f6"))
		"triangulo":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -t * 0.9), c + Vector2(t * 0.95, t * 0.75), c + Vector2(-t * 0.95, t * 0.75)]), Color("#22c55e"))
		"cuadrado":
			caja(Rect2(c - Vector2(t, t) * 0.75, Vector2(t, t) * 1.5), Color("#f97316"), int(t * 0.15))
		"rombo":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -t), c + Vector2(t * 0.7, 0), c + Vector2(0, t), c + Vector2(-t * 0.7, 0)]), Color("#a855f7"))
		"luna":
			draw_circle(c, t * 0.85, Color("#eab308"))
			draw_circle(c + Vector2(t * 0.45, -t * 0.25), t * 0.7, Color.WHITE)
		"sol":
			for k in 8:
				var ang := TAU * k / 8.0
				draw_line(c + Vector2(cos(ang), sin(ang)) * t * 0.6, c + Vector2(cos(ang), sin(ang)) * t, Color("#f59e0b"), t * 0.16, true)
			draw_circle(c, t * 0.5, Color("#facc15"))
		"flor":
			for k in 5:
				var ang := TAU * k / 5.0 - PI / 2
				draw_circle(c + Vector2(cos(ang), sin(ang)) * t * 0.5, t * 0.36, Color("#ec4899"))
			draw_circle(c, t * 0.3, Color("#facc15"))
		"casa":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -t * 0.95), c + Vector2(t * 0.95, -t * 0.1), c + Vector2(-t * 0.95, -t * 0.1)]), Color("#dc2626"))
			draw_rect(Rect2(c + Vector2(-t * 0.7, -t * 0.1), Vector2(t * 1.4, t * 0.95)), Color("#14b8a6"))
			draw_rect(Rect2(c + Vector2(-t * 0.18, t * 0.35), Vector2(t * 0.36, t * 0.5)), Color("#7c2d12"))
