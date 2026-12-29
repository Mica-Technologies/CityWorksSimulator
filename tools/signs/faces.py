"""Makes the faces of the road signs: game/textures/signs.png, one picture with all of them, buttons.png with those at push
buttons, and game/data/signs.json, which says where in it each one is, how large the sign is and what outline its plate has. docs/signs.md has the how and why.

    python3 -m venv .tmp/signs/venv
    .tmp/signs/venv/bin/pip install -r tools/signs/requirements.txt         (Windows: .tmp\\signs\\venv\\Scripts\\pip)
    .tmp/signs/venv/bin/python tools/signs/faces.py                         makes them
    .tmp/signs/venv/bin/python tools/signs/faces.py --check                 says whether they are what this makes

Everything is a shape in inches until the very end: what comes out of the drawings, and the words that are set here with the
alphabets of the same administration.
"""
import json
import math
import os
import sys

import fitz
import numpy as np
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from PIL import Image

import shs

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
PICTURE = os.path.join(ROOT, 'game', 'textures', 'signs.png')
CLOSE = os.path.join(ROOT, 'game', 'textures', 'buttons.png')
TABLE = os.path.join(ROOT, 'game', 'data', 'signs.json')
PARKING = os.path.join(ROOT, 'tools', 'world', 'parking_shapes.json')

WIDE = 2048           # pixels across
PAD = 8               # round every cell, in the color of its edge: so much that three mipmaps down nothing runs together
FINE = 4              # drawn so many times larger, then averaged

# The colors of the sheeting in daylight. The drawings are in printer's approximations of them.
RED, INK, WHITE, GREEN, YELLOW, ORANGE, BLUE, LIME = (170, 22, 36), (20, 20, 20), (238, 238, 234), (0, 98, 66), (252, 196, 8), (238, 106, 16), (0, 66, 142), (190, 226, 22)
PRINTED = {(0.75, 0.19, 0.10): RED, (0.14, 0.12, 0.13): INK, (1, 1, 1): WHITE, (0, 0.43, 0.33): GREEN, (1, 0.82, 0.28): YELLOW, (0.97, 0.57, 0.12): ORANGE, (0, 0.36, 0.63): BLUE, (0.746, 0.843, 0.239): LIME}


def color(c):
    near = min(PRINTED, key=lambda k: sum((a - b) ** 2 for a, b in zip(k, c)))
    if sum((a - b) ** 2 for a, b in zip(near, c)) > 0.05:
        raise SystemExit(f'no sheeting has the color {c}')
    return PRINTED[near]


# ---------------------------------------------------------------- letters

