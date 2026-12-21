#!/usr/bin/env python3
"""Draw the fictional posters of the WatchNext demo catalog.

    python3 AppStore/DemoServer/generate_posters.py

Every poster is an invented title with invented artwork: one scene tied to the
title, a title block, a tagline and a credit line. The script writes each one
as SVG, renders it at 600 x 900 into `posters/` for the demo server, and
scales a 300 x 450 copy into the package resources that demo mode ships.

Needs macOS (the system fonts and `sips`) and Google Chrome, which renders the
SVG filters.
"""
import math
import os
import random
import subprocess
import sys
import tempfile

W, H = 600, 900
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
BUNDLED = "../../Packages/WatchNextCore/Sources/WatchNextCore/Resources/DemoPosters"


def wrap(defs, body):
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
<filter id="grain" x="0" y="0" width="100%" height="100%">
  <feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" seed="7"/>
  <feColorMatrix type="saturate" values="0"/>
</filter>
<filter id="blur4"><feGaussianBlur stdDeviation="4"/></filter>
<filter id="blur10"><feGaussianBlur stdDeviation="10"/></filter>
<filter id="blur24"><feGaussianBlur stdDeviation="24"/></filter>
<radialGradient id="vignette" cx="50%" cy="45%" r="75%">
  <stop offset="55%" stop-color="#000" stop-opacity="0"/>
  <stop offset="100%" stop-color="#000" stop-opacity="0.55"/>
</radialGradient>
{defs}
</defs>
{body}
<rect width="{W}" height="{H}" fill="url(#vignette)"/>
<rect width="{W}" height="{H}" filter="url(#grain)" opacity="0.16" style="mix-blend-mode:overlay"/>
</svg>
"""


def text(x, y, content, size, family, fill, weight="400", spacing=0, anchor="middle", extra=""):
    return (f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" font-weight="{weight}" '
            f'fill="{fill}" letter-spacing="{spacing}" text-anchor="{anchor}" {extra}>{content}</text>')


def credits(line, fill, y=868):
    return text(W / 2, y, line, 13, "'DIN Condensed', 'Avenir Next Condensed', sans-serif", fill, "700", 2.2,
                extra='opacity="0.75"')


def stars(rng, count, y_max, fill="#fff"):
    out = []
    for _ in range(count):
        x, y = rng.uniform(0, W), rng.uniform(0, y_max)
        r = rng.choice([0.6, 0.8, 1.0, 1.4, 1.9])
        out.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{fill}" opacity="{rng.uniform(0.35, 1):.2f}"/>')
    return "".join(out)


def wave(y, amplitude, length, phase, fill, opacity=1.0, step=6):
    points = [f"{x},{y + amplitude * math.sin((x + phase) / length * 2 * math.pi):.1f}" for x in range(0, W + step, step)]
    return f'<polygon points="0,{H} {" ".join(points)} {W},{H}" fill="{fill}" opacity="{opacity}"/>'


def harbor_lights():
    rng = random.Random(11)
    defs = """
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#060b22"/><stop offset="0.55" stop-color="#1b2f63"/><stop offset="0.62" stop-color="#27407a"/>
  <stop offset="0.63" stop-color="#0c1c3f"/><stop offset="1" stop-color="#050b1c"/>
</linearGradient>
<linearGradient id="beam" x1="1" y1="0" x2="0" y2="0">
  <stop offset="0" stop-color="#ffe9a6" stop-opacity="0.85"/><stop offset="1" stop-color="#ffe9a6" stop-opacity="0"/>
</linearGradient>
<linearGradient id="streak" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#ffc861" stop-opacity="0.9"/><stop offset="1" stop-color="#ffc861" stop-opacity="0"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#sky)"/>', stars(rng, 150, 520)]
    # Far shore with the row of harbour lights and their reflections.
    body.append('<path d="M0 560 Q120 540 230 552 T420 548 L600 556 L600 566 L0 566Z" fill="#0a1530"/>')
    for i in range(22):
        x = 18 + i * 19.5 + rng.uniform(-4, 4)
        colour = rng.choice(["#ffc861", "#ffdf9a", "#ff9f5a"])
        length = rng.uniform(60, 170)
        body.append(f'<rect x="{x - 1.6:.1f}" y="566" width="3.2" height="{length:.0f}" fill="url(#streak)" opacity="0.8"/>')
        body.append(f'<circle cx="{x:.1f}" cy="556" r="7" fill="{colour}" opacity="0.35" filter="url(#blur4)"/>')
        body.append(f'<circle cx="{x:.1f}" cy="556" r="2.2" fill="{colour}"/>')
    for i in range(26):
        y = 580 + i * 12
        body.append(f'<line x1="{rng.uniform(0, 200):.0f}" y1="{y}" x2="{rng.uniform(380, 600):.0f}" y2="{y}" '
                    f'stroke="#9db7ff" stroke-width="1" opacity="{rng.uniform(0.04, 0.14):.2f}"/>')
    # Headland and lighthouse.
    body.append('<path d="M330 566 Q380 470 470 455 Q540 445 600 470 L600 566Z" fill="#050914"/>')
    body.append('<polygon points="250,188 508,300 508,360" fill="url(#beam)" filter="url(#blur4)" opacity="0.9" transform="rotate(8 508 330)"/>')
    body.append('<polygon points="60,250 508,318 508,346" fill="url(#beam)" filter="url(#blur10)" opacity="0.55"/>')
    body.append('<polygon points="488,460 528,460 520,352 496,352" fill="#efe6d2"/>')
    body.append('<polygon points="491,420 525,420 523,392 493,392" fill="#b8392f"/>')
    body.append('<rect x="490" y="338" width="36" height="6" fill="#1a1a22"/>')
    body.append('<rect x="496" y="314" width="24" height="26" fill="#ffe9a6"/>')
    body.append('<circle cx="508" cy="327" r="26" fill="#ffe9a6" opacity="0.55" filter="url(#blur10)"/>')
    body.append('<polygon points="492,314 524,314 508,294" fill="#1a1a22"/>')
    # A boat at anchor.
    body.append('<path d="M118 640 L206 640 L192 658 L130 658Z" fill="#03060f"/>')
    body.append('<line x1="160" y1="640" x2="160" y2="566" stroke="#03060f" stroke-width="3"/>')
    body.append('<polygon points="163,574 163,634 204,634" fill="#03060f"/>')
    body.append('<circle cx="160" cy="566" r="2.4" fill="#ffc861"/>')
    body.append(text(W / 2, 752, "HARBOR", 86, "Didot, 'Bodoni 72', serif", "#f6ecd4", "700", 8))
    body.append(text(W / 2, 818, "LIGHTS", 60, "Didot, 'Bodoni 72', serif", "#ffc861", "400", 30))
    body.append(text(W / 2, 110, "Every light keeps a secret.", 21, "Baskerville, serif", "#cfd9ff", "400", 1, extra='font-style="italic"'))
    body.append(credits("A SERIES FROM THE NORTH PIER  ·  CREATED BY THE NIGHT WATCH  ·  MUSIC BY LOW TIDE", "#cfd9ff"))
    return wrap(defs, "".join(body))


