# App Store artwork (header, search results, universal), same set as Watchkeeper Celestial.
# Run from repo root: python3 store/ios/store-art.py   (needs rsvg-convert, Bebas Neue + Work Sans installed)
import base64, random, subprocess
INK, CREAM, GOLD, RED, GREEN = "#111111", "#F6EEDC", "#F5C132", "#E23A2E", "#2DA84F"
ICON = base64.b64encode(open("brand/AppIcon-1024.png", "rb").read()).decode()
# glove from the brand mark (brand/one-glove-mark.svg), box ~352..672 x 442..770
GLOVE = ("M512 442 c-18 0 -32 14 -32 32 v140 h-14 v-118 c0 -18 -14 -32 -32 -32 s-32 14 -32 32 v160 h-14 v-70 c0 -18 -14 -32 -32 -32 "
         "s-32 14 -32 32 v120 c0 86 70 156 156 156 h78 c86 0 156 -70 156 -156 v-144 c0 -18 -14 -32 -32 -32 s-32 14 -32 32 v94 h-14 "
         "v-152 c0 -18 -14 -32 -32 -32 s-32 14 -32 32 v128 h-14 v-158 c0 -18 -14 -32 -32 -32 z")

def glove(cx, base, h, fill, tilt):  # glove standing with its cuff on `base`
    s = h / 328
    return f'<path d="{GLOVE}" fill="{fill}" transform="translate({cx},{base}) rotate({tilt}) scale({s}) translate(-512,-770)"/>'

def art(name, W, H, horizon, layout, k, cy, spread=.27):
    u = W / 1400  # same unit grid as the Celestial set
    random.seed(7)
    flakes = ((random.uniform(0, W), random.uniform(0, horizon)) for _ in range(int(W * H / 25000)))
    clear = lambda x, y: abs(x - W / 2) < 260 * u * k and cy - 150 * u * k < y < cy + 100 * u * k  # keep snow off the title block
    snow = "".join(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{random.choice((1, 1, 1.5, 2.2)) * u:.1f}" fill="{CREAM}" '
                   f'opacity="{random.uniform(.15, .6):.2f}"/>' for x, y in flakes if not clear(x, y))
    # two lonely gloves on the horizon: one on a fence post (left), one in the snow (right)
    px, pw, ph = W * (.5 - spread), 16 * u, 70 * u
    post = (f'<rect x="{px - pw / 2}" y="{horizon - ph}" width="{pw}" height="{ph}" rx="{3 * u}" fill="#3a3832"/>'
            f'<rect x="{px - 70 * u}" y="{horizon - ph * .55}" width="{140 * u}" height="{7 * u}" rx="{3 * u}" fill="#3a3832"/>'
            + glove(px, horizon - ph + 2 * u, 62 * u, CREAM, -8))
    rx = W * (.5 + spread)
    right = (glove(rx, horizon - 2 * u, 46 * u, GOLD, 14) + f'<path d="M{rx - 80 * u} {horizon} Q{rx} {horizon - 26 * u} {rx + 80 * u} {horizon} Z" fill="{CREAM}" opacity=".16"/>')
    stripe = lambda x, y, w: "".join(f'<rect x="{x + i * w * 1.12}" y="{y}" width="{w}" height="{w * .2}" rx="{w * .1}" fill="{c}"/>'
                                     for i, c in enumerate((RED, GOLD, GREEN)))
    ic = 110 * u * k
    if layout == "row":
        tw = 300 * u * k; x0 = W / 2 - (ic + 24 * u * k + tw) / 2; tx = x0 + ic + 24 * u * k
        icon_xy, anchor = (x0, cy - ic / 2), "start"
        t1, t2, t3, sy = cy - 4 * u * k, cy + 26 * u * k, cy + 48 * u * k, cy + 58 * u * k
        sx = tx
    else:  # stack
        icon_xy, tx, anchor = (W / 2 - ic / 2, cy - ic - 60 * u * k), W / 2, "middle"
        t1, t2, t3, sy = cy + 14 * u * k, cy + 44 * u * k, cy + 66 * u * k, cy + 78 * u * k
        sx = W / 2 - 1.56 * 22 * u * k
    text = (f'<image href="data:image/png;base64,{ICON}" x="{icon_xy[0]}" y="{icon_xy[1]}" width="{ic}" height="{ic}" clip-path="url(#ic)"/>'
            f'<rect x="{icon_xy[0]}" y="{icon_xy[1]}" width="{ic}" height="{ic}" rx="{ic * .225}" fill="none" stroke="{CREAM}" stroke-opacity=".18" stroke-width="{1.5 * u * k}"/>'
            f'<text x="{tx}" y="{t1}" text-anchor="{anchor}" font-family="Bebas Neue" font-size="{78 * u * k}" letter-spacing="{2 * u * k}" fill="{CREAM}">ONE GLOVE</text>'
            f'<text x="{tx}" y="{t2}" text-anchor="{anchor}" font-family="Work Sans" font-weight="500" font-size="{19 * u * k}" fill="{CREAM}" opacity=".85">Lost &amp; found gloves, reunited</text>'
            f'<text x="{tx}" y="{t3}" text-anchor="{anchor}" font-family="Bebas Neue" font-size="{17 * u * k}" letter-spacing="{4 * u * k}" fill="{GOLD}">LET\'S GET TOGETHER AND REUNITE</text>'
            + stripe(sx, sy, 22 * u * k))
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0b0b0a"/><stop offset="1" stop-color="#26241f"/></linearGradient>
<linearGradient id="ground" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1c1b17"/><stop offset="1" stop-color="{INK}"/></linearGradient>
<radialGradient id="glow"><stop offset="0" stop-color="{GOLD}" stop-opacity=".22"/><stop offset="1" stop-color="{GOLD}" stop-opacity="0"/></radialGradient>
<clipPath id="ic"><rect x="{icon_xy[0]}" y="{icon_xy[1]}" width="{ic}" height="{ic}" rx="{ic * .225}"/></clipPath></defs>
<rect width="{W}" height="{horizon}" fill="url(#sky)"/>
<ellipse cx="{rx}" cy="{horizon}" rx="{260 * u}" ry="{150 * u}" fill="url(#glow)"/><rect y="{horizon}" width="{W}" height="{H - horizon}" fill="url(#ground)"/>{snow}
<line x1="0" y1="{horizon}" x2="{W}" y2="{horizon}" stroke="{CREAM}" stroke-opacity=".35" stroke-width="{1.2 * u}"/>
{post}{right}{text}</svg>'''
    open(f"/tmp/{name}.svg", "w").write(svg)
    subprocess.run(["rsvg-convert", f"/tmp/{name}.svg", "-o", f"/tmp/{name}.png"], check=True)
    from PIL import Image
    Image.open(f"/tmp/{name}.png").convert("RGB").save(f"store/ios/art/{name}.png")  # App Store wants no alpha

import os; os.makedirs("store/ios/art", exist_ok=True)
art("header-3840x1646", 3840, 1646, 1646 * .62, "row", 1.0, 1646 * .46)
art("search-results-3840x2560", 3840, 2560, 2560 * .62, "row", 1.5, 2560 * .46, spread=.34)
art("universal-5244x2950", 5244, 2950, 2950 * .48, "stack", .75, 2950 * .36)
