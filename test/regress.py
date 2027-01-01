#!/usr/bin/env python3
"""R1b regression suite: one command, real game paths, from the R1a states.

Usage (repo root, after `make ff5-ult`):
  test/regress.py rom/ff5-ult.sfc OUT [--states DIR] [--bless] [--cases a,b]
                  [--baseline DIR] [-j N]

  --states DIR  reuse checkpoint states made for this ROM (test/story_states.sh);
                default: make them in OUT/states first (~10 min)
  --bless       copy this run's screenshots over the baseline (after checking
                OUT/report.txt and OUT/diff_*.png by eye)
  --baseline    default ~/ff5-regress/baseline (screenshots of the game: kept
                outside the repo, never committed)

Every case is one probe.lua run from a state with real input. Two kinds of
checks:
  - self checks, independent of any baseline (battle cases: after the battle
    the field's VRAM equals a run that takes the same step without a battle,
    and the settings bytes $09C1-$09C6 are unchanged; save/load: $0500-$0AFF
    equal after loading);
  - screenshots compared pixel for pixel with the baseline (any change is
    listed with a side-by-side picture; a wanted change is blessed).
Writes OUT/report.txt and exits 1 if anything failed or changed.
"""
import argparse
import os
import random
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
STORY = os.path.join(HERE, "story.sh")

A44 = lambda a, b: [f"{f}:a" for f in range(a, b, 44)]  # noqa: E731  (44: not a multiple of 5)


def seq(*parts):
    out = []
    for p in parts:
        out += p if isinstance(p, list) else [p]
    return ",".join(out)


# --- cases -----------------------------------------------------------------
# state: a checkpoint name; env: probe.lua settings; shots: frames saved as
# s_<frame>.png (compared); check: a function (outdir) -> list of failures

def battle_case(name, state, field, step, end, after):
    """A random battle at a spot, and the same step without one."""
    return [
        dict(name=name, state=state, end=end,
             env=dict(FIELD=f"10:{field}@220;p:16a9=ff" if field else "220:p:16a9=ff",
                      WIN="1", SEQ=seq(f"240:{step}", A44(330, after - 400)),
                      VSNAP=f"{after}:after", DUMP="9c0:8"),
             shots=[], check="battle", control=name + "_ctrl"),
        dict(name=name + "_ctrl", state=state, end=820,
             env=dict(FIELD=f"10:{field}" if field else "", SEQ=f"240:{step}",
                      VSNAP="700:ctrl,730:ctrl2,760:ctrl3,790:ctrl4,820:ctrl5", DUMP="9c0:8"),
             shots=[], check=None),
    ]


def menu_case(name, idx, pick, extra=""):
    """Open the field menu (cursor on Item, index 2), go to entry idx, A
    (and A again for a character pick), screenshots."""
    moves, f = [], 80
    d = idx - 2
    for _ in range(abs(d)):
        moves.append(f"{f}:{'down' if d > 0 else 'up'}")
        f += 14
    moves.append(f"{f}:a")
    f += 40
    if pick:
        moves.append(f"{f}:a")
        f += 40
    shot1 = f + 80
    more = [f"{shot1 + 10}:{extra}"] if extra else []
    return [dict(name=name, state="w3_world", end=shot1 + 120,
                 env=dict(SEQ=seq("30:x", moves, more)),
                 shots=[shot1, shot1 + 110], check=None)]


CASES = (
    # the opening: Boko left, the goblins' trigger, the battle, name entry,
    # Lenna joins (the route of story_states.sh ng_lenna, with pictures)
    [dict(name="opening", state="ng_meteor", end=7000,
          env=dict(FIELD="10:w:122:16:22;@220;w:122:26:21", WIN="1",
                   SEQ=seq("100:up", "140:a", "180:a", "240:a", "300:a", "520:right",
                           A44(600, 7000)),
                   ONCE="0143=0d:60:right:75:a",       # name entry: End
                   DUMP="990:6,550:1,ad6:4"),
          shots=[1000, 1500, 2500, 3450, 4500, 7000], check="opening")]
    + battle_case("battle_forest", "w3_world", "w:59:36:48;", "down", 4400, 4400)
    # (7400: with WIN a healing staff and misses can draw the desert fight out)
    + battle_case("battle_world", "w3_world", "", "down", 7400, 7400)
    + [dict(name="battle_timing", state="w3_world", end=4000,
            env=dict(FIELD="10:w:59:36:48;@220;p:16a9=ff", WIN="1",
                     SEQ=seq("240:down", A44(330, 4000)),
                     TRACE="k=@_c1fc8c", TRACEMAX="100000",
                     SHOTS=",".join(str(f) for f in range(700, 761))),
            shots=[], check="timing")]
    # the battle's clock (the monsters' and the party's turn timers) in a
    # fight whose loop takes nearly 3 frames; the airship's steps, 2 frames
    # each in the original
    + [dict(name="battle_speed", state="w3_world", end=900,
            env=dict(FIELD="30:p:16a9=ff", GOD="1", SEQ=seq([f"{f}:down" for f in range(40, 90, 4)]),
                     WATCH=",".join("%x" % (0x3D7F + 11 * i) for i in range(12))),
            shots=[], check="speed"),
       dict(name="airship_speed", state="w3_world", end=1500,
            env=dict(FIELD="10:p:af1=58;p:af2=0;p:af3=e2;p:af4=27", WATCH="ad8,ad9",
                     SEQ=seq("40:a", [f"{f}:down" for f in range(200, 1480, 4)])),
            shots=[], check="airship")]
    + menu_case("menu_main", 2, False, "")
    + menu_case("menu_job", 0, True, "down")
    + menu_case("menu_ability", 1, True, "down")
    + menu_case("menu_item", 2, False, "down")
    + menu_case("menu_magic", 3, True, "down")
    + menu_case("menu_equip", 4, True, "down")
    + menu_case("menu_status", 5, True, "right")
    + menu_case("menu_config", 6, False, "down")
    + menu_case("menu_achievements", 7, False, "down")
    + menu_case("menu_save", 8, False, "down")
)


def exit_case(name, seq_, b, state="w3_world", env=None):
    """Leaving a screen that borrows Config's window with B at frame b: every
    frame of the fade out is looked at."""
    return dict(name=name, state=state, end=b + 40,
                env=dict(SEQ=seq(seq_, f"{b}:b"),
                         SHOTS=",".join(str(f) for f in range(b - 1, b + 40)), **(env or {})),
                shots=[], check="fade")


def open_case(name, seq_, a, state="w3_world", env=None):
    """Entering such a screen with A at frame a: every frame of the fade in."""
    return dict(name=name, state=state, end=a + 60,
                env=dict(SEQ=seq(seq_, f"{a}:a"),
                         SHOTS=",".join(str(f) for f in range(a, a + 60)), **(env or {})),
                shots=[], check="open")