def cartographers():
    rng = random.Random(23)
    defs = """
<radialGradient id="paper" cx="50%" cy="40%" r="80%">
  <stop offset="0" stop-color="#f2e6c8"/><stop offset="0.7" stop-color="#dcc79a"/><stop offset="1" stop-color="#b89b62"/>
</radialGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#paper)"/>']
    for i in range(1, 12):
        body.append(f'<line x1="{i * 50}" y1="0" x2="{i * 50}" y2="{H}" stroke="#7a5b2e" stroke-width="0.7" opacity="0.22"/>')
    for i in range(1, 18):
        body.append(f'<line x1="0" y1="{i * 50}" x2="{W}" y2="{i * 50}" stroke="#7a5b2e" stroke-width="0.7" opacity="0.22"/>')

    def contours(cx, cy, rings, base, seed):
        local = random.Random(seed)
        waves = [(local.uniform(0.04, 0.16), local.randint(2, 6), local.uniform(0, 6.28)) for _ in range(4)]
        out = []
        for k in range(1, rings + 1):
            points = []
            for step in range(0, 361, 4):
                angle = math.radians(step)
                radius = base * k * (1 + sum(a * math.sin(n * angle + p + k * 0.12) for a, n, p in waves))
                points.append(f"{cx + radius * math.cos(angle):.1f},{cy + radius * 0.8 * math.sin(angle):.1f}")
            width = 2.2 if k % 4 == 0 else 1.1
            out.append(f'<polygon points="{" ".join(points)}" fill="none" stroke="#6b4a22" stroke-width="{width}" opacity="0.7"/>')
        return "".join(out)

    body.append(contours(210, 330, 12, 17, 1))
    body.append(contours(430, 520, 9, 15, 2))
    body.append(contours(140, 590, 6, 13, 3))
    body.append('<path d="M-10 470 C90 440 150 520 250 480 S400 380 470 420 S560 470 620 430" fill="none" stroke="#3f6f8f" stroke-width="5" opacity="0.55"/>')
    body.append('<path d="M70 640 C150 560 190 470 215 335 S330 300 425 515" fill="none" stroke="#a3271f" stroke-width="3.5" stroke-dasharray="11 8"/>')
    for cx, cy in [(425, 515)]:
        body.append(f'<path d="M{cx - 12} {cy - 12} L{cx + 12} {cy + 12} M{cx + 12} {cy - 12} L{cx - 12} {cy + 12}" stroke="#a3271f" stroke-width="5"/>')
    body.append('<circle cx="70" cy="640" r="6" fill="#a3271f"/>')
    for x, y in [(205, 318), (230, 338), (186, 342), (438, 500), (120, 580)]:
        body.append(f'<polygon points="{x},{y} {x - 12},{y + 18} {x + 12},{y + 18}" fill="#f2e6c8" stroke="#4a3216" stroke-width="2"/>')
    # Compass rose.
    cx, cy = 480, 150
    rose = []
    for i in range(8):
        angle = math.radians(i * 45)
        tip = 62 if i % 2 == 0 else 34
        left, right = angle - 0.2, angle + 0.2
        rose.append(f'<polygon points="{cx + tip * math.sin(angle):.1f},{cy - tip * math.cos(angle):.1f} '
                    f'{cx + 12 * math.sin(left):.1f},{cy - 12 * math.cos(left):.1f} {cx},{cy} '
                    f'{cx + 12 * math.sin(right):.1f},{cy - 12 * math.cos(right):.1f}" '
                    f'fill="{"#4a3216" if i % 2 == 0 else "#a3271f"}"/>')
    body.append(f'<circle cx="{cx}" cy="{cy}" r="70" fill="none" stroke="#4a3216" stroke-width="2"/>')
    body.append(f'<circle cx="{cx}" cy="{cy}" r="76" fill="none" stroke="#4a3216" stroke-width="0.8"/>')
    body.append("".join(rose))
    body.append(text(cx, cy - 84, "N", 22, "Baskerville, serif", "#4a3216", "700"))
    body.append(f'<rect x="22" y="22" width="{W - 44}" height="{H - 44}" fill="none" stroke="#4a3216" stroke-width="3"/>')
    body.append(f'<rect x="32" y="32" width="{W - 64}" height="{H - 64}" fill="none" stroke="#4a3216" stroke-width="1"/>')
    body.append(f'<rect x="60" y="690" width="{W - 120}" height="150" fill="#f2e6c8" stroke="#4a3216" stroke-width="2"/>')
    body.append(text(W / 2, 734, "THE", 26, "Baskerville, serif", "#a3271f", "700", 12))
    body.append(text(W / 2, 790, "CARTOGRAPHERS", 44, "Baskerville, 'Bodoni 72', serif", "#3a260f", "700", 2))
    body.append(text(W / 2, 822, "The map ends. They do not.", 19, "Baskerville, serif", "#5c4222", "400", 1, extra='font-style="italic"'))
    body.append(credits("A SERIES OFF THE MAP  ·  SURVEYED BY THE LONG WAY ROUND  ·  DRAWN AT ONE TO ONE", "#3a260f", 874))
    for _ in range(40):
        x, y = rng.uniform(40, 560), rng.uniform(40, 680)
        body.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rng.uniform(1, 9):.1f}" fill="#7a5b2e" opacity="{rng.uniform(0.03, 0.09):.2f}"/>')
    return wrap(defs, "".join(body))


def ninefold_station():
    rng = random.Random(37)
    defs = """