class Alphabet:
    """One series of the Standard Alphabets, from the fonts that ship with the game."""

    def __init__(self, series):
        self.font = TTFont(os.path.join(ROOT, 'game', 'fonts', f'MicaOpenHighway-Series{series}.ttf'))
        self.map, self.glyphs, self.hmtx = self.font.getBestCmap(), self.font.getGlyphSet(), self.font['hmtx']
        self.cap = max(y for c in self.outline('H') for x, y in c)

    def outline(self, ch):
        pen = DecomposingRecordingPen(self.glyphs)
        self.glyphs[self.map[ord(ch)]].draw(pen)
        out = []
        for op, a in pen.value:
            if op == 'moveTo':
                out.append([a[0]])
            elif op == 'lineTo':
                out[-1].append(a[0])
            elif op == 'qCurveTo':
                p = out[-1][-1]
                pts = list(a)
                for i in range(len(pts) - 1):
                    c = pts[i]
                    e = pts[i + 1] if i == len(pts) - 2 else ((pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2)
                    for k in range(1, 6):
                        t = k / 5
                        out[-1].append(((1 - t) ** 2 * p[0] + 2 * t * (1 - t) * c[0] + t * t * e[0], (1 - t) ** 2 * p[1] + 2 * t * (1 - t) * c[1] + t * t * e[1]))
                    p = e
        return out

    def advance(self, ch):
        return self.hmtx[self.map[ord(ch)]][0] / self.cap

    def set(self, text, cap, space=1.0):
        """Contours of a line, capitals `cap` tall, from x = 0 with the tops of the capitals at y = 0; and how wide its ink is.
        `space` is what is left of the room between letters: the drawings close it up on many signs."""
        out, x, end = [], 0.0, None
        for ch in text:
            lines = [[(px / self.cap, py / self.cap) for px, py in c] for c in self.outline(ch)] if ch != ' ' else []
            if not lines:
                x += self.advance(ch)
                continue
            lo, hi = min(p[0] for c in lines for p in c), max(p[0] for c in lines for p in c)
            if end is not None:
                x = end + (x + lo - end) * space - lo
            out += [[((x + px) * cap, (1 - py) * cap) for px, py in c] for c in lines]
            end = x + hi
            x += self.advance(ch)
        left = min(p[0] for c in out for p in c)
        return [[(px - left, py) for px, py in c] for c in out], max(p[0] for c in out for p in c) - left


_abc = {}


def line(text, series, cap, middle, top, ink=INK, space=1.0):
    """One line of words as a shape, about `middle`."""
    if series not in _abc:
        _abc[series] = Alphabet(series)
    c, w = _abc[series].set(text, cap, space)
    return (ink, [[(x + middle - w / 2, y + top) for x, y in p] for p in c], False)


# ---------------------------------------------------------------- faces

class Face:
    """A sign face: `size` in inches, `shapes` of (color, contours, even-odd) from the back to the front, `edge` the outline."""

    def __init__(self, size, sheet, shapes, edge, fine=10.0, turn=0):
        self.size, self.sheet, self.shapes, self.edge, self.fine, self.turn = size, sheet, shapes, edge, fine, turn


def drawn(code, size, sheet=1, pick=None, fine=10.0, orange=False, flip=False, small=False, lime=False, change=None, edged=None):
    """A sign as the book has it. One that stands on its point is kept lying flat, which takes half the room."""
    s = shs.Sign(code, sheet, pick, small)
    diamond = code[0] == 'W' and code not in ('W10-1', 'W16-7P', 'W16-9P') or code == 'S4-5'
    if code[0] == 'S':
        # Behind the letters that name a measure these pages have a patch, which would show on another color.
        s.shapes = [q for q in s.shapes if not q[2].get('even_odd')]
    if change:
        s.shapes = change(s.shapes)
    a = math.radians(45) if diamond else 0.0
    turn = lambda p: (p[0] * math.cos(a) - p[1] * math.sin(a), p[0] * math.sin(a) + p[1] * math.cos(a))
    edge = [turn(p) for p in max(s.outline, key=lambda c: shs.area([c]))]
    x0, x1, y0, y1 = min(p[0] for p in edge), max(p[0] for p in edge), min(p[1] for p in edge), max(p[1] for p in edge)
    kx, ky = size[0] / (x1 - x0), size[1] / (y1 - y0)
    if abs(kx / ky - 1) > 0.02:
        raise SystemExit(f'{code}: {x1 - x0:.1f} by {y1 - y0:.1f} on the page is not {size[0]} by {size[1]} in')

    def put(c):
        out = [((x - x0) * kx, (y - y0) * ky) for x, y in map(turn, c)]
        # In the picture the point at the top of a diamond is its upper right corner, so its mirror image is about that diagonal.
        return [((size[0] - y, size[1] - x) if diamond else (size[0] - x, y)) for x, y in out] if flip else out
    shapes = []
    tone = lambda c: ORANGE if orange and color(c) == YELLOW else LIME if lime and color(c) == YELLOW else color(c)
    for c, lines, d in s.shapes:
        if lines is None:
            raise SystemExit(f'{code}: a line where a shape was expected')
        r = d['rect']
        # The hairline round the plate is there for the printer.
        if len(lines) == 2 and abs(r.width - s.rect.width) < 2 and abs(r.height - s.rect.height) < 2 and abs(shs.area(lines[:1]) - shs.area(lines[1:])) < 0.02 * shs.area(lines[:1]):
            continue
        # Nothing on a yellow or orange diamond is white: those are marks of the page.
        if not (diamond and code[0] == 'W' and color(c) == WHITE):
            shapes.append((tone(c), [put(q) for q in lines], bool(d.get('even_odd'))))
    return Face(size, edged or tone(s.sheet), shapes, put([(p[0], p[1]) for p in max(s.outline, key=lambda c: shs.area([c]))]), fine, 45 if diamond else 0)


def box(shape):
    p = [q for c in shape[1] for q in c]
    return min(x for x, y in p), min(y for x, y in p), max(x for x, y in p), max(y for x, y in p)


def without(f, test):
    """The same face less the shapes whose box fails: those with words that are set anew."""
    return Face(f.size, f.sheet, [s for s in f.shapes if not test(*box(s))], f.edge, f.fine, f.turn)


def speed(mph):
    # Ten inches of Series E, sixteen from the top.
    f = without(drawn('R2-1', (24, 30)), lambda a, b, c, d: b > 15 and d < 27)
    f.shapes.append(line(mph, 'E', 10, 12, 16))
    return f


def speed_large(mph):
    """The one for a street with more lanes, 30 by 36 in. Its table has other proportions than those of the drawing."""
    ring = (INK, [inset(30, 36, 0.5, 1.375), inset(30, 36, 1.25, 0.625)], True)
    words = [line('SPEED', 'E', 5, 15, 4.5), line('LIMIT', 'E', 5, 15, 12), line(mph, 'E', 12, 15, 19.5)]
    return Face((30, 36), WHITE, [ring, *words], rounded(30, 36, 1.875), 8)


def school_ahead(mph):
    """S4-5, whose small sign has the number of the zone it stands before. The page has 20."""
    def other(shapes):
        old = [q for q in shapes if q[1] and q[2]['rect'].y0 > 300 and q[2]['rect'].y1 < 387 and q[2]['rect'].width < 60 and color(q[0]) == INK]
        if len(old) != 2:
            raise SystemExit('S4-5: the number is not where it was')
        ink, lines, odd = line(mph, 'D', 79.3, sum(q[2]['rect'].x0 + q[2]['rect'].x1 for q in old) / 4, 304.4)
        return [q for q in shapes if q not in old] + [(old[0][0], lines, {'rect': old[0][2]['rect'], 'even_odd': odd})]
    return drawn('S4-5', (36, 36), fine=8, change=None if mph == '20' else other)


def other_size(size, margin, border, radius, sheet, words, fine=8):
    """The size of a sign that its page does not draw, with the numbers of its table: words as (text, series, capitals, top, spacing)."""
    ring = (INK, [inset(*size, margin, radius - margin), inset(*size, margin + border, max(radius - margin - border, 0.5))], True)
    return Face(size, sheet, [ring, *(line(t, s, cap, size[0] / 2, top, space=space) for t, s, cap, top, space in words)], rounded(*size, radius), fine)


def bus_lane():
    """R3-11g for a lane that is the buses' at all hours: the head of R3-11e and the words of R3-11g."""
    f = without(drawn('R3-11e', (30, 42), fine=8), lambda a, b, c, d: b > 14 and d < 40 and c - a < 26)
    for i, (t, space) in enumerate([('BUSES AND', 1.0), ('RIGHT TURNS', 0.7), ('ONLY', 1.0)]):
        f.shapes.append(line(t, 'C', 4, 15, 17.6 + i * 7, space=space))
    return f


def one_way(way):
    """R6-1 at 48 by 18, the size for a street with more lanes. The page draws the small one; the numbers for this are in its table."""
    f = drawn('R6-1', (36, 12), sheet=1)
    white = [s for s in f.shapes if s[0] == WHITE and box(s)[2] - box(s)[0] < 30 and box(s)[2] - box(s)[0] > 5]
    out = []
    for s in white:
        out.append((WHITE, [[(24 + (x - 18) * 4 / 3, 9 + (y - 6) * 1.5 * (1.0 if abs(y - 6) > 2.8 else 7 / 7.875)) for x, y in c] for c in s[1]], False))
    e = rounded(48, 18, 1.875)
    if way == 'L':
        out = [(c, [[(48 - x, y) for x, y in q] for q in l], k) for c, l, k in out]
    middle = 24 + (15.38 - 18) * 4 / 3
    return Face((48, 18), WHITE, [(INK, [inset(48, 18, 0.75, 1.125)], False)] + out + [line('ONE WAY', 'D', 5, middle if way == 'R' else 48 - middle, 6.5)], e, 8)


def rounded(w, h, r, at=(0, 0), steps=6):
    out = []
    for i, (cx, cy) in enumerate([(w - r, h - r), (r, h - r), (r, r), (w - r, r)]):
        for k in range(steps + 1):
            a = math.radians(90 * (i + k / steps))
            out.append((at[0] + cx + r * math.cos(a), at[1] + cy + r * math.sin(a)))
    return out


def inset(w, h, by, r):
    return rounded(w - 2 * by, h - 2 * by, r, (by, by))


def crossbuck(which):
    """One arm of R15-1, lying flat. They are two boards, CROSSING over RAILROAD."""
    s = shs.Sign('R15-1')
    a = math.radians(-45 if which == 'RAILROAD' else 45)
    mx, my = (s.rect.x0 + s.rect.x1) / 2, (s.rect.y0 + s.rect.y1) / 2
    turn = lambda p: ((p[0] - mx) * math.cos(a) - (p[1] - my) * math.sin(a), (p[0] - mx) * math.sin(a) + (p[1] - my) * math.cos(a))
    whole = [turn(p) for c in s.outline for p in c]
    k = 48 / (max(p[0] for p in whole) - min(p[0] for p in whole))
    shapes = []
    for c, lines, d in s.shapes:
        if color(c) != INK:
            continue
        q = [[(x * k + 24, y * k + 4.5) for x, y in map(turn, l)] for l in lines]
        x0, y0, x1, y1 = box((c, q))
        if y0 > 0.5 and y1 < 8.5 and x1 - x0 < 9 and y1 - y0 > 3 and (which == 'CROSSING' or abs((x0 + x1) / 2 - 24) > 4.5):
            shapes.append((INK, q, bool(d.get('even_odd'))))
    return Face((48, 9), WHITE, shapes, [(0, 0), (48, 0), (48, 9), (0, 9)], 8)


def button(code, tall, right=None):
    """A sign at a push button, 9 in wide, with its finger and its arrow to the right or to the left: they go one way (2B.58).
    The book has each in one of the two. For the other the hand, the post and the arrow are mirrored; words are not, but
    those that stand beside one of them change sides with it."""
    f = drawn(code, (9, tall), fine=40, small=True)
    wide, high = lambda s: box(s)[2] - box(s)[0], lambda s: box(s)[3] - box(s)[1]
    boards = [box(s) for s in f.shapes if s[0] == INK and 1.1 < wide(s) < 2.9 and 1.1 < high(s) < 2.9]
    on = lambda s: any(b[0] < box(s)[0] and b[1] < box(s)[1] and b[2] > box(s)[2] and b[3] > box(s)[3] for b in boards)
    # White is the sheet and who walks on a black board. All else in white belongs to the measures of the page.
    f.shapes = [s for s in f.shapes if s[0] != WHITE or wide(s) > 7 or on(s)]
    if right is None or right == (code not in ('R10-3a', 'R10-26')):
        return f
    shaft = [box(s) for s in f.shapes if wide(s) > 3 and high(s) < 0.4 and box(s)[1] > 0.75 * tall]
    turns = lambda s: (4.6 < wide(s) < 5.4 and 1.9 < high(s) < 2.7) or (wide(s) < 1 and high(s) > 2.8) or \
        any(abs(b[1] + b[3] - box(s)[1] - box(s)[3]) < 0.1 for b in shaft) or (code == 'R10-3a' and 7.1 < box(s)[1] < 8.8 and box(s)[2] < 3.2)
    out, rows = [], {'R10-3': [(3.9, 4.8)], 'R10-3a': [(3.9, 4.8), (7.4, 8.6)]}.get(code, [])
    for s in f.shapes:
        row = [r for r in rows if box(s)[1] > r[0] and box(s)[3] < r[1]]
        if turns(s):
            s = (s[0], [[(9 - x, y) for x, y in c] for c in s[1]], s[2])
        elif row:
            all_ = [box(q) for q in f.shapes if box(q)[1] > row[0][0] and box(q)[3] < row[0][1] and not turns(q)]
            by = 9 - min(b[0] for b in all_) - max(b[2] for b in all_)
            s = (s[0], [[(x + by, y) for x, y in c] for c in s[1]], s[2])
        out.append(s)
    return Face(f.size, f.sheet, out, f.edge, f.fine)


def paddle():
    """The SLOW side of a flagger's paddle: the diamond on a black octagon."""
    s = shs.Sign('W20-8')
    k, r = s.inches(18), s.rect
    h = 9 * math.tan(math.pi / 8)
    e = [(9 + x, 9 + y) for x, y in [(9, -h), (9, h), (h, 9), (-h, 9), (-9, h), (-9, -h), (-h, -9), (h, -9)]]
    shapes = [(color(c), [[((x - r.x0) / k, (y - r.y0) / k) for x, y in q] for q in lines], bool(d.get('even_odd'))) for c, lines, d in s.shapes]
    # What is outside the diamond is black from edge to edge; the drawing has it a hair smaller.
    return Face((18, 18), INK, shapes, e, 14)


# What the game shows. The names are those of the manual; after a colon the version. A map says the same names.
CELLS = {
    'R1-1': lambda: drawn('R1-1', (30, 30)),
    'R1-2': lambda: drawn('R1-2', (30, 26.47)),
    'R1-3P': lambda: drawn('R1-3P', (18, 6), fine=12),
    **{f'R2-1:{v}': (lambda v=v: speed(str(v))) for v in range(20, 60, 5)},
    **{f'R2-1:{v} 36': (lambda v=v: speed_large(str(v))) for v in (40, 45, 50, 55)},
    'R3-2': lambda: drawn('R3-2', (24, 24)),
    'R3-5': lambda: drawn('R3-5', (30, 36), fine=8),
    'R3-7bP': lambda: drawn('R3-7bP', (24, 12)),
    'R3-11g': bus_lane,
    'R3-12g': lambda: drawn('R3-12g', (30, 36), fine=8),
    'R3-17': lambda: drawn('R3-17', (24, 18), fine=12),
    'R3-27': lambda: drawn('R3-27', (24, 24)),
    'R4-7': lambda: drawn('R4-7', (24, 30)),
    'R4-7c': lambda: drawn('R4-7c', (18, 30)),
    'R6-1:R': lambda: drawn('R6-1', (36, 12)),
    'R6-1:L': lambda: drawn('R6-1', (36, 12), sheet=2),
    'R6-1:R48': lambda: one_way('R'),
    'R6-1:L48': lambda: one_way('L'),
    'R7-1': lambda: drawn('R7-1', (12, 18), fine=14),
    'R8-8': lambda: drawn('R8-8', (24, 30)),
    'R9-9': lambda: drawn('R9-9', (24, 12)),
    'R9-11:L': lambda: drawn('R9-11', (24, 18), fine=12),
    'R9-11:R': lambda: drawn('R9-11', (24, 18), fine=12, pick=1),
    'R10-6a': lambda: drawn('R10-6a', (24, 30)),
    'R10-11a': lambda: drawn('R10-11a', (24, 30)),
    'R10-23': lambda: drawn('R10-23', (24, 30), fine=8),
    'R10-22': lambda: drawn('R10-22', (12, 18), fine=16),
    'R10-40a': lambda: drawn('R10-40a', (12, 21), fine=14),
    'R11-2': lambda: drawn('R11-2', (48, 30), fine=7),
    'R15-1:RAILROAD': lambda: crossbuck('RAILROAD'),
    'R15-1:CROSSING': lambda: crossbuck('CROSSING'),
    'W1-4:R': lambda: drawn('W1-4', (36, 36), fine=8, orange=True),
    'W1-4:L': lambda: drawn('W1-4', (36, 36), fine=8, orange=True, flip=True),
    'W3-3': lambda: drawn('W3-3', (30, 30), fine=8),
    'W4-2': lambda: drawn('W4-2', (36, 36), fine=8, orange=True),
    'W8-18': lambda: drawn('W8-18', (36, 36), fine=9),
    'W10-1': lambda: drawn('W10-1', (36, 36), fine=9),
    'W10-2:R': lambda: drawn('W10-2', (36, 36), fine=9),
    'W10-2:L': lambda: drawn('W10-2', (36, 36), fine=9, flip=True),
    'W11-2': lambda: drawn('W11-2', (30, 30), fine=8),
    'W20-1': lambda: drawn('W20-1', (36, 36), fine=9),
    'W20-3': lambda: drawn('W20-3', (36, 36), fine=9),
    'W20-4': lambda: drawn('W20-4', (36, 36), fine=9),
    'W20-5': lambda: drawn('W20-5', (36, 36), fine=9),
    'W20-7': lambda: drawn('W20-7', (36, 36), fine=9),
    'W20-8': paddle,
    'W21-5': lambda: drawn('W21-5', (36, 36), fine=9),
    'W21-7': lambda: drawn('W21-7', (36, 36), fine=8),
    'G20-2': lambda: drawn('G20-2', (36, 18)),
    'M4-8a': lambda: drawn('M4-8a', (24, 18)),
    'M4-9:R': lambda: drawn('M4-9', (30, 24)),
    'M4-9:L': lambda: drawn('M4-9', (30, 24), pick=1),
    'OM3-L': lambda: drawn('OM3-L', (12, 36)),
    # Schools: fluorescent yellow-green. In California the speed limit of a zone hangs between two plaques; elsewhere one sign says it all.
    'S1-1': lambda: drawn('S1-1', (36, 35.07), fine=8),
    'S4-2P': lambda: drawn('S4-2P', (24, 12)),
    'S4-3P': lambda: other_size((24, 9), 0.375, 0.625, 1.5, LIME, [('SCHOOL', 'D', 4, 2.5, 1.0)], 10),
    'S4-3P 36': lambda: drawn('S4-3P', (36, 12), fine=8),
    'S4-5:20': lambda: school_ahead('20'),
    'S4-5:25': lambda: school_ahead('25'),
    'S5-1:20': lambda: drawn('S5-1', (24, 48), fine=8, edged=WHITE),
    'S5-3': lambda: drawn('S5-3', (24, 30), fine=8),
    'S5-3 36': lambda: other_size((36, 48), 0.625, 0.875, 2.25, WHITE, [('END', 'D', 6, 6, 1.0), ('SCHOOL', 'D', 6, 16, 0.8), ('SPEED', 'D', 6, 26, 1.0), ('LIMIT', 'D', 6, 36, 1.0)], 7),
    'R2-1:25 48': lambda: other_size((36, 48), 0.625, 0.875, 2.25, WHITE, [('SPEED', 'E', 6, 6, 1.0), ('LIMIT', 'E', 6, 17, 1.0), ('25', 'E', 14, 28, 1.0)], 7),
    # People crossing where nothing stops the cars: fluorescent yellow-green too, the plaque with its arrow down to the left or the right.
    'W11-2 lime': lambda: drawn('W11-2', (30, 30), fine=8, lime=True),
    'W11-15': lambda: drawn('W11-15', (30, 30), fine=8, lime=True),
    'W16-7P:R': lambda: drawn('W16-7P', (21, 15), lime=True),
    'W16-7P:L': lambda: drawn('W16-7P', (21, 15), lime=True, flip=True),
    'R1-5': lambda: drawn('R1-5', (36, 36), fine=8),
    'R1-5d': lambda: drawn('R1-5d', (36, 42), fine=8),
    'W16-9P': lambda: drawn('W16-9P', (24, 12), lime=True),
    'W16-9P 30': lambda: other_size((30, 18), 0.375, 0.625, 1.5, LIME, [('AHEAD', 'C', 7, 5.5, 1.0)]),
}
# What is over the button at a crosswalk: a picture of its own, four times as sharp, since it is read from an arm's length.
BUTTONS = {
    **{f'{k}:{w}': (lambda k=k, t=t, w=w: button(k, t, w == 'R')) for k, t in [('R10-3', 12), ('R10-3a', 15), ('R10-3b', 12), ('R10-3e', 15), ('R10-26', 15)] for w in 'LR'},
    'R10-24': lambda: button('R10-24', 15),
    'R10-25': lambda: button('R10-25', 12),
}
# Letters for what is not the same everywhere: names of streets and stops, numbers of routes. White on black, to be colored.
LETTERS = {s: 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789&\'.-/#:,' for s in 'BCD'}
TALL = 44             # pixels of a capital
OVER, UNDER = 0.10, 0.36        # above the capitals and below the line, in capitals


# ---------------------------------------------------------------- the picture

def light(v):
    v = np.asarray(v, dtype=np.float64) / 255.0
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def shown(v):
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(np.maximum(v, 1e-9), 1 / 2.4) - 0.055) * 255.0


