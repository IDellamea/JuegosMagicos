extends "res://scripts/juego_base.gd"
## Piano (juego 1): menú de canciones, juego (teclas negras que bajan) y resultados.
## Todo se dibuja por código; no hay anuncios ni compras ni conexión salvo el actualizador.

const Canciones := preload("res://scripts/canciones.gd")
const CARRILES := 4
const VIDAS := 3

enum Estado { MENU, LISTO, JUGANDO, FIN }

var estado := Estado.MENU

# --- sonido
var sonidos := {}
var parlantes: Array[AudioStreamPlayer] = []
var parlante_i := 0

# --- menú
var menu_scroll := 0.0
var menu_toque := Vector2.ZERO
var menu_arrastra := false
var menu_toque_activo := false

# --- partida
var cancion: Dictionary
var notas := PackedInt32Array()
var filas: Array = []          # cada fila: {carril, tocada, fallada, t}
var base := 0                  # primera fila sin resolver
var scroll := 0.0
var scroll_vuelta := 0.0       # a dónde vuelve la pantalla tras un error
var vel := 1.6                 # filas por segundo
var aciertos := 0
var vidas := VIDAS
var estrellas := 0
var congelado := 0.0
var flashes: Array = []        # toques en blanco: {rect, t}
var anillos: Array = []        # efecto al tocar: {pos, t}
var avisos: Array = []         # textos flotantes: {texto, t}
var record_nuevo := false
var botones_fin := {}


func _ready() -> void:
	super()
	for midi in range(45, 89):
		var p := "res://notas/%d.wav" % midi
		if ResourceLoader.exists(p):
			sonidos[midi] = load(p)
	for i in 12:
		var a := AudioStreamPlayer.new()
		add_child(a)
		parlantes.append(a)


func atras() -> void:
	if estado == Estado.MENU:
		ir_al_selector()
	else:
		estado = Estado.MENU


func tocar_nota(midi: int) -> void:
	if not sonidos.has(midi):
		return
	var a := parlantes[parlante_i]
	parlante_i = (parlante_i + 1) % parlantes.size()
	a.stream = sonidos[midi]
	a.play()


# ====================================================================== partida

func empezar(c: Dictionary) -> void:
	cancion = c
	notas = Canciones.notas_midi(c)
	filas.clear()
	base = 0
	scroll = 0.0
	vel = float(c.vel)
	aciertos = 0
	vidas = VIDAS
	estrellas = 0
	congelado = 0.0
	flashes.clear()
	anillos.clear()
	avisos.clear()
	record_nuevo = false
	estado = Estado.LISTO


func fila(i: int) -> Dictionary:
	while filas.size() <= i:
		var anterior: int = filas[-1].carril if filas.size() > 0 else -1
		var c := randi() % CARRILES
		while c == anterior:
			c = randi() % CARRILES
		filas.append({"carril": c, "tocada": false, "fallada": false, "t": 0.0})
	return filas[i]


func alto_tecla() -> float:
	return S.y / 4.0


func y_fila(i: int) -> float:
	return S.y - (i + 2) * alto_tecla() + scroll


func ancho_carril() -> float:
	return S.x / CARRILES


## Corrimiento extra arriba (por la X y la zona segura del teléfono).
func extra_arriba() -> float:
	return margen_arriba() - 18.0


## Alto de la franja blanca de arriba (vidas, puntos y estrellas).
func alto_franja() -> float:
	return 176.0 + extra_arriba()


