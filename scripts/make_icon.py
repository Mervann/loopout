#!/usr/bin/env python3
"""Loopout uygulama ikonunu üretir (orijinal tasarım, platform logosu yok).

Sönümlenip düz bir çizgiye dönüşen ve bir noktada duran dalga: "döngüden çık".
Geometri UI/SplashView.swift içindeki LoopoutMark ile aynıdır.

Kullanım:  python3 scripts/make_icon.py
Gerekli:   Pillow  (pip install pillow)
"""
from pathlib import Path
from PIL import Image, ImageDraw

SIZE = 1024
SS = 4                     # süper örnekleme (kenar yumuşatma)
BG = (141, 168, 143)       # adaçayı yeşili
LINE = (245, 240, 228)     # krem
BG_DARK = (31, 42, 34)     # koyu mod ikonu zemini
LINE_DARK = (157, 187, 160)

OUT = Path(__file__).resolve().parent.parent / "Loopout" / "Assets.xcassets" / "AppIcon.appiconset"

def bezier(p0, p1, p2, p3, n=900):
    pts = []
    for i in range(n + 1):
        t = i / n
        mt = 1 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts

def render(bg, line):
    s = SIZE * SS
    img = Image.new("RGB", (s, s), bg)
    d = ImageDraw.Draw(img)
    P = lambda x, y: (x * s, y * s)
    pts = []
    pts += bezier(P(0.12, 0.50), P(0.17, 0.30), P(0.25, 0.30), P(0.30, 0.50))
    pts += bezier(P(0.30, 0.50), P(0.35, 0.62), P(0.41, 0.62), P(0.46, 0.50))[1:]
    pts += bezier(P(0.46, 0.50), P(0.50, 0.45), P(0.56, 0.45), P(0.60, 0.50))[1:]
    x0, y0 = P(0.60, 0.50)
    x1, _ = P(0.70, 0.50)
    pts += [(x0 + (x1 - x0) * i / 300, y0) for i in range(1, 301)]
    # Kalınlığı sabit, pürüzsüz bir çizgi: yol boyunca sık aralıklarla daire bas
    r = 0.0275 * s
    for (x, y) in pts:
        d.ellipse((x - r, y - r, x + r, y + r), fill=line)
    cx, cy = P(0.82, 0.50)
    R = 0.055 * s
    d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=line)
    return img.resize((SIZE, SIZE), Image.LANCZOS)

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    render(BG, LINE).save(OUT / "AppIcon.png")
    render(BG_DARK, LINE_DARK).save(OUT / "AppIcon-Dark.png")
    print("Yazıldı:", OUT)