<radialGradient id="space" cx="50%" cy="38%" r="85%">
  <stop offset="0" stop-color="#2a1560"/><stop offset="0.5" stop-color="#120a33"/><stop offset="1" stop-color="#03030c"/>
</radialGradient>
<radialGradient id="planet" cx="38%" cy="12%" r="80%">
  <stop offset="0" stop-color="#7ff3e0"/><stop offset="0.35" stop-color="#1f9d9a"/><stop offset="1" stop-color="#062a3a"/>
</radialGradient>
<linearGradient id="hull" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#f4f1ff"/><stop offset="1" stop-color="#8b86b8"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#space)"/>', stars(rng, 260, 900)]
    body.append('<circle cx="300" cy="1120" r="560" fill="#39e6d2" opacity="0.25" filter="url(#blur24)"/>')
    body.append('<circle cx="300" cy="1130" r="540" fill="url(#planet)"/>')
    for i in range(7):
        body.append(f'<path d="M-40 {640 + i * 34} Q300 {596 + i * 30} 640 {650 + i * 34}" fill="none" stroke="#bafff4" stroke-width="{2 + i % 3}" opacity="0.10"/>')
    rx, ry = 205, 74
    h = ((rx - ry) ** 2) / ((rx + ry) ** 2)
    circumference = math.pi * (rx + ry) * (1 + 3 * h / (10 + math.sqrt(4 - 3 * h)))
    dash = circumference / 9
    gap = 16
    station = [f'<ellipse cx="0" cy="0" rx="{rx}" ry="{ry}" fill="none" stroke="#b56cff" stroke-width="30" opacity="0.35" filter="url(#blur10)"/>']
    for angle in range(0, 360, 40):
        a = math.radians(angle)
        station.append(f'<line x1="0" y1="0" x2="{rx * math.cos(a):.1f}" y2="{ry * math.sin(a):.1f}" stroke="#8b86b8" stroke-width="2.5" opacity="0.8"/>')
    station.append(f'<ellipse cx="0" cy="0" rx="{rx}" ry="{ry}" fill="none" stroke="url(#hull)" stroke-width="22" '
                   f'stroke-dasharray="{dash - gap:.1f} {gap}"/>')
    station.append(f'<ellipse cx="0" cy="0" rx="{rx}" ry="{ry}" fill="none" stroke="#1b1440" stroke-width="3" '
                   f'stroke-dasharray="{dash - gap:.1f} {gap}"/>')
    station.append(f'<ellipse cx="0" cy="0" rx="{rx * 0.42:.0f}" ry="{ry * 0.42:.0f}" fill="none" stroke="#cfcaf0" stroke-width="5"/>')
    station.append('<ellipse cx="0" cy="0" rx="30" ry="14" fill="url(#hull)"/>')
    station.append('<rect x="-7" y="-78" width="14" height="156" rx="7" fill="url(#hull)"/>')
    station.append('<circle cx="0" cy="-82" r="5" fill="#ff5d73"/>')
    for i in range(9):
        a = math.radians(i * 40 + 20)
        station.append(f'<circle cx="{rx * math.cos(a):.1f}" cy="{ry * math.sin(a):.1f}" r="3" fill="#ffe27a"/>')
    body.append(f'<g transform="translate(300 360) rotate(-17)">{"".join(station)}</g>')
    body.append(text(W / 2, 730, "NINEFOLD", 78, "Futura, 'Avenir Next', sans-serif", "#f4f1ff", "700", 10))
    body.append(text(W / 2, 790, "STATION", 40, "Futura, 'Avenir Next', sans-serif", "#062a3a", "700", 34))
    body.append(text(W / 2, 104, "NINE RINGS.  ONE WAY HOME.", 17, "Futura, 'Avenir Next', sans-serif", "#cfcaf0", "500", 6))
    body.append(credits("A SERIES IN NINE RINGS  ·  BUILT IN ORBIT BY THE SLOW ROTATION  ·  SOUND BY DEEP FIELD", "#cfcaf0"))
    return wrap(defs, "".join(body))