func _process(delta: float) -> void:
	super(delta)
	for lista in [flashes, anillos, avisos]:
		for e in lista:
			e.t += delta
	flashes = flashes.filter(func(e): return e.t < 0.5)
	anillos = anillos.filter(func(e): return e.t < 0.4)
	avisos = avisos.filter(func(e): return e.t < 1.4)

	if estado == Estado.JUGANDO:
		if congelado > 0.0:
			congelado -= delta
			scroll = lerpf(scroll, scroll_vuelta, minf(1.0, delta * 10.0))
			if congelado <= 0.0 and vidas <= 0:
				terminar()
		else:
			var vuelta := aciertos / maxi(1, notas.size())
			var velocidad := vel * (1.0 + 0.15 * vuelta) + 0.004 * (aciertos % maxi(1, notas.size()))
			scroll += velocidad * alto_tecla() * delta
			while fila(base).tocada or fila(base).fallada:
				base += 1
			if y_fila(base) > S.y - alto_tecla() * 0.2:
				var f := fila(base)
				f.fallada = true
				f.t = 0.0
				perder_vida(y_fila(base) - (S.y - alto_tecla()))
	queue_redraw()


func perder_vida(retroceso: float) -> void:
	vidas -= 1
	congelado = 1.0 if vidas <= 0 else 0.8
	scroll_vuelta = scroll - maxf(0.0, retroceso)
	Input.vibrate_handheld(120)


func tocar_en(p: Vector2) -> void:
	if congelado > 0.0:
		return
	var carril := clampi(int(p.x / ancho_carril()), 0, CARRILES - 1)
	var th := alto_tecla()
	var desde := maxi(base, int(floor(scroll / th)) - 2)
	var hasta := int(ceil((S.y + scroll) / th))
	for i in range(desde, hasta + 1):
		var f := fila(i)
		if f.tocada or f.fallada or f.carril != carril:
			continue
		var y := y_fila(i)
		if p.y >= y - th * 0.2 and p.y <= y + th * 1.2:
			acertar(i)
			return
	# toque en la franja de arriba (vidas, puntos) o cerca de la X: no cuenta como error
	if p.y < alto_franja() or rect_salir().grow(30).has_point(p):
		return
	# toque en blanco: se marca en rojo la celda tocada
	var desfase := fposmod(scroll, th)
	var celda_y := floorf((p.y - desfase) / th) * th + desfase
	flashes.append({"rect": Rect2(carril * ancho_carril(), celda_y, ancho_carril(), th), "t": 0.0})
	perder_vida(0.0)


func acertar(i: int) -> void:
	var f := fila(i)
	f.tocada = true
	f.t = t_global
	tocar_nota(notas[aciertos % notas.size()])
	aciertos += 1
	anillos.append({"pos": Vector2((f.carril + 0.5) * ancho_carril(), y_fila(i) + alto_tecla() * 0.5), "t": 0.0})
	if aciertos % notas.size() == 0 and estrellas < 3:
		estrellas += 1
		avisos.append({"texto": "¡Estrella!" if estrellas < 3 else "¡3 estrellas!", "t": 0.0})
	elif aciertos % notas.size() == 0:
		avisos.append({"texto": "¡Increíble!", "t": 0.0})
	if estado == Estado.LISTO:
		estado = Estado.JUGANDO


func terminar() -> void:
	estado = Estado.FIN
	var id := str(cancion.id)
	var mejor := int(progreso.get_value(id, "record", 0))
	record_nuevo = aciertos > mejor and aciertos > 0
	progreso.set_value(id, "record", maxi(mejor, aciertos))
	progreso.set_value(id, "estrellas", maxi(int(progreso.get_value(id, "estrellas", 0)), estrellas))
	guardar()


# ====================================================================== entrada

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var p: Vector2 = ev.position
		match estado:
			Estado.MENU:
				if ev.pressed and toca_volver(p):
					ir_al_selector()
				elif ev.pressed:
					menu_toque = p
					menu_arrastra = false
					menu_toque_activo = true
				elif menu_toque_activo:
					menu_toque_activo = false
					if not menu_arrastra:
						_menu_click(p)
			Estado.LISTO, Estado.JUGANDO:
				if ev.pressed:
					if toca_salir(p):
						estado = Estado.MENU
					elif estado == Estado.LISTO:
						var f := fila(0)
						var r := Rect2(f.carril * ancho_carril(), y_fila(0), ancho_carril(), alto_tecla())
						if r.grow(20).has_point(p):
							acertar(0)
					else:
						tocar_en(p)
			Estado.FIN:
				if ev.pressed:
					if botones_fin.get("otra", Rect2()).has_point(p):
						empezar(cancion)
					elif botones_fin.get("menu", Rect2()).has_point(p):
						estado = Estado.MENU
	elif ev is InputEventScreenDrag and estado == Estado.MENU and menu_toque_activo:
		if ev.position.distance_to(menu_toque) > 18:
			menu_arrastra = true
		if menu_arrastra:
			menu_scroll = clampf(menu_scroll - ev.relative.y, 0.0, _menu_scroll_max())