def paint(w, h, back, shapes, sx, sy, dx=0.0, dy=0.0):
    """Shapes in inches as a picture w by h. Averaged as light is, so that a thin line keeps its weight far off."""
    doc = fitz.open()
    pg = doc.new_page(width=w * FINE, height=h * FINE)
    pg.draw_rect(pg.rect, color=None, fill=[v / 255 for v in back])
    for c, lines, odd in shapes:
        sh = pg.new_shape()
        for q in lines:
            p = [fitz.Point((x * sx + dx) * FINE, (y * sy + dy) * FINE) for x, y in q]
            sh.draw_polyline(p + p[:1])
        sh.finish(fill=[v / 255 for v in c], color=None, even_odd=odd, closePath=True)
        sh.commit()
    px = pg.get_pixmap(alpha=False)
    a = light(np.frombuffer(px.samples, dtype=np.uint8).reshape(h * FINE, w * FINE, 3))
    return a.reshape(h, FINE, w, FINE, 3).mean(axis=(1, 3))


def corners(edge, most):
    """The outline with no more corners than it takes to stay within `most` inches of it."""
    n = len(edge)
    if edge[0] == edge[-1] or math.dist(edge[0], edge[-1]) < 1e-3:
        edge = edge[:-1]
        n -= 1
    far = max(range(n), key=lambda i: math.dist(edge[0], edge[i]))

    def thin(p):
        if len(p) < 3:
            return p
        a, b = p[0], p[-1]
        d = math.dist(a, b) or 1e-9
        off = [abs((b[0] - a[0]) * (a[1] - q[1]) - (a[0] - q[0]) * (b[1] - a[1])) / d for q in p[1:-1]]
        i = max(range(len(off)), key=off.__getitem__)
        return [a, b] if off[i] < most else thin(p[:i + 2])[:-1] + thin(p[i + 1:])
    return thin(edge[:far + 1])[:-1] + thin(edge[far:] + edge[:1])[:-1]


