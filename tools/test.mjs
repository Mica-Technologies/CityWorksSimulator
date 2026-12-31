// Imports the project, loads every script and runs the tests that need no screen:
//   node tools/test.mjs [path to the Godot console program] [how many at a time]
//     --only=fuel,metro    only the parts whose names begin so
//     --shard=2/6          one share of six, for a computer that has five others to help it
//     --list               says what would run, and runs nothing
//     --dice=new           other dice than usual, as every night: a part that fails says how to have the same ones again
//     --dice=1234          these dice. Without it a part has its own, always the same
//     --part=tow           this part only, and not others that begin so
//     --repeat=4           each part so many times, every other time on a slow computer, and says which of them went alike
//     --map=mesaquieta     what is run on that map, which has to be in game/maps. Without it, all the rest: those use the first map
//   node tools/test.mjs --report=<folder>   one table of what the shares left there; fails if a part failed or is missing
//   node tools/test.mjs --compare=<folder>,<folder>   whether every part went alike in two runs, by what each left there
//   node tools/test.mjs --learn=<folder>    keeps their times in tools/test-times.json, which is what makes the shares even
// The walk-throughs need a graphics card: see docs/testing.md.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawn } from 'node:child_process';
import { findGodot } from './godot.mjs';
const root = path.resolve(import.meta.dirname, '..'), logs = path.join(root, 'export', 'test-logs'), TIMES = path.join(root, 'tools', 'test-times.json');
const flags = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => { const i = a.indexOf('='); return i < 0 ? [a.slice(2), ''] : [a.slice(2, i), a.slice(i + 1)]; }));
const [asked, width] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
for (const k in flags) if (!['only', 'shard', 'list', 'report', 'learn', 'map', 'dice', 'part', 'repeat', 'compare'].includes(k)) { console.error(`No such option: --${k}`); process.exit(1); }
const wide = Number(width) || Math.max(1, Math.floor(os.availableParallelism() / 2));
const [share, shares] = 'shard' in flags ? flags.shard.split('/').map(Number) : [1, 1];
if (!(share >= 1 && share <= shares)) { console.error('--shard is one of so many: --shard=2/6'); process.exit(1); }
const onGitHub = !!process.env.GITHUB_ACTIONS;
// Godot goes on after a script error and still leaves with 0, so what it says counts too.
const WRONG = /SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|^FAIL/m;
const TOO_LONG = 'Stopped: it took too long.';
// Every part has dice of its own, and they fall alike each time: see scripts/core/dice.gd.
if (flags.dice !== undefined && flags.dice !== 'new' && !/^\d+$/.test(flags.dice)) { console.error('--dice is a number, or new'); process.exit(1); }
const dice = (name) => {
	if (flags.dice) return flags.dice === 'new' ? crypto.randomInt(1, 1e9) : Number(flags.dice);
	let n = 0;
	for (const c of name) n = (n * 31 + c.charCodeAt(0)) % 999999937;
	return n + 1;
};
const again = (name, n) => `The same again: node tools/test.mjs${flags.map ? ` --map=${flags.map}` : ''} --part=${name} --dice=${n}`;
// How long a step is must not depend on the computer either. The real time is for two games that talk to each other, for sound that is
// recorded and measured, which comes at the pace of the sound card, and for the part that tries many frame rates itself.
const LIVE = /^((together|district-together|share-city|discord).*|sounds|sirens|radio|smooth)$/;
const thrown = (name, args, n) => {
	const all = [...args], i = all.indexOf('--');
	if (i < 0) return all;
	all.splice(i + 1, 0, `--dice=${n}`, ...(LIVE.test(name) ? ['--dice-live'] : []));
	return all.includes('--fixed-fps') || LIVE.test(name) ? all : ['--fixed-fps', '60', ...all];
};
// Whether two runs went alike: what a part says, without the numbers of a line that tells how fast the computer was, and where all its dice ended,
// which nobody sees and which shows a difference long before anything fails.
const plain = (text) => text.split('\n').filter((l) => l.trim() && !/leaked|at exit|^DICE|^WARNING|^\s+at: |^Godot Engine/.test(l)).map((l) => (/(\d ?|\b)(ms|us|µs|microseconds|milliseconds|KB a second)\b/.test(l) ? l.replace(/longest step.*/, '').replace(/[\d.]+/g, '#') : l.replace(/fps \d+/, 'fps #'))).join('\n');
const trace = (text) => ({ said: crypto.createHash('sha1').update(plain(text)).digest('hex').slice(0, 8), dice: text.match(/^DICE end: (.*)$/m)?.[1] ?? 'none' });
const done = [];         // what ran: its name, whether it passed, its seconds, and the lines that say what went wrong
// A part is run once. One that fails now and then has a fault, in the game or in the test, and trying again would hide it.
const run = (name, args, { minutes = 20, program = godot, before = ['--headless', '--path', path.join(root, 'game')], slow = null, as = name } = {}) => new Promise((end) => {
	const own = program === godot, n = own ? dice(name) : 0, all = [...before, ...(own ? thrown(name, args, n) : args)];
	const t = Date.now(), p = slow ? spawn(slow[0], [...slow.slice(1), program, ...all]) : spawn(program, all);
	let text = '';
	const stop = setTimeout(() => { text += `\n${TOO_LONG}\n`; p.kill('SIGKILL'); }, minutes * 60000);
	for (const s of [p.stdout, p.stderr]) s.setEncoding('utf8').on('data', (d) => { text += d; });
	p.on('error', (e) => { text += e; });
	p.on('close', (code, signal) => {
		clearTimeout(stop);
		fs.writeFileSync(path.join(logs, as + '.log'), text);
		const ok = code === 0 && !WRONG.test(text), seconds = Math.round((Date.now() - t) / 1000);
		const lines = text.split('\n').filter((l) => l.trim() && !/leaked|at exit/.test(l));
		let why = [];
		if (!ok) {
			why = lines.filter((l) => WRONG.test(l) || l === TOO_LONG).slice(0, 12);
			// Killed from outside is most often a computer that ran out of memory. The part's own last words come with it.
			if (signal && !why.includes(TOO_LONG)) why.push(`Stopped by ${signal}: the computer may have run out of memory.`);
			if (!why.length) why = [`Left with ${code}.`, ...lines.slice(-6)];
			if (own && all.includes(`--dice=${n}`)) why.push(again(name, n));
		}
		console.log(`${ok ? 'ok  ' : 'FAIL'}  ${as}  (${seconds} s)`);
		if (!ok) {
			console.log(lines.slice(-40).map((l) => '      ' + l).join('\n'));
			if (own) console.log('      ' + why.at(-1));
			if (onGitHub) console.log(`::error title=${name}::${why.join('\n').replace(/%/g, '%25').replace(/\r/g, '').replace(/\n/g, '%0A')}`);
		}
		done.push({ name: as, ok, seconds, why, ...(own && trace(text)) });
		end(ok);
	});
});
// What a test or a trade lists in its own script is read from there, so that a new kind of job is tested without a word here.
const source = (f) => fs.readFileSync(path.join(root, 'game', 'scripts', f), 'utf8');
const listed = (f, start) => {
	const text = source(f), from = text.indexOf(start), names = [];
	// The keys of the outer {...} or the first word of each [...] in the outer [...].
	for (let i = from < 0 ? text.length : from + start.length - 1, deep = 0, word = null; i < text.length; i++) {
		const c = text[i];
		if (c === '"' || c === "'") {
			let end = i + 1;
			while (text[end] !== c) end += text[end] === '\\' ? 2 : 1;
			word = text.slice(i + 1, end);
			if (start.endsWith('[') && deep === 2 && text[i - 1] === '[') names.push(word);
			i = end;
		} else if (c === ':' && deep === 1 && start.endsWith('{')) names.push(word);
		else if ('[{'.includes(c)) deep++;
		else if (']}'.includes(c) && !--deep) break;
	}
	return names;
};
const some = (names, what) => { if (!names.length) throw new Error(`tools/test.mjs no longer finds ${what}`); return names; };
const groups = (l, n) => Array.from({ length: Math.ceil(l.length / n) }, (_, i) => l.slice(i * n, i * n + n));
const jobs = [];
for (const p of ['rules', 'fuzz0', 'fuzz1', 'fuzz2', 'map']) jobs.push(['engine-' + p, ['res://scenes/engine_test.tscn', '--', '--test', p]]);
jobs.push(['trash', ['res://scenes/trash_test.tscn', '--', '--test']]);
jobs.push(['round', ['res://scenes/round_test.tscn', '--', '--test']]);
jobs.push(['bus', ['res://scenes/bus_test.tscn', '--', '--test']]);
jobs.push(['needs', ['res://scenes/needs_test.tscn', '--', '--test']]);
jobs.push(['fuel', ['res://scenes/fuel_test.tscn', '--', '--test']]);
jobs.push(['fuel-city', ['res://scenes/fuel_test.tscn', '--', '--test', '--city']]);
jobs.push(['skips', ['res://scenes/skips_test.tscn', '--', '--test']]);
for (const [n, t] of [['medic', 'medic'], ['others', 'fire,engine,police,tow']]) jobs.push(['fuel-arrive-' + n, ['res://scenes/fuel_test.tscn', '--', '--test', '--arrive', `--trade=${t}`]]);
jobs.push(['dispatch', ['res://scenes/dispatch_test.tscn', '--', '--test']]);
jobs.push(['yards', ['res://scenes/yard_test.tscn', '--', '--test']]);
for (const t of ['power,bus', 'tow,engine,police,sweep,parking', 'sanitation,snow,zone,road', 'medic', 'signal']) jobs.push(['rescue-' + t.split(',')[0], ['res://scenes/rescue_test.tscn', '--', '--test', '--trade=' + t]]);
jobs.push(['set-down', ['res://scenes/set_down_test.tscn', '--', '--test']]);
jobs.push(['slide', ['--fixed-fps', '60', 'res://scenes/slide_test.tscn', '--', '--test']]);
jobs.push(['ground', ['res://scenes/ground_test.tscn', '--', '--test']]);
jobs.push(['shop', ['res://scenes/shop_test.tscn', '--', '--test']]);
jobs.push(['net-wire', ['res://scenes/net_wire_test.tscn', '--', '--test']]);
jobs.push(['discord', ['res://scenes/discord_test.tscn', '--', '--test']]);
jobs.push(['paving-mat', ['res://scenes/paving_mat_test.tscn', '--', '--test']]);
for (const t of ['paving', 'road', 'sanitation', 'police']) jobs.push(['street-' + t, ['res://scenes/street_test.tscn', '--', '--test', '--trade=' + t]]);
for (const p of ['when,signal,fire,water,paving,radio,cell', 'power,dispatch,medic,road,snow,sweep,sanitation,engine,police,bus,zone,metro,tow']) jobs.push(['saving-' + p.split(',')[0], ['res://scenes/save_test.tscn', '--', '--test', `--only=${p}`]]);
jobs.push(['saving-play', ['--', '--auto=saving']]);
jobs.push(['free-roam', ['--', '--auto=free-roam']]);
jobs.push(['minimap', ['--', '--auto=minimap']]);
jobs.push(['lessons', ['--', '--auto=lessons']]);
jobs.push(['scroll', ['--', '--auto=scroll']]);
jobs.push(['menus', ['--', '--auto=menus']]);
jobs.push(['music', ['--', '--auto=hour', '--only=music,music_gone', '--quality=0', '--tally=1']]);
// The first lesson of each trade, come up to from 300 m off: the walk-through's step doesn't flip and its mark doesn't go away.
for (const t of ['signal', 'fire', 'power', 'water', 'paving', 'sanitation', 'bus', 'road', 'snow', 'sweep', 'tow', 'radio', 'cell', 'engine', 'medic', 'police', 'parking', 'zone', 'metro']) jobs.push(['marks-' + t, ['--', '--auto=marks', '--trade=' + t]]);
jobs.push(['hour', ['--', '--auto=hour', '--only=settings,career,pages,leaving,pad,map,first,words,cost']]);
for (const t of ['signal,fire,power,water,paving,sanitation', 'bus,road,snow,tow,radio,cell', 'dispatch,engine,medic,police,zone,metro']) jobs.push(['hour-view-' + t.split(',')[0], ['--', '--auto=hour', '--only=hud', `--trade=${t}`]]);
jobs.push(['medic', ['res://scenes/medic_test.tscn', '--', '--test']]);
jobs.push(['utilities', ['res://scenes/utility_test.tscn', '--', '--test']]);
// That a truck can stand where its work is within reach, wherever the map puts it: a part of the city each time.
// The bucket truck of the power company is `places`, below.
for (const t of ['signal', 'engine', 'water', 'cell', 'radio']) jobs.push(['reach-' + t, ['res://scenes/reach_test.tscn', '--', '--test', '--trade=' + t]]);
jobs.push(['road', ['res://scenes/road_test.tscn', '--', '--test']]);
// Its steps are 480 a second, and it looks at each of them.
jobs.push(['tow', ['--fixed-fps', '480', 'res://scenes/tow_test.tscn', '--', '--test']]);
jobs.push(['tow-city', ['res://scenes/tow_test.tscn', '--', '--test', '--city=all']]);
jobs.push(['tow-called', ['res://scenes/tow_test.tscn', '--', '--test', '--city=called']]);
for (const what of ['hand', 'parked', 'ticketed']) jobs.push(['tow-' + what, ['res://scenes/tow_test.tscn', '--', '--test', `--city=${what}`]]);
// ['bike', 561] belongs here too, once nobody comes out of the corner into the shared lane there while it is the others' turn: about 1 run in 13.
for (const [k, seed] of [['illegal', 803]]) jobs.push([`tow-seed-${k}`, ['--fixed-fps', '30', '--', '--auto=resume', '--trade=tow', `--only=${k}`, `--seed=${seed}`, '--at=lever_winch_a']]);
for (const [how, k] of [['behind', 'illegal'], ['askew', 'crash2'], ['edge', 'illegal']]) jobs.push(['tow-stop-' + how, ['res://scenes/tow_test.tscn', '--', '--test', `--city=${k}`, '--work', `--stop=${how}`]]);
jobs.push(['tow-wrecker', ['res://scenes/tow_test.tscn', '--', '--test', '--city=illegal', '--work', '--sort=wrecker']]);
jobs.push(['tow-wrecker-crash', ['res://scenes/tow_test.tscn', '--', '--test', '--city=crash', '--work', '--sort=wrecker']]);
jobs.push(['tow-wrecker-two', ['res://scenes/tow_test.tscn', '--', '--test', '--city=crash2', '--work', '--sort=wrecker']]);
jobs.push(['tow-layout', ['--fixed-fps', '30', 'res://scenes/tow_test.tscn', '--', '--test', '--city=all', '--layout', '--seeds=3']]);
for (const k of some(listed('tow/tow_trade.gd', 'const KINDS := {'), 'the kinds of tow call')) jobs.push(['tow-' + k, ['res://scenes/tow_test.tscn', '--', '--test', `--city=${k}`, '--work']]);
jobs.push(['metro', ['res://scenes/metro_test.tscn', '--', '--test']]);
for (const p of ['first', 'relief', 'door', 'held', 'alarm', 'slow', 'brake', 'power', 'weft', 'turn', 'red', 'ride', 'ways', 'lifts']) jobs.push(['metro-' + p, ['--fixed-fps', '10', 'res://scenes/metro_city_test.tscn', '--', '--test', `--part=metro_${p}`]]);
for (const [p, n] of [['downtown', 5], ['blocked', 3], ['corner', 1], ['flash', 1], ['lefts', 1]]) jobs.push(['pass-' + p, ['res://scenes/pass_test.tscn', '--', '--test', `--only=${p}`, `--seeds=${n}`]]);
jobs.push(['cones-laid', ['res://scenes/bucket_test.tscn', '--', '--test', '--part=lay']]);
jobs.push(['cones-reach', ['res://scenes/bucket_test.tscn', '--', '--test', '--part=reach']]);
for (const p of [0, 1]) jobs.push(['cones-traffic-' + p, ['res://scenes/bucket_test.tscn', '--', '--test', '--part=drive', '--sites=4', '--minutes=3', `--half=${p}`]]);
jobs.push(['cones-city', ['--fixed-fps', '30', '--', '--auto=cones']]);
jobs.push(['zone', ['res://scenes/zone_test.tscn', '--', '--test']]);
for (const p of ['walk,shoulder,onelane,shift,lane', 'inspect,inspect,takedown,mobile', 'inspect:wind,inspect:hit,inspect:moved,inspect:wind,inspect:hit,inspect:moved', 'flag', 'flag:ambulance', 'flag:uneven', 'flag_busy']) jobs.push(['street-zone-' + p.split(',')[0].replace(':', '-'), ['res://scenes/street_test.tscn', '--', '--test', '--trade=zone', `--only=${p}`]]);
jobs.push(['hydrants', ['--fixed-fps', '30', '--', '--auto=hydrants']]);
// The yards of shipping containers, their numbers and what is drawn of them.
jobs.push(['containers', ['res://scenes/containers_test.tscn', '--', '--test']]);
jobs.push(['world', ['res://scenes/world_test.tscn', '--', '--test']]);
jobs.push(['firefighting', ['res://scenes/engine_company_test.tscn', '--', '--test']]);
jobs.push(['sweep', ['res://scenes/sweep_test.tscn', '--', '--test']]);
jobs.push(['plow', ['res://scenes/plow_test.tscn', '--', '--test']]);
// A small town of its own beside the city, built below: see tools/world/maps/testflat.mjs.
const TOWN = path.join(root, '.tmp', 'maps');
jobs.push(['world-testlook', ['res://scenes/world_test.tscn', '--', '--test', '--map=testlook', `--maps=${TOWN}`]]);
// Which jobs come in over a career, in every trade, and how soon the same again.
jobs.push(['draw', ['res://scenes/draw_test.tscn', '--', '--test']]);
// Careers that released versions saved: see tests/saves.
jobs.push(['old-saves', ['res://scenes/old_saves_test.tscn', '--', '--test']]);
jobs.push(['maps', ['res://scenes/maps_test.tscn', '--', '--test', `--maps=${TOWN}`]]);
// The test district of the wide streets, where the signals have the hardware of the Southwest: see tools/world/maps/southwest_test.mjs.
const DISTRICT = path.join(root, '.tmp', 'district'), west = ['--map=southwest_test', `--maps=${DISTRICT}`];
jobs.push(['district-signals', ['res://scenes/swsignal_test.tscn', '--', '--test', ...west]]);
jobs.push(['district-world', ['res://scenes/world_test.tscn', '--', '--test', ...west]]);
for (let p = 0; p < 3; p++) jobs.push(['district-walk-' + p, ['--fixed-fps', '30', '--', `--auto=west_${p}`, ...west]]);
jobs.push(['parking', ['res://scenes/parking_test.tscn', '--', '--test']]);
jobs.push(['school', ['res://scenes/school_test.tscn', '--', '--test']]);
jobs.push(['crossing', ['res://scenes/crossing_test.tscn', '--', '--test']]);
jobs.push(['hybrid', ['res://scenes/hybrid_test.tscn', '--', '--test']]);
for (const p of ['tickets', 'tickets_b', 'tickets_forms', 'tickets_wrong', 'warden']) jobs.push([p, ['--fixed-fps', '30', '--', '--auto=' + p]]);
jobs.push(['sweep_officer', ['--', '--auto=sweep_officer']]);
jobs.push(['curb', ['res://scenes/curb_test.tscn', '--', '--test']]);
jobs.push(['strollers', ['res://scenes/strollers_test.tscn', '--', '--test']]);
// The same town with buried power lines and wet hydrants: see tools/world/maps/testdry.mjs.
const DRY = path.join(root, '.tmp', 'dry');
jobs.push(['dry', ['res://scenes/dry_test.tscn', '--', '--test', '--map=testdry', `--maps=${DRY}`]]);
jobs.push(['power-tools', ['res://scenes/power_tool_test.tscn', '--', '--test']]);
jobs.push(['smooth', ['res://scenes/smooth_test.tscn', '--', '--test']]);
jobs.push(['bike-flow', ['res://scenes/bike_flow_test.tscn', '--', '--test']]);
jobs.push(['bike', ['res://scenes/bike_test.tscn', '--', '--test']]);
jobs.push(['bike-racks', ['res://scenes/bike_test.tscn', '--', '--test', '--racks']]);
jobs.push(['police', ['res://scenes/police_test.tscn', '--', '--test']]);
jobs.push(['police-track', ['res://scenes/police_test.tscn', '--', '--test', '--track=300']]);
jobs.push(['sounds', ['res://scenes/sounds_test.tscn', '--', '--test']]);
jobs.push(['speech', ['res://scenes/speech_test.tscn', '--', '--test']]);
jobs.push(['sirens', ['res://scenes/siren_test.tscn', '--', '--test']]);
jobs.push(['skids', ['res://scenes/skid_test.tscn', '--', '--test']]);
jobs.push(['player-crash', ['res://scenes/player_crash_test.tscn', '--', '--test']]);
// Who comes when the radio sends somebody to a place near the player.
for (const p of ['signal,before,job', 'taken', 'close,feeder', 'cones,return', 'flash,run,boxed', 'crash,words,desk', 'wires', 'ladder']) jobs.push(['seen-calls-' + p.split(',')[0], ['--fixed-fps', '30', 'res://scenes/seen_test.tscn', '--', '--test', `--only=${p}`]]);
for (let p = 0; p < 4; p++) jobs.push(['timing-' + p, ['res://scenes/timing_test.tscn', '--', '--test', `--part=${p}`]]);
for (let p = 0; p < 6; p++) jobs.push(['jobs-' + p, ['res://scenes/job_test.tscn', '--', '--test', `--part=${p}`, '--parts=6']]);
// Every kind of signal call, done in the city by its own walk-through and by nothing else.
for (let p = 0; p < 6; p++) jobs.push(['walk-signal-' + p, ['--fixed-fps', '30', '--', `--auto=walk_${p}`]]);
jobs.push(['walk-signal-bike', ['--fixed-fps', '30', '--', '--auto=walk_bike']]);
jobs.push(['walk-signal-swap', ['--fixed-fps', '30', '--', '--auto=walk_swap']]);
jobs.push(['walk-signal-quiet', ['--fixed-fps', '30', '--', '--auto=walk_quiet']]);
jobs.push(['walk-signal-masts', ['--fixed-fps', '30', '--', '--auto=walk_masts']]);
jobs.push(['walk-signal-cranes', ['--fixed-fps', '30', '--', '--auto=walk_cranes']]);
jobs.push(['walk-signal-borders', ['--fixed-fps', '30', '--', '--auto=walk_borders']]);
for (const s of ['span', 'arm']) jobs.push(['walk-signal-housings-' + s, ['--fixed-fps', '30', '--', '--auto=walk_housings', '--style=' + s]]);
jobs.push(['walk-signal-left', ['--fixed-fps', '30', '--', '--auto=walk_left']]);
jobs.push(['walk-signal-rail', ['--fixed-fps', '30', '--', '--auto=walk_rail']]);
jobs.push(['walk-signal-flasher', ['--fixed-fps', '30', '--', '--auto=walk_flasher']]);
jobs.push(['walk-signal-hybrid', ['--fixed-fps', '30', '--', '--auto=walk_hybrid']]);
jobs.push(['walk-signal-school', ['--fixed-fps', '30', '--', '--auto=walk_school']]);
jobs.push(['walk-signal-stop', ['--fixed-fps', '30', '--', '--auto=walk_stop']]);
jobs.push(['walk-signal-crossing', ['--fixed-fps', '30', '--', '--auto=walk_crossing']]);
jobs.push(['walk-signal-wire', ['--fixed-fps', '30', '--', '--auto=walk_old']]);
jobs.push(['signal-pole-far', ['--fixed-fps', '30', '--', '--auto=pole_far']]);
for (const p of ['heads', 'buttons']) jobs.push(['walk-' + p, ['--fixed-fps', '30', '--', '--auto=walk_' + p]]);
// The garbage truck's first calls in their other forms.
for (const f of ['trash:party', 'trash:cleanout', 'trash:moveout', 'haul:latch', 'jam:stop', 'jam:low']) jobs.push(['trash-' + f.replace(':', '-'), ['--fixed-fps', '30', '--', '--auto=trash_forms', '--only=' + f]]);
// The paving company's jobs in the same way: the small ones, a lane laid over, and one milled and laid again.
for (const [n, p] of [['small', 'paving'], ['overlay', 'paving_b'], ['mill', 'paving_c'], ['forms', 'paving_forms']]) jobs.push(['walk-paving-' + n, ['--fixed-fps', '30', '--', `--auto=${p}`]]);
// The road crew and the plow, each kind of job from the yard to the report.
for (const p of ['road', 'road_sign', 'road_paint', 'road_cut', 'road_more', 'road_forms', 'road_debris', 'road_day', 'plow', 'plow_b', 'plow_storm', 'plow_forms', 'plow_digs', 'plow_day']) jobs.push(['walk-' + p.replace('_', '-'), ['--fixed-fps', '60', '--', `--auto=${p}`]]);
// And every point of a cabinet that the meter has to get at.
jobs.push(['signal-points', ['--fixed-fps', '30', '--', '--auto=probes']]);
jobs.push(['premises', ['res://scenes/premises_test.tscn', '--', '--test']]);
jobs.push(['ready', ['res://scenes/ready_test.tscn', '--', '--test']]);
jobs.push(['start', ['res://scenes/start_test.tscn', '--', '--test']]);
jobs.push(['kept', ['res://scenes/kept_test.tscn', '--', '--test']]);
jobs.push(['flashers', ['res://scenes/flasher_test.tscn', '--', '--test']]);
jobs.push(['stop-lights', ['res://scenes/stop_lights_test.tscn', '--', '--test']]);
jobs.push(['looks', ['res://scenes/looks_test.tscn', '--', '--test']]);
jobs.push(['looks-city', ['res://scenes/looks_test.tscn', '--', '--test', '--city']]);
jobs.push(['radio', ['res://scenes/radio_test.tscn', '--', '--test']]);
jobs.push(['radio-system', ['res://scenes/radio_net_test.tscn', '--', '--test']]);
jobs.push(['share', ['res://scenes/share_test.tscn', '--', '--test']]);
const sharing = 'tests/share_city_test.gd', shared = listed(sharing, 'const TRADES := {');
if (!shared.length) shared.push(...listed(sharing, 'for t: Array in ['));
for (const p of [...groups(some(shared, 'the trades of share_city_test'), 3), ['fire'], ['far'], ['seen']]) jobs.push(['share-city-' + p[0], ['res://scenes/share_city_test.tscn', '--', '--test', `--only=${p}`]]);
// Two games at once, one of them the host's: a call done by the second, who leaves on the way and comes back to it.
jobs.push(['together', ['--', '--auto=together', '--trade=water', '--leave=8']]);
jobs.push(['together-same', ['--', '--auto=together', '--trade=water', '--same', '--leave=8']]);
// What stands in the street there takes longest to build: whoever joined was once taken for gone meanwhile.
jobs.push(['together-cell', ['--', '--auto=together', '--trade=cell', '--only=radio', '--every=6']]);
jobs.push(['together-signal', ['--', '--auto=together', '--trade=signal']]);
// One changes the batteries of a signal's backup, leaves in the middle and comes back. The other stands by and sees each step.
jobs.push(['district-together', ['--', '--auto=together', '--trade=signal', '--host=road', '--only=bbs', '--every=1', '--leave=8', ...west]]);
// One sweeps, and the other goes ahead as the parking officer.
jobs.push(['together-officer', ['--', '--auto=together', '--trade=sweep', '--only=route', '--host=parking', '--seed=2']]);
jobs.push(['together-late', ['--', '--auto=together', '--trade=water', '--late=8']]);
jobs.push(['bus-city', ['res://scenes/bus_city_test.tscn', '--', '--test', '--part=bus']]);
// A trip round a closed street, the longest there is: a slow computer needs more than the usual time for it.
jobs.push(['bus-city-detour', ['--fixed-fps', '30', 'res://scenes/bus_city_test.tscn', '--', '--test', '--part=bus_b', '--only=detour'], { minutes: 20 }]);
for (const p of groups([...some(listed('medic/medic_kit.gd', 'const KINDS := {'), 'the kinds of medical call'), 'others'], 4)) jobs.push(['medic-city-' + p[0], ['res://scenes/medic_city_test.tscn', '--', '--test', `--only=${p}`]]);
// What the least computer has to draw, counted without a screen: the budget is 1.5 million, and a tenth more is for the traffic
// that happens to be about.
jobs.push(['low-budget', ['--', '--auto=shots', `--shot=${path.join(root, 'tools', 'low_views.json')}`, '--quality=0', '--tally=1', '--most=1650']]);
// The same inside the largest buildings one can go into. What is behind a wall counts too: the count knows no walls.
jobs.push(['inside-budget', ['--', '--auto=shots', `--shot=${path.join(root, 'tools', 'inside_views.json')}`, '--quality=0', '--tally=1', '--most=1800']]);
jobs.push(['building-count', ['res://scenes/building_count.tscn', '--', '--test']]);
// A trade that puts its own job away when the game is saved says so with pack_job. The others start the job over, and
// this test is not for them yet: --list names them.
const scripts = fs.readdirSync(path.join(root, 'game', 'scripts'), { recursive: true }).filter((f) => f.endsWith('.gd')).map((f) => [f, source(f)]);
// Its own, or that of the trade it is made from. The one in Crew itself only says that there is none.
const packs = (text) => {
	const base = text.match(/^extends (\w+)/m)?.[1], of = base && base !== 'Crew' && scripts.find(([, q]) => new RegExp(`^class_name ${base}$`, 'm').test(q));
	return /^func pack_job/m.test(text) || (of ? packs(of[1]) : false);
};
const resumes = (t) => scripts.some(([f, text]) => (new RegExp(`^\\tid = "${t}"$`, 'm').test(text) || (t === 'signal' && path.basename(f) === 'jobs.gd')) && packs(text));
const later = [];
const text = fs.readFileSync(path.join(root, 'game', 'scripts', 'tests', 'resume_play.gd'), 'utf8').split('const KINDS := {')[1].split('\n}')[0];
for (const t of some(listed('tests/resume_play.gd', 'const KINDS := {'), 'the trades of --auto=resume')) {
	// A whole bus trip meets too much traffic to go twice alike.
	// Three kinds of job at a time: nine in a row took a slow computer more than ten minutes.
	const kinds = [...(text.match(new RegExp(`"${t}": \\[([^\\]]*)\\]`))?.[1] ?? '').matchAll(/"([\w:]+)"/g)].map((m) => m[1]);
	for (let i = 0; resumes(t) && i < Math.max(1, kinds.length); i += 3) {
		const few = kinds.length > 4 ? [`--only=${kinds.slice(i, i + 3).join('+')}`] : [];
		jobs.push([`resume-${t}${few.length ? '-' + (i / 3 + 1) : ''}`, ['--fixed-fps', '30', '--', '--auto=resume', '--trade=' + t, ...few, ...(t === 'bus' ? ['--stops=3'] : [])]]);
		if (!few.length) break;
	}
	if (!resumes(t)) later.push(t);
	// Two jobs in one day, the second taken where the first one ended.
	jobs.push(['again-' + t, ['--fixed-fps', '30', '--', '--auto=resume', '--again', '--trade=' + t, ...(t === 'bus' ? ['--stops=3'] : [])]]);
}
// Fire calls, each played through by the walk-through: the engine's day above has false alarms only.
for (const [a, b] of [['room_fire', 'pipe'], ['car_fire', 'wires'], ['medical', 'room_fire']]) jobs.push(['engine-' + a, ['--fixed-fps', '30', '--', '--auto=resume', '--again', '--trade=engine', `--only=${a}+${b}`]]);
// The life safety trade and the police detail by the walk-through alone, and what their players see from close by. Without
// a screen they take no pictures.
for (const p of ['alarm', 'alarm_b', 'alarm_d', 'look_people', 'look_siren', 'look_flush', 'look_crash', 'look_slide']) jobs.push(['play-' + p, ['--fixed-fps', '30', '--', '--auto=' + p]]);
for (const p of groups(some(listed('tests/alarm_test.gd', 'const PLACES := {'), 'the buildings of --auto=alarm_e'), 3)) jobs.push(['play-alarm_e-' + p[0], ['--fixed-fps', '30', '--', '--auto=alarm_e', `--place=${p}`]]);
for (const k of ['dark', 'crash', 'flagger', 'gates', 'school', 'disabled', 'letout', 'radar']) jobs.push(['play-police-' + k, ['--', '--auto=' + ({ dark: 'police', crash: 'police_b', flagger: 'police_b', gates: 'police_b' }[k] ?? 'police_c'), '--only=' + k]]);
// A crash round the corner from where the officer begins the day, with the car still standing there.
jobs.push(['play-police-disabled-more', ['--fixed-fps', '30', '--', '--auto=police_d']]);
jobs.push(['play-police-crash-near', ['--', '--auto=police_b', '--only=crash', '--corner=Granite Street at South Myrtle Street']]);
// And a run on the metro the morning after one that was left in the yard and taken up again.
jobs.push(['again-metro-resumed', ['--fixed-fps', '30', '--', '--auto=resume', '--again', '--trade=metro', '--at=cars', '--night']]);
// Careers of the first pre-release, each left in the middle of a job.
jobs.push(['old-saves-lefts', ['res://scenes/lefts_saves_test.tscn', '--', '--test']]);
jobs.push(['old-saves-eyes', ['res://scenes/lefts_saves_test.tscn', '--', '--test', '--eyes']]);
jobs.push(['old-saves-first', ['--fixed-fps', '30', '--', '--auto=resume', '--old']]);
// The whole sweep takes too long to do each time. Without --sample the test would do just that.
if (source('tests/utility_test.gd').includes('"sample"')) jobs.push(['places', ['res://scenes/utility_test.tscn', '--', '--test', '--places', '--sample=40']]);

