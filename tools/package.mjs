// Makes the installers of a build that tools/export.mjs made, on a machine of that build's own kind:
//   node tools/package.mjs <target> <version>
// Windows: a setup program and a .zip.  Mac: a .dmg and a .pkg.  Linux: .deb, .rpm, .AppImage and .tar.gz.
// They go to export/packages. An installer of a newer version replaces the older one in place.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
const [target, version] = process.argv.slice(2);
if (!/^((windows|linux)-(x64|arm64)|macos-universal)$/.test(target || '') || !/^\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?$/.test(version || '')) { console.error('node tools/package.mjs <target> <version>'); process.exit(1); }
const NAME = 'CityWorksSimulator', TITLE = 'City Works Simulator', ID = 'city-works-simulator';
const ABOUT = 'Pick a trade and keep a whole city working', HOME = 'https://github.com/Mica-Technologies/CityWorksSimulator';
const root = path.resolve(import.meta.dirname, '..'), from = path.join(root, 'export', target), out = path.join(root, 'export', 'packages'), here = path.join(root, 'tools', 'package');
const [system, arch] = target.split('-'), base = `${NAME}-${version}-${target}`, numeric = version.replace(/-.*/, '');
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'package-'));
fs.mkdirSync(out, { recursive: true });
const sh = (cmd, args, o = {}) => {
	const r = spawnSync(cmd, args, { stdio: ['ignore', 'inherit', 'inherit'], ...o });
	if (r.status !== 0) { console.error(`${cmd} failed: ${r.error || 'exit ' + r.status}`); process.exit(1); }
};
const write = (f, text, mode) => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, text, { mode }); };

if (system === 'windows') {
	const iscc = ['ISCC.exe', 'C:/Program Files (x86)/Inno Setup 6/ISCC.exe', 'C:/Program Files/Inno Setup 6/ISCC.exe'].find((p) => spawnSync(p, ['/?']).error === undefined);
	if (!iscc) { console.error('Inno Setup 6 is not installed.'); process.exit(1); }
	sh(iscc, ['/Qp', `/DVersion=${version}`, `/DNumeric=${numeric}`, `/DArch=${arch}`, `/DSource=${from}`, `/DOut=${out}`, path.join(here, 'windows.iss')]);
	fs.cpSync(from, path.join(work, base), { recursive: true });
	fs.rmSync(path.join(out, base + '.zip'), { force: true });
	// Windows' own tar writes zip files.
	sh('C:/Windows/System32/tar.exe', ['-a', '-cf', path.join(out, base + '.zip'), '-C', work, base]);
}

if (system === 'macos') {
	const app = fs.readdirSync(from).find((f) => f.endsWith('.app'));
	sh(process.execPath, [path.join(here, 'sign.mjs'), from]);
	const disk = path.join(work, 'disk'), tree = path.join(work, 'tree'), plist = path.join(work, 'parts.plist');
	fs.mkdirSync(disk); fs.mkdirSync(tree);
	sh('ditto', [path.join(from, app), path.join(disk, app)]);
	sh('ditto', [path.join(from, app), path.join(tree, app)]);
	fs.symlinkSync('/Applications', path.join(disk, 'Applications'));
	// hdiutil is refused now and then while macOS is still looking through the new files.
	const image = ['create', '-quiet', '-volname', TITLE, '-srcfolder', disk, '-fs', 'HFS+', '-format', 'UDZO', '-ov', path.join(out, base + '.dmg')];
	for (let n = 0; n < 3 && spawnSync('hdiutil', image, { stdio: 'inherit' }).status !== 0; n++) spawnSync('sleep', ['10']);
	sh('hdiutil', ['verify', '-quiet', path.join(out, base + '.dmg')]);
	// Not relocatable: an upgrade goes to Applications, never to some other copy of the app that macOS remembers.
	sh('pkgbuild', ['--analyze', '--root', tree, plist]);
	sh('plutil', ['-replace', '0.BundleIsRelocatable', '-bool', 'NO', plist]);
	// And whatever is there is replaced: a pre-release and its release have the same number to macOS.
	sh('plutil', ['-replace', '0.BundleIsVersionChecked', '-bool', 'NO', plist]);
	sh('pkgbuild', ['--root', tree, '--component-plist', plist, '--install-location', '/Applications', '--identifier', 'com.micatechnologies.cityworks', '--version', numeric, path.join(out, base + '.pkg')]);
}