def make():
    faces = {k: f() for k, f in CELLS.items()}
    jobs = []                      # name, width, height
    for k, f in faces.items():
        jobs.append((k, round(f.size[0] * f.fine / 4) * 4, round(f.size[1] * f.fine / 4) * 4))
    glyphs = {}
    for s, text in LETTERS.items():
        abc = _abc.setdefault(s, Alphabet(s))
        for ch in text:
            glyphs[s, ch] = abc.advance(ch)
            jobs.append(((s, ch), math.ceil(abc.advance(ch) * TALL), math.ceil((1 + OVER + UNDER) * TALL)))
    bus = shs.Sign('R7-107a')
    part = [(WHITE if color(c) == INK else (0, 0, 0), l, bool(d.get('even_odd'))) for c, l, d in bus.shapes if color(c) in (INK, WHITE) and d['rect'].y1 < bus.rect.y0 + 0.47 * bus.rect.height and d['rect'].width < 0.75 * bus.rect.width and d['rect'].y0 > bus.rect.y0 + 5]
    b = [min(box(s)[0] for s in part), min(box(s)[1] for s in part), max(box(s)[2] for s in part), max(box(s)[3] for s in part)]
    jobs.append(('bus', 128, round(128 * (b[3] - b[1]) / (b[2] - b[0]))))

    at, x, y, row = {}, 24, 0, 24
    for k, w, h in sorted(jobs, key=lambda j: (-j[2], -j[1], str(j[0]))):
        pad = PAD if not isinstance(k, tuple) else 4
        if x + w + 2 * pad > WIDE:
            x, y, row = 0, y + row, 0
        at[k] = (x + pad, y + pad, w, h)
        x, row = x + w + 2 * pad, max(row, math.ceil((h + 2 * pad) / 4) * 4)
    tall = math.ceil((y + row) / 256) * 256
    sheet = np.ones((tall, WIDE, 3)) * light(128)
    sheet[0:24, 0:24] = 1.0        # what has no picture is colored by its corners alone, and reads the white here

    def put(k, a, pad):
        x, y, w, h = at[k]
        sheet[y - pad:y + h + pad, x - pad:x + w + pad] = a
    table = {'size': [WIDE, tall], 'faces': {}, 'letters': {}, 'line': [OVER, UNDER]}
    for k, f in faces.items():
        x, y, w, h = at[k]
        put(k, paint(w + 2 * PAD, h + 2 * PAD, f.sheet, f.shapes, w / f.size[0], h / f.size[1], PAD, PAD), PAD)
        e = corners(f.edge, 0.06 if max(f.size) < 32 else 0.12)
        table['faces'][k] = {'inches': list(f.size), 'at': [x, y, w, h], **({'turn': f.turn} if f.turn else {}), 'edge': [round(v / f.size[i], 4) for p in e for i, v in enumerate(p)]}
    for s in LETTERS:
        table['letters'][s] = {}
        for ch in LETTERS[s]:
            x, y, w, h = at[s, ch]
            lines = [[(px / _abc[s].cap * TALL, (1 + OVER - py / _abc[s].cap) * TALL) for px, py in c] for c in _abc[s].outline(ch)]
            put((s, ch), paint(w + 8, h + 8, (0, 0, 0), [((255, 255, 255), lines, False)], 1, 1, 4, 4), 4)
            table['letters'][s][ch] = [x, y, round(glyphs[s, ch], 4)]
        table['letters'][s][' '] = [0, 0, round(_abc[s].advance(' '), 4)]
    table['tall'] = TALL
    x, y, w, h = at['bus']
    put('bus', paint(w + 2 * PAD, h + 2 * PAD, (0, 0, 0), [((255, 255, 255) if c == WHITE else c, l, o) for c, l, o in part], w / (b[2] - b[0]), h / (b[3] - b[1]), PAD - b[0] * w / (b[2] - b[0]), PAD - b[1] * h / (b[3] - b[1])), PAD)
    table['bus'] = [x, y, w, h]
    used = sum((w + 16) * (h + 16) for w, h in ((q[2], q[3]) for q in at.values()))
    print(f'{len(faces)} faces and {len(glyphs)} letters on {WIDE} x {tall}, {used * 100 // (WIDE * tall)}% of it used')
    return whole(sheet), table


