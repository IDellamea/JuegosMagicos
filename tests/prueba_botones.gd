extends SceneTree
## Prueba de los botones X y atrás con el camino real de entrada (Input.parse_input_event).
## Uso: godot --path . --resolution 720x1280 -s res://tests/prueba_botones.gd
## Necesita ventana con render (sin --headless), porque los toques llegan por la ventana.

const SELECTOR := "res://scenes/main.tscn"
const BACK := Node.NOTIFICATION_WM_GO_BACK_REQUEST
const Canciones := preload("res://scripts/canciones.gd")

var nodo
var fallas := 0
var cambios := 0


func _initialize() -> void:
	scene_changed.connect(func(): cambios += 1)
	_correr.call_deferred()


func check(nombre: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + nombre)
	if not ok:
		fallas += 1


func frames(n := 2) -> void:
	for i in n:
		await process_frame


func ruta_actual() -> String:
	return current_scene.scene_file_path if current_scene else ""


## Espera (con tope) a que la escena cambie a la ruta pedida y se estabilice.
func aguardar_escena(ruta: String) -> void:
	var i := 0
	while i < 120 and ruta_actual() != ruta:
		await process_frame
		i += 1
	await frames(3)


func abrir(ruta: String) -> void:
	change_scene_to_file(ruta)
	await aguardar_escena(ruta)
	nodo = current_scene
	cambios = 0


## Un toque completo (apretar y soltar) en coordenadas del viewport, pasado por la ventana.
func toque(p: Vector2) -> void:
	var pw: Vector2 = root.get_final_transform() * p
	for apretado in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = pw
		e.pressed = apretado
		e.index = 0
		Input.parse_input_event(e)
		await frames(2)


## Toque sobre la primera tecla de la canción (para pasar de LISTO a JUGANDO).
func tocar_primera_tecla() -> void:
	var f = nodo.fila(0)
	await toque(Vector2((f.carril + 0.5) * nodo.ancho_carril(), nodo.y_fila(0) + nodo.alto_tecla() / 2))


func _correr() -> void:
	await frames(3)

	# a) piano, menú de canciones: la flecha de volver lleva al selector
	await abrir("res://scenes/piano.tscn")
	await toque(nodo.rect_volver().get_center())
	await aguardar_escena(SELECTOR)
	check("a) piano menu: flecha volver -> selector", ruta_actual() == SELECTOR)

	# b) piano jugando (tocada la primera tecla): la X vuelve al menú sin quitar vidas
	await abrir("res://scenes/piano.tscn")
	nodo.empezar(Canciones.LISTA[0])
	await frames(2)
	await tocar_primera_tecla()
	check("b) piano: entró a jugando", nodo.estado == nodo.Estado.JUGANDO)
	var vidas_antes: int = nodo.vidas
	await toque(nodo.rect_salir().get_center())
	check("b) piano: X -> menu", nodo.estado == nodo.Estado.MENU)
	check("b) piano: X no quita vidas", nodo.vidas == vidas_antes)

	# c) piano jugando: un toque en la franja de arriba, justo al lado de la X, no quita vida
	await abrir("res://scenes/piano.tscn")
	nodo.empezar(Canciones.LISTA[0])
	await frames(2)
	await tocar_primera_tecla()
	vidas_antes = nodo.vidas
	var rs: Rect2 = nodo.rect_salir()
	await toque(rs.position + Vector2(-45, rs.size.y / 2))
	check("c) piano jugando: toque al lado de la X sigue jugando", nodo.estado == nodo.Estado.JUGANDO)
	check("c) piano jugando: toque al lado de la X no quita vida", nodo.vidas == vidas_antes)

	# d) bloques: la X vuelve al selector
	await abrir("res://scenes/bloques.tscn")
	await toque(nodo.rect_salir().get_center())
	await aguardar_escena(SELECTOR)
	check("d) bloques: X -> selector", ruta_actual() == SELECTOR)

	# e) memoria: volver en la elección -> selector; X en la partida -> elección
	await abrir("res://scenes/memoria.tscn")
	await toque(nodo.rect_volver().get_center())
	await aguardar_escena(SELECTOR)
	check("e) memoria elegir: volver -> selector", ruta_actual() == SELECTOR)

	await abrir("res://scenes/memoria.tscn")
	await toque(nodo.rect_jugar().get_center())
	check("e) memoria: jugar empieza la partida", nodo.estado == nodo.Estado.JUGANDO)
	await toque(nodo.rect_salir().get_center())
	check("e) memoria jugando: X -> elegir", nodo.estado == nodo.Estado.ELEGIR)

	# f) back de Android (notificación) en cada juego se comporta como la X: vuelve al selector
	for ruta in ["res://scenes/piano.tscn", "res://scenes/bloques.tscn", "res://scenes/memoria.tscn"]:
		await abrir(ruta)
		root.propagate_notification(BACK)
		await aguardar_escena(SELECTOR)
		check("f) back en " + ruta.get_file() + " -> selector", ruta_actual() == SELECTOR)

	# f) dos back en el mismo frame: un solo cambio de escena
	await abrir("res://scenes/piano.tscn")
	root.propagate_notification(BACK)
	root.propagate_notification(BACK)
	await aguardar_escena(SELECTOR)
	await frames(10)
	check("f) dos back seguidos: un solo cambio de escena (cambios=%d)" % cambios, cambios == 1)
	check("f) dos back seguidos: queda en el selector", ruta_actual() == SELECTOR)

	# g) el borde del área agrandada (25 px fuera del botón) también responde
	await abrir("res://scenes/piano.tscn")
	var rv: Rect2 = nodo.rect_volver()
	await toque(rv.position - Vector2(25, 25))
	await aguardar_escena(SELECTOR)
	check("g) borde de la flecha (25 px fuera) -> selector", ruta_actual() == SELECTOR)

	await abrir("res://scenes/bloques.tscn")
	rs = nodo.rect_salir()
	await toque(rs.position - Vector2(25, 25))
	await aguardar_escena(SELECTOR)
	check("g) borde de la X (25 px fuera) -> selector", ruta_actual() == SELECTOR)

	print("RESULTADO: %d fallas" % fallas)
	quit()
