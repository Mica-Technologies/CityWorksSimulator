// Stands in for the Discord program, for tests on a computer that has none. It listens where Discord would and answers as it does.
//   node tools/discord/fake.mjs <where> <log>
// where: a folder, or on Windows how the pipe's name begins. The game looks there with --discord-at=<where>.
// log: gets a line of JSON for each message: {op, body, raw}, raw in hexadecimal. It begins with {"op":"ready"}.
//   --refuse   knows no application, and says so
//   --deaf     takes the call and says nothing
//   --ping     asks after the game before each answer
import fs from 'node:fs';
import net from 'node:net';
import path from 'node:path';
const [where, log] = process.argv.slice(2).filter((a) => !a.startsWith('--')), refuse = process.argv.includes('--refuse'), deaf = process.argv.includes('--deaf'), ping = process.argv.includes('--ping');
const at = process.platform === 'win32' ? `\\\\.\\pipe\\${where}discord-ipc-0` : path.join(where, 'discord-ipc-0');
const note = (what) => fs.appendFileSync(log, JSON.stringify(what) + '\n');
const frame = (op, what) => {
	const body = Buffer.from(JSON.stringify(what)), head = Buffer.alloc(8);
	head.writeUInt32LE(op, 0);
	head.writeUInt32LE(body.length, 4);
	return Buffer.concat([head, body]);
};
if (process.platform !== 'win32') fs.rmSync(at, { force: true });
net.createServer((s) => {
	let had = Buffer.alloc(0);
	s.on('error', () => {});
	s.on('close', () => note({ op: 'gone' }));
	s.on('data', (d) => {
		had = Buffer.concat([had, d]);
		while (had.length >= 8 && had.length >= 8 + had.readUInt32LE(4)) {
			const op = had.readUInt32LE(0), raw = had.subarray(0, 8 + had.readUInt32LE(4)), body = JSON.parse(raw.subarray(8));
			had = had.subarray(raw.length);
			note({ op, body, raw: raw.toString('hex') });
			if (op === 4 || deaf) continue;
			if (ping) s.write(frame(3, { asked: true }));
			if (op === 0 && refuse) { s.end(frame(2, { code: 4000, message: 'Invalid Client ID' })); continue; }
			if (op === 0) s.write(frame(1, { cmd: 'DISPATCH', evt: 'READY', data: { v: 1 }, nonce: null }));
			else if (op === 3) s.write(frame(4, body));
			else if (op === 1) s.write(frame(1, { cmd: body.cmd, evt: null, data: body.args.activity, nonce: body.nonce }));
		}
	});
}).listen(at, () => note({ op: 'ready' }));
// Nobody should have to look for it afterwards.
setTimeout(() => process.exit(0), 300000);