# ====================================================================== menú

const MENU_ARRIBA := 250.0
const CARTA_ALTO := 132.0
const CARTA_SEP := 20.0


func _menu_scroll_max() -> float:
	var total := MENU_ARRIBA + extra_arriba() + Canciones.LISTA.size() * (CARTA_ALTO + CARTA_SEP) + 60
	return maxf(0.0, total - S.y)


func _carta(i: int) -> Rect2:
	return Rect2(36, MENU_ARRIBA + extra_arriba() + i * (CARTA_ALTO + CARTA_SEP) - menu_scroll, S.x - 72, CARTA_ALTO)


func _menu_click(p: Vector2) -> void:
	for i in Canciones.LISTA.size():
		if _carta(i).has_point(p):
			empezar(Canciones.LISTA[i])
			return


# ====================================================================== dibujo

func _draw() -> void:
	match estado:
		Estado.MENU:
			_dibujar_menu()
		_:
			_dibujar_juego()
			if estado == Estado.FIN:
				_dibujar_fin()


func _texto(t: String, pos: Vector2, tam: int, col: Color, ancho := -1.0, alin := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, t, alin, ancho, tam, col)


func _texto_centro(t: String, y: float, tam: int, col: Color, sombra := false) -> void:
	if sombra:
		draw_string(font, Vector2(3, y + 3), t, HORIZONTAL_ALIGNMENT_CENTER, S.x, tam, Color(0, 0, 0, 0.35))
	draw_string(font, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, S.x, tam, col)


func _caja(r: Rect2, col: Color, radio := 24, borde := Color.TRANSPARENT, grosor := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radio)
	if grosor > 0:
		sb.border_color = borde
		sb.set_border_width_all(grosor)
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _estrella(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var ang := -PI / 2 + k * PI / 5
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, col)


