extends RefCounted
## Canciones del juego (todas de dominio público). Cada tecla negra toca la próxima nota.
## Para agregar una canción: copiar un bloque, cambiar id/nombre y escribir las notas
## separadas por espacios (Do=C, Re=D, Mi=E, Fa=F, Sol=G, La=A, Si=B; # = sostenido).
## "vel" = filas por segundo al empezar (más alto = más difícil).

const LISTA := [
	{
		"id": "estrellita", "nombre": "Estrellita", "vel": 1.6, "color": Color("#f59e0b"),
		"notas": "C4 C4 G4 G4 A4 A4 G4 F4 F4 E4 E4 D4 D4 C4 G4 G4 F4 F4 E4 E4 D4 G4 G4 F4 F4 E4 E4 D4 C4 C4 G4 G4 A4 A4 G4 F4 F4 E4 E4 D4 D4 C4",
	},
	{
		"id": "corderito", "nombre": "El corderito", "vel": 1.7, "color": Color("#10b981"),
		"notas": "E4 D4 C4 D4 E4 E4 E4 D4 D4 D4 E4 G4 G4 E4 D4 C4 D4 E4 E4 E4 E4 D4 D4 E4 D4 C4",
	},
	{
		"id": "martinillo", "nombre": "Martinillo", "vel": 1.9, "color": Color("#3b82f6"),
		"notas": "C4 D4 E4 C4 C4 D4 E4 C4 E4 F4 G4 E4 F4 G4 G4 A4 G4 F4 E4 C4 G4 A4 G4 F4 E4 C4 C4 G3 C4 C4 G3 C4",
	},
	{
		"id": "cumple", "nombre": "Feliz cumpleaños", "vel": 2.0, "color": Color("#ec4899"),
		"notas": "G4 G4 A4 G4 C5 B4 G4 G4 A4 G4 D5 C5 G4 G4 G5 E5 C5 B4 A4 F5 F5 E5 C5 D5 C5",
	},
	{
		"id": "alegria", "nombre": "Himno de la alegría", "vel": 2.2, "color": Color("#8b5cf6"),
		"notas": "E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 E4 D4 D4 E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 D4 C4 C4 D4 D4 E4 C4 D4 E4 F4 E4 C4 D4 E4 F4 E4 D4 C4 D4 G3 E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 D4 C4 C4",
	},
	{
		"id": "cascabel", "nombre": "Cascabel", "vel": 2.4, "color": Color("#ef4444"),
		"notas": "E4 E4 E4 E4 E4 E4 E4 G4 C4 D4 E4 F4 F4 F4 F4 F4 E4 E4 E4 E4 D4 D4 E4 D4 G4 E4 E4 E4 E4 E4 E4 E4 G4 C4 D4 E4 F4 F4 F4 F4 F4 E4 E4 E4 G4 G4 F4 D4 C4",
	},
	{
		"id": "canon", "nombre": "Canon", "vel": 2.6, "color": Color("#06b6d4"),
		"notas": "F#5 E5 D5 C#5 B4 A4 B4 C#5 D5 C#5 B4 A4 G4 F#4 G4 E4 D4 F#4 A4 G4 F#4 D4 F#4 E4 D4 B3 D4 A4 G4 B4 A4 G4",
	},
	{
		"id": "elisa", "nombre": "Para Elisa", "vel": 2.8, "color": Color("#64748b"),
		"notas": "E5 D#5 E5 D#5 E5 B4 D5 C5 A4 C4 E4 A4 B4 E4 G#4 B4 C5 E4 E5 D#5 E5 D#5 E5 B4 D5 C5 A4 C4 E4 A4 B4 E4 C5 B4 A4",
	},
]

const _SEMI := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


## "C#4" -> 61
static func a_midi(nota: String) -> int:
	var n := _SEMI[nota[0]] as int
	var resto := nota.substr(1)
	if resto.begins_with("#"):
		n += 1
		resto = resto.substr(1)
	elif resto.begins_with("b"):
		n -= 1
		resto = resto.substr(1)
	return 12 * (int(resto) + 1) + n


static func notas_midi(c: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in str(c.notas).split(" ", false):
		out.append(a_midi(t))
	return out


static func dificultad(c: Dictionary) -> String:
	var v := float(c.vel)
	return "Fácil" if v < 1.95 else ("Media" if v < 2.5 else "Difícil")
