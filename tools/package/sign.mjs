// Signs a built Mac app again, on a Mac: node tools/package/sign.mjs <folder of the build>
// The maps go into the app after Godot has signed it, which breaks the seal, and macOS calls a downloaded app with a
// broken seal damaged and will not open it at all. Ad hoc: no Apple account is behind it, so macOS still asks before the
// first start. What Godot wrote about the microphone stays.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const dir = process.argv[2], app = fs.readdirSync(dir).find((f) => f.endsWith('.app'));
for (const args of [['--force', '--deep', '--preserve-metadata=entitlements,flags', '--sign', '-'], ['--verify', '--deep', '--strict']]) {
	const r = spawnSync('codesign', [...args, path.join(dir, app)], { encoding: 'utf8' });
	if (r.status !== 0) { console.error(`codesign failed: ${r.error || r.stderr}`); process.exit(1); }
}
console.log(`${app} is signed, ad hoc.`);
