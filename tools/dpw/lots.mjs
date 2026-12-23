// Finds a level, empty lot beside an industrial street for the transfer station: `node tools/dpw/lots.mjs [map]`.
// Run it again when the map has been built again. Writes game/data/dpw/<map>.json, which TransferStation reads.
import fs from 'fs';
import zlib from 'zlib';

const id = process.argv[2] ?? 'merrimack';
const dir = `game/maps/${id}/`;
const net = JSON.parse(fs.readFileSync(dir + 'world.json'));
const HALF = net.half ?? 5000, SIZE = net.chunk ?? 200;
const WIDE = 46, DEEP = 64, BACK = 8.5;       // the lot, and how far its front is from the middle of the street
const cells = {};

// One square of the map: the height of its ground every two metres, and what stands on it.
function square(x, z) {
  const key = `${x}_${z}`;
  if (key in cells) return cells[key];
  const file = `${dir}chunks/${key}.bin`;
  if (!fs.existsSync(file)) return (cells[key] = null);
  const packed = fs.readFileSync(file).subarray(4);
  let raw;
  try { raw = zlib.inflateSync(packed); } catch { raw = zlib.inflateRawSync(packed); }
  const n = raw.readUInt32LE(0), head = JSON.parse(raw.subarray(8, 8 + n).toString()), base = 8 + n;
  const floats = (at, count) => Float32Array.from({ length: count }, (_, i) => raw.readFloatLE(base + at + i * 4));
  const N = SIZE / 2, h = new Float32Array(N * N).fill(NaN), x0 = x * SIZE - HALF, z0 = z * SIZE - HALF;
  const t = head.faces ? floats(head.faces.at, head.faces.n * 3) : [];
  for (let i = 0; i < t.length; i += 9) {
    const [ax, ay, az, bx, by, bz, cx, cy, cz] = t.subarray(i, i + 9);
    const d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz);
    if (Math.abs(d) < 1e-6) continue;
    const from = (v, o) => Math.max(0, Math.ceil((v - o) / 2 - 0.5)), to = (v, o) => Math.min(N - 1, Math.floor((v - o) / 2 - 0.5));
    for (let gx = from(Math.min(ax, bx, cx), x0); gx <= to(Math.max(ax, bx, cx), x0); gx++)
      for (let gz = from(Math.min(az, bz, cz), z0); gz <= to(Math.max(az, bz, cz), z0); gz++) {
        const px = x0 + gx * 2 + 1, pz = z0 + gz * 2 + 1;
        const u = ((bz - cz) * (px - cx) + (cx - bx) * (pz - cz)) / d, v = ((cz - az) * (px - cx) + (ax - cx) * (pz - cz)) / d;
        if (u < -1e-6 || v < -1e-6 || u + v > 1 + 1e-6) continue;
        const y = u * ay + v * by + (1 - u - v) * cy;
        if (!(h[gx + gz * N] > y)) h[gx + gz * N] = y;
      }
  }
  const things = [];
  for (const q of head.instances) {
    const a = floats(q.at, q.n * 16);
    for (let k = 0; k < q.n; k++) things.push([a[k * 16 + 3], a[k * 16 + 11], 1]);
  }
  const solid = head.boxes ? floats(head.boxes.at, head.boxes.n * 7) : [];
  for (let k = 0; k < solid.length; k += 7) things.push([solid[k], solid[k + 2], Math.max(solid[k + 3], solid[k + 5])]);
  return (cells[key] = { h, things, N });
}

const cell = (v) => Math.floor((v + HALF) / SIZE);
function height(x, z) {
  const c = square(cell(x), cell(z));
  return c ? c.h[Math.floor(((x + HALF) % SIZE) / 2) + Math.floor(((z + HALF) % SIZE) / 2) * c.N] : NaN;
}

const home = net.premises.find((p) => p.id === 'dpw')?.origin ?? [0, 0, 0];
let best = null;
net.edges.forEach((e, index) => {
  if (e.d !== 'industrial' || e.cls !== 'industrial') return;
  for (let i = 2; i < e.pts.length - 2; i += 2) {
    const m = [e.pts[i], e.pts[i + 1]];
    const t = [e.pts[i + 2] - e.pts[i - 2], e.pts[i + 3] - e.pts[i - 1]], q = Math.hypot(...t);
    t[0] /= q; t[1] /= q;
    for (const side of [1, -1]) {
      const o = [-t[1] * side, t[0] * side];
      const inside = (x, z, room) => {
        const dx = x - m[0], dz = z - m[1], b = dx * o[0] + dz * o[1];
        return Math.abs(dx * t[0] + dz * t[1]) < WIDE / 2 + room && b > BACK && b < BACK + DEEP + room;
      };
      let low = 1e9, high = -1e9, open = 0;
      const near = new Set();
      for (let a = -WIDE / 2; a <= WIDE / 2; a += 2) for (let b = BACK + 1; b <= BACK + DEEP; b += 2) {
        const x = m[0] + t[0] * a + o[0] * b, z = m[1] + t[1] * a + o[1] * b, y = height(x, z);
        if (Number.isNaN(y)) { open++; continue; }
        low = Math.min(low, y); high = Math.max(high, y);
        near.add(`${cell(x)}_${cell(z)}`);
      }
      const road = height(...m);
      if (open > 8 || high - low > 1.2 || Math.abs(high - road) > 0.6) continue;
      if ([...near].some((k) => cells[k].things.some((q) => inside(q[0], q[1], q[2])))) continue;
      if (net.premises.some((p) => { for (let u = 0; u <= 1; u += 0.1) for (let v = 0; v <= 1; v += 0.1) if (inside(p.origin[0] + p.size[0] * u, p.origin[2] + p.size[1] * v, 4)) return true; return false; })) continue;
      if (net.edges.some((x, k) => { if (k !== index) for (let j = 0; j < x.pts.length; j += 2) if (inside(x.pts[j], x.pts[j + 1], 9)) return true; return false; })) continue;
      const cost = high - low + Math.hypot(m[0] - home[0], m[1] - home[2]) / 3000;
      if (!best || cost < best.cost) best = { cost, edge: index, street: e.name, at: [m[0], +road.toFixed(3), m[1]], out: o.map((v) => +v.toFixed(4)), level: +(high + 0.05).toFixed(3), low: +low.toFixed(3) };
    }
  }
});
if (!best) { console.error('No lot found.'); process.exit(1); }
delete best.cost;
fs.mkdirSync('game/data/dpw', { recursive: true });
fs.writeFileSync(`game/data/dpw/${id}.json`, JSON.stringify({ transfer: best }) + '\n');
console.log(best);
