// The relation map ("who affects what"): which abilities boost which, in families per group, with the split paths of an
// ability as bubbles under it. One model for every host that draws it: the skills page (Relations tab and the live map of
// the Play tab, both the same web component) and the WoW arena overlay. Graph() says where everything sits and which
// links there are; LiveState() says, for one run, which nodes are owned and which links are lit. Pure: no host calls.
// Texts: family names are locale keys (WoW translates them); the synergy and path link texts are the page's tooltips.
import { Survivor } from "../rules/rules";

export interface Family { group: string; name: string; keys: string[] }
export interface Synergy { from: string; to: string; text: string }
export interface PathLink { key: string; text: string }
export interface PathLinks { drops?: PathLink[]; adds?: PathLink[]; boosts?: { attacks?: boolean; keys: string[]; text: string } }

export const GROUP_ORDER = ["active", "upgrade", "passive"];

// families inside each group (the boxes); every ability is in exactly one (tests/test_survivor_relations.lua)
export const FAMILIES: Family[] = [
    { group: "active", name: "Projectiles", keys: ["bolt", "arcane", "shadow", "arrows", "fireball", "icelance", "knives", "axe"] },
    { group: "active", name: "Around the tower", keys: ["cleave", "nova"] },
    { group: "active", name: "Chains and strikes", keys: ["lightning", "smite", "starfall"] },
    { group: "upgrade", name: "Weapon upgrades", keys: ["might", "haste", "volley", "pierce", "reach"] },
    { group: "upgrade", name: "Thorn upgrade", keys: ["siphon"] },
    { group: "upgrade", name: "Healing upgrade", keys: ["overgrowth"] },
    { group: "passive", name: "Hard skin", keys: ["thorns", "deflect", "armor", "frostaura"] },
    { group: "passive", name: "Shield and strike back", keys: ["barrier", "revenge"] },
    { group: "passive", name: "Life", keys: ["vitality", "undying", "regen", "leech", "laststand"] },
];

// links the requires lists do not show (checked against the rules by hand: keep them true)
export const SYNERGIES: Synergy[] = [
    { from: "laststand", to: "regen", text: "Below 40% health regeneration heals 50% more per level" },
    { from: "laststand", to: "leech", text: "Below 40% health leech heals 50% more per level" },
    { from: "laststand", to: "siphon", text: "Below 40% health siphon heals 50% more per level" },
    { from: "vitality", to: "overgrowth", text: "More maximum health makes a bigger overgrowth shield" },
];

