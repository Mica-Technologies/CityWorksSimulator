// Finds the Godot editor for the other tools: the one that is asked for, else the one GODOT names, else `godot` on
// the path, else where the Windows build is usually unpacked.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
export function findGodot(asked) {
	if (asked || process.env.GODOT) return asked || process.env.GODOT;
	const names = process.platform === 'win32' ? ['godot_console.exe', 'godot.exe'] : ['godot', 'godot4'];
	for (const dir of (process.env.PATH || '').split(path.delimiter)) for (const n of names) {
		const at = path.join(dir, n);
		if (dir && fs.existsSync(at)) return at;
	}
	const usual = path.join(os.homedir(), 'Tools', 'Godot', '4.8', 'Godot_v4.8-stable_win64_console.exe');
	if (fs.existsSync(usual)) return usual;
	console.error('Godot was not found. Put `godot` on the path, name it in GODOT, or give its path as the last argument.');
	process.exit(1);
}