// The other cities one can play in: two jobs of every trade that the city has, the lessons, the menus and the ways there, and what
// the least computer has to draw. The names of these parts begin with the map's.
const CITIES = ['mesaquieta'], away = [];
for (const id of CITIES) {
	const on = `--map=${id}`, plain = fs.readFileSync(path.join(root, 'tools', 'world', 'maps', `${id}.mjs`), 'utf8');
	const offered = plain.match(/^\ttrades: \[([^\]]*)\]/m)?.[1].match(/\w+/g);
	const add = (name, args, how) => away.push([`${id}-${name}`, [...args, on], how]);
	for (const [n, a] of jobs) {
		const t = n.match(/^again-(\w+)$/)?.[1];
		if (t && (!offered || offered.includes(t))) add(n, a);
	}
	for (const n of ['lessons', 'free-roam', 'minimap', 'places', 'ready', 'containers', 'school', 'crossing', 'hybrid', 'cones-laid', 'cones-reach', 'cones-traffic-0', 'cones-traffic-1', 'cones-city', 'seen-calls-taken', 'seen-calls-close']) add(n, jobs.find(([j]) => j === n)[1]);
	if (/^\tolder: \[/m.test(plain)) { add('walk-old', ['--fixed-fps', '30', '--', '--auto=walk_old']); add('old-saves-eyes', ['res://scenes/lefts_saves_test.tscn', '--', '--test', '--eyes']); }
	add('low-budget', ['--', '--auto=shots', `--shot=${path.join(root, 'tools', `low_views_${{ mesaquieta: 'mesa' }[id]}.json`)}`, '--quality=0', '--tally=1', '--most=1650']);
}
if ('map' in flags) {
	if (!CITIES.includes(flags.map)) { console.error(`--map is one of ${CITIES.join(', ')}`); process.exit(1); }
	jobs.splice(0, jobs.length, ...away.filter(([n]) => n.startsWith(flags.map + '-')));
} else if ('report' in flags || 'learn' in flags) jobs.push(...away);

