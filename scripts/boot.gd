extends Control
## Pantalla de arranque con actualización automática (sin Play Store).
##
## Al abrir el juego pregunta en GitHub si hay una versión nueva (latest.json).
## Si la hay, baja solo el contenido del juego (un .pck chico) a user:// y lo carga
## encima del de la app: la nena/el nene no tiene que hacer nada.
## Solo si cambia la "base" de la app (versión de Godot o este archivo) se pide
## instalar una APK nueva, y eso lo indica "apk_version" en latest.json.
## Sin internet, se juega con lo que ya hay.

const URL_RAW := "https://raw.githubusercontent.com/IDellamea/JuegosMagicos/main/releases/latest.json"
## La API de GitHub no tiene la demora de caché de raw.githubusercontent.
const URL_API := "https://api.github.com/repos/IDellamea/JuegosMagicos/contents/releases/latest.json?ref=main"
const ESCENA_JUEGO := "res://scenes/main.tscn"
## Versión de la base de la app (subirla solo cuando haga falta una APK nueva).
const APK_VERSION := "1.0.1"

const DIR := "user://actualizacion"
const PCK := DIR + "/contenido.pck"
const INFO := DIR + "/version.txt"

var _label: Label
var _bar: ProgressBar
var _botones: HBoxContainer
var _http: HTTPRequest
var _logo: TextureRect
var _brillos: Control
var _t := 0.0


func _ready() -> void:
	_armar_pantalla()
	_correr.call_deferred()


func _armar_pantalla() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color("#0b091f")
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var caja := VBoxContainer.new()
	caja.custom_minimum_size = Vector2(560, 0)
	caja.add_theme_constant_override("separation", 24)
	centro.add_child(caja)
	_logo = TextureRect.new()
	_logo.texture = load("res://imagenes/logo.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(560, 560)
	_logo.pivot_offset = Vector2(280, 280)
	caja.add_child(_logo)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 28)
	caja.add_child(_label)
	_bar = ProgressBar.new()
	_bar.visible = false
	_bar.custom_minimum_size = Vector2(0, 30)
	caja.add_child(_bar)
	_botones = HBoxContainer.new()
	_botones.alignment = BoxContainer.ALIGNMENT_CENTER
	_botones.add_theme_constant_override("separation", 20)
	caja.add_child(_botones)
	# estrellitas que titilan alrededor del logo (se dibujan encima de todo)
	_brillos = Control.new()
	_brillos.set_anchors_preset(Control.PRESET_FULL_RECT)
	_brillos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brillos.draw.connect(_dibujar_brillos)
	add_child(_brillos)


func _decir(t: String) -> void:
	_label.text = t
	print("[Actualizador] ", t)


func _correr() -> void:
	var instalada := _contenido_instalado()
	var app := str(ProjectSettings.get_setting("application/config/version", "0"))
	if instalada != "" and not es_mas_nueva(instalada, app):
		_borrar_descarga()  # la APK instalada ya es igual o más nueva
		instalada = ""
	if _actualiza():
		_decir("Buscando novedades...")
		var remoto := await _leer_latest()
		if not remoto.is_empty():
			var ultima := str(remoto.get("version", "0"))
			var tengo := instalada if instalada != "" else app
			if es_mas_nueva(str(remoto.get("apk_version", "0")), APK_VERSION):
				await _pedir_apk(remoto)
			elif es_mas_nueva(ultima, tengo) and str(remoto.get("pck_url", "")) != "":
				if await _descargar(remoto):
					instalada = ultima
	if instalada != "":
		_cargar(instalada)
	# que el logo se vea al menos un momento
	while _t < 1.5 and not OS.has_feature("editor"):
		await get_tree().process_frame
	get_tree().change_scene_to_file(ESCENA_JUEGO)


func _actualiza() -> bool:
	if "--no-update" in OS.get_cmdline_user_args():
		return false
	return not OS.has_feature("editor") or "--force-update" in OS.get_cmdline_user_args()


func _contenido_instalado() -> String:
	if not FileAccess.file_exists(PCK) or not FileAccess.file_exists(INFO):
		return ""
	return FileAccess.get_file_as_string(INFO).strip_edges()


