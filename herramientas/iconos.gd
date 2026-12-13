extends SceneTree
## Genera el ícono de Android y el logo del juego a partir de herramientas/logo_original.jpg.
## Uso: godot --headless --path . -s res://herramientas/iconos.gd

func _initialize() -> void:
	var orig := Image.load_from_file(ProjectSettings.globalize_path("res://herramientas/logo_original.jpg"))
	orig.convert(Image.FORMAT_RGBA8)
	var fondo := orig.get_pixel(20, 20)
	print("color de fondo: ", fondo.to_html(false))
	# logo para mostrar dentro del juego
	var logo: Image = orig.duplicate()
	logo.resize(768, 768, Image.INTERPOLATE_LANCZOS)
	# bordes que se desvanecen, para que el logo se funda con cualquier fondo
	var n: int = logo.get_width()
	var borde: float = n * 0.11
	for y in n:
		for x in n:
			var d := minf(minf(x, n - 1 - x), minf(y, n - 1 - y))
			if d < borde:
				var c: Color = logo.get_pixel(x, y)
				c.a = smoothstep(0.0, borde, d)
				logo.set_pixel(x, y, c)
	logo.save_png("res://imagenes/logo.png")
	# ícono clásico
	var ic := orig.duplicate()
	ic.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	ic.save_png("res://imagenes/icono_192.png")
	# ícono adaptable: Android muestra solo el centro (~66 %), así que el logo va achicado
	var frente := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	frente.fill(fondo)
	var chico := orig.duplicate()
	chico.resize(300, 300, Image.INTERPOLATE_LANCZOS)
	frente.blit_rect(chico, Rect2i(0, 0, 300, 300), Vector2i(66, 66))
	frente.save_png("res://imagenes/icono_frente_432.png")
	var fondo_img := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	fondo_img.fill(fondo)
	fondo_img.save_png("res://imagenes/icono_fondo_432.png")
	quit()
