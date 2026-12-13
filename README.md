# Juegos Mágicos

Juegos para chicos, sin anuncios, hechos en Godot 4.7: **Piano**, **Bloques** y **Memoria**.

**Descargar la app:** https://github.com/IDellamea/JuegosMagicos-releases/raw/main/JuegosMagicos.apk

## Publicar una actualización
1. Subir `config/version` en `project.godot` (ej. 1.0.0 -> 1.0.1).
2. `python herramientas/publicar.py` (agregar `--apk` solo si cambió `scripts/boot.gd` o la versión de Godot).
3. Hacer push en `F:\JuegosMagicos-releases`. Los celulares se actualizan solos al abrir el juego.

Licencia: todos los derechos reservados (ver `LICENSE`).