def saltmarsh():
    rng = random.Random(41)
    defs = """
<linearGradient id="dawn" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#cdd8d4"/><stop offset="0.42" stop-color="#f1e3c4"/><stop offset="0.5" stop-color="#f6d9a8"/>
  <stop offset="0.52" stop-color="#93a892"/><stop offset="1" stop-color="#2c3d33"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#dawn)"/>']
    body.append('<circle cx="390" cy="430" r="120" fill="#fff3cf" opacity="0.7" filter="url(#blur24)"/>')
    body.append('<circle cx="390" cy="430" r="46" fill="#fff8e3"/>')
    body.append('<path d="M0 452 Q90 436 180 448 T360 444 T600 450 L600 470 L0 470Z" fill="#7b9382" opacity="0.8"/>')
    body.append('<path d="M40 448 L52 430 L64 448Z" fill="#5d7566"/><rect x="46" y="440" width="12" height="10" fill="#5d7566"/>')
    # Winding channel that catches the light.
    body.append('<path d="M380 468 C300 520 470 560 360 620 S150 700 260 780 S420 860 330 900 L560 900 '
                'C470 850 330 800 420 730 S560 640 470 590 S360 520 410 468Z" fill="#f6e3b8" opacity="0.75"/>')
    for i in range(5):
        y = 470 + i * 44
        body.append(f'<rect x="-20" y="{y}" width="640" height="26" fill="#ffffff" opacity="{0.18 - i * 0.025:.3f}" filter="url(#blur10)"/>')
    for layer, (colour, count, low, high) in enumerate([("#49604f", 70, 560, 700), ("#2f4337", 90, 640, 800), ("#17241c", 110, 720, 880)]):
        for _ in range(count):
            x = rng.uniform(-10, 610)
            top = rng.uniform(low, high)
            lean = rng.uniform(-26, 26)
            width = rng.uniform(1.4, 3.4)
            body.append(f'<path d="M{x:.0f} 905 Q{x + lean * 0.3:.0f} {(top + 905) / 2:.0f} {x + lean:.0f} {top:.0f}" '
                        f'fill="none" stroke="{colour}" stroke-width="{width:.1f}" stroke-linecap="round"/>')
            if rng.random() < 0.45:
                body.append(f'<ellipse cx="{x + lean:.0f}" cy="{top - 9:.0f}" rx="3.4" ry="12" fill="{colour}" '
                            f'transform="rotate({lean * 0.8:.0f} {x + lean:.0f} {top:.0f})"/>')
    # Heron.
    heron = ('<path d="M0 0 C-6 -30 -24 -44 -16 -78 C-12 -94 -2 -98 6 -96 L34 -92 L8 -88 C2 -86 0 -80 0 -72 '
             'C0 -52 18 -40 22 -14 C40 -6 54 14 58 40 C30 38 6 28 0 0Z" fill="#101a15"/>'
             '<line x1="22" y1="30" x2="20" y2="118" stroke="#101a15" stroke-width="3"/>'
             '<line x1="34" y1="34" x2="40" y2="118" stroke="#101a15" stroke-width="3"/>')
    body.append(f'<g transform="translate(150 600)">{heron}</g>')
    body.append(text(W / 2, 178, "SALTMARSH", 68, "'Gill Sans', 'Avenir Next', sans-serif", "#22332a", "300", 16))
    body.append(f'<line x1="150" y1="204" x2="450" y2="204" stroke="#22332a" stroke-width="1.5"/>')
    body.append(text(W / 2, 236, "The tide remembers.", 21, "Baskerville, serif", "#22332a", "400", 1, extra='font-style="italic"'))
    body.append(credits("A SERIES OF TIDES  ·  FILMED AT LOW WATER BY THE GREY HOUR  ·  SCORE BY THE REED BEDS", "#f1e3c4"))
    return wrap(defs, "".join(body))


def paper_meridian():
    defs = """
<linearGradient id="cream" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#f7f0df"/><stop offset="1" stop-color="#e6d9bd"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#cream)"/>']
    cx, cy, r = 300, 400, 236
    body.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#fbf7ec" stroke="#1d2b4f" stroke-width="3"/>')
    for k in (0.2, 0.42, 0.64, 0.84):
        body.append(f'<ellipse cx="{cx}" cy="{cy}" rx="{r * k:.0f}" ry="{r}" fill="none" stroke="#1d2b4f" stroke-width="1.3" opacity="0.6"/>')
    for k in (-0.66, -0.33, 0, 0.33, 0.66):
        half = r * math.sqrt(1 - k * k)
        body.append(f'<path d="M{cx - half:.0f} {cy + r * k:.0f} Q{cx} {cy + r * k + 34:.0f} {cx + half:.0f} {cy + r * k:.0f}" '
                    f'fill="none" stroke="#1d2b4f" stroke-width="1.3" opacity="0.6"/>')
    body.append(f'<line x1="{cx}" y1="{cy - r - 60}" x2="{cx}" y2="{cy + r + 60}" stroke="#d1372c" stroke-width="7"/>')
    body.append(f'<circle cx="{cx}" cy="{cy - r - 60}" r="9" fill="#d1372c"/><circle cx="{cx}" cy="{cy + r + 60}" r="9" fill="#d1372c"/>')
    # Fold shadow: the right half of the globe sits slightly darker, as if creased.
    body.append(f'<path d="M{cx} {cy - r} A{r} {r} 0 0 1 {cx} {cy + r}Z" fill="#1d2b4f" opacity="0.07"/>')
    body.append('<path d="M78 592 C170 470 300 400 470 268" fill="none" stroke="#1d2b4f" stroke-width="2.4" stroke-dasharray="3 10" stroke-linecap="round"/>')
    plane = ('<polygon points="0,0 150,-64 62,26" fill="#ffffff" stroke="#1d2b4f" stroke-width="2.4" stroke-linejoin="round"/>'
             '<polygon points="62,26 150,-64 86,58" fill="#e9e2d0" stroke="#1d2b4f" stroke-width="2.4" stroke-linejoin="round"/>'
             '<polygon points="62,26 86,58 58,66" fill="#cfc6ae" stroke="#1d2b4f" stroke-width="2.4" stroke-linejoin="round"/>')
    body.append(f'<g transform="translate(398 250) rotate(-6)"><g opacity="0.25" transform="translate(14 22)" filter="url(#blur4)">'
                f'<polygon points="0,0 150,-64 86,58 58,66" fill="#1d2b4f"/></g>{plane}</g>')
    body.append(text(64, 776, "PAPER", 96, "'Bodoni 72', Didot, serif", "#1d2b4f", "700", 4, anchor="start"))
    body.append(text(64, 846, "MERIDIAN", 64, "'Bodoni 72', Didot, serif", "#d1372c", "700", 6, anchor="start"))
    body.append(text(66, 96, "Fold the world in half.", 22, "Baskerville, serif", "#1d2b4f", "400", 1, anchor="start", extra='font-style="italic"'))
    body.append(text(536, 96, "0° 00′ 00″", 18, "Futura, sans-serif", "#d1372c", "500", 3, anchor="end"))
    body.append(credits("A FILM FOLDED BY THE SECOND CREASE  ·  WRITTEN ON ONE SHEET  ·  MUSIC BY NOON", "#1d2b4f", 880))
    return wrap(defs, "".join(body))


