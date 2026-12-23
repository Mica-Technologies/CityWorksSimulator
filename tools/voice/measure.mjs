// Measures the exchanges that the test records: node tools/voice/measure.mjs [folder, .tmp/radio]
// Level, peak, clipped samples, pauses, and how the sound is spread from low to high.
import fs from 'node:fs';
import path from 'node:path';
const dir = process.argv[2] || path.resolve(import.meta.dirname, '../../.tmp/radio');
const db = (x) => +(10 * Math.log10(x + 1e-14)).toFixed(1);
for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.wav'))) {
	const b = fs.readFileSync(path.join(dir, f)), ch = b.readUInt16LE(22), rate = b.readUInt32LE(24);
	let at = 12; while (b.toString('latin1', at, at + 4) !== 'data') at += 8 + b.readUInt32LE(at + 4);
	const n = Math.floor(b.readUInt32LE(at + 4) / 2 / ch), x = Float32Array.from({ length: n }, (_, i) => b.readInt16LE(at + 8 + i * 2 * ch) / 32768);
	let peak = 0, clipped = 0, jump = 0;
	for (let i = 0; i < n; i++) { const v = Math.abs(x[i]); peak = Math.max(peak, v); if (v > 0.999) clipped++; if (i) jump = Math.max(jump, Math.abs(x[i] - x[i - 1])); }
	const step = Math.round(rate / 50), r = [];
	for (let i = 0; i + step <= n; i += step) { let s = 0; for (let k = 0; k < step; k++) s += x[i + k] ** 2; r.push(s / step); }
	const loud = r.filter((v) => v > 1e-4), pauses = [];
	let hush = 0;
	for (const v of r) { if (v < 1e-4) hush++; else { if (hush > 4) pauses.push(hush / 50); hush = 0; } }
	pauses.sort((p, q) => p - q);
	const N = 2048, bands = { '0-200': 0, '200-300': 0, '300-1000': 0, '1000-3400': 0, '3400-5000': 0, '5000+': 0 };
	for (let s = 0; s + N <= n; s += N * 4) {
		const re = Float64Array.from({ length: N }, (_, i) => x[s + i] * (0.5 - 0.5 * Math.cos((2 * Math.PI * i) / N))), im = new Float64Array(N);
		for (let i = 1, j = 0; i < N; i++) { let bit = N >> 1; for (; j & bit; bit >>= 1) j ^= bit; j ^= bit; if (i < j) [re[i], re[j]] = [re[j], re[i]]; }
		for (let len = 2; len <= N; len <<= 1) for (let i = 0; i < N; i += len) for (let k = 0; k < len / 2; k++) { const a = (-2 * Math.PI * k) / len, c = Math.cos(a), d = Math.sin(a), p = i + k, q = p + len / 2, u = re[q] * c - im[q] * d, w = re[q] * d + im[q] * c; re[q] = re[p] - u; im[q] = im[p] - w; re[p] += u; im[p] += w; }
		for (let k = 1; k < N / 2; k++) { const hz = (k * rate) / N, e = re[k] ** 2 + im[k] ** 2; bands[hz < 200 ? '0-200' : hz < 300 ? '200-300' : hz < 1000 ? '300-1000' : hz < 3400 ? '1000-3400' : hz < 5000 ? '3400-5000' : '5000+'] += e; }
	}
	const all = Object.values(bands).reduce((p, q) => p + q, 0);
	console.log(`${f}: ${(n / rate).toFixed(1)} s, speech ${db(loud.reduce((p, q) => p + q, 0) / loud.length)} dBFS, peak ${db(peak ** 2)}, ${clipped} clipped, biggest step ${jump.toFixed(2)}, ${pauses.length} pauses ${pauses[0]} to ${pauses.at(-1)} s, middle ${pauses[pauses.length >> 1]}`);
	console.log('   share by band, dB: ' + Object.entries(bands).map(([k, v]) => `${k} ${db(v / all)}`).join(', '));
}