const times = fs.existsSync(TIMES) ? JSON.parse(fs.readFileSync(TIMES, 'utf8')) : {};
const wanted = flags.only ? flags.only.split(',').filter(Boolean) : flags.part ? flags.part.split(',') : null;
if (flags.part) for (const w of wanted) if (!jobs.some(([n]) => n === w)) { console.error(`There is no part "${w}". --list names them all.`); process.exit(1); }
if (wanted) for (const w of wanted) if (!jobs.some(([n]) => n.startsWith(w))) { console.error(`No part begins with "${w}". --list names them all.`); process.exit(1); }
const every = jobs.filter(([n]) => !wanted || (flags.part ? wanted.includes(n) : wanted.some((w) => n.startsWith(w))));
// The longest first, each to the share with the least to do so far: every computer works this out alike, and the
// shares end together. One that nobody has timed counts as a minute.
const lots = Array.from({ length: shares }, () => ({ jobs: [], seconds: 0 })), long = ([n]) => times[n] ?? 60;
for (const j of [...every].sort((a, b) => long(b) - long(a) || (a[0] < b[0] ? -1 : 1))) {
	const lot = lots.reduce((a, b) => (b.seconds < a.seconds ? b : a));
	lot.jobs.push(j);
	lot.seconds += long(j);
}
const FIRST = ['mutcd', 'map-testlook', 'styles', 'import', 'scripts'];

