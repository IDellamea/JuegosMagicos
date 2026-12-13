extends SceneTree
## Recorre el selector, Bloques y Memoria jugando solo, y saca fotos.
## Uso: godot --path . -s res://tests/prueba_todo.gd -- <carpeta_fotos>

var out := "user://"
var nodo

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	_correr.call_deferred()

func abrir(escena: String) -> void:
	if nodo:
		nodo.queue_free()
	nodo = load(escena).instantiate()
	root.add_child(nodo)
	await esperar(0.3)

func foto(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("foto ", n)

func esperar(s: float) -> void:
	await create_timer(s).timeout

func toque(p: Vector2, idx := 0) -> void:
	for apretado in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = p; e.pressed = apretado; e.index = idx
		nodo._input(e)

func _correr() -> void:
	await abrir("res://scenes/main.tscn")
	await esperar(0.3)
	await foto("a_selector")

	await abrir("res://scenes/bloques.tscn")
	for k in 3:
		toque(nodo.rect_boton(1).get_center())  # girar
		toque(nodo.rect_boton(0).get_center())  # izq
		await esperar(0.4)
	await esperar(1.5)
	await foto("b_bloques")
	# llenar el tablero salvo un hueco para probar una línea
	for x in 9:
		nodo.tablero[17][x] = x % 7
	nodo.tipo = 0
	nodo.n = 4
	nodo.celdas.assign([Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)])
	nodo.pos = Vector2i(8, 10)
	await esperar(0.05)
	var lineas_antes = nodo.lineas
	var t := 0.0
	while nodo.lineas == lineas_antes and t < 8.0:
		await esperar(0.1); t += 0.1
	print("bloques lineas=", nodo.lineas, " puntos=", nodo.puntos)
	nodo.terminar()
	await esperar(0.2)
	await foto("c_bloques_fin")

	await abrir("res://scenes/memoria.tscn")
	await foto("d_memoria_elegir")
	toque(nodo.rect_opcion(0, 0).get_center())
	toque(nodo.rect_opcion(1, 1).get_center())
	toque(nodo.rect_jugar().get_center())
	await esperar(0.2)
	# un error a propósito y después resolver todo
	var a := 0
	var b := 1
	while nodo.cartas[b].valor == nodo.cartas[a].valor:
		b += 1
	toque(nodo.rect_carta(a).get_center())
	toque(nodo.rect_carta(b).get_center())
	await esperar(0.5)
	await foto("e_memoria_error")
	await esperar(1.0)
	var hechos := {}
	for i in nodo.cartas.size():
		if hechos.has(i): continue
		for j in range(i + 1, nodo.cartas.size()):
			if nodo.cartas[j].valor == nodo.cartas[i].valor:
				toque(nodo.rect_carta(i).get_center())
				toque(nodo.rect_carta(j).get_center())
				hechos[j] = true
				await esperar(0.15)
				if i == 6:
					await foto("f_memoria_jugando")
				break
	await esperar(1.6)
	print("memoria intentos=", nodo.intentos, " estado=", nodo.estado)
	await foto("g_memoria_fin")
	nodo.tipo = 2
	nodo.empezar()
	for c in nodo.cartas: c.abierta = true
	await esperar(0.5)
	await foto("h_memoria_letras")
	quit()
