extends Node2D
## Base común de todos los juegos: tamaño de pantalla, dibujo (cajas redondeadas,
## estrellas, corazones, textos), progreso guardado y volver al selector.

const PROGRESO := "user://progreso.cfg"
const SELECTOR := "res://scenes/main.tscn"

var font: Font
var S := Vector2(720, 1280)
var t_global := 0.0
var progreso := ConfigFile.new()
var _saliendo := false           # ya se pidió volver al selector (evita cambios de escena dobles)
var _t_salir := -10.0            # momento del último toque en la X (para dibujarla apretada)
var _t_volver := -10.0           # momento del último toque en la flecha de volver
var _ultimo_atras := -10000      # ms del último pedido de "atrás" (Android)
const PULSO := 0.15              # segundos que el botón se ve apretado
const DEBOUNCE_ATRAS := 300      # ms mínimos entre dos pedidos de "atrás"


func _ready() -> void:
	font = ThemeDB.fallback_font
	get_tree().quit_on_go_back = false
	DisplayServer.screen_set_keep_on(true)
	progreso.load(PROGRESO)
	S = get_viewport_rect().size


func _process(delta: float) -> void:
	S = get_viewport_rect().size
	t_global += delta
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android puede mandar dos "atrás" seguidos: solo se toma el primero
		var ahora := Time.get_ticks_msec()
		if ahora - _ultimo_atras < DEBOUNCE_ATRAS:
			return
		_ultimo_atras = ahora
		atras()


## Botón "atrás" de Android y la X de la pantalla. Cada juego lo cambia si tiene menú propio.
func atras() -> void:
	ir_al_selector()


func ir_al_selector() -> void:
	# si ya se está saliendo, un segundo toque no debe cambiar de escena otra vez
	if _saliendo:
		return
	_saliendo = true
	get_tree().change_scene_to_file.call_deferred(SELECTOR)


## Franja superior segura: debajo de la cámara o de la barra de estado, en unidades del viewport.
func margen_arriba() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y > 0:
		return maxf(28.0, safe.position.y * S.y / win.y + 20.0)
	return 28.0


## True si el toque cae en la X (con margen extra para que sea fácil acertarle).
func toca_salir(p: Vector2) -> bool:
	if rect_salir().grow(30).has_point(p):
		_t_salir = t_global
		return true
	return false


## True si el toque cae en la flecha de volver (con margen extra).
func toca_volver(p: Vector2) -> bool:
	if rect_volver().grow(30).has_point(p):
		_t_volver = t_global
		return true
	return false


func _pulsado(momento: float) -> bool:
	return t_global - momento < PULSO


func guardar() -> void:
	progreso.save(PROGRESO)


# ------------------------------------------------------------------ dibujo

func texto(t: String, pos: Vector2, tam: int, col: Color, ancho := -1.0, alin := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, t, alin, ancho, tam, col)


func texto_centro(t: String, y: float, tam: int, col: Color, sombra := false) -> void:
	if sombra:
		draw_string(font, Vector2(3, y + 4), t, HORIZONTAL_ALIGNMENT_CENTER, S.x, tam, Color(0, 0, 0, 0.3))
	draw_string(font, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, S.x, tam, col)


## Texto centrado dentro de un rectángulo (vertical y horizontal).
func texto_en(t: String, r: Rect2, tam: int, col: Color) -> void:
	var asc := font.get_ascent(tam)
	var desc := font.get_descent(tam)
	draw_string(font, Vector2(r.position.x, r.get_center().y + (asc - desc) / 2.0), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, tam, col)


func caja(r: Rect2, col: Color, radio := 24, borde := Color.TRANSPARENT, grosor := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radio))
	if grosor > 0:
		sb.border_color = borde
		sb.set_border_width_all(grosor)
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## Caja con sombra abajo, como un botón de juguete.
func boton(r: Rect2, col: Color, etiqueta := "", tam := 38, radio := 28) -> void:
	caja(Rect2(r.position + Vector2(0, 7), r.size), col.darkened(0.3), radio)
	caja(r, col, radio)
	if etiqueta != "":
		texto_en(etiqueta, r, tam, Color.WHITE)


