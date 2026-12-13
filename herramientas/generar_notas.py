"""Genera los sonidos de piano (notas/<midi>.wav) sintetizados, sin archivos externos.
Uso: python herramientas/generar_notas.py
"""
import os, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "notas")
os.makedirs(OUT, exist_ok=True)

for midi in range(45, 89):  # A2 .. E6
    f = 440.0 * 2 ** ((midi - 69) / 12)
    dur = 2.2 if midi < 60 else 1.6 if midi < 76 else 1.2
    t = np.arange(int(SR * dur)) / SR
    y = np.zeros_like(t)
    brillo = (f / 262.0) ** 0.35
    for n in range(1, 10):
        fn = f * n * np.sqrt(1 + 0.0004 * n * n)  # leve inarmonía, como cuerda real
        if fn > SR / 2.2:
            break
        amp = 1.0 / n ** 1.4
        decay = (0.9 + 0.75 * n) * brillo
        y += amp * np.exp(-decay * t) * np.sin(2 * np.pi * fn * t + n * 0.3)
    # golpe del martillo: ruido muy corto filtrado
    rng = np.random.default_rng(midi)
    ruido = rng.standard_normal(len(t)) * np.exp(-t * 90)
    ruido = np.convolve(ruido, np.ones(6) / 6, mode="same")
    y += 0.08 * ruido
    # ataque suave y final sin "click"
    ataque = np.minimum(1, t / 0.004)
    final = np.minimum(1, (dur - t) / 0.08)
    y *= ataque * final
    y = y / np.max(np.abs(y)) * 0.55
    pcm = (y * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, f"{midi}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())
print("listo")
