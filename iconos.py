# Genera el icono (planeta con anillo) en todos los tamaños: python iconos.py
import pathlib, zlib, struct, math

def punto(u, v):
    g = max(0, 1 - math.hypot(u + .35, v + .45) / 1.5)
    h = max(0, 1 - math.hypot(u - .5, v - .55) / 1.3)
    c = [12 + 90*g + 120*h*h, 9 + 40*g + 20*h, 24 + 190*g + 90*h]
    a = u*math.cos(-.42) - v*math.sin(-.42)
    b = u*math.sin(-.42) + v*math.cos(-.42)
    planeta = math.hypot(u, v) < .40
    if planeta:
        luz = max(0, 1 - math.hypot(u + .16, v + .18) / .66)
        c = [150 + 105*luz, 90 + 140*luz, 235 + 20*luz]
    if abs(math.hypot(a / .74, b / .25) - 1) < .075 and (b > 0 or not planeta):
        c = [255, 226, 190]
    return c

def png(lado):
    m = 3 if lado < 400 else 2  # muestras por píxel, para bordes suaves
    filas = []
    for y in range(lado):
        fila = bytearray(1)
        for x in range(lado):
            s = [punto((x + (i + .5)/m) / lado*2 - 1, (y + (j + .5)/m) / lado*2 - 1) for i in range(m) for j in range(m)]
            fila += bytes(min(255, int(sum(k)/len(s))) for k in zip(*s))
        filas.append(bytes(fila))
    def trozo(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    return b"\x89PNG\r\n\x1a\n" + trozo(b"IHDR", struct.pack(">IIBBBBB", lado, lado, 8, 2, 0, 0, 0)) + trozo(b"IDAT", zlib.compress(b"".join(filas), 9)) + trozo(b"IEND", b"")

hechos = {}
destinos = [*pathlib.Path("android/app/src/main/res").glob("mipmap-*/ic_launcher.png"),
            *pathlib.Path("ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"),
            *pathlib.Path("web/icons").glob("*.png"), pathlib.Path("web/favicon.png")]
for f in destinos:
    lado = struct.unpack(">I", f.read_bytes()[16:20])[0]
    hechos.setdefault(lado, None)
    hechos[lado] = hechos[lado] or png(lado)
    f.write_bytes(hechos[lado])
print(len(destinos), "iconos")