# (Config's last rows: 9 down Window Color, 10 down the Bestiary)
CONFIG = ["30:x"] + [f"{80 + 14 * i}:down" for i in range(4)] + ["180:a"]
ROWS = lambda n: [f"{240 + 12 * i}:down" for i in range(n)]  # noqa: E731
CASES += [
    exit_case("exit_bestiary", seq(CONFIG, ROWS(10), "385:a"), 480),
    exit_case("exit_color", seq(CONFIG, ROWS(9), "385:a"), 480),
    exit_case("exit_achievements",
              seq("30:x", [f"{80 + 14 * i}:down" for i in range(5)], "180:a"), 330),
    # and entering one (Config's text showed for 11 frames until build 57)
    open_case("open_achievements",
              seq("30:x", [f"{80 + 14 * i}:down" for i in range(5)]), 180),
    # the achievements' icons: the last page, moving back, another page; the
    # party's sprites (their tiles were borrowed) on the main menu and in Job
    dict(name="ach_icons", state="w3_world", end=820,
         env=dict(SEQ=seq("30:x", [f"{80 + 14 * i}:down" for i in range(5)], "180:a", "300:l",
                          "360:up", "420:r", "480:r", "540:b", "650:up", "664:up", "690:a", "720:a")),
         shots=[295, 355, 415, 475, 535, 640, 815], check=None),
    # L and R: the next and previous character, and back to the main menu
    dict(name="lr_equip", state="w3_world", end=700,
         env=dict(SEQ="30:x,80:down,94:down,120:a,150:a,260:r,380:a,440:r,560:l,640:b"),
         shots=[375, 555, 635, 699], check=None),
    dict(name="lr_magic", state="w3_world", end=620,
         env=dict(SEQ="30:x,80:down,110:a,140:a,260:r,380:l,500:l"),
         shots=[375, 495, 615], check=None),
    dict(name="lr_status", state="w3_world", end=620,
         env=dict(SEQ="30:x,80:down,94:down,108:down,130:a,160:a,260:l,380:l,500:r"),
         shots=[375, 495, 615], check=None),
]
# Order over the Job and Ability window, the rest dimmed; and back
CASES.append(dict(name="menu_order", state="w3_world", end=260, env=dict(SEQ="30:x,100:left,190:b"),
                  shots=[170, 255], check=None))
# where saving is not allowed: Save grey, Achievements (the row above) not
CASES.append(dict(name="menu_nosave", state="ng_lenna", end=160,
                  env=dict(SEQ="30:x", DUMP="6360:20,63a0:20"), shots=[150], check="nosave"))
# battle windows nobody had opened before the audit of build 32: the Item
# window's row of the weapons in hand ("Right Hand", "Left Hand"; were stray
# marks), the Magic window's MP box (a small "MP" touched its numbers), the
# Defend and Row pop-ups (read "D e f .")
_FIGHT = dict(FIELD="30:p:16a9=ff", GOD="1", STEP="0")
_WALK = [f"{f}:down" for f in range(40, 90, 4)]
CASES += [
    dict(name="battle_hands", state="w3_world", end=870,
         env=dict(_FIGHT, SEQ=seq(_WALK, "640:down,655:down,670:down,690:a,760:up,800:up")),
         shots=[850], check=None),
    dict(name="battle_magic", state="w3_world", end=1010,
         env=dict(_FIGHT, SEQ=seq(_WALK, "640:right,670:a,760:right,790:a,880:down,910:a")),
         shots=[990], check=None),
    dict(name="battle_popups", state="w3_world", end=940,
         env=dict(_FIGHT, SEQ=seq(_WALK, "720:right,800:left,880:left")),
         shots=[760, 920], check=None),
]
# the ATB gauges, as Advance's: one charging (white), three full (yellow line,
# the frame grey), in the party's window and in the "on whom" window, whose
# rows are 8 lines lower (each bar's colour comes from the hdma table)
CASES.append(dict(name="battle_gauge", state="w3_world", end=1270,
                  env=dict(_FIGHT, SEQ=seq(_WALK, "640:a,700:a,1000:up,1040:a,1120:a,1180:a")),
                  shots=[990, 1250], check=None))
# which battle a step on the world map starts, with four random seeds: one of
# the spot's own (builds until 44 took any region's, or none that exists)
CASES += [dict(name=f"world_encounter_{i}", state="w3_world", end=200,
               env=dict(FIELD=f"30:p:16a9=ff;p:b4f={seed:02x}",
                        SEQ=seq([f"{f}:down" for f in range(40, 90, 4)]), WATCH="4f0,4f1"),
               shots=[], check="encounter")
          for i, seed in enumerate((0x11, 0x52, 0x93, 0xd4))]
# riding the black chocobo out of its wood (its song stopped the game in builds
# 41-43, see music_data.py) and back
CASES.append(dict(name="black_chocobo", state="w3_world", end=1250,
                  env=dict(FIELD="10:w:191:47:14;@200;e:759",
                           SEQ=seq([f"{f}:a" for f in range(260, 1250, 44)])),
                  shots=[600, 1200], check=None))
# the portraits: the first letters of a page without one, after a page with one,
# are sent early in the vertical blank ("Moogle: Kupo!!!" read "ogle: Kupo!!!"
# in Snes9x); the portrait stays at a yes / no question; and its sprites are off
# before its palette goes (an nmi in between showed it in another one's colours,
# also in Snes9x only). All three until build 45
CASES += [
    dict(name="face_letters", state="w3_world", end=1100,
         env=dict(FIELD="10:w:261:36:17;@140;e:1141", SEQ=seq([f"{f}:a" for f in range(240, 1100, 45)]),
                  TRACE="sent=@DlgNmiUndo_ext", TRACEFROM="1000"),
         shots=[1095], check="letters"),
    dict(name="face_yesno", state="w3_world", end=400,
         env=dict(FIELD="10:w:199:53:14;@140;e:137", SEQ="300:a"), shots=[390], check=None),
    dict(name="face_change", state="w3_world", end=1100,
         env=dict(FIELD="10:w:265:36:23;@140;e:240", SEQ=seq([f"{f}:a" for f in range(260, 1100, 60)]),
                  TRACE="hide=@Hide", TRACEW="15a16:2"),
         shots=[], check="faces"),
]
# the ending's parade: job, level and "Learned:" clear of the figure (until build
# 46 "LV99-Freelancer" ran behind it)
CASES += [dict(name="ending_parade", state="w3_world", end=1950,
               env=dict(FORCEBATTLE="20:51:@FieldLoop:@_c0bde6"), shots=[1200, 1900], check=None)]