if (system === 'linux') {
	// In a package a pre-release has to come before its release: that is what ~ means to both.
	const v = version.replace('-', '~'), tree = path.join(work, 'tree'), opt = path.join(tree, 'opt', ID);
	const entry = (exec) => `[Desktop Entry]\nType=Application\nName=${TITLE}\nComment=${ABOUT}\nExec=${exec}\nIcon=${ID}\nTerminal=false\nCategories=Game;Simulation;\n`;
	fs.cpSync(from, opt, { recursive: true });
	fs.chmodSync(path.join(opt, NAME), 0o755);
	write(path.join(tree, 'usr/share/applications', ID + '.desktop'), entry(ID));
	fs.mkdirSync(path.join(tree, 'usr/share/icons/hicolor/512x512/apps'), { recursive: true });
	fs.copyFileSync(path.join(here, 'icon.png'), path.join(tree, 'usr/share/icons/hicolor/512x512/apps', ID + '.png'));
	fs.mkdirSync(path.join(tree, 'usr/bin'), { recursive: true });
	fs.symlinkSync(`/opt/${ID}/${NAME}`, path.join(tree, 'usr/bin', ID));
	const size = Number(spawnSync('du', ['-sk', tree], { encoding: 'utf8' }).stdout.split(/\s/)[0]);

	const deb = path.join(work, 'deb');
	fs.cpSync(tree, deb, { recursive: true, verbatimSymlinks: true });
	write(path.join(deb, 'DEBIAN/control'), `Package: ${ID}\nVersion: ${v}\nArchitecture: ${arch === 'x64' ? 'amd64' : 'arm64'}\nMaintainer: Mica Technologies <${HOME}>\nInstalled-Size: ${size}\nSection: games\nPriority: optional\nHomepage: ${HOME}\nRecommends: libvulkan1, libx11-6, libxcursor1, libxinerama1, libxrandr2, libxi6, libxkbcommon0, libfontconfig1, libpulse0\nDescription: ${ABOUT}\n A realistic open-world game about the trades that keep a New England metro running.\n`);
	sh('dpkg-deb', ['--root-owner-group', '-Zxz', '--build', deb, path.join(out, base + '.deb')]);

	const spec = path.join(work, 'game.spec'), machine = arch === 'x64' ? 'x86_64' : 'aarch64';
	write(spec, `%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
%global _binary_payload w3.zstdio
Name: ${ID}
Version: ${v}
Release: 1
Summary: ${ABOUT}
License: GPL-3.0-only
URL: ${HOME}
AutoReqProv: no
%description
A realistic open-world game about the trades that keep a New England metro running.
%install
cp -a ${tree}/. %{buildroot}/
%files
/opt/${ID}
/usr/bin/${ID}
/usr/share/applications/${ID}.desktop
/usr/share/icons/hicolor/512x512/apps/${ID}.png
`);
	sh('rpmbuild', ['-bb', '--quiet', '--target', machine, '--define', `_topdir ${work}/rpm`, '--define', '_rpmfilename game.rpm', spec]);
	fs.copyFileSync(path.join(work, 'rpm/RPMS/game.rpm'), path.join(out, base + '.rpm'));

	// AppImage: one file that runs as it is, on a Steam Deck too. Its tools are pinned and checked.
	const SUMS = {
		'appimagetool-x86_64.AppImage': 'ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0', 'appimagetool-aarch64.AppImage': 'f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158',
		'runtime-x86_64': '2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d', 'runtime-aarch64': '00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444',
	};
	const fetchTool = async (url) => {
		const name = url.split('/').pop(), r = await fetch(url), data = Buffer.from(await r.arrayBuffer());
		if (!r.ok || createHash('sha256').update(data).digest('hex') !== SUMS[name]) { console.error(`${url} is not the file it should be (${r.status}).`); process.exit(1); }
		write(path.join(work, name), data, 0o755);
		return path.join(work, name);
	};
	const tool = await fetchTool(`https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-${machine}.AppImage`);
	const runtime = await fetchTool(`https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-${machine}`);
	const dir = path.join(work, 'AppDir');
	fs.cpSync(opt, dir, { recursive: true });
	fs.symlinkSync(NAME, path.join(dir, 'AppRun'));
	fs.copyFileSync(path.join(here, 'icon.png'), path.join(dir, ID + '.png'));
	write(path.join(dir, ID + '.desktop'), entry(NAME));
	sh(tool, ['--no-appstream', '--runtime-file', runtime, dir, path.join(out, base + '.AppImage')], { env: { ...process.env, ARCH: machine, APPIMAGE_EXTRACT_AND_RUN: '1' } });

	fs.renameSync(opt, path.join(work, base));
	sh('tar', ['-C', work, '-czf', path.join(out, base + '.tar.gz'), base]);
}
fs.rmSync(work, { recursive: true, force: true });
for (const f of fs.readdirSync(out)) console.log(`${(fs.statSync(path.join(out, f)).size / 1e6).toFixed(0).padStart(5)} MB  ${f}`);
