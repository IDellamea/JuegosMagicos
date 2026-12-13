extends "res://scripts/juego_base.gd"
## Bloques (juego 2): caen piezas de 4 cuadraditos; al completar una fila, desaparece.
## Controles grandes abajo: izquierda, girar, derecha y bajar (mantener = baja rápido).
## Tocar el tablero también gira la pieza.

const ANCHO := 10
const ALTO := 18
const COLORES := [Color("#38bdf8"), Color("#facc15"), Color("#a855f7"), Color("#22c55e"), Color("#ef4444"), Color("#3b82f6"), Color("#f97316")]
## Forma de cada pieza: tamaño de su cuadro y celdas ocupadas.
const FORMAS := [
	[4, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]],  # I
	[2, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]],  # O
	[3, [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]],  # T
	[3, [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)]],  # S
	[3, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)]],  # Z
	[3, [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]],  # J
	[3, [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]],  # L
]
const PUNTOS_LINEAS := [0, 100, 300, 500, 800]

enum Estado { JUGANDO, FIN }
enum Boton { IZQ, GIRAR, DER, BAJAR }

var estado := Estado.JUGANDO
var tablero: Array = []        # ALTO filas de ANCHO enteros (-1 = vacío, si no índice de color)
var tipo := 0
var celdas: Array[Vector2i] = []
var n := 3
var pos := Vector2i.ZERO
var siguiente := 0
var bolsa: Array = []
var puntos := 0
var lineas := 0
var caida := 0.0               # tiempo acumulado hasta el próximo paso
var apoyo := 0.0               # tiempo apoyada antes de fijarse
var filas_borrando: Array = []
var t_borrado := 0.0
var apretados := {}            # índice de dedo -> botón
var repetir := {}              # botón -> tiempo hasta repetir
var record_nuevo := false
var botones_fin := {}
var parlantes: Array[AudioStreamPlayer] = []
var parlante_i := 0


func _ready() -> void:
	super()
	for i in 6:
		var a := AudioStreamPlayer.new()
		a.volume_db = -4
		add_child(a)
		parlantes.append(a)
	empezar()


func nota(midi: int) -> void:
	var p := "res://notas/%d.wav" % midi
	if not ResourceLoader.exists(p):
		return
	var a := parlantes[parlante_i]
	parlante_i = (parlante_i + 1) % parlantes.size()
	a.stream = load(p)
	a.play()


func empezar() -> void:
	tablero.clear()
	for y in ALTO:
		var fila := []
		fila.resize(ANCHO)
		fila.fill(-1)
		tablero.append(fila)
	puntos = 0
	lineas = 0
	bolsa.clear()
	filas_borrando.clear()
	record_nuevo = false
	siguiente = _sacar()
	nueva_pieza()
	estado = Estado.JUGANDO


func nivel() -> int:
	return 1 + lineas / 8


func intervalo() -> float:
	return maxf(0.1, 0.85 - (nivel() - 1) * 0.07)


func _sacar() -> int:
	if bolsa.is_empty():
		bolsa = [0, 1, 2, 3, 4, 5, 6]
		bolsa.shuffle()
	return bolsa.pop_back()


func nueva_pieza() -> void:
	tipo = siguiente
	siguiente = _sacar()
	n = FORMAS[tipo][0]
	celdas.assign(FORMAS[tipo][1])
	pos = Vector2i((ANCHO - n) / 2, -1 if tipo == 0 else 0)
	caida = 0.0
	apoyo = 0.0
	if not cabe(celdas, pos):
		terminar()


func cabe(cs: Array[Vector2i], p: Vector2i) -> bool:
	for c in cs:
		var x := c.x + p.x
		var y := c.y + p.y
		if x < 0 or x >= ANCHO or y >= ALTO:
			return false
		if y >= 0 and tablero[y][x] != -1:
			return false
	return true


func mover(dx: int, dy: int) -> bool:
	var p := pos + Vector2i(dx, dy)
	if cabe(celdas, p):
		pos = p
		if dx != 0:
			apoyo = 0.0
		return true
	return false


func girar() -> void:
	if tipo == 1:
		return
	var nuevas: Array[Vector2i] = []
	for c in celdas:
		nuevas.append(Vector2i(n - 1 - c.y, c.x))
	# si choca, probar corriéndola un poco para los costados (así gira contra las paredes)
	for dx in [0, -1, 1, -2, 2]:
		for dy in [0, -1]:
			if cabe(nuevas, pos + Vector2i(dx, dy)):
				celdas = nuevas
				pos += Vector2i(dx, dy)
				apoyo = 0.0
				return