# build 48, all from the Sealed Temple and the sea floor. temple_home: the switch
# that takes the room back (the dive, the sea floor, the room again: black for
# ever until build 47; the temple settles there, its eyes light: build 50).
# water_face: a portrait where the sprites are on the sub-screen. clio: the
# fortune teller's page in English. cave_menu: no red border. old_man: he takes a Behemoth (277, two bytes), catch: Catch keeps that
# number, caught_name: Status names it
CASES += [
    dict(name="temple_home", state="w3_world", end=1910,
         env=dict(FIELD="10:w:543:39:13;f+214;f+215;f+219;f+21a;@120;e:2054",
                  SEQ=seq([f"{f}:a" for f in range(180, 480, 40)])),
         shots=[760, 1040, 1300, 1411, 1437, 1560, 1900], check=None),
    dict(name="water_face", state="w3_world", end=900,
         env=dict(FIELD="10:w:343:13:14;@120;e:281"), shots=[880], check=None),
    dict(name="clio", state="w3_world", end=900,
         env=dict(FIELD="10:w:71:14:49;@120;e:1865", SEQ="300:a,380:a"), shots=[880], check=None),
    dict(name="cave_menu", state="w3_world", end=420,
         env=dict(FIELD="10:w:520:12:34", SEQ="260:x", TRACE="g=@GradNmi_ext", TRACEFROM="262",
                  WRITES="420c", WFROM="262", WTO="420"), shots=[410], check="late_hdma"),
    dict(name="old_man", state="w3_world", end=520,
         env=dict(FIELD="10:w:518:15:8;f+203;p:5b5=eb;p:5e6=15;p:5e7=01", SEQ="200:up,240:a"),
         shots=[420], check=None),
    dict(name="caught_name", state="w3_world", end=420,
         env=dict(FIELD="10:p:515=eb;p:546=15;p:547=01",
                  SEQ="60:x,140:down,154:down,168:down,200:a,240:a"), shots=[410], check=None),
    dict(name="catch", state="w3_world", end=1150,          # (four times Catch: the loop past the 4th)
         env=dict(FIELD="10:w:520:12:34;p:516=1d;p:517=1d;p:518=1d;p:519=1d;p:566=1d;p:567=1d;p:568=1d;p:569=1d;"
                        "p:5b6=1d;p:5b7=1d;p:5b8=1d;p:5b9=1d;p:606=1d;p:607=1d;p:608=1d;p:609=1d;"
                        "p:515=ff;p:565=ff;p:5b5=ff;p:605=ff;@220;p:16a9=ff",
                  WIN="1", GOD="1", SEQ=seq("240:down", [f"{f}:a" for f in range(420, 1000, 44)]),
                  DUMP="500:140"), shots=[660], check="caught"),
]
# build 49. ammo_shop: the ammunition merchant sells (his shop was empty): one
# Buckshot for 200. sell_new: Advance's items with their icons (all had the
# sword), its weapons sell for 5 gil (not 50) and the medal not at all
_GIL = "10:p:947=a0;p:948=86;p:949=01;"                      # gil 100000
_NEW = [0x6F, 0x7C, *range(0x70, 0x7C), *range(0xD1, 0xDB)]
CASES += [
    dict(name="ammo_shop", state="w3_world", end=620,
         env=dict(FIELD=_GIL + "p:640=e0;p:740=1;p:641=0;p:741=0;w:266:30:34;@120;e:2094",
                  SEQ="300:a,360:a,420:a,480:a", DUMP="640:310"),
         shots=[350, 600], check="shop"),
    dict(name="sell_new", state="w3_world", end=660,
         env=dict(FIELD=_GIL + "".join(f"p:{0x640 + k:x}={i:x};p:{0x740 + k:x}=2;" for k, i in enumerate(_NEW))
                  + "w:266:30:34;@120;e:2094",
                  SEQ="300:right,330:a,390:a,440:a,490:b,530:right,560:a,600:a", DUMP="640:310"),
         shots=[380, 640], check="shop"),
]
# a bag with every item (build 59), scrolled to the 45th row. Until build 58 the menu's
# text tiles ran out on the way and names, title and description were mixed up
_BAG = [i for i in [*range(0x02, 0x7D), *range(0x81, 0xDB), *range(0xE0, 0xFF)] if i != 0xEE]
random.Random(1).shuffle(_BAG)
CASES += [
    dict(name="bag_full", state="w3_world", end=1420, check=None, shots=[900, 1410],
         env=dict(FIELD="10:" + "".join(f"p:{0x640 + k:x}={i:x};p:{0x740 + k:x}=2;" for k, i in enumerate(_BAG)),
                  SEQ=seq("60:x,120:a", [f"{200 + 26 * i}:down" for i in range(45)]))),
]
# build 51, from the comparison of all rule tables (test/rules_parity.py): Advance's
# armor protects (Force Shield and three more had empty entries), and a muted
# character cannot open the Dark Arts (the new commands had no statuses). The
# gear on Lenna, the commands on Bartz: his menu opens first (heavy gear is
# slow), and that is when the grey ones are worked out
CASES += [
    dict(name="adv_gear", state="w3_world", end=420,
         env=dict(FIELD="10:p:55e=d9;p:55f=d5;p:560=d7;p:561=d3;p:516=5;p:517=57;p:518=5d;p:519=5f",
                  FORCEBATTLE="20:1:@FieldLoop:@_c0bde6", POKE="200:201b=04",
                  DUMP="2090:70,375c:14"), shots=[410], check="adv_gear"),
]
# L and R in Job and Ability; after a change they do nothing and the tabs go
CASES += [
    dict(name="lr_job", state="w3_world", end=620,
         env=dict(SEQ="30:x,80:up,94:up,130:a,160:a,260:r,380:l,470:right,500:a,540:r,570:a"),
         shots=[250, 375, 465, 560, 615], check=None),
    dict(name="lr_ability", state="w3_world", end=620,
         env=dict(SEQ="30:x,80:up,130:a,160:a,260:r,380:r,480:a,530:a,570:r"),
         shots=[250, 375, 475, 520, 615], check=None),
]
# Status's second page (A), kept by R; back to the first; left and opened again
# it is the first. Equip's B button with its commands only
CASES += [
    dict(name="status_page2", state="w3_world", end=900,
         env=dict(SEQ="30:x,80:down,94:down,108:down,130:a,160:a,260:a,340:r,460:a,540:a,600:b,"
                      "720:down,734:down,748:down,770:a,800:a"),
         shots=[330, 450, 530, 590, 890], check=None),
    dict(name="equip_back", state="w3_world", end=520,
         env=dict(SEQ="30:x,80:down,94:down,120:a,150:a,250:a,320:a,400:b,460:b"),
         shots=[240, 310, 390, 450, 515], check=None),
]
# Magic's L and R tabs: with the "on whom" window, and back in the list (which
# clears the first 24 sprites)
CASES.append(dict(name="magic_whom", state="w3_world", end=510,
                  env=dict(SEQ="30:x,80:down,110:a,130:down,145:down,165:a,250:a,310:a,390:a,450:b"),
                  shots=[380, 500], check=None))