// how a path changes which upgrades and abilities act on its ability (checked against the rules: the tests hold the parts
// the numbers can show). `drops`: upgrades that boost the plain ability but do nothing on this path; `adds`: what boosts
// only this path; `boosts`: what only this path makes better. Every path has an entry (an empty one when it changes none).
export const PATH_LINKS: { [path: string]: PathLinks } = {
    heartwood: {},
    colossus: { boosts: { attacks: true, keys: ["thorns", "revenge", "barrier"],
        text: "Works like might: maximum health raises the damage of every attack, thorns, poison, revenge and the barrier's retribution" } },
    phoenix: { adds: [
        { key: "might", text: "Might raises the burst damage" },
        { key: "reach", text: "Reach widens the burst" },
        { key: "vitality", text: "The burst is a share of maximum health" }] },
    eternal: {},
    napalm: { adds: [
        { key: "reach", text: "Reach also widens the burning ground" },
        { key: "might", text: "Might also raises the burning ground's damage" }] },
    flamesnake: {
        drops: [{ key: "pierce", text: "Not a projectile any more: the flame passes through every monster anyway" }],
        adds: [
            { key: "reach", text: "Reach makes the flame wider (no explosion any more)" },
            { key: "volley", text: "Volley sends one more flame" }] },
    imps: {
        drops: [{ key: "pierce", text: "The bolt stops in the first monster: penetration does nothing" }],
        adds: [{ key: "reach", text: "Reach widens the imps' blast" }] },
    void: { adds: [{ key: "reach", text: "Reach widens the black hole's pull and core" }] },
    prickly: {
        drops: [{ key: "reach", text: "No blast any more: the star hits its target only, so reach does nothing" }],
        adds: [{ key: "volley", text: "Volley sends one more star, so one more monster carries a pricking star" }] },
    highlight: { boosts: { attacks: true, keys: ["thorns", "deflect", "revenge", "barrier"],
        text: "Marked monsters take more damage from every attack, thorns, poison, burns, revenge and the barrier's retribution" },
        adds: [{ key: "might", text: "Might also raises the mark's bonus damage" }] },
    volcano: { adds: [{ key: "volley", text: "More bolts make more kills, so volcanoes come sooner" }] },
    ring: {
        drops: [{ key: "haste", text: "Haste only fills the ring faster: a full ring does not grow" }],
        adds: [{ key: "reach", text: "Reach widens the ring" }] },
    infinite: { adds: [{ key: "haste", text: "Haste raises the blade's damage per second" }] },
    knockout: { adds: [{ key: "volley", text: "Volley adds one more block" }] },
    zero: { adds: [{ key: "haste", text: "Haste raises the disc's damage per second" }] },
    iced: { boosts: { attacks: true, keys: [], text: "Every hit on an iced monster shoves it along the hit" } },
    blast: {
        drops: [{ key: "pierce", text: "No missiles any more: penetration does nothing" }],
        adds: [{ key: "reach", text: "Reach widens the ring of force" }] },
    beam: {
        drops: [{ key: "pierce", text: "No missiles any more: the beam hits everything along it anyway" }],
        adds: [{ key: "volley", text: "Volley adds one more beam" }, { key: "reach", text: "Reach makes the beam wider" }] },
    rapid: {},
    needle: { adds: [{ key: "might", text: "Might also raises the bleeding" }] },
    tesla: {
        adds: [
            { key: "volley", text: "Volley lets the charge jump to one more monster" },
            { key: "reach", text: "Reach widens the field and the jumps" }] },
    surge: { drops: [{ key: "volley", text: "Every monster is hit anyway: volley does nothing" }] },
    glacier: { adds: [{ key: "reach", text: "Reach makes the ice block bigger" }] },
    bite: { drops: [{ key: "pierce", text: "The lance stops in the first monster: penetration does nothing" }] },
    banish: {
        drops: [{ key: "might", text: "The strike kills outright: might does nothing to it" },
            { key: "reach", text: "No blast any more: reach does nothing" }],
        adds: [{ key: "volley", text: "Volley banishes one more monster" }] },
    scorch: { drops: [{ key: "reach", text: "No blast any more: reach does nothing" }] },
    big: { adds: [{ key: "pierce", text: "Penetration lets the big knife pass more monsters" }] },
    wind: { adds: [{ key: "reach", text: "Reach widens the whirlwinds" }] },
    dog: { drops: [{ key: "pierce", text: "The dog runs through everything anyway" }] },
    bouncy: {
        drops: [{ key: "pierce", text: "The axe bounces instead of passing through" }],
        adds: [{ key: "reach", text: "Reach lengthens the bounces" }] },
    wrath: {},
    retaliate: { drops: [{ key: "reach", text: "No shockwave any more: reach does nothing" }] },
    venom: { adds: [
        { key: "might", text: "Might also raises the poison's damage" },
        { key: "siphon", text: "Siphon also heals from the poison" }] },
    bramble: { adds: [{ key: "reach", text: "Reach widens the root ring" }] },
    bulwark: {},
    retribution: { adds: [
        { key: "might", text: "Might raises the reflected damage and the break blast" },
        { key: "reach", text: "Reach widens the break blast" }] },
};

export type EdgeKind = "req" | "syn" | "fork" | "drop";

export interface Node {
    key: string;            // an ability, or a path
    item: string;           // the ability it belongs to (itself for an ability)
    path: boolean;          // a path bubble
    group: string;
    x: number;
    y: number;
    r: number;
}

export interface Edge {
    from: string;
    to: string;
    kind: EdgeKind;         // req: an upgrade boosts it, syn: a synergy, fork: an ability to one of its paths, drop: an
                            // upgrade that no longer acts once this path is taken
    path?: string;          // the path the link belongs to (a path link: lit only once that path is taken)
    text?: string;
    curve: number[];        // cubic Bezier: x0, y0, cx0, cy0, cx1, cy1, x1, y1
}

export interface Box { x: number; y: number; w: number; h: number; group: string; family: number }
export interface Column { group: string; x: number; w: number }

export interface Graph { width: number; height: number; columns: Column[]; boxes: Box[]; nodes: Node[]; edges: Edge[];
    byKey: { [key: string]: Node } }

// sizes in map units (the web draws them 1:1 in a viewBox, WoW scales the whole map to its overlay)
export const SIZE = { width: 960, column: 276, row: 86, head: 34, top: 64, radius: 21, pathRadius: 16, pathRow: 66,
    pathGap: 38, bow: 90, boxGap: 14 };

function itemOf(key: string): string {
    const path = Survivor.PATH_BY_KEY[key];
    return path !== undefined ? path.of : key;
}
function groupOf(key: string): string { return Survivor.ITEM_BY_KEY[itemOf(key)].kind }

