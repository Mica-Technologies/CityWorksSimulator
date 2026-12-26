// The looks a map can have: `style` in its settings names one. A style says which houses, buildings, trees and street
// furniture the build puts up, how it lays out the lots along a street, and what grows where nothing was built. What the
// game itself draws differently (ground, plaster, sky) goes by the same name in game/scripts/world/scenery.gd.
import newengland from './styles/newengland.mjs';
import southwest from './styles/southwest.mjs';

export const STYLES = { newengland, southwest };
export const FIRST = 'newengland';

/**
 * Everything the build asks a style for. A piece that a style has no use for is written down as null, so that nobody
 * can forget one: there is no falling back on another region's.
 */
export const PIECES = {
	prefabs: 'models by name', homes: 'footprints of the houses by name', siding: 'colors of houses', shops: 'names over small shops', big: 'names over large stores',
	facades: 'the styles of wall its buildings may have (facade.gdshader)', roof: 'color of a flat roof by style of wall', fill: 'walls of the small buildings that close a gap downtown',
	tones: 'colors of the trees by name, where they are not as modelled', trees: 'trees by where they stand: street, wood, town', lots: 'lays out the lots along one side of a street, or null for the plain way', avenue: 'plants the trees along a street, or null',
	resort: 'walls of a resort that the map names: low part, tower, and a key for both, or undefined to draw one', site: 'color of a building one can go into, from far off',
	alley: 'the bin along an alley', inside: 'puts something on the ground in the middle of large blocks, or null',
	wild: 'what grows on one free spot of ten meters, or null', soil: 'what the ground is at a place: two numbers for land.gdshader', verge: 'the same for the strip beside a street',
	far: 'a tree from far off, or null for a round one', backdrop: 'land past the edge of the map, or null', overview: 'colors of the drawn map', walls: 'what fences are made of, or null',
};

/** The style by its name. Asking it for a piece it does not list is an error, not `undefined`. */
export function styleOf(name = FIRST) {
	const s = STYLES[name];
	if (!s) throw new Error(`there is no style called ${name}: ${Object.keys(STYLES).join(', ')}`);
	return new Proxy(s, { get(o, k) { if (typeof k === 'string' && !(k in o)) throw new Error(`the style ${name} says nothing about ${k}`); return o[k]; } });
}

/** What is wrong with a finished map's things: models that neither this style nor the common ones have, and walls of another style. */
export const strays = (style, models, facades, known) => [
	...[...models].filter((k) => !known.has(k)).map((k) => `there is no model called ${k}`),
	...[...facades].filter((k) => !style.facades.includes(k)).map((k) => `a wall of style ${k}`),
];