func fijar() -> void:
	for c in celdas:
		var y := c.y + pos.y
		if y < 0:
			terminar()
			return
		tablero[y][c.x + pos.x] = tipo
	nota(48)
	filas_borrando.clear()
	for y in ALTO:
		if not tablero[y].has(-1):
			filas_borrando.append(y)
	if filas_borrando.is_empty():
		nueva_pieza()
	else:
		t_borrado = 0.0
		var k := filas_borrando.size()
		puntos += PUNTOS_LINEAS[k] * nivel()
		lineas += k
		for i in k + 1:
			nota([72, 76, 79, 84, 88][i])


func borrar_filas() -> void:
	for y in filas_borrando:
		tablero.remove_at(y)
		var fila := []
		fila.resize(ANCHO)
		fila.fill(-1)
		tablero.insert(0, fila)
	filas_borrando.clear()
	nueva_pieza()


func terminar() -> void:
	estado = Estado.FIN
	var mejor := int(progreso.get_value("bloques", "record", 0))
	record_nuevo = puntos > mejor and puntos > 0
	progreso.set_value("bloques", "record", maxi(mejor, puntos))
	guardar()
	Input.vibrate_handheld(200)


func estrellas() -> int:
	return 3 if lineas >= 30 else (2 if lineas >= 15 else (1 if lineas >= 5 else 0))


func _process(delta: float) -> void:
	super(delta)
	if estado != Estado.JUGANDO:
		return
	if not filas_borrando.is_empty():
		t_borrado += delta
		if t_borrado > 0.3:
			borrar_filas()
		return
	# botones mantenidos: repetir movimiento
	for b in repetir.keys():
		repetir[b] -= delta
		if repetir[b] <= 0.0:
			repetir[b] = 0.07
			_accion(b)
	var rapido := repetir.has(Boton.BAJAR)
	caida += delta
	var paso := 0.04 if rapido else intervalo()
	if caida >= paso:
		caida = 0.0
		if mover(0, 1):
			apoyo = 0.0
			if rapido:
				puntos += 1
	if not cabe(celdas, pos + Vector2i(0, 1)):
		apoyo += delta
		if apoyo > (0.15 if rapido else 0.5):
			fijar()


func _accion(b: int) -> void:
	match b:
		Boton.IZQ:
			mover(-1, 0)
		Boton.DER:
			mover(1, 0)
		Boton.GIRAR:
			girar()


# ------------------------------------------------------------------ pantalla

## Corrimiento extra arriba (por la X y la zona segura del teléfono).
func extra_arriba() -> float:
	return margen_arriba() - 18.0


func celda() -> float:
	return floorf(minf((S.x - 72 - 190) / ANCHO, (S.y - 130 - 250 - extra_arriba()) / ALTO))


func rect_tablero() -> Rect2:
	var c := celda()
	return Rect2(24, 126 + extra_arriba(), c * ANCHO, c * ALTO)


func rect_boton(b: int) -> Rect2:
	var w := (S.x - 24 * 5) / 4
	var h := 180.0
	return Rect2(24 + b * (w + 24), S.y - h - 34, w, h)


func _input(ev: InputEvent) -> void:
	if not ev is InputEventScreenTouch:
		return
	var p: Vector2 = ev.position
	if estado == Estado.FIN:
		if ev.pressed:
			if botones_fin.get("otra", Rect2()).has_point(p):
				empezar()
			elif botones_fin.get("menu", Rect2()).has_point(p):
				ir_al_selector()
		return
	if ev.pressed:
		if toca_salir(p):
			ir_al_selector()
			return
		for b in 4:
			if rect_boton(b).grow(10).has_point(p):
				apretados[ev.index] = b
				_accion(b)
				repetir[b] = 0.2 if b != Boton.GIRAR else 9999.0
				if b == Boton.BAJAR:
					caida = 1.0
				return
		if rect_tablero().has_point(p):
			girar()
	else:
		if apretados.has(ev.index):
			repetir.erase(apretados[ev.index])
			apretados.erase(ev.index)


func _cuadrito(r: Rect2, col: Color) -> void:
	caja(r.grow(-1.5), col, 7)
	draw_rect(Rect2(r.position + Vector2(5, 4), Vector2(r.size.x - 10, 4)), Color(1, 1, 1, 0.45))
	draw_rect(Rect2(r.position + Vector2(4, r.size.y - 8), Vector2(r.size.x - 8, 4)), Color(0, 0, 0, 0.15))


