"""Reads sign faces out of the drawings of "Standard Highway Signs", 2024 edition, by the Federal Highway Administration.

The book is a work of the US government and in the public domain. Each page is a drawing with dimensions, and its bookmark is
the number of the sign. All of it is vectors, the letters too, so a sign can be taken out of its page: what stays is every
filled shape larger than an arrowhead of a dimension line. How to tell the two apart was worked out in the owner's own
Minecraft City Super Mod (dev-env-utils/scripts/shs_signs.py), from which the limits here come.
"""
import math
import os
from urllib.request import Request, urlopen

import fitz

CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '.tmp', 'signs', 'cache')
URL = 'https://mutcd.fhwa.dot.gov/kno-shs_2024-release-status/pdf/%s.pdf'
# The newest release of a sign first. The second has 120 MB, the third 65.
BOOKS = ('2024_SHS_Release_6-Regulatory_Signs', '2024_SHS_Releases_1-4-Regulatory_Warning_TTC_School_Signs', '2024_SHS_Release_6-Guide_Signs')

LEAST = 6.0           # points: anything smaller is the head of a dimension arrow
HEAD = 7.5            # and up to this a triangle is one too
THIN = 1.0            # ticks are filled bars half a point thick
SMALLEST_SIGN = 20.0
MARGIN = 20.0         # the edge of the plate is this near its outermost shape

_docs = {}


def _doc(book):
    if book not in _docs:
        os.makedirs(CACHE, exist_ok=True)
        path = os.path.join(CACHE, book + '.pdf')
        if not os.path.exists(path):
            print('fetching', book)
            with urlopen(Request(URL % book, headers={'User-Agent': 'Mozilla/5.0'}), timeout=600) as r, open(path + '.part', 'wb') as f:
                while block := r.read(1 << 20):
                    f.write(block)
            os.replace(path + '.part', path)
        _docs[book] = fitz.open(path)
    return _docs[book]


def page(code, sheet=1):
    for book in BOOKS:
        doc = _doc(book)
        found = [p for level, title, p in doc.get_toc() if level == 1 and code in [t.strip() for t in title.split(',')]]
        if found:
            return doc[found[min(sheet, len(found)) - 1] - 1]
    raise SystemExit(f'{code}: not in the 2024 book')


def contours(d, steps=16):
    """The closed lines of one drawing as lists of points."""
    out, last = [], None

    def to(p):
        out[-1].append((p.x, p.y))

    def start(p):
        if last is None or abs(last.x - p.x) > 1e-3 or abs(last.y - p.y) > 1e-3:
            out.append([(p.x, p.y)])
    for it in d['items']:
        if it[0] == 'l':
            start(it[1])
            to(it[2])
            last = it[2]
        elif it[0] == 'c':
            start(it[1])
            a, b, c, e = it[1:5]
            for i in range(1, steps + 1):
                t = i / steps
                u = 1 - t
                to(a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + e * (t * t * t))
            last = e
        else:
            q = it[1].quad if it[0] == 're' else it[1]
            out.append([(p.x, p.y) for p in (q.ul, q.ur, q.lr, q.ll)])
            last = None
    return [c for c in out if len(c) > 2]


def area(lines):
    return sum(abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(c, c[1:] + c[:1]))) / 2 for c in lines)


def _light(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2] > 0.78


def _solid(d):
    return str(d.get('dashes') or '[] 0') == '[] 0'


def _outer(fills):
    """The outermost shapes of a page: one for each sign on it. The two arms of a crossbuck are one."""
    out = []
    for d in sorted(fills, key=lambda d: -(d['rect'].width * d['rect'].height)):
        r = d['rect']
        if min(r.width, r.height) >= SMALLEST_SIGN and not any(o.contains(r) for o in out):
            out.append(fitz.Rect(r))
    size = lambda r: r.width * r.height
    again = True
    while again:
        again = False
        for i in range(len(out)):
            for j in range(i + 1, len(out)):
                if not again and out[i].intersects(out[j]) and min(size(out[i]), size(out[j])) * 3 >= max(size(out[i]), size(out[j])):
                    out[i] |= out.pop(j)
                    again = True
                    break
            if again:
                break
    return out


