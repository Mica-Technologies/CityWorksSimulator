// Helpers for writing building plans (game/data/life/sites/*.json). x runs east, z runs south; faces name the
// direction a device's front points: n = -z, s = +z, e = +x, w = -x.
import { writeFileSync } from "node:fs";

export const r2 = (v) => Math.round(v * 100) / 100;

export class Building {
  constructor(meta) {
    this.m = {
      name: meta.name, description: meta.description, site: meta.site, sun_yaw: meta.sun_yaw ?? 35,
      systems: [{ id: "main", name: meta.alarm, ...(meta.program ? { program: meta.program } : {}) }],
      spawn: meta.spawn, hotspots: [], occupancy: meta.occupancy, ...(meta.chairs ? { chairs: meta.chairs } : {}), paving: [], floors: [], roofs: [],
      stairs: [], props: [], devices: [],
    };
  }
  floor(y, height) {
    const f = { y, height, rooms: [], walls: [] };
    this.m.floors.push(f);
    return new Floor(this, f);
  }
  hot(name, x, y, z, cls) { this.m.hotspots.push({ name, pos: [r2(x), r2(y), r2(z)], ...(cls ? { class: cls } : {}) }); }
  pave(rect, surface, y) { this.m.paving.push({ rect, surface, ...(y !== undefined ? { y } : {}) }); }
  roof(rect, y, parapet = 0.6, edge = "brick") { this.m.roofs.push({ rect, y, parapet, edge }); }
  stairs(rect, from, to, dir, surface = "concrete") { this.m.stairs.push({ rect, from, to, dir, surface }); }
  // A switchback stair (scripts/stairwell.gd): the flights and half landing in rect.
  switchback(rect, from, to, start, o = {}) { (this.m.switchbacks ??= []).push({ rect, from, to, start, ...o }); }
  prop(lo, hi, surface = "wood", collide) {
    this.m.props.push({ box: [lo[0], lo[1], lo[2], hi[0], hi[1], hi[2]].map(r2), surface, ...(collide !== undefined ? { collide } : {}) });
  }
  // Furniture or equipment (scripts/props.gd) filling a box; `face` is the side its front is on.
  // Metal surfaces are never sat at; give surface "wood" for a table people use.
  model(name, lo, hi, face = "n", { surface = "metal", collide, ...opts } = {}) {
    this.prop(lo, hi, surface, collide);
    Object.assign(this.m.props.at(-1), { model: name, face, ...(Object.keys(opts).length ? { opts } : {}) });
  }
  // A screened office desk, open toward `face`: screens on three sides, the desk along the back.
  cubicle(x0, y, z0, x1, z1, face, o = {}) {
    const T = 0.05, D = 0.73, H = 1.32, ns = face === "n" || face === "s";
    if (!ns) throw new Error("cubicles face n or s");
    const back = face === "s" ? [z0, z0 + T] : [z1 - T, z1];
    const desk = face === "s" ? [z0 + T, z0 + T + D] : [z1 - T - D, z1 - T];
    this.model("screen", [x0, y, back[0]], [x1, y + H, back[1]], "n", { cloth: o.cloth });
    for (const x of [x0, x1 - T]) this.model("screen", [x, y, z0], [x + T, y + H, z1], "e", { cloth: o.cloth });
    this.model("bay_desk", [x0 + T, y, desk[0]], [x1 - T, y + D, desk[1]], face, { surface: "wood", seats: "front", seed: (o.seed ?? 0) % 6 });
  }
  dev(id, x, y, z, face, extra = {}) { this.m.devices.push({ id, at: [r2(x), r2(y), r2(z)], face, ...extra }); }

  write(path) {
    apart(this.m);
    const text = JSON.stringify(this.m, null, 1);
    JSON.parse(text);
    writeFileSync(path, text + "\n");
    return this.m;
  }
}

/** A detector and a sprinkler head that fell on the same spot: the detector moves off it, along the longer side of its room. */
export function apart(m) {
  const heads = m.devices.filter((d) => /^sprinkler_(?!alarm)/.test(d.id));
  let n = 0;
  for (const d of m.devices) {
    if (!/^(smoke|heat)_/.test(d.id) || d.face !== "down") continue;
    if (!heads.some((h) => Math.hypot(...h.at.map((v, i) => v - d.at[i])) < 0.3)) continue;
    const q = m.floors.flatMap((f) => f.rooms.filter((r) => d.at[1] > f.y && d.at[1] < f.y + (r.ceiling_height ?? f.height) + 0.1 && d.at[0] > r.rect[0] && d.at[0] < r.rect[2] && d.at[2] > r.rect[1] && d.at[2] < r.rect[3])).at(-1)?.rect;
    const i = q && q[3] - q[1] > q[2] - q[0] ? 2 : 0;
    d.at[i] = r2(d.at[i] + 0.6);
    n++;
  }
  return n;
}