func estrella(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var ang := -PI / 2 + k * PI / 5
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, col)


func corazon(c: Vector2, tam: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 32:
		var t := TAU * k / 32.0
		var x := 16 * pow(sin(t), 3)
		var y := -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
		pts.append(c + Vector2(x, y) * tam / 32.0)
	draw_colored_polygon(pts, col)


func fondo(arriba: Color, abajo: Color) -> void:
	var pasos := 24
	for k in pasos:
		var a := float(k) / pasos
		draw_rect(Rect2(0, S.y * a, S.x, S.y / pasos + 1), arriba.lerp(abajo, a))


func rect_salir() -> Rect2:
	return Rect2(S.x - 112, margen_arriba(), 96, 96)


## X para salir al selector. Apretada: más oscura y 4 px más abajo durante PULSO.
func dibujar_salir(col := Color(0, 0, 0, 0.55)) -> void:
	var b := rect_salir()
	var relleno := Color(col.r, col.g, col.b, 0.28)
	if _pulsado(_t_salir):
		b.position += Vector2(0, 4)
		relleno = Color(0, 0, 0, 0.4)
	caja(b, relleno, 39)
	var c := b.get_center()
	draw_line(c + Vector2(-16, -16), c + Vector2(16, 16), col, 9, true)
	draw_line(c + Vector2(16, -16), c + Vector2(-16, 16), col, 9, true)


## Flecha para volver (arriba a la izquierda) en los menús.
func rect_volver() -> Rect2:
	return Rect2(16, margen_arriba(), 96, 96)


## Apretada: más oscura y 4 px más abajo durante PULSO.
func dibujar_volver(col := Color.WHITE) -> void:
	var b := rect_volver()
	var relleno := Color(col.r, col.g, col.b, 0.3)
	if _pulsado(_t_volver):
		b.position += Vector2(0, 4)
		relleno = Color(0, 0, 0, 0.4)
	caja(b, relleno, 39)
	var c := b.get_center()
	draw_line(c + Vector2(14, -18), c + Vector2(-8, 0), col, 9, true)
	draw_line(c + Vector2(-8, 0), c + Vector2(14, 18), col, 9, true)


## Ventana de resultado: título, estrellas, número grande y dos botones.
## Devuelve {"otra": Rect2, "menu": Rect2} para saber dónde se tocó.
func ventana_fin(titulo: String, subtitulo: String, estrellas: int, numero: String, linea: String, linea_destacada: bool, color: Color, txt_menu := "Menú") -> Dictionary:
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.1, 0.05, 0.2, 0.6))
	var w := minf(S.x - 60, 620)
	var r := Rect2((S.x - w) / 2, S.y / 2 - 360, w, 720)
	caja(r, Color.WHITE, 40)
	texto_centro(titulo, r.position.y + 100, 54, Color("#1f1f2e"))
	texto_centro(subtitulo, r.position.y + 150, 30, Color("#6b6b80"))
	for k in 3:
		var tam := 52.0 if k == 1 else 44.0
		var dy := -16.0 if k == 1 else 0.0
		estrella(Vector2(S.x / 2 - 110 + k * 110, r.position.y + 250 + dy), tam, Color("#facc15") if k < estrellas else Color("#e5e5ee"))
	texto_centro(numero, r.position.y + 410, 110, color)
	texto_centro(linea, r.position.y + 470, 32, Color("#f59e0b") if linea_destacada else Color("#6b6b80"))
	var bw := (w - 90) / 2
	var otra := Rect2(r.position.x + 30, r.end.y - 160, bw, 120)
	var menu := Rect2(otra.end.x + 30, otra.position.y, bw, 120)
	boton(otra, Color("#10b981"), "Otra vez", 38, 30)
	boton(menu, Color("#3b82f6"), txt_menu, 38, 30)
	return {"otra": otra, "menu": menu}
