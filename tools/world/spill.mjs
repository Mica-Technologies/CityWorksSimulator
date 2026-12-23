// Squares are drawn a street at a time, so every one of them is unfinished until the end. What has been drawn so far
// waits in a file instead of in memory: `flush` puts it there and `load` brings one square back, number for number.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const LEAST = 1000, BLOCK = 1 << 24;      // shorter lists stay where they are; bytes gathered before they are written

export class Spill {
	constructor() {
		this.dir = fs.mkdtempSync(path.join(os.tmpdir(), 'map-'));
		this.fd = fs.openSync(path.join(this.dir, 'squares'), 'w+');
		this.off = 0;
		this.held = [];
		this.heldBytes = 0;
		// However the build ends.
		process.on('exit', () => this.close());
	}

	close() {
		if (this.fd === null) return;
		fs.closeSync(this.fd);
		this.fd = null;
		fs.rmSync(this.dir, { recursive: true, force: true });
	}

	_out(typed) {
		const b = Buffer.from(typed.buffer), at = this.off + this.heldBytes;
		this.held.push(b);
		this.heldBytes += b.length;
		if (this.heldBytes > BLOCK) this._write();
		return at;
	}

	_write() {
		for (const b of this.held) for (let done = 0; done < b.length;) { const n = fs.writeSync(this.fd, b, done, b.length - done, this.off); done += n; this.off += n; }
		this.held = [];
		this.heldBytes = 0;
	}

	_in(Kind, [at, n]) {
		const out = new Kind(n), b = Buffer.from(out.buffer);
		for (let done = 0; done < b.length;) { const got = fs.readSync(this.fd, b, done, b.length - done, at + done); if (!got) throw new Error('the scratch file is short'); done += got; }
		return out;
	}

	flush(chunks) {
		for (const c of chunks.values()) {
			for (const kit of [c.kit, c.far]) for (const s of Object.values(kit.s)) {
				if (s.v.length < LEAST) continue;
				(s.away ||= []).push([[this._out(Float64Array.from(s.v)), s.v.length], [this._out(Int32Array.from(s.i)), s.i.length]]);
				s.before += s.v.length / 10;
				s.v = [];
				s.i = [];
			}
			if (c.faces.length >= LEAST) { (c.away ||= []).push([this._out(Float64Array.from(c.faces)), c.faces.length]); c.faces = []; }
		}
	}

	/** Everything of one square in memory again, in the order it was drawn. */
	load(c) {
		if (this.heldBytes) this._write();
		const join = (Kind, list, last) => { const out = []; for (const q of list) for (const x of this._in(Kind, q)) out.push(x); for (const x of last) out.push(x); return out; };
		for (const kit of [c.kit, c.far]) for (const s of Object.values(kit.s)) {
			if (!s.away) continue;
			s.v = join(Float64Array, s.away.map((q) => q[0]), s.v);
			s.i = join(Int32Array, s.away.map((q) => q[1]), s.i);
			s.before = 0;
			s.away = null;
		}
		if (c.away) { c.faces = join(Float64Array, c.away, c.faces); c.away = null; }
	}
}