def long_static():
    rng = random.Random(59)
    defs = """
<linearGradient id="night" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#0b0f14"/><stop offset="0.6" stop-color="#1b2a35"/><stop offset="1" stop-color="#0a0d10"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#night)"/>']
    for radius in range(60, 520, 46):
        body.append(f'<circle cx="300" cy="250" r="{radius}" fill="none" stroke="#9fd7e8" stroke-width="1.6" opacity="{max(0.04, 0.34 - radius / 1700):.2f}"/>')
    body.append('<path d="M0 640 Q110 590 210 626 T400 610 T600 640 L600 900 L0 900Z" fill="#06090c"/>')
    # Lattice mast.
    mast = []
    top, bottom, half = 250, 660, 46
    for i in range(10):
        y1 = top + (bottom - top) * i / 10
        y2 = top + (bottom - top) * (i + 1) / 10
        w1 = half * i / 10 + 3
        w2 = half * (i + 1) / 10 + 3
        mast.append(f'<path d="M{300 - w1:.1f} {y1:.0f} L{300 + w2:.1f} {y2:.0f} M{300 + w1:.1f} {y1:.0f} L{300 - w2:.1f} {y2:.0f} '
                    f'M{300 - w2:.1f} {y2:.0f} L{300 + w2:.1f} {y2:.0f}" stroke="#04070a" stroke-width="2.6"/>')
    mast.append(f'<path d="M297 {top} L{300 - half - 3} {bottom} M303 {top} L{300 + half + 3} {bottom}" stroke="#04070a" stroke-width="4"/>')
    mast.append(f'<line x1="300" y1="{top}" x2="300" y2="{top - 70}" stroke="#04070a" stroke-width="4"/>')
    body.append("".join(mast))
    body.append(f'<circle cx="300" cy="{top - 72}" r="26" fill="#ff3b3b" opacity="0.5" filter="url(#blur10)"/>')
    body.append(f'<circle cx="300" cy="{top - 72}" r="6" fill="#ff5a4d"/>')
    for _ in range(520):
        y = rng.uniform(0, H)
        x = rng.uniform(-40, W)
        length = rng.uniform(6, 150)
        body.append(f'<rect x="{x:.0f}" y="{y:.0f}" width="{length:.0f}" height="{rng.choice([1, 1, 2, 3])}" fill="#dff3f8" opacity="{rng.uniform(0.03, 0.22):.2f}"/>')
    for y in (318, 544, 702):
        body.append(f'<rect x="0" y="{y}" width="{W}" height="{rng.randint(10, 22)}" fill="#dff3f8" opacity="0.10"/>')
    family = "'DIN Condensed', 'Avenir Next Condensed', Impact, sans-serif"
    for dx, colour, opacity in ((-5, "#ff3b5c", 0.75), (5, "#27e0ff", 0.75), (0, "#f2f7f8", 1)):
        body.append(text(W / 2 + dx, 760, "THE LONG", 82, family, colour, "700", 10, extra=f'opacity="{opacity}"'))
        body.append(text(W / 2 + dx, 842, "STATIC", 104, family, colour, "700", 22, extra=f'opacity="{opacity}"'))
    body.append(text(W / 2, 100, "NOBODY ANSWERS.  SOMETHING LISTENS.", 16, "Futura, sans-serif", "#9fd7e8", "500", 5))
    body.append(credits("A FILM ON 91.7  ·  RECORDED AFTER MIDNIGHT BY THE DEAD AIR  ·  NO SIGNAL PICTURES", "#9fd7e8", 880))
    return wrap(defs, "".join(body))


def glasshouse_summer():
    rng = random.Random(67)
    defs = """
<linearGradient id="heat" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#ffd27a"/><stop offset="0.45" stop-color="#ffb26b"/><stop offset="0.62" stop-color="#f48c5a"/>
  <stop offset="0.63" stop-color="#6f9b52"/><stop offset="1" stop-color="#24482c"/>
