extends Node2D
## Base común de todos los juegos: tamaño de pantalla, dibujo (cajas redondeadas,
## estrellas, corazones, textos), progreso guardado y volver al selector.

const PROGRESO := "user://progreso.cfg"
const SELECTOR := "res://scenes/main.tscn"

var font: Font
var S := Vector2(720, 1280)
var t_global := 0.0
var progreso := ConfigFile.new()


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
		atras()


## Botón "atrás" de Android y la X de la pantalla. Cada juego lo cambia si tiene menú propio.
func atras() -> void:
	ir_al_selector()


func ir_al_selector() -> void:
	get_tree().change_scene_to_file.call_deferred(SELECTOR)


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
	return Rect2(S.x - 96, 18, 78, 78)


func dibujar_salir(col := Color(0, 0, 0, 0.55)) -> void:
	var b := rect_salir()
	caja(b, Color(col.r, col.g, col.b, 0.15), 39)
	var c := b.get_center()
	draw_line(c + Vector2(-16, -16), c + Vector2(16, 16), col, 6, true)
	draw_line(c + Vector2(16, -16), c + Vector2(-16, 16), col, 6, true)


## Flecha para volver (arriba a la izquierda) en los menús.
func rect_volver() -> Rect2:
	return Rect2(18, 18, 78, 78)


func dibujar_volver(col := Color.WHITE) -> void:
	var b := rect_volver()
	caja(b, Color(col.r, col.g, col.b, 0.2), 39)
	var c := b.get_center()
	draw_line(c + Vector2(14, -18), c + Vector2(-8, 0), col, 7, true)
	draw_line(c + Vector2(-8, 0), c + Vector2(14, 18), col, 7, true)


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