// the links of the map: the requires of every upgrade, the synergies, and with paths each path's fork and its own links
// (what boosts the path, drawn into its bubble even when it boosts the plain ability too, and what the path drops)
function buildEdges(withPaths: boolean): Edge[] {
    const edges: Edge[] = [];
    for (const item of Survivor.ITEMS) {
        for (const target of item.requires ?? []) edges[edges.length] = { from: item.key, to: target, kind: "req", curve: [] };
    }
    for (const synergy of SYNERGIES) {
        edges[edges.length] = { from: synergy.from, to: synergy.to, kind: "syn", text: synergy.text, curve: [] };
    }
    if (!withPaths) return edges;
    for (const path of Survivor.PATHS) {
        edges[edges.length] = { from: path.of, to: path.key, kind: "fork", path: path.key, curve: [] };
        const links = PATH_LINKS[path.key] ?? {};
        for (const add of links.adds ?? []) {
            edges[edges.length] = { from: add.key, to: path.key, kind: "req", path: path.key, text: add.text, curve: [] };
        }
        for (const drop of links.drops ?? []) {
            edges[edges.length] = { from: drop.key, to: path.key, kind: "drop", path: path.key, text: drop.text, curve: [] };
        }
        for (const key of links.boosts?.keys ?? []) {
            edges[edges.length] = { from: path.key, to: key, kind: "req", path: path.key, text: links.boosts!.text, curve: [] };
        }
    }
    return edges;
}

// where the line of one link runs: inside one column it bows out to the side, across columns it swings over, and a fork
// grows down out of the ability into its path bubble
function curveOf(edge: Edge, at: { [key: string]: Node }): number[] {
    const a = at[edge.from], b = at[edge.to];
    if (edge.kind === "fork") {
        return [a.x, a.y + a.r, a.x, a.y + a.r + 26, b.x, b.y - b.r - 26, b.x, b.y - b.r];
    }
    const ga = groupOf(edge.from), gb = groupOf(edge.to);
    if (ga === gb) {
        const side = ga === "active" ? -1 : 1;
        const cx = side > 0 ? Math.max(a.x, b.x) + SIZE.bow : Math.min(a.x, b.x) - SIZE.bow;
        return [a.x + side * a.r, a.y, cx, a.y, cx, b.y, b.x + side * b.r, b.y];
    }
    const dir = b.x > a.x ? 1 : -1, x0 = a.x + dir * a.r, x1 = b.x - dir * b.r, m = (x1 - x0) / 2;
    return [x0, a.y, x0 + m, a.y, x1 - m, b.y, x1, b.y];
}

// the whole map; withPaths leaves a row under an ability with paths for its path bubbles
export function BuildGraph(withPaths: boolean): Graph {
    const width = SIZE.width, gap = (width - 3 * SIZE.column) / 4;
    const columns: Column[] = [], boxes: Box[] = [], nodes: Node[] = [], byKey: { [key: string]: Node } = {};
    let height = 0;
    const add = (node: Node): void => { nodes[nodes.length] = node; byKey[node.key] = node; };
    for (let ci = 0; ci < GROUP_ORDER.length; ci++) {
        const group = GROUP_ORDER[ci], x = gap + ci * (SIZE.column + gap);
        columns[columns.length] = { group: group, x: x, w: SIZE.column };
        let y = SIZE.top;
        for (let fi = 0; fi < FAMILIES.length; fi++) {
            const family = FAMILIES[fi];
            if (family.group !== group) continue;
            const keys = family.keys, count = keys.length;
            let rowY = y + SIZE.head;
            for (let first = 0; first < count; first += 2) {
                let forked = false;
                for (let i = first; i < first + 2 && i < count; i++) {
                    const key = keys[i], lone = i === count - 1 && first === count - 1;
                    const nx = x + (lone ? SIZE.column / 2 : i === first ? SIZE.column * 0.25 : SIZE.column * 0.75);
                    add({ key: key, item: key, path: false, group: group, x: nx, y: rowY + 24, r: SIZE.radius });
                    const paths = withPaths ? Survivor.ITEM_BY_KEY[key].paths ?? [] : [];
                    for (let n = 0; n < paths.length; n++) {
                        add({ key: paths[n], item: key, path: true, group: group, x: nx + (n - (paths.length - 1) / 2) * 2 * SIZE.pathGap,
                            y: rowY + 24 + SIZE.pathRow, r: SIZE.pathRadius });
                        forked = true;
                    }
                }
                rowY += SIZE.row + (forked ? SIZE.pathRow : 0);
            }
            const h = rowY - y;
            boxes[boxes.length] = { x: x, y: y, w: SIZE.column, h: h, group: group, family: fi + 1 };
            y += h + SIZE.boxGap;
        }
        height = Math.max(height, y);
    }
    const edges = buildEdges(withPaths);
    for (const edge of edges) edge.curve = curveOf(edge, byKey);
    return { width: width, height: height, columns: columns, boxes: boxes, nodes: nodes, edges: edges, byKey: byKey };
}