</linearGradient>
<linearGradient id="glass" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#ffffff" stop-opacity="0.55"/><stop offset="1" stop-color="#cfeee0" stop-opacity="0.18"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#heat)"/>']
    body.append('<circle cx="300" cy="300" r="210" fill="#fff2c4" opacity="0.55" filter="url(#blur24)"/>')
    body.append('<circle cx="300" cy="300" r="150" fill="#fff6d8"/>')
    left, right, base, eave, ridge = 110, 490, 570, 400, 290
    body.append(f'<polygon points="{left},{base} {left},{eave} 300,{ridge} {right},{eave} {right},{base}" fill="url(#glass)"/>')
    # Plants behind the glass.
    for _ in range(46):
        x = rng.uniform(left + 14, right - 14)
        height = rng.uniform(40, 150)
        tilt = rng.uniform(-38, 38)
        colour = rng.choice(["#2f6b3a", "#3f8448", "#1f4d2b", "#5a9c52"])
        body.append(f'<ellipse cx="{x:.0f}" cy="{base - height / 2:.0f}" rx="{rng.uniform(7, 15):.0f}" ry="{height / 2:.0f}" fill="{colour}" opacity="0.88" '
                    f'transform="rotate({tilt:.0f} {x:.0f} {base})"/>')
    for _ in range(14):
        body.append(f'<circle cx="{rng.uniform(left + 30, right - 30):.0f}" cy="{rng.uniform(eave + 20, base - 20):.0f}" r="{rng.uniform(4, 8):.0f}" fill="{rng.choice(["#ff6b6b", "#fff0f0", "#ffd166"])}"/>')
    frame = [f'<polygon points="{left},{base} {left},{eave} 300,{ridge} {right},{eave} {right},{base}" fill="none" stroke="#fffaf0" stroke-width="6" stroke-linejoin="round"/>',
             f'<line x1="{left}" y1="{eave}" x2="{right}" y2="{eave}" stroke="#fffaf0" stroke-width="4"/>',
             f'<line x1="{left}" y1="{(eave + base) / 2}" x2="{right}" y2="{(eave + base) / 2}" stroke="#fffaf0" stroke-width="2.5"/>']
    for i in range(1, 8):
        x = left + (right - left) * i / 8
        roof_y = eave - (eave - ridge) * (1 - abs(x - 300) / 190)
        frame.append(f'<line x1="{x:.0f}" y1="{base}" x2="{x:.0f}" y2="{roof_y:.0f}" stroke="#fffaf0" stroke-width="2.5"/>')
    frame.append(f'<rect x="270" y="{base - 110}" width="60" height="110" fill="none" stroke="#fffaf0" stroke-width="4"/>')
    body.append("".join(frame))
    body.append('<polygon points="130,560 150,400 300,300 300,420" fill="#ffffff" opacity="0.14"/>')
    for layer, (colour, count, low, high) in enumerate([("#3d7a40", 90, 600, 720), ("#1f4d2b", 110, 680, 860)]):
        for _ in range(count):
            x = rng.uniform(-10, 610)
            top = rng.uniform(low, high)
            lean = rng.uniform(-22, 22)
            body.append(f'<path d="M{x:.0f} 905 Q{x + lean * 0.2:.0f} {(top + 905) / 2:.0f} {x + lean:.0f} {top:.0f}" fill="none" stroke="{colour}" '
                        f'stroke-width="{rng.uniform(2, 5):.1f}" stroke-linecap="round"/>')
            if rng.random() < 0.16:
                body.append(f'<circle cx="{x + lean:.0f}" cy="{top:.0f}" r="{rng.uniform(5, 9):.0f}" fill="{rng.choice(["#fff0f0", "#ffd166", "#ff8fa3"])}"/>')
    body.append(text(W / 2, 128, "Glasshouse", 76, "Didot, 'Bodoni 72', serif", "#7a2e1d", "400", 1, extra='font-style="italic"'))
    body.append(text(W / 2, 196, "SUMMER", 58, "Didot, 'Bodoni 72', serif", "#7a2e1d", "700", 26))
    body.append(text(W / 2, 240, "One season under glass.", 22, "Baskerville, serif", "#7a2e1d", "400", 1, extra='font-style="italic"'))
    body.append(credits("A FILM GROWN BY THE LATE BLOOM  ·  WRITTEN IN JULY  ·  MUSIC BY OPEN WINDOWS", "#fff6d8"))
    return wrap(defs, "".join(body))