func _draw() -> void:
	fondo(Color("#1e1b4b"), Color("#7c2d12"))
	texto("Bloques", Vector2(28, 82 + extra_arriba()), 54, Color.WHITE)
	dibujar_salir(Color.WHITE)
	var tr := rect_tablero()
	var c := celda()
	caja(tr.grow(8), Color(0, 0, 0, 0.35), 16)
	for y in ALTO:
		for x in ANCHO:
			var r := Rect2(tr.position + Vector2(x, y) * c, Vector2(c, c))
			draw_rect(r.grow(-1), Color(1, 1, 1, 0.04))
			var v: int = tablero[y][x]
			if v != -1:
				if y in filas_borrando:
					var parpadeo := int(t_borrado * 20) % 2 == 0
					_cuadrito(r, Color.WHITE if parpadeo else COLORES[v])
				else:
					_cuadrito(r, COLORES[v])
	if estado == Estado.JUGANDO and filas_borrando.is_empty():
		# sombra: dónde va a caer
		var fantasma := pos
		while cabe(celdas, fantasma + Vector2i(0, 1)):
			fantasma.y += 1
		for k in celdas:
			var cell := k + fantasma
			if cell.y >= 0:
				var col: Color = COLORES[tipo]
				caja(Rect2(tr.position + Vector2(cell) * c, Vector2(c, c)).grow(-3), Color(col.r, col.g, col.b, 0.18), 7, Color(col.r, col.g, col.b, 0.6), 2)
		for k in celdas:
			var cell := k + pos
			if cell.y >= 0:
				_cuadrito(Rect2(tr.position + Vector2(cell) * c, Vector2(c, c)), COLORES[tipo])

	# panel derecho
	var px := tr.end.x + 24
	var pw := S.x - px - 24
	var caja_sig := Rect2(px, tr.position.y - 8, pw, pw)
	caja(caja_sig, Color(1, 1, 1, 0.12), 20)
	texto("Sigue", Vector2(px, caja_sig.position.y + 38), 28, Color(1, 1, 1, 0.8), pw, HORIZONTAL_ALIGNMENT_CENTER)
	var cs := minf(pw / 5.0, 34.0)
	var forma: Array = FORMAS[siguiente][1]
	var minimo := Vector2(9, 9)
	var maximo := Vector2(-9, -9)
	for k in forma:
		minimo = minimo.min(Vector2(k))
		maximo = maximo.max(Vector2(k))
	var medida := (maximo - minimo + Vector2.ONE) * cs
	var origen := caja_sig.get_center() + Vector2(0, 18) - medida / 2 - minimo * cs
	for k in forma:
		_cuadrito(Rect2(origen + Vector2(k) * cs, Vector2(cs, cs)), COLORES[siguiente])
	var y0 := caja_sig.end.y + 60
	for dato in [["Puntos", str(puntos)], ["Líneas", str(lineas)], ["Nivel", str(nivel())], ["Récord", str(int(progreso.get_value("bloques", "record", 0)))]]:
		texto(dato[0], Vector2(px, y0), 26, Color(1, 1, 1, 0.7), pw, HORIZONTAL_ALIGNMENT_CENTER)
		texto(dato[1], Vector2(px, y0 + 48), 44, Color.WHITE, pw, HORIZONTAL_ALIGNMENT_CENTER)
		y0 += 120

	# botones
	var colores_b := [Color("#3b82f6"), Color("#a855f7"), Color("#3b82f6"), Color("#f97316")]
	for b in 4:
		var r := rect_boton(b)
		var hundido := repetir.has(b)
		var rr := Rect2(r.position + Vector2(0, 6 if hundido else 0), r.size)
		if not hundido:
			caja(Rect2(r.position + Vector2(0, 8), r.size), colores_b[b].darkened(0.35), 30)
		caja(rr, colores_b[b], 30)
		_flecha(b, rr.get_center(), minf(rr.size.x, rr.size.y) * 0.28)

	if estado == Estado.FIN:
		var frases := ["¡Buen intento!", "¡Muy bien!", "¡Genial!", "¡Sos una estrella!"]
		botones_fin = ventana_fin(frases[estrellas()], "Líneas: %d" % lineas, estrellas(), str(puntos),
			"¡RÉCORD NUEVO!" if record_nuevo else "Récord: %d" % int(progreso.get_value("bloques", "record", 0)),
			record_nuevo, Color("#f97316"), "Juegos")


func _flecha(b: int, c: Vector2, t: float) -> void:
	var blanco := Color.WHITE
	match b:
		Boton.IZQ:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-t, 0), c + Vector2(t * 0.7, -t), c + Vector2(t * 0.7, t)]), blanco)
		Boton.DER:
			draw_colored_polygon(PackedVector2Array([c + Vector2(t, 0), c + Vector2(-t * 0.7, -t), c + Vector2(-t * 0.7, t)]), blanco)
		Boton.BAJAR:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, t), c + Vector2(-t, -t * 0.7), c + Vector2(t, -t * 0.7)]), blanco)
		Boton.GIRAR:
			draw_arc(c, t * 0.8, -PI * 0.9, PI * 0.6, 32, blanco, t * 0.32, true)
			var punta := c + Vector2(cos(PI * 0.6), sin(PI * 0.6)) * t * 0.8
			draw_colored_polygon(PackedVector2Array([punta + Vector2(-t * 0.5, -t * 0.1), punta + Vector2(t * 0.35, -t * 0.45), punta + Vector2(t * 0.25, t * 0.45)]), blanco)