const left = (dir) => (fs.existsSync(dir) ? fs.readdirSync(dir, { recursive: true }) : []).filter((f) => /results-\d+\.json$/.test(f)).flatMap((f) => JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')));
if ('compare' in flags) {
	const [one, two] = flags.compare.split(',').map((d) => new Map(left(d).filter((r) => r.dice).map((r) => [r.name, r])));
	const both = [...one.keys()].filter((n) => two?.has(n)), other = both.filter((n) => {
		const a = one.get(n), b = two.get(n);
		// Where all the dice and the frames end alike it was the same day, and what it says differs by how fast the computer was.
		return a.ok !== b.ok || a.dice !== b.dice || a.dice === 'none' && a.said !== b.said;
	});
	const tell = (r) => `${r.ok ? 'ok' : 'FAIL'} ${r.said} ${r.dice}`;
	for (const n of other) console.log(`${n}: ${tell(one.get(n))} | ${tell(two.get(n))}`);
	console.log(`${both.length - other.length} of ${both.length} parts went alike`);
	process.exit(both.length && !other.length ? 0 : 1);
}
if ('report' in flags || 'learn' in flags) {
	const dir = flags.report || flags.learn;
	const found = left(dir);
	if ('learn' in flags) {
		for (const r of found) if (r.ok && !FIRST.includes(r.name)) times[r.name] = r.seconds;
		for (const n in times) if (!jobs.some(([j]) => j === n)) delete times[n];
		fs.writeFileSync(TIMES, JSON.stringify(Object.fromEntries(Object.entries(times).sort(([a], [b]) => (a < b ? -1 : 1))), null, '\t') + '\n');
		console.log(`${Object.keys(times).length} times kept.`);
		process.exit(0);
	}
	// Every share imports the project and loads the scripts: once in the table is enough, unless it failed.
	for (let i = found.length - 1; i > 0; i--) if (found[i].ok && found.findIndex((r) => r.name === found[i].name) < i) found.splice(i, 1);
	// A share that broke down before its end leaves parts that nobody ran: those count as failed too.
	for (const n of [...FIRST, ...every.map(([j]) => j)]) if (!found.some((r) => r.name === n)) found.push({ name: n, ok: false, seconds: 0, why: ['It never ran, or its runner broke down.'] });
	const wrong = found.filter((r) => !r.ok), right = found.filter((r) => r.ok).sort((a, b) => b.seconds - a.seconds);
	const row = (r) => `| ${r.ok ? 'ok' : '**FAIL**'} | ${r.name} | ${r.seconds} |`;
	let md = `## ${wrong.length ? `${wrong.length} of ${found.length} parts failed` : `All ${found.length} parts passed`}\n\n`;
	for (const r of wrong) md += `### ${r.name}\n\n~~~~text\n${r.why.join('\n').slice(0, 4000)}\n~~~~\n\n`;
	md += `| | Part | Seconds |\n|---|---|---:|\n${[...wrong, ...right].map(row).join('\n')}\n`;
	if (process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, md);
	console.log(md);
	process.exit(wrong.length ? 1 : 0);
}
if ('list' in flags) {
	lots.forEach((l, i) => { if (shares === 1 || i === share - 1) console.log(`${l.jobs.map(([n]) => n).join('\n')}\n${l.jobs.length} parts, about ${Math.round(l.seconds / 60)} minutes of one processor's work`); });
	if (later.length) console.log(`Not among them: --auto=resume for ${later.join(', ')}, whose jobs start over after a save.`);
	process.exit(0);
}

const godot = findGodot(asked);
fs.rmSync(logs, { recursive: true, force: true });
fs.mkdirSync(logs, { recursive: true });
const finish = () => {
	fs.writeFileSync(path.join(logs, `results-${share}.json`), JSON.stringify(done, null, '\t'));
	const bad = done.filter((r) => !r.ok);
	console.log(bad.length ? `${bad.length} failed: ${bad.map((r) => r.name).join(', ')}` : 'all passed');
	process.exit(bad.length ? 1 : 0);
};
// Plain Node, with nothing of the game's: quick, so it goes first. One share does it for all.
if (share === 1 && !wanted && !flags.map) await run('mutcd', [path.join(root, 'tools/world/mutcd_test.mjs')], { program: process.execPath, before: [] });
// With the small desert town, which has one of everything the style of the Southwest can put up.
if (share === 1 && !wanted && !flags.map && await run('map-testlook', [path.join(root, 'tools/world/build.mjs'), 'testlook', `--out=${path.join(TOWN, 'testlook')}`], { program: process.execPath, before: [] })) await run('styles', [path.join(root, 'tools/world/styles_test.mjs'), path.join(TOWN, 'testlook')], { program: process.execPath, before: [] });
if (share === 1 && !wanted && !flags.map) await run('wzones', [path.join(root, 'tools/world/wzones_test.mjs')], { program: process.execPath, before: [] });
if (share === 1 && !wanted && !flags.map) await run('kerbs', [path.join(root, 'tools/world/kerbs_test.mjs')], { program: process.execPath, before: [] });
if (share === 1 && !wanted && !flags.map) await run('clearway', [path.join(root, 'tools/world/clearway_test.mjs')], { program: process.execPath, before: [] });
if (share === 1 && !wanted && !flags.map) await run('map-settings', [path.join(root, 'tools/world/settings_test.mjs')], { program: process.execPath, before: [] });
// No mast arm comes a long way from the right where a pole on the left would do. A city built here before that rule fails until it is built again.
if (share === 1 && !wanted) { const built = fs.readdirSync(path.join(root, 'game/maps')).filter((d) => (!flags.map || d === flags.map) && fs.existsSync(path.join(root, 'game/maps', d, 'world.json')) && fs.existsSync(path.join(root, 'tools/world/maps', `${d}.mjs`))); if (built.length) await run('map-arms', [path.join(root, 'tools/world/arms.mjs'), ...built.map((d) => path.join(root, 'game/maps', d))], { program: process.execPath, before: [] }); }
// The first import writes the list of classes, and complains until it has: the second is the one that counts.
if (!fs.existsSync(path.join(root, 'game', '.godot'))) await new Promise((d) => spawn(godot, ['--headless', '--path', path.join(root, 'game'), '--import'], { stdio: 'ignore' }).on('close', d).on('error', d));
if (!(await run('import', ['--import'])) || !(await run('scripts', ['res://scenes/check.tscn', '--', '--test']))) finish();
const todo = lots[share - 1].jobs;
// The build stops at anything in it that breaks a Standard of the MUTCD, as it does for the city.
if (todo.some(([n]) => n === 'world-testlook' || n === 'maps') && !done.some((r) => r.name === 'map-testlook')) await run('map-testlook', [path.join(root, 'tools/world/build.mjs'), 'testlook', `--out=${path.join(TOWN, 'testlook')}`], { program: process.execPath, before: [] });
// Nothing in it lies over open air or runs above the road.
if (todo.some(([n]) => n === 'world-testlook')) await run('map-ground', [path.join(root, 'tools/world/ground_check.mjs'), path.join(TOWN, 'testlook'), ...(process.env.CI ? [path.join(root, 'game/maps/merrimack')] : [])], { program: process.execPath, before: [] });
// Nor in the other cities, which are only there when their own parts run.
for (const id of CITIES) if (process.env.CI && todo.some(([n]) => n === `${id}-ready`)) await run(`${id}-map-ground`, [path.join(root, 'tools/world/ground_check.mjs'), path.join(root, 'game/maps', id)], { program: process.execPath, before: [] });
// And a truck gets along every lane of a city without touching anything that is drawn.
for (const id of CITIES) if (process.env.CI && todo.some(([n]) => n === `${id}-ready`)) await run(`${id}-map-clear`, [path.join(root, 'tools/world/clear_check.mjs'), path.join(root, 'game/maps', id)], { program: process.execPath, before: [] });
if (process.env.CI && todo.some(([n]) => n === 'world-testlook')) await run('map-clear', [path.join(root, 'tools/world/clear_check.mjs'), path.join(root, 'game/maps/merrimack')], { program: process.execPath, before: [] });
// The walks along the river are whole, dry and clear. A city built here before it had them is older than this check; GitHub's never is.
const city = path.join(root, 'game/maps/merrimack');
if (todo.some(([n]) => n === 'world-testlook') && (process.env.CI || (fs.existsSync(path.join(city, 'world.json')) && fs.readFileSync(path.join(city, 'world.json'), 'utf8').includes('"riverwalk"')))) await run('map-river', [path.join(root, 'tools/world/river_check.mjs'), city, '--must'], { program: process.execPath, before: [] });
if (todo.some(([n]) => n === 'maps')) await run('map-testflat', [path.join(root, 'tools/world/build.mjs'), 'testflat', `--out=${path.join(TOWN, 'testflat')}`], { program: process.execPath, before: [] })
	&& await run('map-pack', [path.join(root, 'tools/pack_map.mjs'), 'testflat', '0.0.1', `--from=${path.join(TOWN, 'testflat')}`, `--to=${path.join(root, '.tmp/packs/testflat.citymap')}`], { program: process.execPath, before: [] })
	// GitHub builds the city from what is there. The one in a working folder may be older, so it is left out here.
	&& await run('map-shape', [path.join(root, 'tools/world/shape.mjs'), path.join(TOWN, 'testflat'), path.join(TOWN, 'testlook'), ...(process.env.CI ? [path.join(root, 'game/maps/merrimack')] : [])], { program: process.execPath, before: [] });
if (todo.some(([n]) => n.startsWith('district-'))) await run('map-district', [path.join(root, 'tools/world/build.mjs'), 'southwest_test', `--out=${path.join(DISTRICT, 'southwest_test')}`], { program: process.execPath, before: [] })
	&& await run('map-ground-district', [path.join(root, 'tools/world/ground_check.mjs'), path.join(DISTRICT, 'southwest_test')], { program: process.execPath, before: [] });
if (todo.some(([n]) => n === 'dry')) await run('map-testdry', [path.join(root, 'tools/world/build.mjs'), 'testdry', `--out=${path.join(DRY, 'testdry')}`], { program: process.execPath, before: [] });
if ('repeat' in flags) {
	// Nothing here says whether a part is right: only whether it does the same thing every time.
	const times = Math.max(2, Number(flags.repeat) || 4), seen = {}, runs = todo.flatMap((j) => Array.from({ length: times }, (_, i) => [j, i]));
	const slow = { darwin: ['taskpolicy', '-b'], linux: ['taskset', '-c', '0'] }[process.platform] ?? null;
	await Promise.all(Array.from({ length: wide }, async () => {
		while (runs.length) {
			const [[name, args, how], i] = runs.shift(), as = `${name}.${i + 1}`;
			const ok = await run(name, args, { ...how, minutes: 40, as, slow: i % 2 ? slow : null });
			(seen[name] ??= []).push({ i, ok, ...trace(fs.readFileSync(path.join(logs, as + '.log'), 'utf8')) });
			if (seen[name].length < times) continue;
			const all = seen[name].sort((a, b) => a.i - b.i), one = (k) => all.every((r) => r[k] === all[0][k]);
			console.log(`${one('said') && one('dice') && one('ok') ? 'SAME' : one('ok') && one('said') ? 'WORDS' : one('ok') ? 'OTHER' : 'DIFFERS'}  ${name}  ${all.map((r) => `${r.ok ? 'ok' : 'FAIL'} ${r.said} ${r.dice}`).join(' | ')}`);
		}
	}));
	process.exit(0);
}
await Promise.all(Array.from({ length: wide }, async () => { while (todo.length) await run(...todo.shift()); }));
finish();