# Advance's own effects (ex/effect_u.asm), cast from the Dark Arts list: Dark
# Haze (the caster's sparks, eight pieces, all loaded first) and Deep Freeze
# (tiles that are loaded while it plays); afterwards the battle as before
_DARK = dict(_FIGHT, POKE="20:516=5b,20:ff62=ff,20:ff63=03,20:50a=e7,20:50b=03,20:50c=e7,20:50d=03")
CASES += [
    dict(name="dark_arts", state="w3_world", end=1090,
         env=dict(_DARK, SEQ=seq(_WALK, "640:a,720:right,760:a,820:a")),
         shots=[900, 980, 1085], check=None),
    dict(name="dark_arts_load", state="w3_world", end=1130,
         env=dict(_DARK, SEQ=seq(_WALK, "640:a,720:down,760:a,820:a")),
         shots=[960, 1040, 1125], check=None),
]
# Silence: Advance's round seal, where the SNES has a kanji (builds until 50 too)
CASES.append(dict(name="silence", state="w3_world", end=1045, check=None, shots=[956, 1040],
                  env=dict(_FIGHT, POKE="20:516=37,20:53d=66,20:950=ff,20:951=ff,20:952=ff",
                           SEQ=seq(_WALK, "640:a,720:down,760:a,820:a"))))
# on six: three seals at most, each whole (until build 54 a piece of a fourth)
CASES.append(dict(name="silence_group", state="w3_world", end=1175, check=None, shots=[1116, 1132, 1148, 1164],
                  env=dict(_FIGHT, FIELD="5:p:16a9=ff", FORCEBATTLE="20:12:@FieldLoop:@_c0bde6",
                           POKE="20:516=37,20:53d=66,20:950=ff,20:951=ff,20:952=ff",
                           SEQ="640:a,720:down,760:a,800:left,812:left,824:left,836:left,848:left,860:left,890:a")))
# Advance's effects for its commands ($FC $0B in the queue): the clock, the
# cannon and its shot, the blade, Combine with two kinds of ammo; Predict
# and Finisher act after their delay (the others attack meanwhile: Wait mode
# stops the time in their menus)
def _command(name, cmd, keys, shots, items=""):
    return dict(name=name, state="w3_world", end=max(shots) + 5, check=None, shots=shots,
                env=dict(_FIGHT, POKE=f"20:516={cmd}" + items, SEQ=seq(_WALK, keys)))


CASES += [
    _command("adv_condemn", "5d", "640:a,720:a,800:a", [930, 1000]),
    _command("adv_open_fire", "5f", "640:a,720:a", [800, 850, 880]),
    _command("adv_bladeblitz", "61", "640:a,720:a", [776, 782]),
    _command("adv_combine", "60", "640:a,720:a,790:right,820:a,900:a", [1000, 1170],
             ",20:640=79,20:641=fc,20:740=63,20:741=63"),
    _command("adv_combine_blitz", "60", "640:a,720:a,790:right,820:a,900:a", [1080, 1100, 1225],
             ",20:640=7b,20:641=f3,20:740=63,20:741=63"),
    # (enemies that last: Predict's second turn comes late, whatever the luck)
    _command("adv_predict", "5e", ",".join(["640:a,720:a,800:a"] + [f"{f}:a" for f in range(900, 3420, 14)]),
             [3420, 3570, 3630, 3870],
             "".join(f",{f}:{0x2200 + 0x80 * m + o:x}={v}" for f in (500, 1400) for m in range(2)
                     for o, v in ((0x2d, "ff"), (0x2f, "ff"), (6, "ff"), (7, "1f")))),
    _command("adv_finisher", "62", ",".join(["640:a,720:a"] + [f"{f}:a" for f in range(904, 3400, 14)]),
             [2712, 2736, 2744, 2800], ",20:ff49=50"),        # (Gladiator level 5)
]
# a prediction comes true (its countdown set to 2, its kind by hand): the
# lights, the comets (their own colours), the rocks (an effect with no picture
# before them), the judgment and what heals after it, the bird and the rings
CASES += [dict(name=f"adv_future_{k}", state="w3_world", end=max(sh) + 5, check=None, shots=sh,
               env=dict(_FIGHT, POKE=f"640:ffa3=02,640:ffa4=00,640:ffab=0{k}", SEQ=seq(_WALK)))
          for k, sh in ((0, [740, 770]), (3, [740, 800]), (4, [700, 850]), (5, [740, 830]), (9, [725, 860]))]
# build 53. Advance's ten new weapons ($6f-$78) in the party's hands, everyone
# attacks: their pictures, colours and hits (their records were empty: nothing
# was seen or heard)
def _weapons(name, ids, shots):
    poke = []
    for k, w in enumerate(ids):
        c, m = 0x500 + 0x50 * k, 0x2200 + 0x80 * k
        poke += [f"10:{c + 0x11 + i:x}={v:x}" for i, v in enumerate((0, 0, w, 0))]
        poke += [f"10:{c + 0x16 + i:x}=05" for i in range(4)]
        poke += [f"{f}:{m + o:x}={v}" for f, o, v in ((300, 6, "ff"), (300, 7, "7f"), (299, 8, "ff"), (299, 9, "7f"))]
    return dict(name=name, state="w3_world", end=max(shots) + 5, check=None, shots=shots,
                env=dict(FIELD="5:p:16a9=ff", GOD="1", STEP="0", FORCEBATTLE="20:1:@FieldLoop:@_c0bde6",
                         POKE=",".join(poke), SEQ=",".join(f"{f}:a" for f in range(330, 1060, 20))))


CASES += [_weapons("adv_weapons_1", (0x6F, 0x70, 0x71, 0x72), [540, 704, 880, 1068]),
          _weapons("adv_weapons_2", (0x73, 0x74, 0x75, 0x76), [452, 640, 868, 1048]),
          _weapons("adv_weapons_3", (0x77, 0x78, 0x02, 0x15), [456, 688])]
# menu_main: just the main menu (the A on Item is a second picture)
# the menus, looked at one by one (build 56): Config's values and its hand on each
# row (Battle Speed lit two numbers; Right did nothing on "Wait"; the hand stood at
# the options: beside nothing on Bestiary), all of a description's text, blue
# magic's full names, the save prompt's windows, the shortcut settings, a shop's
# text in its narrower window, a blue mage's list in battle
CASES += [
    dict(name="config_values", state="w3_world", end=620, check=None, shots=[250, 300, 350, 500, 610],
         env=dict(SEQ=seq(CONFIG, "230:right,270:down,284:right,310:down,324:right,360:down,380:down,400:down,"
                          "420:down,440:down,470:right,520:down,540:down"))),
    dict(name="job_text", state="w3_world", end=560, check=None, shots=[330, 440, 550],
         env=dict(SEQ=seq("30:x,80:up,94:up,110:a,140:a", [f"{240 + 16 * i}:right" for i in range(5)],
                          "340:right,356:right,372:right,388:right,450:right,466:right,482:right,498:right"))),
    dict(name="magic_blue", state="w3_world", end=520, check=None, shots=[250, 420, 510],
         env=dict(SEQ=seq("30:x,80:down,110:a,140:a", [f"{260 + 14 * i}:down" for i in range(5)], "340:a,440:b,460:down,480:a"))),
    dict(name="save_prompt", state="w3_world", end=420, check=None, shots=[410],
         env=dict(SEQ=seq("30:x", [f"{80 + 14 * i}:down" for i in range(6)], "180:a,300:a"))),
    dict(name="shortcut", state="w3_world", end=460, check=None, shots=[450],
         env=dict(SEQ=seq(CONFIG, "230:down,250:down,270:down,290:right,320:a"))),
    dict(name="ability_text", state="w3_world", end=480, check=None, shots=[380, 470],
         env=dict(SEQ="30:x,80:up,110:a,140:a,260:a,290:down,304:down,318:down,400:b,420:down")),
    # (the ammo shop's list with a lance, a lamp and the Medal of Smiting)
    dict(name="shop_text", state="w3_world", end=790, check=None, shots=[470, 620, 780],
         env=dict(FIELD=_GIL + "w:266:30:34;@120;e:2094", PRGPOKE="112f1f=1aef7c",
                  SEQ="300:a,360:a,480:b,510:down,540:a,630:b,660:down,690:a")),
    dict(name="battle_blue", state="w3_world", end=835, check=None, shots=[730, 830],
         env=dict(_FIGHT, POKE="20:516=4d," + ",".join(f"20:{a:x}=ff" for a in range(0x950, 0x970)),
                  SEQ=seq(_WALK, "640:a,740:down,755:down,770:down,785:down"))),
]
CASES = [c for c in CASES if c["name"] != "menu_main"] + [
    dict(name="menu_main", state="w3_world", end=200, env=dict(SEQ="30:x"),
         shots=[150], check=None)]


