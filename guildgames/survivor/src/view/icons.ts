// The picture of every card: one table, two images. The addon draws the WoW icon texture (the path on the rules entry:
// items, the heal card, elements); the web page draws an SVG glyph (the artifact page may not load images). A path card
// shows the picture of the ability it changes. MissingIcons lists every key without both, and the tests fail on it.
import { Survivor } from "../rules/rules";

export interface Icon { wow: string; glyph: string }

// glyph shapes, drawn as one SVG path in a 24 x 24 box
export const GLYPH_SHAPES: { [name: string]: string } = {
    arrow: "M4 12h14M13 7l5 5-5 5", fan: "M5 12l13-6M5 12h14M5 12l13 6",
    spiral: "M12 12a2 2 0 1 1 2 2a4 4 0 1 1 4-4a6 6 0 1 1-6-6", chain: "M7 3l5 6-4 2 6 7-1-4 4-1",
    star: "M12 3l2.6 5.6 6 .7-4.5 4 1.3 6-5.4-3.1-5.4 3.1 1.3-6-4.5-4 6-.7z", down: "M12 3v11M7 10l5 5 5-5M5 20h14",
    arc: "M4 16a8 8 0 0 1 16 0M4 16l-1-4M20 16l1-4",
    burst: "M12 8a4 4 0 1 0 .01 0M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2",
    boomerang: "M5 19c0-8 6-14 14-14M5 19l5-1M19 5l-1 5", heavy: "M5 12h8M12 7l6 5-6 5M3 9v6",
    drop: "M12 3c4 5 6 8 6 11a6 6 0 0 1-12 0c0-3 2-6 6-11z", shield: "M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6z",
    heart: "M12 20s-7-4.5-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.5-7 10-7 10z", plus: "M12 5v14M5 12h14",
    spikes: "M12 2v5M12 17v5M2 12h5M17 12h5M5 5l3 3M16 16l3 3M19 5l-3 3M8 16l-3 3", snow: "M12 3v18M4.5 7.5l15 9M19.5 7.5l-15 9",
    up: "M12 20V5M6 11l6-6 6 6", clock: "M12 4a8 8 0 1 0 .01 0M12 8v4l3 2", three: "M4 7h12M4 12h15M4 17h12M13 4l3 3-3 3",
    pierce: "M3 12h16M15 8l4 4-4 4M10 5v14", rings: "M12 9a3 3 0 1 0 .01 0M12 4a8 8 0 1 0 .01 0",
    swirl: "M18 12a6 6 0 1 1-6-6M12 6l3-2M12 6l2 3", leaf: "M5 19C5 9 11 5 19 5c0 8-4 14-14 14zM5 19l7-7",
    ankh: "M12 11v10M8 14h8M12 11c-3-2-3-7 0-7s3 5 0 7", flag: "M6 21V4h11l-3 4 3 4H6",
    cross: "M5 19L19 5M5 5l14 14M5 15v4h4M19 15v4h-4", wall: "M4 6h16v12H4zM4 12h16M10 6v6M14 12v6", fang: "M6 5h12l-3 12-3-6-3 6z",
    fist: "M12 3l2.6 5.6 6 .7-4.5 4 1.3 6-5.4-3.1-5.4 3.1 1.3-6-4.5-4 6-.7zM12 9v4",
};

// the glyph of every ability and of the heal card
export const ITEM_GLYPHS: { [key: string]: string } = {
    bolt: "arrow", arcane: "fan", shadow: "heavy", arrows: "three", lightning: "chain", fireball: "burst", icelance: "snow",
    smite: "down", knives: "spiral", axe: "boomerang", starfall: "star", cleave: "arc", nova: "rings", might: "up",
    haste: "clock", volley: "three", pierce: "pierce", reach: "rings", venom: "drop", bramble: "spikes", siphon: "swirl",
    bulwark: "wall", retribution: "burst", overgrowth: "leaf", armor: "shield", vitality: "heart", regen: "plus",
    thorns: "spikes", deflect: "cross", barrier: "shield", leech: "fang", revenge: "fist", laststand: "flag",
    frostaura: "snow", undying: "ankh", heal: "heart",
};

// the glyph of every element (its orb and the ring of an element card)
export const ELEMENT_GLYPHS: { [key: string]: string } = {
    fire: "burst", frost: "snow", storm: "chain", shadow: "swirl", earth: "wall", arcane: "star",
};

function pair(wow: string | undefined, glyph: string | undefined): Icon | undefined {
    if (wow === undefined || wow === "" || glyph === undefined || GLYPH_SHAPES[glyph] === undefined) return undefined;
    return { wow: wow, glyph: glyph };
}

// The picture of an ability or of the heal card (a path key gives its ability's picture).
export function ItemIcon(key: string): Icon | undefined {
    const path = Survivor.PATH_BY_KEY[key];
    const itemKey = path !== undefined ? path.of : key;
    const item = itemKey === Survivor.HEAL.key ? Survivor.HEAL : Survivor.ITEM_BY_KEY[itemKey];
    return pair(item !== undefined ? item.icon : undefined, ITEM_GLYPHS[itemKey]);
}

// The picture of an element.
export function ElementIcon(key: string): Icon | undefined {
    const element = Survivor.ELEMENT_BY_KEY[key];
    return pair(element !== undefined ? element.icon : undefined, ELEMENT_GLYPHS[key]);
}

// Every ability, path, element and the heal card without both pictures ("item:<key>", "path:<key>", "element:<key>").
export function MissingIcons(): string[] {
    const missing: string[] = [];
    for (const item of Survivor.ITEMS) {
        if (ItemIcon(item.key) === undefined) missing[missing.length] = "item:" + item.key;
    }
    if (ItemIcon(Survivor.HEAL.key) === undefined) missing[missing.length] = "item:" + Survivor.HEAL.key;
    for (const path of Survivor.PATHS) {
        if (ItemIcon(path.key) === undefined) missing[missing.length] = "path:" + path.key;
    }
    for (const element of Survivor.ELEMENTS) {
        if (ElementIcon(element.key) === undefined) missing[missing.length] = "element:" + element.key;
    }
    return missing;
}
