# Header-captioned App Store screenshots (6.9", 1320x2868) from store/ios/screenshots. Run from repo root.
from PIL import Image, ImageDraw, ImageFont
W, H, BG, Y, CREAM = 1320, 2868, "#111111", "#F5C132", "#F6EEDC"
F = ImageFont.truetype("ios/OneGlove/Resources/Fonts/BebasNeue-Regular.ttf", 190)
SHOTS = [("01-home", "FOUND ONE? LOST ONE?", "START HERE."),
         ("02-map", "EVERY LONELY GLOVE", "ON ONE MAP."),
         ("03-gloves", "EVERY GLOVE", "HAS A STORY."),
         ("04-detail", "SPOT YOURS.", "CLAIM IT."),
         ("05-found", "POST A GLOVE", "IN THREE TAPS."),
         ("06-lost", "LOST ONE?", "SEARCH WHERE YOU LOST IT.")]
SW, TOP, R = 1060, 660, 96
for name, l1, l2 in SHOTS:
    c = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(c)
    fit = lambda t: F if F.getlength(t) < W-140 else ImageFont.truetype(F.path, int(190*(W-140)/F.getlength(t)))
    d.text((W/2, 210), l1, font=fit(l1), fill=CREAM, anchor="mm")
    d.text((W/2, 390), l2, font=fit(l2), fill=Y, anchor="mm")
    for i, col in enumerate(("#E23A2E", Y, "#2DA84F")):  # brand stripe
        d.rounded_rectangle((W/2-150+i*104, 530, W/2-58+i*104, 548), 9, fill=col)
    s = Image.open(f"store/ios/screenshots/{name}.png").convert("RGB")
    s = s.resize((SW, round(s.height*SW/s.width)), Image.LANCZOS)
    m = Image.new("L", s.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, *s.size), R, fill=255)
    x = (W-SW)//2
    d.rounded_rectangle((x-8, TOP-8, x+SW+8, TOP+s.height+8), R+8, fill="#3a3832")  # bezel so dark screens separate from bg
    c.paste(s, (x, TOP), m)  # ponytail: bottom of phone bleeds off-canvas on purpose
    c.save(f"store/ios/framed/{name}.png")
