#!/usr/bin/env python3
"""The letters on the pavement as the federal book of standard pavement markings draws them, cut into bands for the map build.

  pavement.py Pavement.pdf      writes tools/world/letters.json

The book (Standard Highway Signs, "Pavement Markings", a work of the United States government) has each letter on a grid: 25 squares
tall and 4 wide. A band is [y0, left, right, y1, left, right], in squares from the lower left corner, going up the letter.
Needs PyMuPDF.
"""
import json, os, sys
import fitz

UNIT = 14.168
# Each letter: its page, and where on it. The book's U is four squares short: its stems are made longer.
WHERE = {'C': (0, 112), 'B': (0, 368), 'H': (1, 112), 'L': (2, 198), 'N': (2, 112), 'O': (2, 282), 'P': (2, 453), 'S': (3, 112), 'T': (3, 283), 'U': (3, 453), 'Y': (4, 283)}
STEP, LEAST = 1.6, 0.55      # squares between two cuts of a curve; the map build leaves out what is shorter than 5 cm


def loops(page, x):
	"""The outlines of a letter, holes too, as lists of corners in squares, and how high its real corners are."""
	all_ = [g for g in page.get_drawings() if g['fill'] and g['rect'].height > 40]
	body = next(g for g in all_ if abs(g['rect'].x0 - x) < 1.6 and g['fill'][0] < 0.5)
	r = body['rect']
	base = 694.4 if r.y1 > 600 else 439.2
	out, sharp = [], []
	put = lambda p: ((p.x - r.x0) / UNIT, (base - p.y) / UNIT)
	for g in [body] + [g for g in all_ if g['fill'][0] > 0.5 and r.contains(g['rect'])]:
		pen, at = [], None
		for it in g['items']:
			pts = [it[1].ul, it[1].ur, it[1].lr, it[1].ll] if it[0] == 're' else list(it[1:])
			if it[0] == 're':
				out.append([put(p) for p in pts]); sharp += [put(p)[1] for p in pts]; continue
			if at is None or abs(at - pts[0]) > 0.5:
				if len(pen) > 2: out.append(pen)
				pen = [put(pts[0])]
			if it[0] == 'l': pen.append(put(pts[1])); sharp += [put(p)[1] for p in pts]
			else:
				for k in range(1, 25):
					t = k / 24; u = 1 - t
					pen.append(put(pts[0] * u ** 3 + pts[1] * 3 * u * u * t + pts[2] * 3 * u * t * t + pts[3] * t ** 3))
				sharp += [put(p)[1] for p in (pts[0], pts[3])]
			at = pts[-1]
		if len(pen) > 2: out.append(pen)
	return out, sharp


def spans(rings, y):
	xs = []
	for q in rings:
		for (ax, ay), (bx, by) in zip(q, q[1:] + q[:1]):
			if (ay <= y) != (by <= y): xs.append(ax + (y - ay) / (by - ay) * (bx - ax))
	xs.sort()
	return list(zip(xs[::2], xs[1::2]))


def bands(rings, sharp):
	ys = [y for q in rings for _, y in q]
	lo, hi = min(ys), max(ys)
	# Where the number of strokes changes there has to be a cut.
	n = 2000
	must, last = [lo, hi], None
	for i in range(1, n):
		y = lo + (hi - lo) * i / n; c = len(spans(rings, y))
		if last is not None and c != last: must.append(y)
		last = c
	cuts = sorted(must)
	for y in sorted(sharp):
		if min(abs(y - c) for c in cuts) > LEAST: cuts = sorted(cuts + [y])
	fine = []
	for a, b in zip(cuts, cuts[1:]):
		k = max(1, round((b - a) / STEP))
		straight = all(max(abs((p[0] + q[0]) / 2 - m[0]), abs((p[1] + q[1]) / 2 - m[1])) < 0.02 for p, q, m in zip(spans(rings, a + 0.02), spans(rings, b - 0.02), spans(rings, (a + b) / 2)))
		fine += [a + (b - a) * i / (1 if straight else k) for i in range(1 if straight else k)]
	fine.append(cuts[-1])
	# A round end is flat, not a point.
	for y, way in ((lo, 1), (hi, -1)):
		near = min((abs(c - y) for c in fine if c != y), default=9)
		if near > 2 * LEAST and sum(b - a for a, b in spans(rings, y + way * 0.02)) < 2.0: fine = sorted(fine + [y + way * LEAST])
	out = []
	for a, b in zip(fine, fine[1:]):
		e = min(0.02, (b - a) / 4); p, q = spans(rings, a + e), spans(rings, b - e)
		assert len(p) == len(q), (a, b, p, q)
		out += [[round(v, 2) for v in (a, s[0], s[1], b, t[0], t[1])] for s, t in zip(p, q)]
	return out


book, table = fitz.open(sys.argv[1]), {}
for c, (page, x) in sorted(WHERE.items()):
	rings, sharp = loops(book[page], x)
	if c == 'U':
		top = max(y for q in rings for _, y in q)
		rings = [[(x, 25.0 if y > top - 0.1 else y) for x, y in q] for q in rings]; sharp = [25.0 if y > top - 0.1 else y for y in sharp]
	table[c] = bands(rings, sharp)
	print(c, len(table[c]), 'bands')
where = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'world', 'letters.json')
with open(where, 'w', newline='\n') as f:
	f.write('{\n' + ',\n'.join('\t"%s": %s' % (c, json.dumps(t, separators=(',', ':'))) for c, t in table.items()) + '\n}\n')