class Sign:
    """One sign off its page: `rect` its edges on the page, `shapes` what it is made of from the back to the front, as
    (color, contours), and `outline` the contours of its plate."""

    def __init__(self, code, sheet=1, pick=None, small=False):
        p = page(code, sheet)
        every = p.get_drawings()
        fills = [d for d in every if max(d['rect'].width, d['rect'].height) >= LEAST and (d.get('fill') is not None or (d.get('color') is not None and (d.get('width') or 0) >= 0.75 and _solid(d)))]
        outer = sorted(_outer(fills), key=lambda r: (round(r.y0 / 40), r.x0))
        rect = max(outer, key=lambda r: r.width * r.height) if pick is None else outer[pick]
        # The edge of the plate, where the page draws it as a line round the outermost shape.
        edge = None
        for d in every:
            r = d['rect']
            m = (rect.x0 - r.x0, rect.y0 - r.y0, r.x1 - rect.x1, r.y1 - rect.y1)
            if d.get('fill') is None and d.get('color') is not None and _solid(d) and all(-0.5 <= v <= MARGIN for v in m) and max(m) >= 1.5 and (edge is None or r.width * r.height < edge['rect'].width * edge['rect'].height):
                edge = d
        self.code = code
        self.shapes = []
        outmost = [d for d in fills if d.get('fill') is not None and max(abs(a - b) for a, b in zip(d['rect'], rect)) <= 1.5]
        # Yellow and orange go on to the edge of the plate. Everything else is on white.
        bright = [d['fill'][:3] for d in fills if d.get('fill') is not None and d['rect'].width > 0.9 * rect.width and d['fill'][0] > 0.6 and 0.4 < d['fill'][1] < 0.95 and d['fill'][2] < 0.45]
        self.sheet = bright[0] if bright else (1, 1, 1)
        self.rect = fitz.Rect(edge['rect']) if edge else fitz.Rect(rect)
        self.outline = contours(edge) if edge else [max(contours(d), key=lambda c: area([c])) for d in outmost]
        inner = self._insets(rect, fills, outmost)
        for d in fills:
            r = d['rect']
            mid = fitz.Point((r.x0 + r.x1) / 2, (r.y0 + r.y1) / 2)
            if not rect.contains(mid) or any(q.contains(mid) for q in inner):
                continue
            if d.get('fill') is None:
                # An outline is drawn once more over its own shape: that adds nothing.
                # Nor is a straight line on its own: it measures a letter.
                if min(r.width, r.height) < THIN or any(max(abs(a - b) for a, b in zip(q['rect'], r)) < 1.5 for q in fills if q.get('fill') is not None) or _light(d['color']):
                    continue
                self.shapes.append((tuple(d['color'][:3]), None, d))
                continue
            lines = contours(d)
            box = r.width * r.height
            much = area(lines)
            if min(r.width, r.height) < THIN or (max(r.width, r.height) < HEAD and much < 0.7 * box):
                continue
            # Marks over something black are white: bars a point thick, and small heads. The hole of a letter fills its box.
            if _light(d['fill']) and (min(r.width, r.height) < 2.5 or much < 0.06 * box or (much < 80 and (much < 0.3 * box or max(r.width, r.height) < 8))):
                continue
            self.shapes.append((tuple(d['fill'][:3]), lines, d))
        # The two dots of a colon are smaller than all of that, and round.
        for d in every:
            r = d['rect']
            if d.get('fill') is not None and 3.0 <= min(r.width, r.height) and max(r.width, r.height) < LEAST and 0.8 < r.width / r.height < 1.25 and rect.contains(r) and area(contours(d)) > 0.7 * r.width * r.height:
                self.shapes.append((tuple(d['fill'][:3]), contours(d), d))

        if small:
            self._small(every, rect)

    def _small(self, every, rect):
        """Adds what is smaller than a mark on a sign of 9 in: the dots over an i, the head of somebody walking, and the rays
        round a hand, which lie askew where the ticks of the page do not."""
        have = [d['rect'] for c, l, d in self.shapes]
        for d in every:
            r = d['rect']
            if d.get('fill') is None or max(r.width, r.height) >= HEAD or not rect.contains(r) or any(max(abs(a - b) for a, b in zip(q, r)) < 0.1 for q in have):
                continue
            lines = contours(d)
            if len(lines) != 1:
                continue
            c = lines[0][:-1] if math.dist(lines[0][0], lines[0][-1]) < 1e-3 else lines[0]
            dot = min(r.width, r.height) >= 2.0 and 0.95 < r.width / r.height < 1.05 and 0.75 < area(lines) / (r.width * r.height) < 0.82 and all(i[0] == 'c' for i in d['items'])
            ray = False
            if len(c) == 4:
                a, b = math.dist(c[0], c[1]), math.dist(c[1], c[2])
                ray = min(a, b) > THIN and max(a, b) > 2.5 * min(a, b) and abs(area(lines) - a * b) < 0.12 * a * b
            if dot or ray:
                self.shapes.append((tuple(d['fill'][:3]), lines, d))

    @staticmethod
    def _insets(rect, fills, outmost):
        """Small copies for the other hand that a page draws in the corner beside a diamond."""
        out = []
        for d in fills:
            r = d['rect']
            if outmost and d.get('fill') == outmost[0]['fill'] and rect.intersects(r) and not rect.contains(r) and max(abs(a - b) for a, b in zip(r, rect)) > 1.5 and r.width * r.height < 0.2 * rect.width * rect.height:
                out.append(fitz.Rect(r))
        return out

    def inches(self, wide):
        """How many points an inch of the sign has where the sign is `wide` inches wide."""
        return self.rect.width / wide

    def lines(self, i, wide):
        """Contours of one shape in inches from the upper left corner of the plate."""
        k = self.inches(wide)
        return [[((x - self.rect.x0) / k, (y - self.rect.y0) / k) for x, y in c] for c in self.shapes[i][1]]

    def edge(self, wide):
        k = self.inches(wide)
        return [[((x - self.rect.x0) / k, (y - self.rect.y0) / k) for x, y in c] for c in self.outline]