# save in slot 4 from the menu, then boot with that battery file and load it:
# $0500-$0AFF must come back (play time aside). Run one after the other,
# after the others: every run writes the emulator's shared battery file.
SAVE_CASES = [
    dict(name="save", state="w3_world", end=700,
         env=dict(FIELD="10:p:947=40;p:948=e2;p:949=01",   # gil 123456: the marker
                  SEQ=seq("30:x", [f"{80 + 14 * i}:down" for i in range(6)], "180:a",
                          "260:a", "330:a", A44(420, 650)),
                  DUMP="500:600"),
         shots=[250, 400, 700], check=None),
    # (from power-on: a button at 160 ends Advance's opening)
    dict(name="load", state=None, end=1880,
         env=dict(SEQ="160:a,880:start,920:a,1170:a,1300:a", DUMP="500:600"),
         shots=[1880], check="load"),
    # from the title: Extra, the Bestiary's file, back to Extra
    exit_case("exit_extra", "160:a,740:start,800:down,870:a,1040:a,1140:a", 1280, None),
    # New Game: the castle scene keeps time with its song
    dict(name="prologue", state=None, end=6930,
         env=dict(SRM="none", SEQ="160:a,880:start,940:a",
                  TRACE="song=@EventCmd_b4,sfx=@EventCmd_b5", MEM="spcRam", WATCH="b9"),
         shots=[], check="prologue"),
    # Advance's opening to its end: a picture of each scene, the title after it,
    # its work ram empty again
    dict(name="intro", state=None, end=7100,
         env=dict(SRM="none", DUMP="2000:a10,1000:40"),
         shots=[270, 500, 1500, 1900, 2294, 2350, 2700, 3000, 3434, 3494, 3600, 4000, 4500, 4800, 5180, 5400, 5920, 6300, 7100],
         check="intro"),
    # the title, its menu; left alone, the staff roll
    dict(name="title", state=None, end=2600,
         env=dict(SRM="none", SEQ="160:a", MEM="spcRam", WATCH="ec"), shots=[900, 2600], check="title"),
    dict(name="title_menu", state=None, end=700,
         env=dict(SRM="none", SEQ="160:a,420:a"), shots=[480, 700], check=None),
]


# the pictures of the cases that walk into a fight were made when that step gave
# battle $19f (build 44 and before); they keep it, world_encounter_* look at the
# choice itself
for _c in CASES:
    if _c["env"].get("FIELD") == _FIGHT["FIELD"] and _c["shots"]:
        _c["env"] = dict(_c["env"], POKE=",".join(filter(None, [_c["env"].get("POKE"), "58:4f0=9f,58:4f1=01"])))

# --- running ---------------------------------------------------------------

def run_case(rom, states, out, c):
    d = os.path.join(out, c["name"])
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        os.remove(os.path.join(d, f))
    env = dict(os.environ)
    env.update({k: v for k, v in c["env"].items() if v})
    if "@" in env.get("TRACE", "") + env.get("FORCEBATTLE", ""):
        import re
        dbg = os.path.splitext(rom)[0] + ".dbg"
        def addr(m):
            for line in open(dbg):
                if f'name="{m.group(1)}"' in line and "val=0x" in line and "type=imp" not in line:
                    return re.search(r"val=0x([0-9A-F]+)", line).group(1)
            raise SystemExit(f"no symbol {m.group(1)}")
        for v in ("TRACE", "FORCEBATTLE"):
            if v in env:
                env[v] = re.sub(r"@(\w+)", addr, env[v])
    env.update(OUT=d, END=str(c["end"]))
    if c["state"]:
        env["LOAD"] = os.path.join(states, c["state"] + ".mss")
    if c["shots"]:
        env["SHOTS"] = ",".join(str(s) for s in c["shots"])
    subprocess.run([STORY, rom, "600"], env=env, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL, timeout=900)
    return c["name"]


def dumps(d):
    out = {}
    p = os.path.join(d, "log.txt")
    if os.path.exists(p):
        for line in open(p):
            if line.startswith("dump "):
                a, v = line[5:].split(":", 1)
                out[int(a, 16)] = bytes(int(x, 16) for x in v.split())
    return out


def check_battle(out, c):
    fails = []
    d, dc = os.path.join(out, c["name"]), os.path.join(out, c["control"])
    try:
        a = open(os.path.join(d, "after.vram"), "rb").read()
        b = open(os.path.join(dc, "ctrl.vram"), "rb").read()
    except OSError:
        return ["no VRAM snapshot (the run did not reach the end)"]
    mode7 = any(l.strip() == "ppu.bgMode = 7" for l in open(os.path.join(dc, "ctrl.ppu")))
    if not mode7:       # (the world map streams its mode 7 map: VRAM differs by design)
        for lo, hi, what in ((0x0000, 0x9000, "map and window tiles"),
                             (0xB000, 0xE000, "party and NPC sprites")):
            n = sum(1 for i in range(lo, hi) if a[i] != b[i])
            if n:
                fails.append(f"after the battle, {what} (VRAM ${lo:04X}-${hi - 1:04X}) "
                             f"differ from the no-battle run in {n} bytes")
    if not mode7:
        return fails
    # the world map (mode 7): the screen equals the no-battle run's, except
    # pixels that also change between its own frames (the animated water);
    # normal maps have the VRAM check (their cloud layers drift with time)
    from PIL import Image, ImageChops
    import glob
    ctrls = [Image.open(f).convert("RGB") for f in
             sorted(glob.glob(os.path.join(dc, "ctrl*_*.png")))]
    after = Image.open(glob.glob(os.path.join(d, "after_*.png"))[0]).convert("RGB")
    mask = Image.new("L", after.size, 0)
    for c1 in ctrls:
        for c2 in ctrls:
            mask = ImageChops.lighter(mask, ImageChops.difference(c1, c2).convert("L"))
    # against the control frame it matches best: the sand's colour cycle
    # (colours 81-85) may be in another phase at the snapshot
    bad = min(sum(1 for p, m in zip(ImageChops.difference(c1, after).convert("L").tobytes(),
                                    mask.tobytes()) if p and not m) for c1 in ctrls)
    if bad > 64:        # (a few pixels: the party's step pose)
        fails.append(f"after the battle, {bad} pixels of the screen differ from the "
                     f"no-battle run outside its animated parts")
    da, db = dumps(d).get(0x9C0), dumps(dc).get(0x9C0)
    if da and db and da[1:7] != db[1:7]:
        fails.append(f"settings $09C1-$09C6 changed by the battle: {db[1:7].hex()} -> {da[1:7].hex()}")
    return fails