func _borrar_descarga() -> void:
	for f in [PCK, PCK + ".part", INFO]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _leer_latest() -> Dictionary:
	var a := await _json(URL_API, ["Accept: application/vnd.github.raw+json", "User-Agent: JuegosMagicos"])
	var b := await _json(URL_RAW + "?t=%d" % Time.get_unix_time_from_system())
	if a.is_empty() or (not b.is_empty() and es_mas_nueva(str(b.get("version", "0")), str(a.get("version", "0")))):
		a = b
	return a


func _json(url: String, headers: PackedStringArray = PackedStringArray()) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 6.0
	add_child(http)
	if http.request(url, headers) != OK:
		http.queue_free()
		return {}
	var res: Array = await http.request_completed
	http.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return {}
	var data = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return data if data is Dictionary else {}


func _descargar(remoto: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var part := PCK + ".part"
	_decir("¡Hay novedades! Actualizando...")
	_bar.visible = true
	_bar.value = 0
	_http = HTTPRequest.new()
	_http.download_file = part
	_http.use_threads = true
	_http.timeout = 120.0
	add_child(_http)
	var res: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0]
	if _http.request(str(remoto.pck_url)) == OK:
		res = await _http.request_completed
	_http.queue_free()
	_http = null
	_bar.visible = false
	var sha := str(remoto.get("sha256", "")).to_lower()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200 or (sha != "" and FileAccess.get_sha256(part) != sha):
		DirAccess.remove_absolute(part)
		_decir("No se pudo actualizar, se juega igual.")
		await get_tree().create_timer(1.0).timeout
		return false
	if FileAccess.file_exists(PCK):
		DirAccess.remove_absolute(PCK)
	DirAccess.rename_absolute(part, PCK)
	var f := FileAccess.open(INFO, FileAccess.WRITE)
	f.store_string(str(remoto.version))
	f.close()
	return true


func _cargar(version: String) -> void:
	if ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(PCK), true):
		ProjectSettings.set_setting("application/config/version", version)
		print("[Actualizador] Contenido v%s cargado" % version)
	else:
		_borrar_descarga()


func _process(d: float) -> void:
	_t += d
	# el logo flota y "respira"
	_logo.scale = Vector2.ONE * (1.0 + 0.025 * sin(_t * 2.2))
	_logo.rotation = 0.02 * sin(_t * 1.3)
	_logo.modulate = Color(1, 1, 1, minf(1.0, _t * 2.5))
	_brillos.queue_redraw()
	if _http and _http.get_body_size() > 0:
		_bar.value = 100.0 * _http.get_downloaded_bytes() / _http.get_body_size()


func _pedir_apk(remoto: Dictionary) -> void:
	var url := str(remoto.get("apk_url", ""))
	if url == "":
		return
	_decir("Hay una versión nueva de la app.\nTocá \"Actualizar\", abrí el archivo y elegí Instalar.")
	var si := Button.new()
	si.text = "Actualizar"
	si.custom_minimum_size = Vector2(230, 80)
	si.add_theme_font_size_override("font_size", 30)
	var no := Button.new()
	no.text = "Jugar igual"
	no.custom_minimum_size = Vector2(230, 80)
	no.add_theme_font_size_override("font_size", 26)
	_botones.add_child(si)
	_botones.add_child(no)
	si.pressed.connect(func(): OS.shell_open(url))
	await no.pressed


func _dibujar_brillos() -> void:
	var tam := _brillos.size
	var c := _logo.get_global_rect().get_center()
	for k in 14:
		var ang := k * 2.399 + _t * 0.15
		var dist := 240.0 + 60.0 * sin(k * 1.7)
		var p := c + Vector2(cos(ang), sin(ang)) * dist
		if p.x < 0 or p.x > tam.x:
			continue
		var brillo := 0.5 + 0.5 * sin(_t * 3.0 + k * 1.3)
		var r := (5.0 + (k % 3) * 3.0) * (0.6 + 0.6 * brillo)
		var col := Color("#facc15") if k % 2 == 0 else Color("#a5f3fc")
		col.a = brillo
		_brillos.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 2), p + Vector2(r * 0.4, -r * 0.4), p + Vector2(r * 2, 0), p + Vector2(r * 0.4, r * 0.4), p + Vector2(0, r * 2), p + Vector2(-r * 0.4, r * 0.4), p + Vector2(-r * 2, 0), p + Vector2(-r * 0.4, -r * 0.4)]), col)


## "1.10.0" > "1.9.3"
static func es_mas_nueva(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in max(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false
