"""Genera la música y los sonidos del juego (todo sintetizado, sin grabaciones).

Uso:  python3 herramientas/generar_sonidos.py   (necesita numpy y ffmpeg)
Crea archivos .ogg en la carpeta sonidos/. Cambia los números y vuelve a correrlo.
"""
import os
import subprocess
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "sonidos")
rng = np.random.default_rng(7)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def note(name):
    """Frecuencia de una nota, p. ej. 'A3'."""
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    return 440.0 * 2 ** ((names[name[:-1]] + 12 * (int(name[-1]) - 4)) / 12)


def band_noise(n, lo, hi):
    """Ruido que solo tiene frecuencias entre lo y hi (y que se puede repetir sin corte)."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(spec, n)
    return x / (np.abs(x).max() + 1e-9)


def reverb(x, seconds=2.5, wet=0.35, circular=True):
    """Eco de sala grande. circular=True: la cola le da la vuelta, para que el loop no se corte."""
    ir = band_noise(int(seconds * SR), 200, 6000) * np.exp(-t_axis(seconds) * 6.0 / seconds)
    n = len(x) if circular else len(x) + len(ir)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    y = y / (np.abs(y).max() + 1e-9) * np.abs(x).max()
    if not circular:
        x = np.concatenate([x, np.zeros(len(ir))])
    return x * (1 - wet) + y * wet


def env(n, attack, release):
    e = np.ones(n)
    a, r = int(attack * SR), int(release * SR)
    if a:
        e[:a] = np.linspace(0, 1, a)
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def bell(freq, sec, decay=2.5):
    t = t_axis(sec)
    x = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 2.76 * t) * np.exp(-t * 3) + 0.15 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t * 6)
    return x * np.exp(-t * decay) * env(len(t), 0.005, 0.05)


def pad(freqs, sec):
    t = t_axis(sec)
    x = np.zeros_like(t)
    for f in freqs:
        for d in (-0.6, 0.0, 0.7):  # tres voces un poco desafinadas: suena a coro / sintetizador viejo
            x += np.sin(2 * np.pi * (f + d) * t) + 0.25 * np.sin(2 * np.pi * 2 * (f + d) * t)
    return x / (len(freqs) * 3)


def place(track, x, at):
    i = int(at * SR) % len(track)
    end = min(len(track), i + len(x))
    track[i:end] += x[: end - i]
    if i + len(x) > len(track):  # lo que sobra da la vuelta al principio (loop)
        track[: i + len(x) - len(track)] += x[end - i:]


def save(name, x, loop=False, gain=0.8):
    x = x / (np.abs(x).max() + 1e-9) * gain
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "4", path], input=pcm, check=True)
    print("ok", name, round(len(x) / SR, 1), "s")


# ---------------------------------------------------------------- música del título (lenta y nostálgica)
def musica_titulo():
    sec = 64.0
    track = np.zeros(int(sec * SR))
    chords = [["A2", "C3", "E3"], ["F2", "A2", "C3", "E3"], ["C3", "E3", "G3"], ["E2", "G2", "B2"]]
    melody = [["E4", None, "C4", None], ["A4", None, "G4", "E4"], ["G4", None, "E4", None], ["B3", None, None, None]]
    for k in range(8):
        c = chords[k % 4]
        p = pad([note(n) for n in c], 10.0) * env(int(10 * SR), 2.5, 3.5) * 0.5
        p += np.sin(2 * np.pi * note(c[0]) / 2 * t_axis(10.0)) * env(int(10 * SR), 2.0, 3.0) * 0.35  # bajo
        place(track, p, k * 8.0)
        for j, m in enumerate(melody[k % 4] if k >= 2 else [None] * 4):  # la cajita de música entra después
            if m:
                place(track, bell(note(m), 4.0) * 0.28, k * 8.0 + j * 2.0 + 0.5)
    save("musica_titulo", reverb(track, 3.5, 0.45), gain=0.7)


# ---------------------------------------------------------------- dentro de la estación
def zumbido():
    """Zumbido eléctrico de lámparas fluorescentes (como los backrooms). 10 s que se repiten."""
    t = t_axis(10.0)
    x = np.zeros_like(t)
    for h, a in [(60, 0.6), (120, 1.0), (180, 0.35), (240, 0.25), (360, 0.12), (480, 0.06)]:
        x += a * np.sin(2 * np.pi * h * t + h)
    buzz = np.sign(np.sin(2 * np.pi * 120 * t)) * 0.08  # el "bzzz" áspero
    x += buzz + band_noise(len(t), 2000, 9000) * 0.04 + band_noise(len(t), 80, 400) * 0.15
    x *= 1 + 0.12 * np.sin(2 * np.pi * 0.2 * t) + 0.05 * np.sin(2 * np.pi * 1.3 * t)
    save("zumbido", x, gain=0.6)


def ambiente_estacion():
    """Música de fondo muy baja: un drone oscuro con campanas lejanas. 60 s que se repiten."""
    sec = 60.0
    t = t_axis(sec)
    x = (np.sin(2 * np.pi * note("A1") * t) + 0.6 * np.sin(2 * np.pi * note("E2") * t + 1)) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 30))
    x += 0.3 * np.sin(2 * np.pi * note("C3") * t) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 20 + 2)) ** 2
    x *= 0.4
    for at, n in [(7, "E4"), (19, "C4"), (33, "B3"), (46, "A3"), (52, "E4")]:
        place(x, bell(note(n), 5.0, 1.2) * 0.12, at)
    save("ambiente_estacion", reverb(x, 4.0, 0.5), gain=0.6)


# ---------------------------------------------------------------- efectos
def sfx():
    t = t_axis(0.25)
    save("agarrar", (band_noise(len(t), 100, 1500) * 0.6 + np.sin(2 * np.pi * 110 * t)) * np.exp(-t * 30), gain=0.5)
    t = t_axis(0.2)
    f = np.where(t < 0.08, 660, 990)
    save("recoger", np.sin(2 * np.pi * f * t) * env(len(t), 0.005, 0.06) * np.exp(-t * 6), gain=0.4)
    t = t_axis(0.5)
    clunk = np.sin(2 * np.pi * 70 * t) * np.exp(-t * 18) + band_noise(len(t), 300, 4000) * np.exp(-t * 60) * 0.7
    latch = np.zeros_like(t)
    latch[int(0.18 * SR):] = (band_noise(len(t), 2000, 8000) * np.exp(-t * 200))[: len(t) - int(0.18 * SR)] * 0.5
    save("guardar", clunk + latch, gain=0.6)
    t = t_axis(0.35)
    f = np.where(t < 0.12, 880, 1320)
    save("pitido", np.sign(np.sin(2 * np.pi * f * t)) * 0.3 * env(len(t), 0.005, 0.05) * (t < 0.3), gain=0.25)
    t = t_axis(1.0)
    clicks = band_noise(len(t), 1500, 7000) * (np.sin(2 * np.pi * 12 * t) > 0.9)
    zap = np.sin(2 * np.pi * 220 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 9 * t)) * 0.3
    save("reparar", clicks * 0.6 + zap, gain=0.4)
    x = np.zeros(int(1.6 * SR))
    for i, n in enumerate(["A4", "C5", "E5", "A5"]):
        place(x, bell(note(n), 1.6 - i * 0.1, 3.0)[: len(x) - int(i * 0.1 * SR)], i * 0.1)
    save("exito", x, gain=0.4)
    t = t_axis(0.02)
    save("tecla", band_noise(len(t), 2000, 9000) * np.exp(-t * 300), gain=0.25)
    t = t_axis(0.5)
    save("terminal", np.sin(2 * np.pi * (4000 + 6000 * t) * t) * 0.15 * env(len(t), 0.01, 0.2) + band_noise(len(t), 50, 300) * np.exp(-t * 20) * 0.5, gain=0.35)
    t = t_axis(1.0)
    save("propulsor", band_noise(len(t), 400, 5000) + band_noise(len(t), 60, 300) * 0.5, gain=0.35)
    t = t_axis(1.6)
    hiss = band_noise(len(t), 800, 7000) * env(len(t), 0.1, 0.6) * 0.6
    thunk = np.zeros_like(t)
    thunk[int(1.2 * SR):] = (np.sin(2 * np.pi * 55 * t) * np.exp(-t * 12))[: len(t) - int(1.2 * SR)]
    save("puerta", hiss + thunk, gain=0.5)
    t = t_axis(0.4)
    save("choque", (np.sin(2 * np.pi * 80 * t) + band_noise(len(t), 100, 2000) * 0.5) * np.exp(-t * 15), gain=0.5)
    t = t_axis(3.2)
    save("viaje", (band_noise(len(t), 30, 200) + 0.5 * np.sin(2 * np.pi * 40 * t)) * env(len(t), 1.5, 1.2), gain=0.7)
    t = t_axis(0.06)
    save("menu_mover", np.sin(2 * np.pi * 1200 * t) * np.exp(-t * 50), gain=0.25)
    t = t_axis(0.3)
    save("menu_ok", (np.sin(2 * np.pi * 440 * t) + 0.5 * np.sin(2 * np.pi * 660 * t)) * np.exp(-t * 10), gain=0.35)


def fm_tone(f0, wob, wob_hz, t):
    """Seno cuya frecuencia ondula: f0 + wob*sin(2*pi*wob_hz*t). La fase se integra, así no truena."""
    phase = 2 * np.pi * np.cumsum(f0 + wob * np.sin(2 * np.pi * wob_hz * t)) / SR
    return np.sin(phase)


def sweep_noise(n, f_from, f_to, q=6.0):
    """Ruido que pasa por un filtro resonante que se mueve de f_from a f_to (un "fiuuu" de viento)."""
    x = rng.standard_normal(n)
    f = np.geomspace(f_from, f_to, n)
    y = np.zeros(n)
    y1 = y2 = 0.0
    for i in range(n):  # filtro pasa-banda de dos polos, con la frecuencia cambiando en cada muestra
        w = 2 * np.pi * f[i] / SR
        r = 1.0 - w / q
        y0 = x[i] * (1 - r) + 2 * r * np.cos(w) * y1 - r * r * y2
        y[i] = y0
        y2, y1 = y1, y0
    return y / (np.abs(y).max() + 1e-9)


def pulsar():
    """El pulsar: nada de golpes. Un pulso cósmico, como en las películas del espacio.
    "pulsar_fondo": un drone grave que late, viento cósmico que va y viene, un coro fantasma
    desafinado y silbidos lejanos. Se repite cada 8 s sin corte.
    "pulso": cada vuelta del haz, un "uuuuum" que crece y se va: un grave profundo, un soplido
    que baja como si algo enorme pasara junto a ti, y un brillo de tonos que se desafinan."""
    sec = 8.0
    t = t_axis(sec)
    n = len(t)
    # Drone grave: dos senos casi iguales (41 y 41.25 Hz) que "laten" juntos, y su octava.
    drone = np.sin(2 * np.pi * 41.0 * t) + np.sin(2 * np.pi * 41.25 * t) + 0.4 * np.sin(2 * np.pi * 82.125 * t)
    drone *= 0.55 + 0.45 * np.sin(2 * np.pi * 0.25 * t) ** 2
    # Viento cósmico: ruido en dos bandas que suben y bajan despacio, alternadas.
    wind = band_noise(n, 180, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 8.0)) + band_noise(n, 600, 2400) * 0.5 * (0.5 - 0.5 * np.sin(2 * np.pi * t / 8.0))
    # Coro fantasma: acorde menor con un tritono (suena raro, "mal"), cada voz ondulando un poco.
    choir = sum(fm_tone(f, f * 0.006, 0.125 * k, t) * a for k, (f, a) in enumerate([(110.0, 0.5), (130.875, 0.35), (155.625, 0.3), (220.25, 0.18), (311.25, 0.1)], 1))
    choir *= 0.6 + 0.4 * np.sin(2 * np.pi * t / 4.0 + 1.0)
    # Silbidos lejanos, como un theremin que no se decide.
    whistle = fm_tone(880.0, 120.0, 0.125, t) * (np.maximum(np.sin(2 * np.pi * t / 8.0 + 2.0), 0) ** 3) * 0.12
    whistle += fm_tone(1320.0, 90.0, 0.25, t) * (np.maximum(np.sin(2 * np.pi * t / 8.0 - 1.0), 0) ** 4) * 0.07
    # Muy al fondo, el "tic" del radiotelescopio: chasquidos suaves a 40 por segundo, filtrados.
    clicks = band_noise(n, 300, 1500) * np.exp(-((t * 40.0) % 1.0) * 30.0) * 0.12
    bed = drone * 0.5 + wind * 0.35 + choir * 0.5 + whistle + clicks
    save("pulsar_fondo", reverb(bed, 3.5, 0.5), gain=0.7)

    sec = 1.6
    t = t_axis(sec)
    n = len(t)
    swell = np.minimum(t / 0.12, 1.0) * np.exp(-np.maximum(t - 0.12, 0) * 3.2)  # crece rápido y se va despacio
    sub = np.sin(2 * np.pi * np.cumsum(46.0 * np.exp(-t * 0.35)) / SR) * swell
    whoosh = sweep_noise(n, 2400.0, 180.0) * np.exp(-((t - 0.2) / 0.3) ** 2)
    shimmer = sum(np.sin(2 * np.pi * np.cumsum(f * (1.0 - 0.04 * t / sec) * np.ones(n)) / SR + k) for k, f in enumerate([220.0, 221.3, 329.6, 466.2, 659.3, 932.3]))
    shimmer *= swell * (0.6 + 0.4 * np.sin(2 * np.pi * 7.0 * t)) / 6.0  # trémolo: brilla
    # El cuerpo del "uuum": un tono grave-medio que baja un poco, con armónicos (se oye en bocinas chicas).
    body = sum(np.sin(2 * np.pi * np.cumsum(h * 98.0 * (1.0 - 0.18 * t / sec) * np.ones(n)) / SR) / h for h in (1, 2, 3, 5)) * swell
    pulso = sub * 0.5 + body * 0.45 + whoosh * 0.6 + shimmer * 0.8
    pulso *= env(n, 0.0, 0.3)
    save("pulso", reverb(pulso, 2.2, 0.4, circular=False), gain=0.75)


if __name__ == "__main__":
    import sys
    os.makedirs(OUT, exist_ok=True)
    if sys.argv[1:] == ["pulsar"]:  # solo los del pulsar
        pulsar()
        sys.exit()
    musica_titulo()
    zumbido()
    ambiente_estacion()
    sfx()
    pulsar()