def watched(out, c):
    import re
    try:
        t = open(os.path.join(out, c["name"], "log.txt")).read()
    except OSError:
        return []
    return [(int(f), int(a, 16), int(v, 16))
            for f, a, v in re.findall(r"^f(\d+) 00([0-9A-F]{4})=([0-9A-F]+)", t, re.M)]


def check_speed(out, c):
    """Frames per tick of the turn timers: 2.54 (3.29 when the gradient's
    hdma pushed the battle loop into another frame, build 79252195)."""
    last, gaps = {}, []
    for f, a, v in watched(out, c):
        if f > 250:
            if a in last and v == last[a][1] - 1 and f - last[a][0] < 10:
                gaps.append(f - last[a][0])
            last[a] = (f, v)
    if len(gaps) < 40:
        return [f"only {len(gaps)} ticks of the turn timers seen"]
    mean = sum(gaps) / len(gaps)
    return [f"the battle's clock ticks every {mean:.2f} frames (2.7 at most)"] if mean > 2.7 else []


WORLD3_BATTLES = (0x163, 0x164, 0x165)     # the desert there


def check_encounter(out, c):
    """The battle is one the original has for this spot (World 3, 226,40)."""
    v = {}
    for _, a, x in watched(out, c):
        v[a] = x
    n = v.get(0x4F0, 0) | v.get(0x4F1, 0) << 8
    return [] if n in WORLD3_BATTLES else [f"battle ${n:x} does not belong to this spot"]


def check_airship(out, c):
    """Every step of a long flight takes 2 frames, as in the original."""
    t = [f for f, a, _ in watched(out, c) if f > 205]
    gaps = [b - a for a, b in zip(t, t[1:])]
    slow = sum(1 for g in gaps if g > 2)
    if len(gaps) < 500:
        return [f"only {len(gaps)} steps flown"]
    return [f"{slow} of {len(gaps)} steps of the airship took more than 2 frames"] if slow else []


def check_intro(out, c):
    d = dumps(os.path.join(out, c["name"]))
    n = [sum(1 for v in d.get(a, b"\1") if v) for a in (0x2000, 0x1000)]
    return [f"the opening left {n[0]} + {n[1]} bytes in its work ram"] if any(n) else []


def check_letters(out, c):
    """Every block of letters has gone to vram by line 252 (258 in build 45,
    where the map's tiles, 5 lines more, could come before it; 261 is the last)."""
    import re
    t = open(os.path.join(out, c["name"], "log.txt")).read()
    n = [int(v) for v in re.findall(r" sent .* line=(\d+)", t)]
    if len(n) < 20:
        return [f"only {len(n)} blocks of letters seen"]
    late = [v for v in n if not 225 <= v <= 252]
    return [f"{len(late)} blocks of letters sent late, line {max(late)}"] if late else []


def check_faces(out, c):
    """Whenever a portrait is taken off (Hide), the finished sprite copy with it
    is no longer the one the nmi sends (F_SHADOW, $a55a while it is)."""
    import re
    t = open(os.path.join(out, c["name"], "log.txt")).read()
    n = re.findall(r" hide .* mem (\w\w) (\w\w)", t)
    if len(n) < 5:
        return [f"only {len(n)} portraits taken off"]
    bad = n.count(("5A", "A5"))
    return [f"{bad} of {len(n)} portraits still sent while their palette goes"] if bad else []


def check_fade(out, c):
    """No pixel gets brighter than on the screen being left before the picture
    is black (Config's help drew itself over it for two frames, 87C8C1F2)."""
    import glob
    from PIL import Image, ImageChops
    fr = sorted(glob.glob(os.path.join(out, c["name"], "s_*.png")))
    if not fr:
        return ["no screenshots"]
    first = Image.open(fr[0]).convert("RGB")
    if first.getbbox() is None:
        return ["the screen to leave was not shown"]
    for f in fr[1:]:
        im = Image.open(f).convert("RGB")
        if im.getbbox() is None:
            return []
        box = ImageChops.subtract(im, first).point(lambda v: 255 if v > 16 else 0).getbbox()
        if box:
            return [f"{os.path.basename(f)}: something is drawn while the screen fades out, "
                    f"x {box[0]}-{box[2] - 1}, y {box[1]}-{box[3] - 1}"]
    return ["the screen did not fade out"]


def check_open(out, c):
    """While the picture fades in, every white dot is one of the screen's own:
    white (or nearly) on the last picture too (until build 57 the Config
    screen's text was there first on Achievements, for 11 frames)."""
    import glob
    from PIL import Image, ImageChops
    fr = sorted(glob.glob(os.path.join(out, c["name"], "s_*.png")))
    if not fr:
        return ["no screenshots"]
    def white(f):                       # a dot's darkest channel: blue is none
        r, g, b = Image.open(f).convert("RGB").split()
        return ImageChops.darker(ImageChops.darker(r, g), b)
    last = white(fr[-1])
    if last.getextrema()[1] < 200:
        return ["the screen was not shown"]
    dark = last.point(lambda v: 255 if v < 100 else 0)
    black = [i for i, f in enumerate(fr) if Image.open(f).convert("RGB").getbbox() is None]
    if not black:
        return ["the screen before did not fade out"]
    for f in fr[black[-1] + 1:]:
        im = white(f)
        top = im.getextrema()[1]
        if not top:
            continue
        box = ImageChops.multiply(im.point(lambda v: 255 if v > top * 3 / 4 else 0), dark).getbbox()
        if box:
            return [f"{os.path.basename(f)}: another screen's text while this one fades in, "
                    f"x {box[0]}-{box[2] - 1}, y {box[1]}-{box[3] - 1}"]
    return []


