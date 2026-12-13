"""Arma la actualización del juego y la deja lista en el repo de descargas.

Uso:
  python herramientas/publicar.py          -> solo contenido (.pck): los celulares se actualizan solos
  python herramientas/publicar.py --apk    -> además arma la APK (la primera vez, o si cambió boot.gd/Godot)

Antes de publicar: subir config/version en project.godot (ej. 1.0.0 -> 1.0.1).
Después: entrar a F:/JuegosMagicos-releases y hacer git add/commit/push.
"""
import hashlib, json, os, re, shutil, subprocess, sys

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT = r"F:\Godot\Godot_v4.7.2-stable_win64_console.exe"
DESTINO = r"F:\JuegosMagicos-releases"
FIRMA = r"F:\teclas-firma"
URL = "https://raw.githubusercontent.com/IDellamea/JuegosMagicos-releases/main/"


def leer(p):
    return open(os.path.join(RAIZ, p), encoding="utf-8").read()


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()


def godot(*args, env=None):
    r = subprocess.run([GODOT, "--headless", "--path", RAIZ, *args], env=env, capture_output=True, text=True)
    errores = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l and "BUG: Unreferenced" not in l and "leaked" not in l and "PagedAllocator" not in l]
    if errores:
        print("\n".join(errores[:15]))


version = re.search(r'config/version="([^"]+)"', leer("project.godot")).group(1)
apk_version = re.search(r'APK_VERSION := "([^"]+)"', leer("scripts/boot.gd")).group(1)
os.makedirs(os.path.join(DESTINO, "pck"), exist_ok=True)
print(f"Versión {version} (base de la app {apk_version})")

godot("--import")
pck = os.path.join(DESTINO, "pck", f"JuegosMagicos_{version}.pck")
godot("--export-pack", "Android", pck)
assert os.path.exists(pck), "no se generó el .pck"

latest_p = os.path.join(DESTINO, "latest.json")
latest = json.load(open(latest_p)) if os.path.exists(latest_p) else {}
latest.update({"version": version, "pck_url": URL + f"pck/JuegosMagicos_{version}.pck", "sha256": sha(pck)})

if "--apk" in sys.argv:
    firma = dict(l.split("=", 1) for l in open(os.path.join(FIRMA, "firma.txt")).read().split("\n") if "=" in l)
    env = dict(os.environ,
               GODOT_ANDROID_KEYSTORE_RELEASE_PATH=os.path.join(FIRMA, "teclas-release.keystore"),
               GODOT_ANDROID_KEYSTORE_RELEASE_USER=firma["ALIAS"],
               GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=firma["PASSWORD"])
    # el código de versión de Android tiene que subir siempre
    presets = leer("export_presets.cfg")
    code = int(re.search(r"version/code=(\d+)", presets).group(1)) + 1
    presets = re.sub(r"version/code=\d+", f"version/code={code}", presets)
    presets = re.sub(r'version/name="[^"]*"', f'version/name="{version}"', presets)
    open(os.path.join(RAIZ, "export_presets.cfg"), "w", encoding="utf-8").write(presets)
    os.makedirs(os.path.join(RAIZ, "export"), exist_ok=True)
    apk = os.path.join(RAIZ, "export", "JuegosMagicos.apk")
    if os.path.exists(apk):
        os.remove(apk)
    godot("--export-release", "Android", apk, env=env)
    assert os.path.exists(apk), "no se generó la APK"
    shutil.copy(apk, os.path.join(DESTINO, "JuegosMagicos.apk"))
    latest.update({"apk_version": apk_version, "apk_url": URL + "JuegosMagicos.apk"})
    print(f"APK lista: {apk} ({os.path.getsize(apk) // 1024 // 1024} MB)")

latest.setdefault("apk_version", apk_version)
latest.setdefault("apk_url", URL + "JuegosMagicos.apk")
json.dump(latest, open(latest_p, "w"), indent=2)
print(json.dumps(latest, indent=2))
print("\nListo. Falta subirlo: cd F:/JuegosMagicos-releases && git add . && git commit -m \"Juegos Mágicos " + version + "\" && git push")