def vantablack_sonata():
    defs = """
<radialGradient id="halo" cx="50%" cy="50%" r="50%">
  <stop offset="0.74" stop-color="#000" stop-opacity="0"/><stop offset="0.80" stop-color="#f4ead6" stop-opacity="0.95"/>
  <stop offset="0.86" stop-color="#9a8f7c" stop-opacity="0.35"/><stop offset="1" stop-color="#000" stop-opacity="0"/>
</radialGradient>
<linearGradient id="keysfade" x1="0" y1="0" x2="1" y2="0">
  <stop offset="0" stop-color="#050505" stop-opacity="1"/><stop offset="0.25" stop-color="#050505" stop-opacity="0"/>
  <stop offset="0.75" stop-color="#050505" stop-opacity="0"/><stop offset="1" stop-color="#050505" stop-opacity="1"/>
</linearGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="#050505"/>']
    body.append('<circle cx="300" cy="320" r="230" fill="#3a3327" opacity="0.5" filter="url(#blur24)"/>')
    body.append('<circle cx="300" cy="320" r="212" fill="url(#halo)"/>')
    body.append('<circle cx="300" cy="320" r="160" fill="#000"/>')
    body.append('<line x1="300" y1="480" x2="300" y2="640" stroke="#f4ead6" stroke-width="1.4" opacity="0.9"/>')
    # Keyboard receding towards the disc.
    keys = []
    top_y, bottom_y, top_half, bottom_half, count = 640, 730, 170, 330, 21
    for i in range(count):
        t0, t1 = i / count, (i + 1) / count
        x0t, x1t = 300 - top_half + 2 * top_half * t0, 300 - top_half + 2 * top_half * t1
        x0b, x1b = 300 - bottom_half + 2 * bottom_half * t0, 300 - bottom_half + 2 * bottom_half * t1
        keys.append(f'<polygon points="{x0t:.1f},{top_y} {x1t - 1.5:.1f},{top_y} {x1b - 2.5:.1f},{bottom_y} {x0b:.1f},{bottom_y}" fill="#efe6d4"/>')
    for i in range(count - 1):
        if i % 7 in (2, 6):
            continue
        t = (i + 1) / count
        xt = 300 - top_half + 2 * top_half * t
        xm = 300 - (top_half + (bottom_half - top_half) * 0.6) + 2 * (top_half + (bottom_half - top_half) * 0.6) * t
        keys.append(f'<polygon points="{xt - 5:.1f},{top_y} {xt + 5:.1f},{top_y} {xm + 8:.1f},{top_y + 54} {xm - 8:.1f},{top_y + 54}" fill="#050505"/>')
    body.append("".join(keys))
    body.append(f'<rect x="-40" y="{top_y - 4}" width="680" height="{bottom_y - top_y + 8}" fill="url(#keysfade)"/>')
    body.append(text(W / 2, 806, "VANTABLACK", 62, "Didot, 'Bodoni 72', serif", "#f4ead6", "400", 12))
    body.append(text(W / 2, 852, "SONATA", 30, "Didot, 'Bodoni 72', serif", "#b9ae98", "400", 40))
    body.append(text(W / 2, 96, "Play what you cannot see.", 20, "Baskerville, serif", "#b9ae98", "400", 2, extra='font-style="italic"'))
    body.append(credits("A FILM IN ONE MOVEMENT  ·  PERFORMED IN THE DARK BY THE LAST PEDAL", "#b9ae98", 884))
    return wrap(defs, "".join(body))


def orbital_kitchen():
    rng = random.Random(83)
    defs = """
<radialGradient id="warm" cx="50%" cy="42%" r="80%">
  <stop offset="0" stop-color="#ffcf6b"/><stop offset="0.6" stop-color="#ff8b4a"/><stop offset="1" stop-color="#d9482f"/>
</radialGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#warm)"/>']
    for i in range(24):
        a0, a1 = math.radians(i * 15), math.radians(i * 15 + 7.5)
        body.append(f'<polygon points="300,380 {300 + 900 * math.cos(a0):.0f},{380 + 900 * math.sin(a0):.0f} '
                    f'{300 + 900 * math.cos(a1):.0f},{380 + 900 * math.sin(a1):.0f}" fill="#fff3c9" opacity="0.13"/>')
    for _ in range(26):
        x, y, s = rng.uniform(20, 580), rng.uniform(40, 640), rng.uniform(4, 11)
        body.append(f'<path d="M{x:.0f} {y - s:.0f} L{x + s * 0.28:.1f} {y - s * 0.28:.1f} L{x + s:.0f} {y:.0f} L{x + s * 0.28:.1f} {y + s * 0.28:.1f} '
                    f'L{x:.0f} {y + s:.0f} L{x - s * 0.28:.1f} {y + s * 0.28:.1f} L{x - s:.0f} {y:.0f} L{x - s * 0.28:.1f} {y - s * 0.28:.1f}Z" fill="#fff8e1" opacity="0.9"/>')
    orbit = '<ellipse cx="300" cy="380" rx="270" ry="92" fill="none" stroke="#3a1c2e" stroke-width="3" stroke-dasharray="2 12" stroke-linecap="round" transform="rotate(-18 300 380)"/>'
    body.append(orbit)
    # The pan, seen from above, with its handle.
    body.append('<rect x="392" y="366" width="190" height="34" rx="17" fill="#2b1a2a" transform="rotate(24 392 383)"/>')
    body.append('<circle cx="312" cy="396" r="150" fill="#000" opacity="0.25" filter="url(#blur10)"/>')
    body.append('<circle cx="300" cy="380" r="150" fill="#2b1a2a"/>')
    body.append('<circle cx="300" cy="380" r="128" fill="#3d2a3b"/>')
    body.append('<path d="M224 352 C214 300 286 284 318 306 C352 280 404 316 388 362 C420 400 376 452 332 440 C300 474 236 458 238 414 C200 404 198 366 224 352Z" fill="#fffaf0"/>')
    body.append('<circle cx="310" cy="380" r="44" fill="#ffb81f"/>')
    body.append('<circle cx="296" cy="366" r="12" fill="#ffe08a"/>')
    # Things in orbit.
    fork = ('<rect x="-5" y="0" width="10" height="92" rx="5" fill="#fff8e1"/>'
            '<path d="M-16 -44 L-16 -4 Q-16 6 -5 6 L5 6 Q16 6 16 -4 L16 -44 L10 -44 L10 -8 L3 -8 L3 -44 L-3 -44 L-3 -8 L-10 -8 L-10 -44Z" fill="#fff8e1"/>')
    spoon = '<rect x="-5" y="0" width="10" height="92" rx="5" fill="#fff8e1"/><ellipse cx="0" cy="-22" rx="20" ry="30" fill="#fff8e1"/>'
    body.append(f'<g transform="translate(92 250) rotate(-32)">{fork}</g>')
    body.append(f'<g transform="translate(520 540) rotate(152)">{spoon}</g>')
    body.append('<circle cx="94" cy="520" r="30" fill="#d7263d"/><path d="M82 492 L94 478 L106 492 L118 484 L112 500 L76 500 L70 484Z" fill="#2f7d3b"/>')
    body.append('<circle cx="500" cy="200" r="20" fill="#fffaf0"/><circle cx="500" cy="200" r="8" fill="#ffb81f"/>')
    family = "Rockwell, 'American Typewriter', serif"
    for dx, dy, colour in ((5, 5, "#7c1f1c"), (0, 0, "#fff8e1")):
        body.append(text(W / 2 + dx, 712 + dy, "ORBITAL", 92, family, colour, "700", 4))
        body.append(text(W / 2 + dx, 796 + dy, "KITCHEN", 88, family, colour, "700", 4))
    body.append(text(W / 2, 92, "Dinner is served in zero gravity.", 22, "Rockwell, serif", "#3a1c2e", "400", 1, extra='font-style="italic"'))
    body.append(credits("A COMEDY AT 400 KILOMETRES  ·  COOKED BY THE SECOND HELPING  ·  NO RECIPE PICTURES", "#3a1c2e", 872))
    return wrap(defs, "".join(body))