func _corazon(c: Vector2, tam: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 32:
		var t := TAU * k / 32.0
		var x := 16 * pow(sin(t), 3)
		var y := -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
		pts.append(c + Vector2(x, y) * tam / 32.0)
	draw_colored_polygon(pts, col)


func _dibujar_fondo(arriba: Color, abajo: Color) -> void:
	var pasos := 24
	for k in pasos:
		var a := float(k) / pasos
		draw_rect(Rect2(0, S.y * a, S.x, S.y / pasos + 1), arriba.lerp(abajo, a))


func _dibujar_menu() -> void:
	_dibujar_fondo(Color("#6d28d9"), Color("#db2777"))
	# notas musicales flotando de fondo
	for k in 9:
		var x := fposmod(k * 97.0 + t_global * 12.0 * (1 + k % 3), S.x + 80) - 40
		var y := fposmod(k * 173.0 - t_global * 30.0 * (1 + k % 2), S.y + 100) - 50
		var cn := Color(1, 1, 1, 0.12)
		draw_circle(Vector2(x, y), 14, cn)
		draw_line(Vector2(x + 12, y), Vector2(x + 12, y - 46), cn, 5)
		draw_line(Vector2(x + 12, y - 46), Vector2(x + 30, y - 32), cn, 5)
	var titulo_y := 130.0 + extra_arriba() - menu_scroll
	draw_string(font, Vector2(3, titulo_y + 4), "Teclas Mágicas", HORIZONTAL_ALIGNMENT_CENTER, S.x, 72, Color(0, 0, 0, 0.25))
	draw_string(font, Vector2(0, titulo_y), "Teclas Mágicas", HORIZONTAL_ALIGNMENT_CENTER, S.x, 72, Color.WHITE)
	_texto_centro("Elegí una canción", titulo_y + 60, 32, Color(1, 1, 1, 0.85))
	for i in Canciones.LISTA.size():
		var c: Dictionary = Canciones.LISTA[i]
		var r := _carta(i)
		if r.end.y < 0 or r.position.y > S.y:
			continue
		_caja(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.18), 28)
		_caja(r, Color.WHITE, 28)
		var col: Color = c.color
		draw_circle(r.position + Vector2(68, r.size.y / 2), 44, col)
		_texto(str(i + 1), r.position + Vector2(24, r.size.y / 2 + 17), 46, Color.WHITE, 88, HORIZONTAL_ALIGNMENT_CENTER)
		_texto(str(c.nombre), r.position + Vector2(132, 58), 38, Color("#1f1f2e"))
		var rec := int(progreso.get_value(str(c.id), "record", 0))
		var sub := Canciones.dificultad(c) + ("   ·   Récord: %d" % rec if rec > 0 else "")
		_texto(sub, r.position + Vector2(132, 102), 26, Color("#6b6b80"))
		var est := int(progreso.get_value(str(c.id), "estrellas", 0))
		for k in 3:
			var centro := Vector2(r.end.x - 130 + k * 42, r.position.y + 40)
			_estrella(centro, 19, Color("#facc15") if k < est else Color("#e5e5ee"))
	dibujar_volver()
	_texto("v" + str(ProjectSettings.get_setting("application/config/version", "")), Vector2(16, S.y - 16), 20, Color(1, 1, 1, 0.5))


func _dibujar_juego() -> void:
	var th := alto_tecla()
	var aw := ancho_carril()
	var tinte: Color = cancion.color
	_dibujar_fondo(Color.WHITE.lerp(tinte, 0.10), Color.WHITE.lerp(tinte, 0.28))
	for k in range(1, CARRILES):
		draw_line(Vector2(k * aw, 0), Vector2(k * aw, S.y), Color(0, 0, 0, 0.12), 2)

	# toques en blanco (rojo)
	for e in flashes:
		var a: float = 1.0 - e.t / 0.5
		draw_rect(e.rect, Color(0.95, 0.2, 0.25, 0.55 * a))

	# teclas
	var desde := maxi(0, int(floor(scroll / th)) - 2)
	var hasta := int(ceil((S.y + scroll) / th))
	for i in range(desde, hasta + 1):
		var f := fila(i)
		var y := y_fila(i)
		if y > S.y or y + th < 0:
			continue
		var r := Rect2(f.carril * aw + 3, y + 3, aw - 6, th - 6)
		if f.fallada:
			var parpadeo := int(t_global * 8) % 2 == 0
			_caja(r, Color("#ef4444") if parpadeo else Color("#1f1f2e"), 14)
		elif f.tocada:
			var a := clampf((t_global - f.t) / 0.25, 0.0, 1.0)
			_caja(r, Color("#1f1f2e").lerp(Color(1, 1, 1, 0.0), a * 0.85), 14)
		else:
			_caja(r, Color("#1b1b2b"), 14)
			draw_rect(Rect2(r.position + Vector2(10, 8), Vector2(r.size.x - 20, 6)), Color(1, 1, 1, 0.12))
			if i == 0 and estado == Estado.LISTO:
				var pulso := 1.0 + 0.08 * sin(t_global * 6)
				draw_string(font, Vector2(r.position.x, r.get_center().y + 16), "TOCÁ", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(40 * pulso), Color.WHITE)

	# anillos al acertar
	for e in anillos:
		var a: float = e.t / 0.4
		draw_arc(e.pos, 30 + 90 * a, 0, TAU, 40, Color(tinte.r, tinte.g, tinte.b, 1.0 - a), 8 * (1.0 - a) + 1, true)

	# franja de arriba para que se lean las vidas y los puntos
	draw_rect(Rect2(0, 0, S.x, alto_franja()), Color(1, 1, 1, 0.72))
	draw_rect(Rect2(0, alto_franja(), S.x, 3), Color(0, 0, 0, 0.06))

	# barra de progreso de la canción
	var progreso_vuelta := float(aciertos % notas.size()) / notas.size() if estrellas < 3 else 1.0
	draw_rect(Rect2(0, 0, S.x, 12), Color(0, 0, 0, 0.15))
	draw_rect(Rect2(0, 0, S.x * progreso_vuelta, 12), tinte)

	# vidas
	for k in VIDAS:
		_corazon(Vector2(46 + k * 58, 60 + extra_arriba()), 46, Color("#ef4444") if k < vidas else Color(0, 0, 0, 0.18))
	# puntos y estrellas
	_texto_centro(str(aciertos), 110 + extra_arriba(), 84, Color("#ef4444") if congelado > 0 and estado == Estado.JUGANDO else tinte.darkened(0.25), false)
	for k in 3:
		_estrella(Vector2(S.x / 2 - 44 + k * 44, 150 + extra_arriba()), 18, Color("#facc15") if k < estrellas else Color(0, 0, 0, 0.15))
	# botón salir (X), el de la base
	dibujar_salir()

	# avisos ("¡Estrella!")
	for e in avisos:
		var a: float = e.t / 1.4
		var y := S.y * 0.42 - 80 * a
		var col := Color("#f59e0b")
		col.a = 1.0 - a * a
		draw_string(font, Vector2(4, y + 4), e.texto, HORIZONTAL_ALIGNMENT_CENTER, S.x, 76, Color(0, 0, 0, 0.3 * col.a))
		draw_string(font, Vector2(0, y), e.texto, HORIZONTAL_ALIGNMENT_CENTER, S.x, 76, col)