def near():
    """The picture of the signs at push buttons, and what the table says of it."""
    faces = {k: f() for k, f in BUTTONS.items()}
    at, x, y, row = {}, 0, 0, 0
    for k, f in sorted(faces.items(), key=lambda q: (-q[1].size[1], q[0])):
        w, h = (round(v * f.fine) for v in f.size)
        if x + w + 2 * PAD > WIDE:
            x, y, row = 0, y + row, 0
        at[k] = [x + PAD, y + PAD, w, h]
        x, row = x + w + 2 * PAD, max(row, h + 2 * PAD)
    tall = math.ceil((y + row) / 128) * 128
    sheet = np.ones((tall, WIDE, 3)) * light(128)
    for k, (x, y, w, h) in at.items():
        f = faces[k]
        sheet[y - PAD:y + h + PAD, x - PAD:x + w + PAD] = paint(w + 2 * PAD, h + 2 * PAD, f.sheet, f.shapes, w / f.size[0], h / f.size[1], PAD, PAD)
    return whole(sheet), {'size': [WIDE, tall], 'faces': {k: {'inches': list(faces[k].size), 'at': at[k]} for k in BUTTONS}}


def whole(sheet):
    return Image.fromarray(np.clip(np.rint(shown(np.clip(sheet, 0, 1))), 0, 255).astype(np.uint8))