def copper_and_tide():
    defs = """
<linearGradient id="dusk" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#0b2b36"/><stop offset="0.5" stop-color="#1b6473"/><stop offset="0.62" stop-color="#e09a5b"/>
  <stop offset="1" stop-color="#0a2c36"/>
</linearGradient>
<radialGradient id="sun" cx="40%" cy="35%" r="70%">
  <stop offset="0" stop-color="#ffd9a0"/><stop offset="0.5" stop-color="#e08a4a"/><stop offset="1" stop-color="#9c4424"/>
</radialGradient>"""
    body = [f'<rect width="{W}" height="{H}" fill="url(#dusk)"/>']
    body.append('<circle cx="300" cy="470" r="230" fill="#f2a860" opacity="0.45" filter="url(#blur24)"/>')
    body.append('<circle cx="300" cy="470" r="168" fill="url(#sun)"/>')
    for i, y in enumerate((392, 430, 462, 490)):
        body.append(f'<rect x="100" y="{y}" width="400" height="{5 + i * 3}" fill="#1b6473" opacity="{0.25 + i * 0.12:.2f}"/>')
    palette = ["#1d6b78", "#17596a", "#124a5a", "#0e3c4b", "#0b303d", "#08252f", "#061c24"]
    for i, colour in enumerate(palette):
        body.append(wave(540 + i * 48, 14 + i * 3, 220 + i * 40, i * 70, colour))
        crest = [f"{x},{540 + i * 48 + (14 + i * 3) * math.sin((x + i * 70) / (220 + i * 40) * 2 * math.pi):.1f}" for x in range(0, W + 6, 6)]
        body.append(f'<polyline points="{" ".join(crest)}" fill="none" stroke="#f2a860" stroke-width="{1.2 + i * 0.25:.1f}" opacity="{0.6 - i * 0.07:.2f}"/>')
    for i in range(9):
        y = 560 + i * 34
        half = 70 - i * 5
        body.append(f'<rect x="{300 - half}" y="{y}" width="{half * 2}" height="5" rx="2.5" fill="#ffd9a0" opacity="{0.55 - i * 0.05:.2f}"/>')
    body.append('<path d="M214 566 Q262 590 326 566 L312 584 Q268 596 226 584Z" fill="#05151b"/>')
    body.append('<path d="M262 566 L258 536 L266 536 L270 566Z" fill="#05151b"/><circle cx="262" cy="530" r="7" fill="#05151b"/>')
    body.append('<line x1="232" y1="560" x2="304" y2="590" stroke="#05151b" stroke-width="3"/>')
    family = "Copperplate, 'Bodoni 72', serif"
    body.append(text(W / 2, 188, "COPPER", 92, family, "#f2a860", "700", 6))
    body.append(text(W / 2, 244, "AND TIDE", 46, family, "#ffe6c2", "400", 18))
    body.append(text(W / 2, 102, "What the sea takes, it polishes.", 21, "Baskerville, serif", "#ffe6c2", "400", 1, extra='font-style="italic"'))
    body.append(credits("A FILM FROM THE FAR SHORE  ·  SHOT AT SLACK WATER BY THE EBB  ·  MUSIC BY BRASS AND SALT", "#ffe6c2"))
    return wrap(defs, "".join(body))


POSTERS = {
    "harbor-lights": harbor_lights,
    "the-cartographers": cartographers,
    "ninefold-station": ninefold_station,
    "saltmarsh": saltmarsh,
    "paper-meridian": paper_meridian,
    "the-long-static": long_static,
    "glasshouse-summer": glasshouse_summer,
    "vantablack-sonata": vantablack_sonata,
    "orbital-kitchen": orbital_kitchen,
    "copper-and-tide": copper_and_tide,
}


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    posters = os.path.join(here, "posters")
    bundled = os.path.normpath(os.path.join(here, BUNDLED))
    if not os.path.exists(CHROME):
        sys.exit(f"Google Chrome is needed to render the posters: {CHROME} not found.")
    with tempfile.TemporaryDirectory() as scratch:
        for slug, draw in POSTERS.items():
            svg_path = os.path.join(scratch, f"{slug}.svg")
            with open(svg_path, "w", encoding="utf-8") as handle:
                handle.write(draw())
            full = os.path.join(posters, f"{slug}.png")
            subprocess.run([CHROME, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                            f"--window-size={W},{H}", f"--screenshot={full}", f"file://{svg_path}"],
                           check=True, capture_output=True)
            small = os.path.join(bundled, f"{slug}.png")
            subprocess.run(["sips", "-z", str(H // 2), str(W // 2), full, "--out", small], check=True, capture_output=True)
            print(slug)


if __name__ == "__main__":
    main()