func _dibujar_fin() -> void:
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.1, 0.05, 0.2, 0.6))
	var w := minf(S.x - 60, 620)
	var r := Rect2((S.x - w) / 2, S.y / 2 - 360, w, 720)
	_caja(r, Color.WHITE, 40)
	var frases := ["¡Buen intento!", "¡Muy bien!", "¡Genial!", "¡Sos una estrella!"]
	_texto_centro(frases[estrellas], r.position.y + 100, 54, Color("#1f1f2e"))
	_texto_centro(str(cancion.nombre), r.position.y + 150, 30, Color("#6b6b80"))
	for k in 3:
		var tam := 52.0 if k == 1 else 44.0
		var dy := -16.0 if k == 1 else 0.0
		_estrella(Vector2(S.x / 2 - 110 + k * 110, r.position.y + 250 + dy), tam, Color("#facc15") if k < estrellas else Color("#e5e5ee"))
	_texto_centro(str(aciertos), r.position.y + 410, 110, cancion.color)
	_texto_centro("¡RÉCORD NUEVO!" if record_nuevo else "Récord: %d" % int(progreso.get_value(str(cancion.id), "record", 0)), r.position.y + 470, 32, Color("#f59e0b") if record_nuevo else Color("#6b6b80"))
	var bw := (w - 90) / 2
	var otra := Rect2(r.position.x + 30, r.end.y - 160, bw, 120)
	var menu := Rect2(otra.end.x + 30, otra.position.y, bw, 120)
	botones_fin = {"otra": otra, "menu": menu}
	_caja(otra, Color("#10b981"), 30)
	_caja(menu, Color("#3b82f6"), 30)
	draw_string(font, Vector2(otra.position.x, otra.get_center().y + 14), "Otra vez", HORIZONTAL_ALIGNMENT_CENTER, otra.size.x, 38, Color.WHITE)
	draw_string(font, Vector2(menu.position.x, menu.get_center().y + 14), "Canciones", HORIZONTAL_ALIGNMENT_CENTER, menu.size.x, 38, Color.WHITE)