def parking():
    """What tools/world/parking.mjs cannot set in letters: the frames, the arrows, the hand with the coin and the wheelchair, in
    inches from the upper left corner of the plate. A map draws its own parking signs, as the hours on them are its own."""
    def take(code, wide, want):
        s = shs.Sign(code)
        return [(color(c), [[[round(x, 3), round(y, 3)] for x, y in thinned(q)] for q in s.lines(i, wide)]) for i, (c, l, d) in enumerate(s.shapes) if l and want(*box((c, s.lines(i, wide))))]

    def thinned(q):
        return corners(q, 0.004)

    def turned(q, left):
        a = sum(m[0] * n[1] - n[0] * m[1] for m, n in zip(q, q[1:] + q[:1]))
        return q if (a > 0) == left else q[::-1]
    out = {'frames': {}, 'arrows': {}}
    for code, wide in [('R7-1', 12), ('R7-107', 12), ('R7-108', 12), ('R7-21', 12), ('R7-20', 24), ('R7-8aP', 12)]:
        big = [l for c, l in take(code, wide, lambda a, b, c, d: 0.2 < a < 0.9 and 0.2 < b < 0.9 and c > wide - 1.4) if c != INK]
        # The largest is the sheet of ink; what is cut out of it, or lies white on it, is a hole.
        rest = sorted((q for l in big for q in l), key=lambda q: -shs.area([q]))
        out['frames'][code] = [turned(q, i == 0) for i, q in enumerate(rest)]
    for k, code in [('L', 'R7-1'), ('B', 'R7-4a')]:
        out['arrows'][k] = [turned([[x, round(y - 15.49, 3)] for x, y in q], True) for c, l in take(code, 12, lambda a, b, c, d: b > 14.4 and c < 10 and c - a > 1.2) if c == RED for q in l]
    out['down'] = [turned(q, True) for c, l in take('R7-20', 24, lambda a, b, c, d: a > 18 and b > 10 and d < 16.2 and d - b > 2) if c == GREEN for q in l]
    out['coin'] = [turned(q, True) for c, l in take('R7-20', 24, lambda a, b, c, d: a > 1 and c < 17 and d < 15.5 and d - b > 1) if c == GREEN for q in l]
    isa = take('R7-8', 12, lambda a, b, c, d: b > 7.9 and d < 14.05 and d - b > 2)
    out['isa'] = [l for c, l in isa]
    return out


def main():
    im, table = make()
    close, table['buttons'] = near()
    text = json.dumps(table, separators=(',', ':'), ensure_ascii=False) + '\n'
    shapes = json.dumps(parking(), separators=(',', ':')) + '\n'
    if '--check' in sys.argv:
        same = open(PARKING, encoding='utf-8').read() == shapes and all(os.path.exists(p) and np.array_equal(np.asarray(Image.open(p).convert('RGB')), np.asarray(q)) for p, q in [(PICTURE, im), (CLOSE, close)]) and open(TABLE, encoding='utf-8').read() == text
        print('the same' if same else 'NOT the same as what is in game/')
        return 0 if same else 1
    im.save(PICTURE, optimize=True)
    close.save(CLOSE, optimize=True)
    with open(TABLE, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)
    with open(PARKING, 'w', encoding='utf-8', newline='\n') as f:
        f.write(shapes)
    return 0


if __name__ == '__main__':
    sys.exit(main())
