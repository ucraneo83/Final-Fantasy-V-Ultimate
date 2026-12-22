#!/usr/bin/env python3
"""Vehicles: the same steps in the original Japanese game and in Ultimate.

Each case starts on the World 3 map (the save of test/story_states.sh), puts
a vehicle under the party (the table at $0ADD, 4 bytes each: map << 5 | type
<< 2 | direction, height / hidden, x, y), presses the same buttons in both
games and compares every change of the map, position and vehicle table, in
order (the frames may differ), and the pictures at the given frames.

Usage: test/vehicles.py <ult rom> <ult w3_world.mss> <jp rom> <jp w3_world.mss> <out> [case ...]
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WATCH = "ad6,ad8,ad9,adc," + ",".join("%x" % a for a in range(0xadd, 0xaf5))


def seq(*steps):
    """(frame, button, frames held) -> SEQ with HOLD=4 presses back to back"""
    out = []
    for f, b, n in steps:
        out += [f"{k}:{b}" for k in range(f, f + max(n, 1), 4)]
    return ",".join(out)


CASES = {
    "chocobo": dict(field="10:p:add=44;p:ade=0;p:adf=e2;p:ae0=27",
                    steps=[(40, "a", 4), (120, "down", 48), (200, "right", 48), (280, "a", 4),
                           (360, "left", 16), (420, "right", 16), (480, "a", 4), (540, "up", 40)],
                    end=640, shots=[100, 180, 330, 400, 630]),
    "blackchoco": dict(field="10:p:ae1=48;p:ae2=0;p:ae3=e2;p:ae4=27",
                       steps=[(40, "a", 4), (200, "down", 60), (320, "a", 4), (420, "left", 40),
                              (520, "up", 60), (640, "a", 4), (760, "right", 30), (840, "a", 4),
                              (940, "right", 30), (1040, "a", 4)],
                       end=1200, shots=[180, 300, 400, 620, 750, 1190]),
    "hiryuu": dict(field="10:p:ae5=4c;p:ae6=0;p:ae7=e2;p:ae8=27",
                   steps=[(40, "a", 4), (200, "down", 60), (340, "a", 4), (480, "left", 16),
                          (540, "right", 16), (600, "a", 4), (760, "left", 90)],
                   end=960, shots=[180, 330, 470, 740, 950]),
    "submarine": dict(field="10:p:aea=80;w:1:27:114;p:ae9=30;p:aea=0;p:aeb=1b;p:aec=72",
                      steps=[(140, "a", 4), (260, "right", 60), (400, "left", 90), (560, "a", 4),
                             (900, "down", 60), (1040, "a", 4), (1400, "left", 60)],
                      end=1600, shots=[130, 250, 540, 700, 880, 1020, 1380, 1590]),
    "ship": dict(field="10:p:aee=80;w:0:205:202;p:aee=0",
                 steps=[(260, "left", 60), (400, "down", 60), (540, "right", 90), (720, "a", 4),
                        (800, "up", 60)],
                 end=1000, shots=[150, 250, 380, 520, 700, 990]),
    "airship": dict(field="10:p:af1=58;p:af2=0;p:af3=e2;p:af4=27",
                    steps=[(40, "a", 4), (200, "down", 60), (340, "a", 4), (520, "a", 4),
                           (700, "left", 120), (900, "a", 4), (1100, "up", 40)],
                    end=1300, shots=[100, 180, 330, 500, 680, 880, 1080, 1290]),
    "forest": dict(field="10:p:ae2=80;w:2:232:52;p:ae1=48;p:ae2=0;p:ae3=e8;p:ae4=34",
                   steps=[(140, "a", 4), (300, "right", 8), (400, "a", 4), (520, "down", 16),
                          (620, "up", 16), (720, "a", 4), (860, "left", 40)],
                   end=1000, shots=[130, 280, 390, 500, 600, 700, 850, 990]),
    # over the open sea of World 1: down to a ship, sail, up again, dive
    "sail": dict(field="10:p:aee=80;w:0:190:202;p:af1=18;p:af2=0;p:af3=be;p:af4=ca",
                 steps=[(140, "a", 4), (320, "left", 24), (420, "a", 4), (600, "left", 60),
                        (740, "up", 60), (860, "a", 4), (1060, "right", 40)],
                 end=1200, shots=[130, 300, 400, 590, 700, 850, 1050, 1190]),
    "dive": dict(field="10:f+1f9;f+1fa;p:aee=80;w:0:190:202;p:af1=18;p:af2=0;p:af3=be;p:af4=ca",
                 steps=[(140, "a", 4), (320, "a", 4), (400, "down", 8), (460, "a", 4),
                        (900, "down", 60), (1040, "a", 4), (1300, "a", 4), (1500, "a", 4),
                        (1700, "left", 40)],
                 end=1900, shots=[130, 300, 380, 450, 700, 880, 1030, 1280, 1480, 1690, 1890]),
    # from the ship, "down" at the arrows: the sea floor, and up again
    "under": dict(field="10:f+1f9;f+1fa;p:aee=80;w:0:190:202;p:af1=18;p:af2=0;p:af3=be;p:af4=ca",
                  steps=[(140, "a", 4), (320, "a", 4), (460, "down", 8), (520, "a", 4),
                         (900, "left", 40), (1040, "a", 4), (1200, "down", 8), (1300, "a", 4), (1700, "down", 40), (1900, "a", 4)],
                  end=2300, shots=[510, 700, 1280, 1450, 1690, 1890, 2100, 2290]),
}


def run(rom, state, out, c):
    os.makedirs(out, exist_ok=True)
    env = dict(os.environ, OUT=out, LOAD=state, END=str(c["end"]), FIELD=c["field"],
               SEQ=seq(*c["steps"]), HOLD="4", SHOTS=",".join(map(str, c["shots"])),
               WATCH=WATCH, STEP="0")
    subprocess.run([os.path.join(HERE, "story.sh"), rom, "300"], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    ev = []
    for l in open(os.path.join(out, "log.txt")):
        m = re.match(r"f(\d+) (000A[DEF][0-9A-F])=([0-9A-F]+)", l)
        if m:
            ev.append((int(m[1]), m[2][3:], m[3]))
    return ev


def main():
    ult, us, jp, js, out, *want = sys.argv[1:]
    from PIL import Image, ImageChops
    bad = 0
    for name, c in CASES.items():
        if want and name not in want:
            continue
        a = run(jp, os.path.abspath(js), os.path.join(out, name, "jp"), c)
        b = run(ult, os.path.abspath(us), os.path.join(out, name, "ult"), c)
        sa, sb = [e[1:] for e in a], [e[1:] for e in b]
        same = sa == sb
        k = next((i for i, (x, y) in enumerate(zip(sa, sb)) if x != y), min(len(sa), len(sb)))
        note = "" if same else f" first difference at change {k}: jp {a[k:k+3]} ult {b[k:k+3]}"
        late = max((abs(x[0] - y[0]) for x, y in zip(a, b)), default=0) if same else "-"
        pics = []
        sheet = Image.new("RGB", (256 * len(c["shots"]), 478))
        for i, f in enumerate(c["shots"]):
            p = [Image.open(os.path.join(out, name, g, "s_%05d.png" % f)).convert("RGB")
                 for g in ("jp", "ult")]
            for j in (0, 1):
                sheet.paste(p[j], (256 * i, 239 * j))
            d = ImageChops.difference(*p).convert("L").point(lambda v: 255 if v else 0)
            pics.append(d.histogram()[255])
        sheet.save(os.path.join(out, name + ".png"))
        bad += not same
        print(f"{'ok  ' if same else 'DIFF'} {name}: {len(a)}/{len(b)} changes, "
              f"frames apart {late}, pixels {pics}{note}", flush=True)
    sys.exit(bad > 0)


main()
