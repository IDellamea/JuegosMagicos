extends SceneTree
## Prueba automática: menú, juego que se juega solo (acierta 60 y después falla), resultados.
## Uso: godot --path . -s res://tests/prueba.gd -- <carpeta_fotos>

var main
var out := "user://"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	main = load("res://scenes/piano.tscn").instantiate()
	root.add_child(main)
	_correr.call_deferred()

func foto(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("foto ", n)

func esperar(s: float) -> void:
	await create_timer(s).timeout

func toque(p: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p; e.pressed = true
	main._input(e)
	var e2 := InputEventScreenTouch.new()
	e2.position = p; e2.pressed = false
	main._input(e2)

func _correr() -> void:
	await esperar(0.5)
	await foto("1_menu")
	toque(main._carta(3).get_center())  # Feliz cumpleaños
	await esperar(0.3)
	await foto("2_listo")
	var f = main.fila(0)
	toque(Vector2((f.carril + 0.5) * main.ancho_carril(), main.y_fila(0) + main.alto_tecla() / 2))
	var errores := 0
	# juega solo: toca la tecla más baja cuando entra en pantalla
	while main.aciertos < 60 and main.estado == main.Estado.JUGANDO:
		await process_frame
		var b = main.fila(main.base)
		var y = main.y_fila(main.base)
		if y > main.S.y * 0.5 and not b.tocada and main.congelado <= 0:
			toque(Vector2((b.carril + 0.5) * main.ancho_carril(), y + main.alto_tecla() / 2))
		if main.aciertos == 30 and errores == 0:
			errores = 1
			await foto("3_jugando")
	print("aciertos=", main.aciertos, " estrellas=", main.estrellas, " vidas=", main.vidas)
	# ahora deja de tocar para perder las vidas
	var t := 0.0
	while main.estado != main.Estado.FIN and t < 20.0:
		await process_frame
		t += 0.016
		if main.congelado > 0.5 and main.vidas == 2:
			await foto("4_error")
	await esperar(0.3)
	await foto("5_fin")
	print("estado final=", main.estado, " record guardado=", main.progreso.get_value("cumple", "record"))
	quit()