def check_prologue(out, c):
    """The wind drake takes off 5506 frames after the Opening Theme's first
    notes (5588 after its command: how long the instruments take to load depends
    on the songs before it), as in the original (6715 in 6F0F1D02: the English pages' pauses were too long,
    and the whole prologue up to the meteor late by as much)."""
    import re
    t = {}
    for l in open(os.path.join(out, c["name"], "log.txt")):
        m = re.match(r"f(\d+) (song|sfx) ", l)
        if m:
            t.setdefault(m.group(2), []).append(int(m.group(1)))
    if len(t.get("sfx", [])) < 2 or not t.get("song"):
        return [f"the wind drake did not take off by frame {c['end']}"]
    # $b9 of the sound chip: the channels playing. After New Game (940) the
    # load screen's song started for two seconds and was cut (build 30). The
    # title's own (build 42) ends first
    ended = False
    for l in open(os.path.join(out, c["name"], "log.txt")):
        m = re.match(r"f(\d+) 0000B9=([0-9A-F]+)", l)
        if m and 950 < int(m.group(1)) < t["song"][0] - 1:
            if not int(m.group(2), 16):
                ended = True
            elif ended:
                return [f"a song starts at frame {m.group(1)}, before the opening's"]
    if not ended:
        return ["the title's song does not end before the opening's"]
    quiet, first = False, None
    for l in open(os.path.join(out, c["name"], "log.txt")):
        m = re.match(r"f(\d+) 0000B9=([0-9A-F]+)", l)
        if m and first is None and int(m.group(1)) > t["song"][0]:
            if not int(m.group(2), 16):
                quiet = True
            elif quiet:
                first = int(m.group(1))
    if first is None:
        return ["the opening's song does not start"]
    n = t["sfx"][1] - first
    return [] if abs(n - 5506) <= 4 else [f"the take-off is {n} frames after the song's first notes, not 5506"]


def check_title(out, c):
    """The title plays The Prelude (song 8, as Advance's; it was silent until
    build 41), its staff roll the main theme (song 0)."""
    import re
    ids = []
    for l in open(os.path.join(out, c["name"], "log.txt")):
        m = re.match(r"f(\d+) 0*%s=([0-9A-F]+)" % c["env"]["WATCH"].upper(), l)
        if m:
            ids.append((int(m.group(1)), int(m.group(2), 16)))
    at = lambda f: ([v for g, v in ids if g <= f] or [None])[-1]  # noqa: E731
    return [f"song {at(f)} at frame {f}, not {n}" for f, n in ((900, 8), (c["end"], 0)) if at(f) != n]


def check_late_hdma(out, c):
    """On a frame whose nmi comes when the picture has begun, the menu leaves the
    gradient's hdma channel (bit 1) off: it would run with the map's settings
    (Snes9x: a red border; Mesen shows nothing, so the cause is checked)."""
    late, on = set(), set()
    for line in open(os.path.join(out, c["name"], "log.txt")):
        m = re.match(r"f(\d+) g .*line=(\d+)", line)
        if m and int(m[2]) < 225:
            late.add(int(m[1]))
        m = re.match(r"f(\d+) write \w*420C=(\w+)", line)
        if m and int(m[2], 16) & 2:
            on.add(int(m[1]))
    if not late or not on:
        return [f"nothing seen (late {len(late)}, on {len(on)})"]
    return [f"frame {f}: channel 1 on, too late" for f in sorted(late & on)]


def check_caught(out, c):
    """Who caught one of Advance's new monsters (their bytes $d6-$ee) has its
    full number beside it, who caught another has none."""
    ram = dumps(os.path.join(out, c["name"])).get(0x500)
    if not ram:
        return ["no dump"]
    got, bad = 0, []
    for k in range(4):
        b = ram[80 * k:80 * k + 80]
        word = b[0x46] | b[0x47] << 8
        if b[0x15] == 0xEB:
            got += 1
            if word != 277:
                bad.append(f"slot {k}: Behemoth's byte, number {word}")
        elif b[0x15] == 0xFF and word:
            bad.append(f"slot {k}: nobody caught, number {word}")
    return bad or ([] if got else ["no Behemoth caught"])


def check_shop(out, c):
    """What was bought or sold, and the gil after it (100000 before)."""
    ram = dumps(os.path.join(out, c["name"])).get(0x640)
    if not ram:
        return ["no dump"]
    have = {ram[k]: ram[0x100 + k] for k in range(256) if ram[k]}
    gil = int.from_bytes(ram[0x307:0x30A], "little")
    want = ({0x79: 1}, 99800) if c["name"] == "ammo_shop" else ({0x6F: 1, 0x7C: 2}, 100005)
    bad = [f"item {i:02x}: {have.get(i, 0)}, not {n}" for i, n in want[0].items() if have.get(i, 0) != n]
    return bad + ([f"gil {gil}, not {want[1]}"] if gil != want[1] else [])


def check_adv_gear(out, c):
    """Elements and statuses of $D3, $D5, $D7 and $D9; which commands are grey."""
    d = dumps(os.path.join(out, c["name"]))
    ch, cmd = d.get(0x2090), d.get(0x375C)
    if not ch or not cmd:
        return ["no dump"]
    bad = []
    if ch[0x22] != 0xFF:                                  # EImmune: the shield
        bad.append(f"immune to elements {ch[0x22]:02x}, not ff")
    if ch[0x23] != 0xFF:                                  # EHalf
        bad.append(f"halves elements {ch[0x23]:02x}, not ff")
    if ch[0x62] & 1 or not ch[0x63] & 8:                  # $D7: HP leak, regen for the undead only
        bad.append(f"always statuses {ch[0x62]:02x} {ch[0x63]:02x}, not HP leak alone")
    if cmd[:4] != bytes([0x05, 0x57, 0x5D, 0x5F]):
        return bad + [f"commands {cmd[:4].hex(' ')}"]
    grey = [bool(x & 0x80) for x in cmd[16:20]]
    if grey != [False, True, False, False]:
        bad.append(f"grey commands while muted {grey}, not the Dark Arts alone")
    return bad


def check_nosave(out, c):
    """The main menu's tilemap: Save's cells in the grey palette, Achievements'
    in the white one (its first three were grey too in builds 30 and 31)."""
    d = dumps(os.path.join(out, c["name"]))
    ach, save = d.get(0x6360), d.get(0x63A0)
    if not ach or not save:
        return ["no dump of the menu's tilemap"]
    fails = []
    if any(b & 0x1C for b in ach[17:31:2]):
        fails.append("Achievements is partly grey: " + ach[16:30].hex())
    if any(b & 0x1C != 4 for b in save[17:23:2]):
        fails.append("Save is not grey: " + save[16:22].hex())
    return fails


def check_load(out, c):
    a = dumps(os.path.join(out, "save")).get(0x500)
    b = dumps(os.path.join(out, "load")).get(0x500)
    if not a or not b:
        return ["no RAM dump of the save or the load run"]
    diff = [0x500 + i for i in range(len(a)) if a[i] != b[i]
            and not 0x94A <= 0x500 + i <= 0x94E          # play time
            and 0x500 + i != 0xAF9]                       # random seed
    fails = [f"after loading, {len(diff)} bytes of $0500-$0AFF differ from the "
             f"saved game: " + " ".join(f"${x:04X}" for x in diff[:16])] if diff else []
    if b[0x447:0x44A] != bytes([0x40, 0xe2, 0x01]):
        fails.append(f"the loaded gil is not the marker 123456 (the save did not happen): "
                     f"{b[0x447:0x44A].hex()}")
    return fails


