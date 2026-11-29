#!/usr/bin/env python3
"""Builds chapter 1 (Britannia) into story.json: the one big map, its enemies, NPCs, campfires and scenes.
Run from game/:  python3 tools/ch1.py   (deterministic: same seed, same map)"""
import json, random

W, H = 48, 212
rnd = random.Random(1916)
g = [['#'] * W for _ in range(H)]

def put(x, y, ch):
    if 0 <= x < W and 0 <= y < H:
        g[y][x] = ch

def box(x0, y0, x1, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(x, y, ch)

# Regions, bottom (start) to top (lake). Base terrain per band.
REG = [  # name, y0, y1, ground, wall
    ("The Homestead Woods", 171, 211, ".", "#"),
    ("Hollin, the holdout", 135, 170, ".", "#"),
    ("St. Aldhelm's Churchyard", 105, 134, ";", "#"),
    ("The Barrow Moors", 40, 104, "m", "^"),
    ("Cliffs of Gogmagog", 0, 39, ".", "^"),
]
for _, y0, y1, gr, wl in REG:
    box(0, y0, W - 1, y1, wl)

# The road winds north in switchbacks: (x, y) waypoints, joined by straight runs.
WP = [(24, 210), (24, 199), (9, 199), (9, 188), (34, 188), (34, 178), (22, 178), (22, 170),
      (22, 152), (30, 152), (30, 135), (30, 128), (14, 128), (14, 112), (26, 112), (26, 104),
      (26, 96), (40, 96), (40, 84), (12, 84), (12, 70), (30, 70), (30, 58), (20, 58), (20, 40),
      (20, 32), (34, 32), (34, 22), (24, 22), (24, 16)]
road = []
for (ax, ay), (bx, by) in zip(WP, WP[1:]):
    n = max(abs(bx - ax), abs(by - ay))
    for i in range(n + 1):
        road.append((ax + (bx - ax) * i // n, ay + (by - ay) * i // n))

def ground(y):
    for _, y0, y1, gr, _ in REG:
        if y0 <= y <= y1:
            return gr
    return "."

# Open land around the road (wider on the moors), then the road itself.
for (x, y) in road:
    r = 5 if 40 <= y <= 104 else 3
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if abs(dx) + abs(dy) <= r + rnd.randint(0, 2):
                put(x + dx, y + dy, ground(y + dy))
for (x, y) in road:
    for dx in (-1, 0, 1):
        put(x + dx, y, ",")
    put(x, y, ",")
for (x, y) in road:   # vertical runs get width too
    put(x - 1, y, ","); put(x + 1, y, ",")

# Woods: clearings, scattered trees and logs at the forest edge.
def clearing(cx, cy, r, gr="."):
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r - 1, cx + r + 2):
            if (x - cx) ** 2 / 1.4 + (y - cy) ** 2 <= r * r:
                put(x, y, gr)
clearing(13, 193, 3)      # campfire 1
clearing(4, 191, 2)       # Merlin's hat
clearing(40, 182, 3)      # knocked-out scout
for y in range(171, 212):
    for x in range(W):
        if g[y][x] == "." and rnd.random() < 0.06:
            g[y][x] = rnd.choice("TTK")

# Hollin: a palisade ring with gates on the road.
box(6, 138, 40, 167, ".")
for x in range(6, 41):
    put(x, 138, "Y"); put(x, 167, "Y")
for y in range(138, 168):
    put(6, y, "Y"); put(40, y, "Y")
for x in (21, 22, 23):
    put(x, 167, ",")
for x in (29, 30, 31):
    put(x, 138, ",")
for (x, y) in road:
    if 138 <= y <= 167:
        for dx in (-1, 0, 1):
            put(x + dx, y, ",")
for hx, hy in [(9, 141), (15, 141), (34, 142), (9, 157), (34, 157), (14, 162), (33, 162)]:
    box(hx, hy, hx + 4, hy + 2, "H")
box(9, 146, 17, 151, "C")
box(8, 145, 18, 145, "F"); box(8, 152, 18, 152, "F")
put(26, 147, "Q"); put(27, 147, "A")  # smithy

# Churchyard: wall, church, rows of graves.
box(6, 106, 38, 133, ";")
for x in range(6, 39):
    put(x, 106, "X"); put(x, 133, "X")
for y in range(106, 134):
    put(6, y, "X"); put(38, y, "X")
for (x, y) in road:
    if 105 <= y <= 134:
        for dx in (-1, 0, 1):
            put(x + dx, y, ",")
put(25, 106, "X"); put(27, 106, "X")   # north gate: chained until the crypt key comes back up
box(30, 115, 36, 123, "X")   # the church
put(33, 124, ",")
for gy in range(109, 131, 3):
    for gx in range(9, 37, 3):
        if g[gy][gx] == ";" and rnd.random() < 0.8:
            put(gx, gy, "+")

# Moors: boulders, and the ruined border tower around the road at y 46-54.
for y in range(40, 105):
    for x in range(W):
        if g[y][x] == "m" and rnd.random() < 0.04:
            g[y][x] = "O"
for x in range(15, 26):
    for y in (46, 54):
        if not 19 <= x <= 21 and rnd.random() < 0.85:
            put(x, y, "X")
for y in range(46, 55):
    for x in (15, 25):
        if rnd.random() < 0.85:
            put(x, y, "X")
box(16, 47, 24, 53, "m")
box(19, 46, 21, 54, ",")

# Cliffs: the plateau, the edge, the misty lake far below.
box(12, 9, 36, 20, ".")
box(0, 0, W - 1, 5, "~")
box(0, 6, W - 1, 7, "^")
for x in range(12, 37):
    put(x, 8, "^" if rnd.random() < 0.5 else ".")
box(22, 14, 26, 20, ",")
for y in range(9, 21):
    for x in range(12, 37):
        if g[y][x] == "." and rnd.random() < 0.05:
            g[y][x] = "O"

tiles = ["".join(r) for r in g]

# ---------- actors ----------
R_SP, R_AR, R_BR, R_CAP = 3, 4, 5, 6
npcs = {}
def foe(id, f, x, y, patrol="", ambush=0, d="down"):
    n = {"char": "captain" if f == R_CAP else "rebel", "at": [x, y], "foe": f, "dir": d}
    if patrol:
        n["patrol"] = patrol
    if ambush:
        n["ambush"] = ambush
        n["hidden"] = True
    npcs[id] = n
# Woods: scouts
foe("r_w1", R_SP, 18, 199, patrol="LLLLLLLRRRRRRR", d="left")
foe("r_w2", R_AR, 30, 186, ambush=3)
foe("r_w3", R_SP, 28, 178, patrol="RRRRRLLLLL", d="right")
# Churchyard
foe("r_c1", R_BR, 20, 126, ambush=3)
foe("r_c2", 11, 11, 118, ambush=2)
foe("r_c3", 11, 22, 110, ambush=2)
# Woods and Hollin road: more scouts
foe("r_w4", R_AR, 12, 186, patrol="RRRRRRLLLLLL", d="right")
foe("r_w5", R_BR, 22, 173, ambush=3)
# Moors: fog ambushes and an elite captain
foe("r_m1", R_BR, 37, 92, ambush=3)
foe("r_m2", R_AR, 22, 86, ambush=3)
foe("r_m3", R_SP, 13, 76, ambush=3)
foe("r_m4", R_CAP, 24, 70, patrol="RRRRRRLLLLLL", d="right")
foe("r_m5", R_BR, 27, 62, ambush=3)
foe("r_m6", R_SP, 36, 84, patrol="LLLLLLRRRRRR", d="left")
foe("r_m7", R_AR, 16, 68, ambush=3)
foe("r_m8", R_SP, 30, 101, ambush=3)
# Cliffs
foe("r_k1", R_CAP, 28, 32, patrol="RRRRRLLLLL", d="right")
foe("r_k2", R_AR, 34, 26, ambush=2)
foe("r_k3", R_BR, 20, 36, ambush=2)

npcs["fire1"] = {"char": "fire", "at": [13, 192], "talk": "rest"}
npcs["fire2"] = {"char": "fire", "at": [25, 158], "talk": "rest"}
npcs["fire3"] = {"char": "fire", "at": [24, 43], "talk": "rest"}
# Merlin's traces: he is following, unseen.
npcs["hat"] = {"char": "merlin_hat", "at": [3, 190], "talk": "hint_hat", "show": "!seen_hat"}
npcs["ko1"] = {"char": "rebel", "at": [41, 182], "talk": "hint_ko", "down": True}
npcs["ko2"] = {"char": "rebel", "at": [38, 98], "talk": "hint_ko2", "down": True}
# Hollin
npcs["gate"] = {"char": "guard", "at": [24, 166], "dir": "down", "talk": "n_gate"}
npcs["elder"] = {"char": "elder", "at": [16, 160], "talk": "n_elder"}
npcs["smith"] = {"char": "smith", "at": [27, 148], "talk": "n_smith"}
npcs["widow"] = {"char": "widow", "at": [11, 154], "talk": "n_widow"}
npcs["child"] = {"char": "child", "at": [31, 160], "talk": "n_child"}
npcs["monk"] = {"char": "monk", "at": [34, 145], "talk": "n_monk"}
npcs["sexton"] = {"char": "sexton", "at": [26, 106], "dir": "down", "talk": "n_sexton", "show": "!crypt_open"}
npcs["north"] = {"char": "guard", "at": [32, 139], "dir": "down", "talk": "n_north", "show": "!lake_done"}
npcs["north2"] = {"char": "guard", "at": [32, 139], "dir": "down", "talk": "n_north2", "show": "lake_done"}
npcs["general"] = {"char": "general", "at": [17, 153], "dir": "right", "talk": "n_general"}
# Bosses (appear in their scenes)
npcs["shuck"] = {"char": "shuck", "at": [14, 113], "hidden": True}
npcs["redcap"] = {"char": "redcap", "at": [20, 49], "hidden": True}
npcs["gog"] = {"char": "gog", "at": [24, 11], "show": "!gog_down"}
npcs["merlin"] = {"char": "merlin", "at": [12, 20], "hidden": True}

regions = [
    {"y": [171, 212], "name": "The Homestead Woods", "amb": "wind"},
    {"y": [135, 170], "name": "Hollin, the holdout", "amb": "wind"},
    {"y": [105, 134], "name": "St. Aldhelm's Churchyard", "weather": "rain", "tint": "#0a103070", "amb": "rain"},
    {"y": [40, 104], "name": "The Barrow Moors", "weather": "fog", "tint": "#30304020", "amb": "wind"},
    {"y": [0, 39], "name": "Cliffs of Gogmagog", "weather": "fog", "tint": "#20304030", "amb": "water"},
]
triggers = [
    {"y": 120, "scene": "shuck", "if": "!beat_shuck"},
    {"at": [33, 124], "scene": "crypt_in", "if": "!crypt_open"},
    {"y": 52, "scene": "redcap", "if": "!beat_redcap"},
    {"y": 19, "scene": "gog1", "if": "!gog_down"},
]

# The crypt under St. Aldhelm's: two winding wings that meet below the priest's chamber.
crypt = [r.replace(".", "d") for r in [
    "DDDDDDDDDDDDDDDDDDDDD",
    "DDDDDDD.......DDDDDDD",
    "DDDDDD.Z.....Z.DDDDDD",
    "DDDDDD.........DDDDDD",
    "DDDDDD.Z.....Z.DDDDDD",
    "DDDDDDDD.....DDDDDDDD",
    "DDDDDDDDDD.DDDDDDDDDD",
    "D...DDDDDD.DDDDDD...D",
    "D.Z.................D",
    "D...DDDDDDDDDDDDD...D",
    "DD.DDDDDDDDDDDDDDD.DD",
    "DD.DDDDDDDDDDDDDDD.DD",
    "D.....DDDDDDDDD.....D",
    "D.Z.Z.DDDDDDDDD.Z.Z.D",
    "D.....DDDDDDDDD.....D",
    "DDD.DDDDDDDDDDDDD.DDD",
    "DDD.DDDDDDDDDDDDD.DDD",
    "DDD...............DDD",
    "DDDDDDDDDD.DDDDDDDDDD",
    "DDDDDDD.......DDDDDDD",
    "DDDDDDD.Z...Z.DDDDDDD",
    "DDDDDDD.......DDDDDDD",
    "DDDDDDDDD...DDDDDDDDD",
    "DDDDDDDDDDSDDDDDDDDDD"]]
cnpcs = {}
def cfoe(id, f, x, y, patrol="", ambush=0, d="down"):
    n = {"char": {11: "dead", 12: "rats"}[f], "at": [x, y], "foe": f, "dir": d}
    if patrol:
        n["patrol"] = patrol
    if ambush:
        n["ambush"] = ambush
        n["hidden"] = True
    cnpcs[id] = n
cfoe("c_1", 12, 6, 17, patrol="LLLRRR", d="left")
cfoe("c_2", 12, 14, 17, patrol="RRRLLL", d="right")
cfoe("c_3", 11, 3, 13, ambush=2)
cfoe("c_4", 11, 17, 13, ambush=2)
cfoe("c_5", 12, 1, 7, ambush=2)
cfoe("c_6", 12, 18, 8, ambush=2)
cfoe("c_7", 11, 7, 8, patrol="RRRRRRLLLLLL", d="right")
cnpcs["priest"] = {"char": "priest", "at": [10, 2], "hidden": True}
cnpcs["fire_c"] = {"char": "fire", "at": [12, 21], "talk": "rest"}

lake = ["~~~~~~~~~~~", "~~~~~~~~~~~", "~~~~~~~~~~~", "~~~~sss~~~~", "~ssssssss~~",
        "sssssssssss", "___________", "^^___._^^^^", "^^^^^^^^^^^"]

S = {}
def say(who, text, face=""):
    c = {"say": who, "text": text}
    if face:
        c["face"] = face
    return c

S["ch1_start"] = [
    {"fade": "out", "t": 0}, {"map": "britannia", "at": [24, 209], "dir": "up"}, {"give": "player", "item": "blade"}, {"set": "merlin_away"},
    {"caption": "Chapter 1\nBritannia", "big": True, "t": 3.5}, {"fade": "in", "t": 1.5},
    {"loc": "The Homestead Woods"}, say("player", "North, then. Toward the lake, and whatever it remembers."),
    {"hint": "Rebels walk these woods. Touch one and you fight. Rest at stone fire rings."},
]
S["rest"] = [{"rest": True}, {"emote": "player", "icon": "~"}, {"wait": 0.8},
             {"caption": "You rest by the fire.\nResonance banked in the jar.\nThe road ahead stirs again.", "t": 2.2}, {"camp": True}]
S["hint_hat"] = [say("player", "A hat. Pointed. Wet with dew, like someone was wearing it a moment ago."),
                 say("player", "...Hello?"), {"wait": 0.8}, {"set": "seen_hat"}, {"hide": "hat"},
                 say("player", "Gone. Must have been the wind.")]
S["hint_ko"] = [say("player", "A rebel scout. Out cold, singed at the edges."),
                say("player", "Something hit him. Something that crackles.")]
S["hint_ko2"] = [say("player", "Another one, flat on the heather. Smells like a thunderstorm."),
                 say("player", "Either I have a guardian, or a very strange rival.")]
S["n_gate"] = [say("gate", "Stop! ...You're not one of theirs. Get inside, quick."),
               say("gate", "Hollin's the last village that still flies the old banner. Sixteen years we've held."),
               say("gate", "The rebels call it a rebellion. We call it what happened the night the king fell.")]
S["n_elder"] = [say("elder", "A sword on your back and the king's eyes. Hmph. I'm too old to believe in omens."),
                say("elder", "But if you're going north, listen. The churchyard of St. Aldhelm's isn't empty at night."),
                say("elder", "A black dog walks there in storms. Watch for the lightning. It shows you where he is."),
                say("elder", "And when he growls, the sound tells you which side he'll come from.")]
S["n_smith"] = [say("smith", "Rebel spears are cheap pine. Break their guard and they fold."),
                say("smith", "Their captains are another matter. Red sashes. Don't trade blows, wait for the opening.")]
S["n_widow"] = [say("widow", "My husband went to the border tower to bring back stone for the wall."),
                say("widow", "There's a thing there now. Small. A red cap. They say it dyes it in what it kills."),
                say("widow", "If you bleed, it gets stronger. Don't let it touch you.")]
S["n_child"] = [say("child", "Did you know there's a GIANT at the cliffs? A real one!"),
                say("child", "Gogmagog. He throws rocks at the gulls. Mum says he's older than Britannia."),
                say("child", "Can you kill him? Can I watch?")]
S["n_monk"] = [say("monk", "Beyond the cliffs lies a lake no map agrees on. The mist never lifts."),
               say("monk", "The old songs say a lady lives beneath it, keeping a blade for the rightful king."),
               say("monk", "The rebels laugh at that song. They also never go near the lake.")]
S["n_general"] = [say("general", "Bedivere. I lead what's left of the old guard. Which is mostly farmers with spears."),
                  say("general", "If you're headed north, go carefully. If you come back, come back with good news.")]
S["n_north"] = [say("north", "North gate. Past here it's the churchyard, then the moors, then the cliffs."),
                say("north", "Fog on the moors hides them. They'll jump you from it. Keep your blade loose.")]

S["n_sexton"] = [say("sexton", "Gate's chained, lad. Has been since the dog started walking the graves."),
                 say("sexton", "Father Hollis took the key down into the crypt to bless the old dead. He never came back up."),
                 say("sexton", "The way down is through the church door. I'd not go myself. I'd not go for a crown.")]
S["crypt_in"] = [{"fade": "out", "t": 0.6}, {"map": "crypt", "at": [10, 22], "dir": "up"}, {"fade": "in", "t": 0.8},
                 {"loc": "The Crypt of St. Aldhelm"},
                 say("player", "Cold. And something down here is still breathing."),
                 {"hint": "Step back onto the stair to leave. The fire here is safe."}]
S["crypt_out"] = [{"fade": "out", "t": 0.5}, {"map": "britannia", "at": [33, 125], "dir": "down"}, {"fade": "in", "t": 0.6}]
S["priest"] = [
    {"cam": [10, 3]}, {"place": "priest", "at": [10, 2], "dir": "down"}, {"flash": 0.3, "col": "#b0c0ff", "snd": "hum"},
    say("priest", "Another one come for the key. They all come for the key."),
    say("player", "Father Hollis? The sexton is waiting for you."),
    say("priest", "Hollis is a name. I was a name once. Now I am the door, and the door stays shut.", "angry"),
    {"battle": 13, "flag": "beat_priest"},
    {"cam": [10, 3]}, {"fall": "priest"}, {"wait": 0.6},
    say("priest", "...Light. I can see the light again. Take it, boy. Tell them I'm sorry.", "sad"),
    {"hide": "priest"}, {"flash": 0.4, "col": "#fff2b0", "snd": "chime"},
    {"caption": "You found the north gate key.", "t": 2.0},
    {"set": "crypt_open"},
    {"fade": "out", "t": 1.0}, {"map": "britannia", "at": [26, 108], "dir": "up"}, {"fade": "in", "t": 1.0},
    say("player", "The chain's off. North, then. The moors."),
    {"save": True},
]
S["shuck"] = [
    {"cam": [14, 114]}, {"flash": 0.3, "col": "#cfd8ff", "shake": 0.4},
    {"place": "shuck", "at": [14, 114], "dir": "down"}, {"wait": 0.6},
    {"emote": "player", "icon": "!"}, say("player", "The black dog. The elder wasn't lying."),
    {"hide": "shuck"}, {"flash": 0.25, "col": "#cfd8ff"}, {"wait": 0.4},
    {"place": "shuck", "at": [15, 117], "dir": "player"}, {"sfx": "thud"},
    {"battle": 0, "flag": "beat_shuck"},
    {"cam": "player"}, {"hide": "shuck"},
    say("player", "He's gone. Like smoke through the gravestones."),
    {"save": True},
]
S["redcap"] = [
    {"cam": [20, 49]}, {"place": "redcap", "at": [20, 49], "dir": "down"}, {"wait": 0.5},
    say("redcap", "Fresh. Warm. My cap's been so dry, so long."),
    say("player", "Then it can stay that way."),
    {"battle": 7, "flag": "beat_redcap"},
    {"cam": "player"}, {"fall": "redcap"}, {"wait": 0.5}, {"hide": "redcap"},
    say("player", "Clean fight. Not a drop."),
    {"save": True},
]
S["gog1"] = [
    {"cam": "gog"}, {"zoom": 0.8}, {"shake": 0.8}, {"sfx": "thud"}, {"wait": 0.8},
    say("gog", "SMALL KING. I REMEMBER YOUR FATHER'S SMELL."),
    {"memory": "king", "t": 2.0, "text": "a crowned man, falling"},
    say("player", "Then you remember how this ends."),
    {"battle": 8, "flag": "gog_p1"},
    {"cam": "gog"}, {"shake": 0.6},
    say("gog", "STILL STANDING? THEN BE STILL."),
    {"place": "merlin", "at": [12, 20], "dir": "up"}, {"unset": "merlin_away"},
    {"bolt": "merlin", "at": "gog", "t": 0.6}, {"bolt": "merlin", "at": "gog", "t": 0.5},
    {"flash": 0.4, "col": "#9fd8ff", "shake": 0.8},
    say("gog", "MY ANKLES. WHO?"), {"cam": "merlin"},
    say("merlin", "Sorry I'm late. Took the scenic route. The whole scenic route, actually.", "happy"),
    say("player", "Merlin?! You've been following me since the woods!"),
    say("merlin", "And knocking out the ones you didn't see. Eyes on the giant, boy. He's kneeling. Go for the eyes."),
    {"cam": "gog"},
    {"battle": 9, "flag": "gog_p2"},
    {"set": "gog_eye1"}, {"flash": 0.3, "col": "#ff6040", "shake": 0.7},
    say("gog", "MY EYE!"),
    {"battle": 10, "flag": "gog_p3"},
    {"cam": "gog"}, {"swing": "player"}, {"flash": 0.4, "col": "#ffffff", "shake": 1.0},
    {"set": "gog_eye2"}, {"set": "clarent_lost"},
    say("player", "Clarent! It's stuck, I can't pull it free!"),
    say("gog", "DARK. ALL DARK."),
    {"walk": "gog", "path": "UU", "spd": 0.5}, {"fall": "gog"}, {"wait": 0.6}, {"hide": "gog"},
    {"shake": 1.2}, {"sfx": "thud"}, {"wait": 1.0}, {"set": "gog_down"},
    {"cam": "player"}, {"zoom": 1.2},
    say("player", "He went over. And Clarent with him."),
    say("merlin", "Then we go down and get it. There's a goat path. Probably a goat path. Possibly a goat."),
    {"fade": "out", "t": 1.5},
    {"map": "lake", "at": [5, 6], "dir": "up"},
    {"goto": "lake"},
]
S["lake"] = [
    {"place": "player", "at": [5, 6], "dir": "up"}, {"place": "merlin", "at": [3, 6], "dir": "up"}, {"fade": "in", "t": 1.5}, {"loc": "The Misty Lake"}, {"wait": 0.8},
    say("player", "No giant. No Clarent. Just mist."),
    {"place": "lady", "at": [5, 3], "dir": "down"}, {"flash": 0.6, "col": "#e8f4ff", "snd": "pop"}, {"wait": 0.6},
    say("lady", "Peace, child of Camelot. You have done nothing wrong here."),
    say("lady", "Clarent slipped past my reach. Some blades choose their own road, and that one has already chosen."),
    say("lady", "Its road is not yours. Take this instead. Forged for the one true king, and for no one else."),
    {"walk": "player", "path": "U"}, {"give": "player", "item": "blade"}, {"flash": 0.8, "col": "#fff2b0", "snd": "pop"},
    {"set": "excalibur"},
    {"caption": "Excalibur", "big": True, "t": 2.5},
    say("player", "It's light. Like it already knows my hand."),
    {"hide": "lady"}, {"wait": 0.5},
    {"place": "scabbard", "at": [7, 6]},
    say("merlin", "There, on the stones. A scabbard. Rusted through."),
    {"walk": "player", "path": "DR"}, {"turn": "player", "dir": "right"},
    say("player", "It's whispering. Can you hear it?"),
    say("merlin", "Don't listen too closely. Old things lie.", "sad"),
    say("player", "I'm breaking it."),
    {"swing": "player"}, {"hide": "scabbard"}, {"flash": 0.5, "col": "#c08cff", "shake": 0.5}, {"set": "scabbard_destroyed"},
    {"warp": 1.0}, {"wait": 0.5},
    {"memory": "whisper", "t": 3.5, "text": "...the whisper says a name.\nIt is yours, spoken by someone who hates you."},
    {"warp": 0.0}, {"wait": 0.5},
    say("merlin", "What did you see?"),
    say("player", "Someone who knows me. Who wants the crown more than I do."),
    say("merlin", "Then I have reading to do. Old books, older debts.", "sad"),
    say("merlin", "Go on to the coast. I'll find you before the next storm.", "happy"),
    {"walk": "merlin", "path": "LL"}, {"hide": "merlin"}, {"set": "merlin_away"}, {"wait": 1.0},
    {"fade": "out", "t": 1.2}, {"cam": [5, 4]},
    {"place": "mordred", "at": [9, 5], "dir": "left"}, {"hide": "player"},
    {"fade": "in", "t": 1.2},
    {"caption": "Later. The shallows.", "t": 2.0},
    {"walk": "mordred", "path": "LL", "spd": 0.6}, {"turn": "mordred", "dir": "up"},
    {"place": "clarent", "at": [6, 4]}, {"wait": 0.6},
    say("mordred", "So the lake spat something out. Clarent. The little king's peace sword."),
    say("mordred", "Keep it. I've no use for peace."),
    {"turn": "mordred", "dir": "right"}, {"walk": "mordred", "path": "R", "spd": 0.6},
    {"sfx": "hum"}, {"bolt": "clarent", "at": "mordred", "t": 0.5},
    {"hide": "clarent"}, {"give": "mordred", "item": "blade"}, {"flash": 0.5, "col": "#ff3030", "snd": "crack", "shake": 1.0},
    {"memory": "bind", "t": 2.2},
    {"emote": "mordred", "icon": "!"},
    say("mordred", "Get off me. Let go. LET GO!", "angry"),
    {"swing": "mordred", "snd": "whoosh"}, {"swing": "mordred", "snd": "whoosh"},
    say("mordred", "...My hand won't open."),
    {"wait": 1.0}, {"turn": "mordred", "dir": "down"},
    say("mordred", "Fine. You want a war, sword? Then you chose the right hand."),
    {"wait": 1.0}, {"fade": "out", "t": 2.0}, {"hide": "mordred"},
    {"set": "lake_done"}, {"map": "britannia", "at": [24, 17], "dir": "down"}, {"give": "player", "item": "blade"}, {"cam": "player"},
    {"fade": "in", "t": 1.2}, {"loc": "Cliffs of Gogmagog"},
    say("player", "Merlin's off with his books again. And I've a sword the whole country will want to see."),
    say("player", "Hollin kept the old banner flying for sixteen years. They should see it first."),
    {"hint": "Take the road south to Hollin."}, {"save": True},
]
S["lake_out"] = [{"fade": "out", "t": 0.6}, {"map": "britannia", "at": [24, 17], "dir": "down"}, {"give": "player", "item": "blade"},
                 {"fade": "in", "t": 0.8}, {"loc": "Cliffs of Gogmagog"}]
S["n_north2"] = [
    say("north2", "You're back! We saw the giant go over from the watchtower. Half the village cheered."),
    say("north2", "Where's that sword of yours, the plain one?"),
    say("player", "Lost with the giant. I came back with another."),
    say("player", "My name is Arthur. Uther was my father. I am the true king of kings, and this is Excalibur."),
    {"swing": "player"}, {"flash": 0.8, "col": "#fff2b0", "snd": "pop", "shake": 0.4},
    {"caption": "Excalibur shines over Hollin.", "t": 2.0},
    {"emote": "north2", "icon": "!"},
    say("north2", "...The lake's sword. The song was true."),
    say("north2", "Forgive me, my king. The general has to see this. Come, quickly."),
    {"fade": "out", "t": 0.8}, {"place": "player", "at": [20, 153], "dir": "left"}, {"place": "north2", "at": [21, 154], "dir": "left"},
    {"place": "general", "at": [17, 153], "dir": "right"}, {"cam": [19, 153]}, {"fade": "in", "t": 0.8},
    say("north2", "General Bedivere. He carries the lake's blade. He says he's Uther's son."),
    say("general", "Every year some farm boy says he's Uther's son. Show me."),
    {"swing": "player"}, {"flash": 0.8, "col": "#fff2b0", "snd": "chime", "shake": 0.3}, {"wait": 0.6},
    {"emote": "general", "icon": "!"},
    say("general", "...I carried your father's banner at the last stand. I watched that light go into the lake with him."),
    say("general", "Sixteen years I've waited for it to come back out. My sword is yours, Arthur. My king."),
    say("player", "Then help me take back what's ours. Who sits on the throne now?"),
    say("general", "Vortigern. The rebel lord. He calls himself king and wears your father's crown in Camelot."),
    say("general", "His walls are strong, but his men are paid, not loyal. Show them that light and half will run."),
    say("general", "We march at dawn. I'll take the outer gate with Hollin's spears. You cut through the town to the keep."),
    say("player", "And the throne room is mine."),
    say("general", "Rest first. Camelot won't fall to a tired king.", "happy"),
    {"set": "ch1_plans"}, {"save": True},
    {"fade": "out", "t": 1.5}, {"caption": "Dawn.\nHollin marches on Camelot.", "big": True, "t": 3.0},
    {"goto": "camelot_start"},
]

d = json.load(open("story.json"))
d["chars"].update({
    "rebel": {"name": "Rebel", "col": "#7a3a2a"},
    "captain": {"name": "Rebel Captain", "col": "#8a1e1e"},
    "fire": {"name": "", "col": "#e07020", "kind": "fire"},
    "merlin_hat": {"name": "", "col": "#4a5aa0", "kind": "hat"},
    "guard": {"name": "Gate Guard", "col": "#5a6a7a"},
    "elder": {"name": "Elder Wenna", "col": "#7a6a5a"},
    "smith": {"name": "Smith", "col": "#4a3a30"},
    "widow": {"name": "Widow", "col": "#3a3a4a"},
    "child": {"name": "Pip", "col": "#a07040"},
    "monk": {"name": "Brother Aed", "col": "#6a5a3a"},
    "shuck": {"name": "Black Shuck", "col": "#15151c", "kind": "dog"},
    "redcap": {"name": "Redcap", "col": "#a01818"},
    "gog": {"name": "Gogmagog", "col": "#6b6250", "kind": "giant"},
    "lady": {"name": "Lady of the Lake", "col": "#a8c8e8", "glow": "#ffffff"},
    "scabbard": {"name": "", "col": "#7a5030", "kind": "scabbard"},
    "mordred": {"name": "???", "col": "#2a1a2a", "glow": "#ff3030"},
    "general": {"name": "General Bedivere", "col": "#3a5a3a"},
})
d["maps"]["britannia"] = {"player": "arthur", "bg": "#1a2a1c", "amb": "wind", "tiles": tiles,
                          "npcs": npcs, "triggers": triggers, "regions": regions, "start": [24, 209]}
d["maps"]["lake"] = {"player": "arthur", "bg": "#20303a", "amb": "water", "regions": [{"y": [0, 9], "weather": "fog", "tint": "#c0d0e040"}],
                     "tiles": lake, "npcs": {
                         "merlin": {"at": [3, 6], "hidden": True}, "lady": {"at": [5, 3], "hidden": True},
                         "scabbard": {"at": [7, 6], "hidden": True}, "mordred": {"at": [9, 5], "hidden": True},
                         "clarent": {"at": [6, 4], "hidden": True}},
                     "triggers": [{"at": [5, 7], "scene": "lake_out", "if": "lake_done"}],
                     "restart": [{"if": "!lake_done", "scene": "lake"}]}
d["chars"].update({
    "sexton": {"name": "Old Sexton", "col": "#5a5048"},
    "priest": {"name": "The Hollow Priest", "col": "#4a5068", "glow": "#b0c0ff"},
    "dead": {"name": "Restless Dead", "col": "#6a7460"},
    "rats": {"name": "Grave Rats", "col": "#4a3c30", "kind": "dog"},
})
d["maps"]["crypt"] = {"player": "arthur", "bg": "#0a080c", "amb": "wind", "tiles": crypt, "npcs": cnpcs, "start": [10, 22],
                      "regions": [{"y": [0, 24], "name": "The Crypt of St. Aldhelm", "tint": "#10081840"}],
                      "triggers": [{"y": 5, "scene": "priest", "if": "!beat_priest"}, {"at": [10, 23], "scene": "crypt_out"}]}
d["scenes"].update(S)
# Memory vignettes in the prologue's flashbacks (idempotent).
sc = d["scenes"]
def has_mem(k):
    return any("memory" in c for c in sc[k])
if not has_mem("opening"):
    o = sc["opening"]
    o.insert(1, {"memory": "flight", "hold": True})
    o.insert(len(o) - 1, {"memory": ""})
if not has_mem("clearing"):
    ids = {"fire on a hillside temple": "temple", "a great scale, tipping": "scale",
           "a ring of empty thrones": "thrones", "an armoured hand": "hand"}
    sc["clearing"] = [{"memory": ids[c["caption"]], "t": 1.3, "text": c["caption"]} if c.get("caption") in ids else c
                      for c in sc["clearing"]]
if not has_mem("return_home"):
    r = sc["return_home"]
    for line, m in [("the scale", "scale"), ("EMPTY.", "thrones"), ("A R T H U R", "three")]:
        i = next(k for k, c in enumerate(r) if c.get("text", "").startswith(line))
        r.insert(i + 1, {"memory": m, "t": 1.4})
# The prologue now leads into chapter 1.
m = d["scenes"]["montage"]
i = next((k for k, c in enumerate(m) if c.get("caption", "").startswith("End of the prologue")), None)
if i is not None:
    d["scenes"]["montage"] = m[:i] + [{"goto": "ch1_start"}]
d["maps"]["forest"]["restart"] = [{"if": "departed", "scene": "ch1_start"}]   # old saves that ended the prologue
open("story.json", "w").write(json.dumps(d, indent=1, ensure_ascii=False))
print("britannia", W, "x", H, "road tiles", len(road))
