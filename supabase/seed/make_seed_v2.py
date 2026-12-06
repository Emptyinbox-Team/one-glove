#!/usr/bin/env python3
"""20 demo sightings for One Glove v2 + placeholder photos. Writes seed_v2.sql and photos/*.svg."""
import json, os, random, html
random.seed(7)
S = [
 # caption, type, colours, lat, lng, place, city, country, days_ago, handle
 ("Left behind in Davos. Waiting for my other half.", "ski", ["black","red"], 46.8027, 9.8360, "Jakobshorn base", "Davos", "CH", 2, "alpine_amy"),
 ("Last seen enjoying après-ski.", "ski", ["orange"], 50.1155, -122.9532, "Village Gondola, lower terminal", "Whistler", "CA", 1, "wil_stock"),
 ("One glove. No plans. Just chilling in Zurich.", "leather", ["brown"], 47.3769, 8.5417, "Bahnhofplatz tram stop", "Zurich", "CH", 4, None),
 ("Relationship status: it's complicated.", "knit", ["pink"], 59.3251, 18.0711, "Stortorget Christmas market", "Stockholm", "SE", 6, "nordic_nina"),
 ("Currently looking for a new owner. Low maintenance.", "glove", ["navy"], 51.5033, -0.1195, "Waterloo station, platform 4", "London", "GB", 3, None),
 ("Abandoned on the slopes. Send help.", "ski", ["blue"], 45.9237, 6.8694, "Aiguille du Midi mid-station", "Chamonix", "FR", 5, "gondola_ghost"),
 ("Reflected 400 times and still alone.", "glove", ["grey"], 41.8827, -87.6233, "Cloud Gate, Millennium Park", "Chicago", "US", 7, None),
 ("Knit by a grandmother. She will be asking about it.", "mitten", ["green","white"], 64.1466, -21.9426, "Hallgrímskirkja steps", "Reykjavik", "IS", 9, "iceland_ivar"),
 ("Found at 2,317 m. It has been higher than most of us.", "ski", ["blue","black"], 45.9290, 6.8870, "Plan de l'Aiguille", "Chamonix", "FR", 2, None),
 ("Placed next to the oden. Not for sale.", "ski", ["orange"], 43.0611, 141.3543, "Konbini, Odori Nishi 1-chome", "Sapporo", "JP", 1, "yuki_finds_things"),
 ("Standing upright in the snow like a flag.", "leather", ["tan"], 52.5163, 13.3777, "Pariser Platz", "Berlin", "DE", 8, None),
 ("Convertible mitten, flap open, facing the skyline. Dramatic.", "mitten", ["grey","black"], 45.5088, -73.5878, "Kondiaronk Belvedere", "Montreal", "CA", 4, "mitten_mo"),
 ("Lost in wind conditions the owner would describe as personal.", "leather", ["black"], 55.9486, -3.1999, "Royal Mile, St Giles'", "Edinburgh", "GB", 12, None),
 ("Found in summer. Either very lost or very early.", "glove", ["red"], -45.0312, 168.6626, "Skyline Gondola, top terminal", "Queenstown", "NZ", 3, "kiwi_kate"),
 ("Monogrammed 'J.D.' This has not narrowed it down.", "leather", ["brown"], 40.7580, -73.9855, "42nd St subway entrance", "New York", "US", 2, None),
 ("Cross-country racing glove. Owner presumably still going.", "ski", ["black","yellow"], 59.9639, 10.6640, "Holmenkollen viewing platform", "Oslo", "NO", 10, "ski_siri"),
 ("Tiny. Unicorn on the cuff. The unicorn is described as important.", "kids", ["pink","white"], 43.6426, -79.3871, "Nathan Phillips Square rink", "Toronto", "CA", 1, None),
 ("White leather, now presumably less white.", "leather", ["white"], 37.5665, 126.9780, "Seoul Plaza skating rink", "Seoul", "KR", 5, "seoul_sam"),
 ("Waving from a fence post on the Sea to Sky. Very polite.", "work", ["yellow"], 50.3192, -122.8010, "Pemberton Meadows Rd", "Pemberton", "CA", 0, None),
 ("Dropped mid-selfie. The selfie was worth it.", "knit", ["red"], 48.8584, 2.2945, "Champ de Mars", "Paris", "FR", 6, "paris_pauline"),
]
COL = {"black":"#1b1b1b","red":"#d9372b","orange":"#f28c28","brown":"#7a4b2a","tan":"#c9a472","grey":"#8a8a8a","white":"#f2f2f2","navy":"#1f2f5c","blue":"#2f6fd6","green":"#2e9e4f","pink":"#ef7fb0","yellow":"#f2c94c"}
GROUND = ["#dfe7ee","#e9e3d4","#cfd8c2","#d9d2e6","#f0ddc9"]
os.makedirs("photos", exist_ok=True)
def svg(i, cols, kind):
    c1 = COL[cols[0]]; c2 = COL[cols[1]] if len(cols) > 1 else c1
    g = GROUND[i % len(GROUND)]
    rot = random.randint(-35, 35)
    mitten = kind in ("mitten", "kids")
    fingers = "" if mitten else "".join(
        f'<rect x="{150+ k*52}" y="{170 - [40,70,80,55][k]}" width="44" height="{[150,180,190,165][k]}" rx="22" fill="{c1}"/>' for k in range(4))
    body = f'<rect x="150" y="200" width="210" height="190" rx="70" fill="{c1}"/>' if not mitten else f'<path d="M150 250 a105 105 0 0 1 210 0 v130 a30 30 0 0 1 -30 30 h-150 a30 30 0 0 1 -30 -30 z" fill="{c1}"/>'
    thumb = f'<rect x="112" y="210" width="50" height="120" rx="25" fill="{c2}" transform="rotate(-30 137 270)"/>'
    cuff = f'<rect x="150" y="360" width="210" height="40" fill="{c2}" opacity="0.9"/>'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" fill="{g}"/>
<ellipse cx="256" cy="330" rx="220" ry="90" fill="#000" opacity="0.07"/>
<g transform="rotate({rot} 256 280)">{fingers}{body}{thumb}{cuff}</g>
<text x="16" y="496" font-family="Arial" font-size="18" fill="#000" opacity="0.35">demo placeholder</text></svg>'''
rows = []
for i, (cap, kind, cols, lat, lng, place, city, country, days, handle) in enumerate(S):
    fn = f"photos/demo-{i+1:02d}.svg"; open(fn, "w").write(svg(i, cols, kind))
    q = lambda v: "null" if v is None else "'" + str(v).replace("'", "''") + "'"
    rows.append(f"insert into og_sightings (photo_path, caption, glove_type, colours, lat, lng, place, city, country, found_at, source, instagram_handle, device_id, likes_count{', is_glove_of_day' if i==1 else ''}) values ("
                f"'demo/demo-{i+1:02d}.svg', {q(cap)}, {q(kind)}, array[{','.join(q(c) for c in cols)}]::text[], {lat}, {lng}, {q(place)}, {q(city)}, {q(country)}, "
                f"now() - interval '{days} days' - interval '{random.randint(1,22)} hours', {q('instagram' if handle else 'app')}, {q(handle)}, 'demo', {random.randint(3,140)}{', current_date' if i==1 else ''});")
open("seed_v2.sql", "w").write("-- One Glove v2 demo seed (generated by make_seed_v2.py)\ndelete from og_sightings where device_id = 'demo';\n" + "\n".join(rows) + "\n")
print(len(rows), "sightings,", len(os.listdir('photos')), "photos")