const IN = 0.3;    // a wall device sits this far into the room from the room's edge
const OUT = 0.45;  // an outdoor device this far outside the building's face

export class Floor {
  constructor(b, f) { this.b = b; this.f = f; this.y = f.y; this.rooms = {}; }
  room(name, rect, opts = {}) {
    const r = { name, rect, ...opts };
    this.f.rooms.push(r);
    this.rooms[name] = r;
    return r;
  }
  // A wall from a to b; openings: [at, w, type, extra].
  wall(a, b, openings = [], opts = {}) {
    const w = { a, b, ...opts };
    if (openings.length) w.openings = openings.map(([at, width, type = "door", extra = {}]) => ({ at: r2(at), w: width, type, ...extra }));
    this.f.walls.push(w);
  }
  ceil(name) {
    const r = this.rooms[name];
    return this.y + (r.ceiling === "none" ? (r.ceiling_height ?? this.f.height) : (r.ceiling_height ?? this.f.height - 0.05));
  }
  // A ceiling device in a room at (x, z).
  top(id, name, x, z, extra = {}) { this.b.dev(id, x, this.ceil(name) - 0.05, z, "down", extra); }
  // A wall device on a room's side (n, s, e, w) at `along` (x for n/s, z for e/w), `h` above the floor.
  side(id, name, side, along, h, extra = {}) {
    const r = this.rooms[name].rect;
    const y = this.y + h;
    if (side === "n") this.b.dev(id, along, y, r[1] + IN, "s", extra);
    else if (side === "s") this.b.dev(id, along, y, r[3] - IN, "n", extra);
    else if (side === "w") this.b.dev(id, r[0] + IN, y, along, "e", extra);
    else this.b.dev(id, r[2] - IN, y, along, "w", extra);
  }
  // An outdoor device on the building's face: rect is the building's outline.
  outside(id, bldg, side, along, h, extra = {}) {
    const y = this.y + h;
    if (side === "n") this.b.dev(id, along, y, bldg[1] - OUT, "n", extra);
    else if (side === "s") this.b.dev(id, along, y, bldg[3] + OUT, "s", extra);
    else if (side === "w") this.b.dev(id, bldg[0] - OUT, y, along, "w", extra);
    else this.b.dev(id, bldg[2] + OUT, y, along, "e", extra);
  }
  // Sprinkler heads on a grid no wider than `spacing`, `skip` lists grid indices to leave out.
  sprinklers(id, name, spacing = 4.0, skip = []) {
    const r = this.rooms[name].rect;
    const w = r[2] - r[0], d = r[3] - r[1];
    const nx = Math.max(1, Math.ceil(w / spacing)), nz = Math.max(1, Math.ceil(d / spacing));
    let k = 0;
    for (let j = 0; j < nz; j++)
      for (let i = 0; i < nx; i++, k++)
        if (!skip.includes(k)) this.top(id, name, r[0] + w * (i + 0.5) / nx, r[1] + d * (j + 0.5) / nz);
  }
  // Ceiling devices spread over a room: n x m.
  spread(id, name, nx, nz, extra = {}) {
    const r = this.rooms[name].rect;
    for (let j = 0; j < nz; j++)
      for (let i = 0; i < nx; i++)
        this.top(id, name, r[0] + (r[2] - r[0]) * (i + 0.5) / nx, r[1] + (r[3] - r[1]) * (j + 0.5) / nz, extra);
  }
  // The way out through a door on a room's side: the exit sign over it, a pull station beside it,
  // an emergency light, and with `B` (the building's outline) a light over it outside.
  wayOut(name, side, along, o = {}) {
    this.side(o.sign ?? "exit_edge", name, side, along, o.h ?? 2.6);
    if (o.pull !== false) this.side(o.pull ?? "pull_wedgeline", name, side, along + (o.dp ?? 1.4), o.ph ?? 1.1);
    if (o.light !== false) this.side(o.lamp ?? "emergency_light_twin_head_white", name, side, along + (o.dl ?? -(o.dp ?? 1.4)), o.lh ?? 2.5);
  }
  // A floor-standing box in this floor's coordinates.
  prop(x0, z0, x1, z1, h, surface = "wood", collide) { this.b.prop([x0, this.y, z0], [x1, this.y + h, z1], surface, collide); }
  // Tables with room for chairs: rows x cols of w x d tops, `h` tall, centred in the rect.
  tables(rect, cols, rows, w, d, h = 0.76, surface = "wood") {
    for (let j = 0; j < rows; j++)
      for (let i = 0; i < cols; i++) {
        const cx = rect[0] + (rect[2] - rect[0]) * (i + 0.5) / cols, cz = rect[1] + (rect[3] - rect[1]) * (j + 0.5) / rows;
        this.prop(cx - w / 2, cz - d / 2, cx + w / 2, cz + d / 2, h, surface);
      }
  }
}