// a point on an edge's curve at t (0..1): WoW draws a link as short lines and moves its dots along it
export function CurvePoint(curve: number[], t: number): number[] {
    const u = 1 - t, a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
    return [a * curve[0] + b * curve[2] + c * curve[4] + d * curve[6], a * curve[1] + b * curve[3] + c * curve[5] + d * curve[7]];
}

export interface NodeState { on: boolean; open: boolean; level: number; element?: string }
export interface LiveView { nodes: { [key: string]: NodeState }; lit: boolean[] }

// what one run shows on the map. items: level per owned ability; paths: the path each ability took; elements: the element
// on each ability. A path bubble is owned once its path is taken; while its ability has not chosen yet, both bubbles show
// as open choices. A dropped upgrade's link stays dark once the path that drops it is taken.
export function LiveState(graph: Graph, items: { [key: string]: number | undefined }, paths: { [key: string]: string | undefined },
    elements: { [key: string]: string | undefined }): LiveView {
    const has = (key: string): boolean => {
        const path = Survivor.PATH_BY_KEY[key];
        if (path !== undefined) return (items[path.of] ?? 0) > 0 && paths[path.of] === key;
        return (items[key] ?? 0) > 0;
    };
    const nodes: { [key: string]: NodeState } = {};
    for (const node of graph.nodes) {
        const owned = has(node.key);
        if (node.path) {
            const base = (items[node.item] ?? 0) > 0;
            nodes[node.key] = { on: owned || (base && paths[node.item] === undefined), open: !owned, level: 0 };
        } else {
            nodes[node.key] = { on: owned, open: false, level: items[node.key] ?? 0, element: elements[node.key] };
        }
    }
    const lit: boolean[] = [];
    for (let i = 0; i < graph.edges.length; i++) {
        const edge = graph.edges[i];
        let on: boolean;
        if (edge.kind === "fork") {
            on = (items[edge.from] ?? 0) > 0 && (paths[edge.from] === undefined || paths[edge.from] === edge.to);
        } else if (edge.kind === "drop") {   // lit (red) while the run owns an upgrade the path took away
            on = has(edge.from) && has(edge.to);
        } else {
            on = has(edge.from) && has(edge.to) && !Dropped(edge.from, edge.to, paths[edge.to]);
        }
        lit[i] = on;
    }
    return { nodes: nodes, lit: lit };
}

// the upgrade no longer acts on the ability once the ability took `path`
export function Dropped(upgrade: string, ability: string, path: string | undefined): boolean {
    if (path === undefined || Survivor.PATH_BY_KEY[path] === undefined || Survivor.PATH_BY_KEY[path].of !== ability) return false;
    for (const link of PATH_LINKS[path]?.drops ?? []) if (link.key === upgrade) return true;
    return false;
}

// the node an event of the run flashes: the striking ability, or its path once it took one (undefined: none)
// cues that belong to a path, not to an ability: an imp's blast, a black hole opening
const PATH_CUES: { [cue: string]: string | undefined } = { imp: "imps", void: "void" };

export function PingKey(event: { kind: string; weapon?: string; field?: string },
    paths: { [key: string]: string | undefined }): string | undefined {
    const cue = PATH_CUES[event.weapon ?? event.field ?? ""];
    if (cue !== undefined) return cue;
    const base = event.weapon ?? (Survivor.ITEM_BY_KEY[event.kind] !== undefined ? event.kind : undefined);
    if (base === undefined) return undefined;
    return paths[base] ?? base;
}

// the links one node takes part in (indices into graph.edges): the Relations tab lights them on hover and click
export function LinksOf(graph: Graph, key: string): number[] {
    const found: number[] = [];
    for (let i = 0; i < graph.edges.length; i++) {
        const edge = graph.edges[i];
        if (edge.from === key || edge.to === key) found[found.length] = i;
    }
    return found;
}

// the colour a link's moving dots carry: the source ability's, synergies all the same blue, a dropped upgrade red
export const SYNERGY_COLOR = [0.435, 0.827, 1];
export const DROP_COLOR = [1, 0.35, 0.29];
export function EdgeColor(edge: Edge): number[] {
    if (edge.kind === "drop") return DROP_COLOR;
    return edge.kind === "syn" ? SYNERGY_COLOR : Survivor.ITEM_BY_KEY[itemOf(edge.from)].color;
}

export const Relations = { FAMILIES, SYNERGIES, PATH_LINKS, GROUP_ORDER, SIZE, SYNERGY_COLOR, DROP_COLOR, BuildGraph, CurvePoint, LiveState,
    Dropped, PingKey, LinksOf, EdgeColor };