def check_timing(out, c):
    """The battle's top black band is 7 lines on every frame (it grew to 9
    when the battle nmi ran past vblank), and the key-wait loop runs on
    (nearly) every frame of a wait (it skipped one in five: lost presses)."""
    import glob
    import re
    from PIL import Image
    d = os.path.join(out, c["name"])
    fails, bands = [], []
    for f in sorted(glob.glob(os.path.join(d, "s_*.png"))):
        im = Image.open(f).convert("RGB")
        w, h = im.size
        n = 0
        for y in range(h):
            if any(im.getpixel((x, y)) != (0, 0, 0) for x in range(0, w, 2)):
                break
            n += 1
        bands.append(n)
    if not bands:
        return ["no battle screenshots"]
    if set(bands) != {7}:
        fails.append(f"top black band not 7 lines on every frame: "
                     f"{dict((b, bands.count(b)) for b in sorted(set(bands)))}")
    fr = sorted(set(int(m.group(1)) for m in (re.match(r"f(\d+) k ", l)
                    for l in open(os.path.join(d, "log.txt"))) if m))
    waits = skipped = 0
    for a, b in zip(fr, fr[1:]):
        if b - a <= 3:
            waits += b - a
            skipped += b - a - 1
    if not waits:
        fails.append("the key-wait loop never ran")
    elif skipped / waits > 0.05:
        fails.append(f"the key-wait loop skipped {skipped} of {waits} frames "
                     f"({100 * skipped / waits:.1f}%: key presses are lost)")
    return fails


def check_opening(out, c):
    dm = dumps(os.path.join(out, c["name"]))
    fails = []
    if dm.get(0x990, b"")[:5] != bytes.fromhex("d46266617f"):
        fails.append(f"Bartz's name is not \"Bartz\": {dm.get(0x990, b'').hex()}")
    if dm.get(0x550, b"\0")[0] != 0x09:
        fails.append("Lenna is not in slot 2")
    return fails


def same_png(p, q):
    from PIL import Image, ImageChops
    a, b = Image.open(p).convert("RGB"), Image.open(q).convert("RGB")
    if a.size != b.size:
        return False, None
    bbox = ImageChops.difference(a, b).getbbox()
    return bbox is None, (a, b)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("rom")
    ap.add_argument("out")
    ap.add_argument("--states")
    ap.add_argument("--bless", action="store_true")
    ap.add_argument("--cases")
    ap.add_argument("--baseline", default=os.path.expanduser("~/ff5-regress/baseline"))
    ap.add_argument("-j", type=int, default=4)
    a = ap.parse_args()
    rom, out = os.path.abspath(a.rom), os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)
    states = a.states or os.path.join(out, "states")
    if not a.states:
        subprocess.run([os.path.join(HERE, "story_states.sh"), rom, states], check=True)
    want = set(a.cases.split(",")) if a.cases else None
    cases = [c for c in CASES if want is None or c["name"] in want
             or c["name"].removesuffix("_ctrl") in want]
    with ThreadPoolExecutor(a.j) as ex:
        list(ex.map(lambda c: run_case(rom, states, out, c), cases))
    if want is None or "save" in want or "load" in want:
        sc = SAVE_CASES
        run_case(rom, states, out, sc[0])
        srm = os.path.join(os.environ.get("MESEN_HOME", os.path.expanduser("~/emu/home")),
                           "Saves", os.path.splitext(os.path.basename(rom))[0] + ".srm")
        shutil.copy(srm, os.path.join(out, "save", "saved.srm"))
        sc[1]["env"]["SRM"] = os.path.join(out, "save", "saved.srm")
        run_case(rom, states, out, sc[1])
        sc[2]["env"]["SRM"] = sc[1]["env"]["SRM"]
        run_case(rom, states, out, sc[2])
        cases = cases + sc[:3]
    alone = [c for c in SAVE_CASES[3:] if want is None or c["name"] in want]     # (from power-on, without a save)
    with ThreadPoolExecutor(a.j) as ex:
        list(ex.map(lambda c: run_case(rom, states, out, c), alone))
    cases = cases + alone
    lines, bad = [], 0
    from PIL import Image
    for c in cases:
        if c["name"].endswith("_ctrl"):
            continue
        d = os.path.join(out, c["name"])
        fails = []
        if c["check"] == "battle":
            fails += check_battle(out, c)
        elif c["check"] == "opening":
            fails += check_opening(out, c)
        elif c["check"] == "load":
            fails += check_load(out, c)
        elif c["check"] == "timing":
            fails += check_timing(out, c)
        elif c["check"] == "speed":
            fails += check_speed(out, c)
        elif c["check"] == "open":
            fails += check_open(out, c)
        elif c["check"] == "prologue":
            fails += check_prologue(out, c)
        elif c["check"] == "title":
            fails += check_title(out, c)
        elif c["check"] == "nosave":
            fails += check_nosave(out, c)
        elif c["check"] == "late_hdma":
            fails += check_late_hdma(out, c)
        elif c["check"] == "caught":
            fails += check_caught(out, c)
        elif c["check"] == "shop":
            fails += check_shop(out, c)
        elif c["check"] == "intro":
            fails += check_intro(out, c)
        elif c["check"] == "faces":
            fails += check_faces(out, c)
        elif c["check"] == "letters":
            fails += check_letters(out, c)
        elif c["check"] == "fade":
            fails += check_fade(out, c)
        elif c["check"] == "adv_gear":
            fails += check_adv_gear(out, c)
        elif c["check"] == "encounter":
            fails += check_encounter(out, c)
        elif c["check"] == "airship":
            fails += check_airship(out, c)
        for s in c["shots"]:
            p = os.path.join(d, f"s_{s:05d}.png")
            q = os.path.join(a.baseline, c["name"], f"s_{s:05d}.png")
            if not os.path.exists(p):
                fails.append(f"no screenshot at frame {s}")
            elif a.bless:
                os.makedirs(os.path.dirname(q), exist_ok=True)
                shutil.copy(p, q)
            elif not os.path.exists(q):
                fails.append(f"frame {s}: no baseline (run with --bless after checking it)")
            else:
                ok, ims = same_png(p, q)
                if not ok:
                    fails.append(f"frame {s}: differs from the baseline (diff_{c['name']}_{s}.png)")
                    if ims:
                        w, h = ims[0].size
                        sheet = Image.new("RGB", (w * 2, h))
                        sheet.paste(ims[1], (0, 0))
                        sheet.paste(ims[0], (w, 0))
                        sheet.save(os.path.join(out, f"diff_{c['name']}_{s}.png"))
        if fails:
            bad += 1
            lines.append(f"FAIL {c['name']}")
            lines += [f"     {f}" for f in fails]
        else:
            lines.append(f"ok   {c['name']}")
    report = "\n".join(lines) + f"\n{len([c for c in cases if not c['name'].endswith('_ctrl')]) - bad} passed, {bad} failed\n"
    open(os.path.join(out, "report.txt"), "w").write(report)
    sys.stdout.write(report)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
