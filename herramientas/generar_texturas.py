"""Genera las texturas realistas de la estación (todas se repiten sin costura).

Cada material sale en tres imágenes dentro de texturas/:
  <nombre>_color.png   el color
  <nombre>_normal.png  los relieves (tornillos, costuras, arrugas)
  <nombre>_orm.png     R = sombra en los huecos, G = qué tan áspero (rugosidad), B = qué tan metálico

Uso:  python3 herramientas/generar_texturas.py
Necesita numpy y Pillow.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

N = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "texturas")
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:N, 0:N] / N


def font(size, bold=False):
    for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""),
              "/usr/share/fonts/truetype/freefont/FreeSans.ttf"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def noise(scale, n=N):
    """Ruido suave que se repite: ruido blanco filtrado en frecuencia. scale = tamaño de los grumos en px."""
    f = np.fft.fftfreq(n)
    k = np.sqrt(f[:, None] ** 2 + f[None, :] ** 2)
    filt = np.exp(-(k * scale) ** 2)
    r = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * filt))
    return (r - r.mean()) / (r.std() + 1e-9)


def fbm(scale, octaves=5):
    v = np.zeros((N, N))
    a = 1.0
    for _ in range(octaves):
        v += a * noise(scale)
        scale /= 2.0
        a *= 0.5
    return v / 1.9


def blur(img, scale):
    f = np.fft.fftfreq(img.shape[0])
    k = np.sqrt(f[:, None] ** 2 + f[None, :] ** 2)
    return np.real(np.fft.ifft2(np.fft.fft2(img) * np.exp(-(k * scale) ** 2)))


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)  # convención OpenGL (la que usa Godot)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(name, color, height, strength, rough, metal=0.0, ao=None):
    def u8(a):
        return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    u8(color).save(os.path.join(OUT, name + "_color.png"))
    u8(normal_from_height(height, strength)).save(os.path.join(OUT, name + "_normal.png"))
    if ao is None:
        ao = np.clip(1.0 - np.maximum(0, -(height - blur(height, 12))) * 3.0, 0.4, 1.0)
    metal = np.broadcast_to(metal, (N, N))
    u8(np.stack([ao, rough, metal], -1)).save(os.path.join(OUT, name + "_orm.png"))
    print("listo", name)


def rect_mask(x0, y0, x1, y1, soft=1.5):
    px, py = xx * N, yy * N
    d = np.minimum(np.minimum(px - x0, x1 - px), np.minimum(py - y0, y1 - py))
    return np.clip(d / soft + 0.5, 0, 1), d


def circle(cx, cy, r, soft=1.0):
    px, py = xx * N, yy * N
    d = np.sqrt(((px - cx + N / 2) % N - N / 2) ** 2 + ((py - cy + N / 2) % N - N / 2) ** 2)
    return np.clip((r - d) / soft + 0.5, 0, 1), d


def text_layer(items):
    """Letreros pintados: [(texto, x, y, tamaño, negrita)] -> máscara 0..1."""
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)
    for t, x, y, s, b in items:
        d.text((x, y), t, fill=255, font=font(s, b))
    return np.asarray(img) / 255.0


def grime(amount):
    """Suciedad: manchas suaves + marcas de dedos cerca de las orillas."""
    return np.clip(fbm(160) * 0.35 + 0.45, 0, 1) ** 4 * amount * (0.7 + 0.3 * np.clip(noise(6) * 0.5 + 0.5, 0, 1))


# ---------------------------------------------------------------- paneles blancos del interior

def panels(name, base, seed):
    global rng
    rng = np.random.default_rng(seed)
    h = np.zeros((N, N))
    col = np.ones((N, N, 3)) * base
    rough = np.full((N, N), 0.42)
    # Dos tapas por cuadro (como los paneles de los racks), con una ranura entre ellas.
    tiles = [(0, 0, 512, 1024), (512, 0, 1024, 600), (512, 600, 1024, 1024)]
    for (x0, y0, x1, y1) in tiles:
        m, d = rect_mask(x0 + 6, y0 + 6, x1 - 6, y1 - 6)
        bevel = np.clip(d / 10.0, 0, 1)
        h += m * (0.6 + 0.4 * bevel)
        tint = 1.0 + rng.uniform(-0.025, 0.025)
        col *= np.where(m[..., None] > 0.5, tint, 1.0)
        # Tornillos en las esquinas.
        for cx, cy in [(x0 + 26, y0 + 26), (x1 - 26, y0 + 26), (x0 + 26, y1 - 26), (x1 - 26, y1 - 26)]:
            c, cd = circle(cx, cy, 9)
            h -= c * 0.25 * (1 - (cd / 9) ** 2).clip(0)
            slot = c * (np.abs((yy * N - cy) * 0.7 + (xx * N - cx) * 0.7) < 1.6)
            h -= slot * 0.3
            col = col * (1 - c[..., None] * 0.35) + c[..., None] * np.array([0.55, 0.56, 0.58]) * 0.35
            rough = rough * (1 - c) + c * 0.3
    # Manijas empotradas y letreros pequeños de la tripulación/NASA-ish.
    for (cx, cy) in [(256, 512), (768, 300)]:
        m, d = rect_mask(cx - 60, cy - 14, cx + 60, cy + 14, 2)
        h -= m * 0.35
        col *= 1 - m[..., None] * 0.15
    # Manchitas y raspones.
    g = grime(0.08)
    col *= (1 - g)[..., None]
    scratches = np.clip(noise(1.2) * (noise(60) > 1.2), 0, 1) * 0.5
    rough = rough + g * 0.6 + fbm(40) * 0.04 + scratches * 0.2
    h += fbm(3) * 0.004  # textura fina de la pintura
    col += fbm(6)[..., None] * 0.008
    save(name, col, h, 6.0, rough)


# ---------------------------------------------------------------- pared acolchada (tela blanca)

def quilted(name, base, cells, seed, stitch_col=None):
    global rng
    rng = np.random.default_rng(seed)
    c = cells
    u, v = (xx * c) % 1.0, (yy * c) % 1.0
    # Cojín: más alto en el centro de cada cuadro, hundido en las costuras.
    pillow = np.sin(u * np.pi) * np.sin(v * np.pi)
    pillow = pillow ** 0.45
    wrinkles = fbm(30) * 0.08 + noise(8) * 0.02
    weave = (np.sin(xx * N * np.pi * 0.9) * np.sin(yy * N * np.pi * 0.9)) * 0.004
    seam = np.exp(-((np.minimum(u, 1 - u) * N / c) / 2.0) ** 2) + np.exp(-((np.minimum(v, 1 - v) * N / c) / 2.0) ** 2)
    stitches = seam.clip(0, 1) * (np.sin((xx + yy) * N * 0.9) > 0.3)
    h = pillow + wrinkles * pillow + weave - stitches * 0.05
    col = np.ones((N, N, 3)) * base
    col *= (0.88 + 0.12 * pillow)[..., None]
    col *= (1 + fbm(80) * 0.02)[..., None]
    if stitch_col is not None:
        col = col * (1 - stitches[..., None] * 0.6) + np.array(stitch_col) * stitches[..., None] * 0.6
    g = grime(0.06)
    col *= (1 - g)[..., None]
    rough = 0.85 + noise(4) * 0.04 - stitches * 0.1
    save(name, col, h * 10.0, 1.0, rough, ao=np.clip(0.75 + 0.25 * pillow, 0, 1))


# ---------------------------------------------------------------- metal cepillado

def brushed(name):
    global rng
    rng = np.random.default_rng(3)
    f = np.fft.fftfreq(N)
    # Ruido estirado en una dirección: las rayitas del cepillado.
    filt = np.exp(-(f[:, None] * 2.0) ** 2 - (f[None, :] * 300.0) ** 2)
    streak = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * filt))
    streak = (streak - streak.mean()) / streak.std()
    col = np.ones((N, N, 3)) * 0.78 + streak[..., None] * 0.025 + fbm(120)[..., None] * 0.02
    g = grime(0.12)
    col *= (1 - g)[..., None]
    rough = 0.3 + streak * 0.03 + g * 0.3 + fbm(30) * 0.03
    save(name, col, streak * 0.02, 2.0, rough, metal=1.0)


# ---------------------------------------------------------------- casco exterior (mantas blancas)

def hull(name):
    global rng
    rng = np.random.default_rng(11)
    h = np.zeros((N, N))
    col = np.ones((N, N, 3)) * 0.86
    # Mantas cosidas en cuadros grandes; cada una un poco arrugada e inflada distinto.
    for i in range(2):
        for j in range(2):
            m, d = rect_mask(i * 512 + 4, j * 512 + 4, i * 512 + 508, j * 512 + 508, 3)
            puff = np.clip(d / 60.0, 0, 1) ** 0.6
            h += m * puff * 0.5
            col *= np.where(m[..., None] > 0.5, 1 + rng.uniform(-0.03, 0.02), 1.0)
    wr = fbm(40)
    wr2 = np.abs(noise(24)) * 0.3
    h += (wr * 0.25 - wr2 * 0.3)
    col *= (1 + wr * 0.03 - wr2 * 0.05)[..., None]
    # Parches de velcro y cintas de aluminio entre mantas.
    tape, _ = rect_mask(500, 0, 524, 1024, 1)
    tape2, _ = rect_mask(0, 500, 1024, 524, 1)
    tape = np.maximum(tape, tape2)
    col = col * (1 - tape[..., None]) + tape[..., None] * 0.7
    for (cx, cy) in [(120, 140), (880, 700), (300, 820)]:
        m, _ = rect_mask(cx - 30, cy - 20, cx + 30, cy + 20, 1)
        col = col * (1 - m[..., None] * 0.6) + m[..., None] * np.array([0.6, 0.6, 0.55]) * 0.6
    labels = text_layer([("ALBA  MOD-2", 600, 60, 26, True), ("HDL 04", 60, 600, 30, True)])
    col = col * (1 - labels[..., None] * 0.6) + labels[..., None] * np.array([0.1, 0.15, 0.35]) * 0.6
    g = grime(0.15)
    col = col * (1 - g[..., None]) + g[..., None] * np.array([0.5, 0.45, 0.38]) * 0.8
    rough = 0.7 + wr * 0.1 - tape * 0.4
    metal = tape * 0.9
    save(name, col, h, 2.5, rough, metal=metal)


# ---------------------------------------------------------------- paneles solares

def solar(name):
    global rng
    rng = np.random.default_rng(5)
    cells = 8
    u, v = (xx * cells) % 1.0, (yy * cells) % 1.0
    gap = (np.minimum(u, 1 - u) < 0.025) | (np.minimum(v, 1 - v) < 0.025)
    # Celdas con las esquinas cortadas (como las de silicio).
    corner = (np.minimum(u, 1 - u) + np.minimum(v, 1 - v)) < 0.08
    fingers = (np.abs(((v * 24) % 1.0) - 0.5) > 0.47)
    busbar = (np.abs(u - 0.33) < 0.008) | (np.abs(u - 0.66) < 0.008)
    col = np.ones((N, N, 3)) * np.array([0.03, 0.05, 0.12])
    col += noise(200)[..., None] * np.array([0.01, 0.01, 0.03])
    col = np.where((fingers | busbar)[..., None], np.array([0.45, 0.45, 0.47]), col)
    col = np.where((gap | corner)[..., None], np.array([0.85, 0.83, 0.78]), col)
    h = np.where(gap, -0.5, 0.0) + np.where(busbar, 0.2, 0.0)
    rough = np.where(gap | corner, 0.6, 0.15) + noise(80) * 0.02
    metal = np.where(fingers | busbar, 1.0, 0.0)
    save(name, col, h, 2.0, rough, metal=metal)


# ---------------------------------------------------------------- tela de bolsas de carga

def fabric(name, base, seed):
    global rng
    rng = np.random.default_rng(seed)
    weave = np.sin(xx * N * np.pi * 0.5) * 0.5 + np.sin(yy * N * np.pi * 0.5) * 0.5
    h = weave * 0.15 + fbm(60) * 0.4 + np.abs(noise(20)) * -0.3
    col = np.ones((N, N, 3)) * base * (1 + weave[..., None] * 0.04 + fbm(100)[..., None] * 0.04)
    seam_d = np.minimum(np.abs(xx * N - 512), np.abs(yy * N - 512))
    stitch = (seam_d < 3) & (np.sin((xx + yy) * N * 0.6) > 0)
    col = np.where(stitch[..., None], col * 0.7, col)
    h -= np.exp(-(seam_d / 6) ** 2) * 0.5
    g = grime(0.12)
    col *= (1 - g)[..., None]
    save(name, col, h, 4.0, 0.9 + noise(5) * 0.03)


# ---------------------------------------------------------------- rejilla perforada

def grille(name):
    holes = 24
    u, v = (xx * holes) % 1.0, (yy * holes + ((np.floor(xx * holes) % 2) * 0.5)) % 1.0
    d = np.sqrt((u - 0.5) ** 2 + (v - 0.5) ** 2)
    hole = np.clip((0.32 - d) * 60, 0, 1)
    col = np.ones((N, N, 3)) * 0.8 * (1 - hole[..., None] * 0.95)
    h = -hole
    save(name, col, h, 12.0, 0.4 + hole * 0.5, metal=0.8 * (1 - hole), ao=1 - hole * 0.9)


# ---------------------------------------------------------------- franjas de advertencia

def stripes(name):
    global rng
    rng = np.random.default_rng(2)
    s = ((xx + yy) * 8) % 1.0 < 0.5
    col = np.where(s[..., None], np.array([0.95, 0.72, 0.05]), np.array([0.04, 0.04, 0.04]))
    wear = np.clip(fbm(50) * 0.8 + noise(3) * 0.3 - 1.1, 0, 1)
    col = col * (1 - wear[..., None]) + wear[..., None] * 0.6
    save(name, col, fbm(4) * 0.01 - wear * 0.1, 4.0, 0.5 + wear * 0.2, metal=wear * 0.8)


# ---------------------------------------------------------------- pantallas, mapa, foto, hoja

def screen(name, tint):
    img = Image.new("RGB", (N, N), (3, 6, 8))
    d = ImageDraw.Draw(img)
    t = tuple(int(c * 255) for c in tint)
    dim = tuple(int(c * 90) for c in tint)
    d.rectangle([20, 20, N - 20, 90], outline=t, width=3)
    d.text((40, 32), "ECLSS  O2 21.3%  CO2 0.38 kPa", fill=t, font=font(36, True))
    for k in range(5):  # gráficas
        y0 = 130 + k * 170
        d.rectangle([20, y0, 600, y0 + 140], outline=dim, width=2)
        pts = [(20 + i * 6, y0 + 70 + int(50 * np.sin(i * 0.15 + k) * np.cos(i * 0.05 * (k + 1)))) for i in range(97)]
        d.line(pts, fill=t, width=3)
        d.text((630, y0 + 10), ["CABIN P", "TEMP", "HUMID", "FAN RPM", "PWR BUS"][k], fill=t, font=font(34, True))
        d.text((630, y0 + 60), ["101.2 kPa", "22.4 C", "41 %", "3120", "120.4 V"][k], fill=dim, font=font(40))
    a = np.asarray(img) / 255.0
    scan = (np.sin(yy * N * np.pi * 0.5) * 0.08 + 0.92)[..., None]
    a = a * scan
    save(name, a, np.zeros((N, N)), 1.0, np.full((N, N), 0.08))


def station_map(name):
    img = Image.new("RGB", (N, N), (4, 10, 16))
    d = ImageDraw.Draw(img)
    c = (110, 220, 255)
    for (x0, y0, x1, y1) in [(450, 100, 574, 900), (150, 440, 874, 560), (450, 20, 574, 100)]:
        d.rectangle([x0, y0, x1, y1], outline=c, width=5)
    for (x, y) in [(512, 500), (512, 160), (512, 840)]:
        d.ellipse([x - 70, y - 70, x + 70, y + 70], outline=c, width=5)
    d.text((40, 40), "ALBA  //  PLANO", fill=c, font=font(40, True))
    d.ellipse([500, 488, 524, 512], fill=(255, 80, 60))
    d.text((540, 480), "USTED ESTA AQUI", fill=(255, 120, 100), font=font(26, True))
    a = np.asarray(img) / 255.0
    save(name, a, np.zeros((N, N)), 1.0, np.full((N, N), 0.1))


def photo(name):
    # Una foto de casa: atardecer en montañas, con un borde blanco.
    sky = np.stack([0.95 - yy * 0.3, 0.55 + yy * 0.1, 0.35 + yy * 0.4], -1)
    ridge = 0.55 + 0.08 * np.sin(xx * 9) + 0.05 * np.sin(xx * 23 + 1) + noise(30)[0][None, :] * 0.0
    mount = (yy > ridge)[..., None]
    col = np.where(mount, np.array([0.12, 0.1, 0.16]) + (yy[..., None] - 0.55) * 0.2, sky)
    sun, _ = circle(600, 520, 60, 3)
    col = np.where(mount, col, col * (1 - sun[..., None]) + sun[..., None] * np.array([1.0, 0.85, 0.5]))
    border, _ = rect_mask(40, 40, N - 40, N - 40, 1)
    col = col * border[..., None] + (1 - border[..., None]) * 0.93
    save(name, col, fbm(3) * 0.01, 1.0, np.full((N, N), 0.25))


def leaf(name):
    global rng
    rng = np.random.default_rng(9)
    vein = np.exp(-((xx - 0.5) * 120) ** 2) + sum(np.exp(-((yy - 0.5 - (xx - 0.5) * s - k) * 200) ** 2) * 0.6
                                                  for s in (0.8, -0.8) for k in np.arange(-0.6, 0.7, 0.12))
    vein = np.clip(vein, 0, 1)
    col = np.array([0.12, 0.32, 0.06]) * (1 + fbm(60)[..., None] * 0.15) + vein[..., None] * np.array([0.12, 0.18, 0.05])
    save(name, col, vein * 0.3 + fbm(10) * 0.05, 4.0, 0.45 + noise(20) * 0.05)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    panels("panel_blanco", np.array([0.86, 0.87, 0.86]), 1)
    panels("panel_crema", np.array([0.85, 0.82, 0.74]), 2)
    quilted("pared_acolchada", np.array([0.9, 0.9, 0.88]), 3, 3)
    quilted("saco_azul", np.array([0.12, 0.25, 0.55]), 6, 4, [0.8, 0.8, 0.8])
    quilted("saco_rojo", np.array([0.55, 0.1, 0.08]), 6, 5, [0.8, 0.8, 0.8])
    brushed("metal")
    hull("casco")
    solar("solar")
    fabric("tela", np.array([0.78, 0.76, 0.7]), 6)
    grille("rejilla")
    stripes("franjas")
    screen("pantalla_azul", (0.5, 0.8, 1.0))
    screen("pantalla_verde", (0.4, 1.0, 0.55))
    station_map("mapa")
    photo("foto")
    leaf("hoja")
