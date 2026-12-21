// The relation map on the skills page: one component for the Relations tab (hover and click light an ability's links)
// and the live map of the Play tab (the run's abilities lit, a node flashes when it strikes). Both draw the same graph
// (view/relations.ts, the one the WoW overlay draws) and differ only by options.
import { Survivor } from "../rules/rules";
import { GLYPH_SHAPES, ITEM_GLYPHS } from "../view/icons";
import { GROUP_COLORS } from "../view/menus";
import { BuildGraph, EdgeColor, Graph, LinksOf, LiveState, PingKey } from "../view/relations";

export interface MapOptions {
    paths: boolean;                 // path bubbles under the abilities that have paths
    interactive: boolean;           // hover and click light a node's links; filters and link toggles act
    live: boolean;                  // setState / ping show a run
    still?: boolean;                // reduced motion: no moving dots, no flashes, no entry animation
    name: (key: string) => string;  // the label of an ability or a path
    family: (index: number) => string;
    head: (group: string) => [string, string];
    onSelect?: (key: string | null) => void;
}

const MAX_DOTS = 60, PING_MS = 300;
const esc = (s: string): string => s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
const hex = (c: number[]): string => "#" + c.slice(0, 3).map((v) => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
const d = (c: number[]): string => `M${c[0]},${c[1]} C${c[2]},${c[3]} ${c[4]},${c[5]} ${c[6]},${c[7]}`;

export function mountMap(svg: SVGSVGElement, options: MapOptions) {
    const graph: Graph = BuildGraph(options.paths);
    const still = options.still === true;
    const colorOf = (key: string): string => hex(Survivor.ITEM_BY_KEY[graph.byKey[key].item].color);
    const glyph = (key: string, r: number): string => {
        const item = graph.byKey[key].item;
        return `<circle class="body" r="${r}" fill="${colorOf(key)}"/><circle class="ring" r="${r}" stroke="${hex(GROUP_COLORS[graph.byKey[key].group])}"/>` +
            `<path transform="translate(${-r * 0.62},${-r * 0.62}) scale(${r * 1.24 / 24})" d="${GLYPH_SHAPES[ITEM_GLYPHS[item]] ?? GLYPH_SHAPES.star}"/>`;
    };
    const W = graph.width, H = graph.height;
    svg.setAttribute("viewBox", `0 0 ${W} ${H}`);
    const frame = graph.columns.map((col) => {
        const [title, sub] = options.head(col.group);
        return `<text class="colh" x="${col.x + col.w / 2}" y="26" text-anchor="middle" fill="${hex(GROUP_COLORS[col.group])}">${esc(title)}</text>` +
            `<text class="colh2" x="${col.x + col.w / 2}" y="45" text-anchor="middle">${esc(sub)}</text>`;
    }).join("") + graph.boxes.map((b) => `<g class="box"><rect x="${b.x}" y="${b.y}" width="${b.w}" height="${b.h}" rx="12"/>` +
        `<text x="${b.x + 12}" y="${b.y + 21}">${esc(options.family(b.family))}</text></g>`).join("");
    const edgeSvg = graph.edges.map((e) => `<path class="edge ${e.kind}" d="${d(e.curve)}" stroke="${e.kind === "syn" || e.kind === "drop" ? "" : colorOf(e.from)}"/>`).join("");
    const nodeSvg = graph.nodes.map((n, i) => {
        const act = options.interactive ? ` tabindex="0" role="button"` : "";
        const entry = options.interactive ? `--vx:${W / 2 - n.x}px;--vy:${H / 2 - n.y}px;` : "";
        return `<g class="node${n.path ? " pnode" : ""}"${act} aria-label="${esc(options.name(n.key))}" data-k="${n.key}" transform="translate(${n.x},${n.y})"` +
            ` style="--c:${colorOf(n.key)};${entry}"><g class="in" style="--d:${still || !options.interactive ? 0 : i * 28}ms"><g class="lift"><g class="sw">` +
            `<circle class="halo" r="${n.r + 2}"/>${glyph(n.key, n.r)}<text y="${n.r + 17}">${esc(options.name(n.key))}</text>` +
            `<text class="lv" y="${n.r + 31}"></text></g></g></g></g>`;
    }).join("");
    svg.innerHTML = frame + `<g class="edges">${edgeSvg}</g><g class="pts"></g>` + nodeSvg;

    const nodeEls: { [key: string]: SVGGElement } = {};
    svg.querySelectorAll<SVGGElement>(".node").forEach((n) => { nodeEls[n.dataset.k!] = n; });
    const edgeEls = [...svg.querySelectorAll<SVGPathElement>(".edge")];
    const pts = svg.querySelector(".pts")!;

    // moving dots along the given links, in the source ability's colour (synergies blue)
    const dots = (lit: number[]): void => {
        pts.innerHTML = still ? "" : lit.slice(0, MAX_DOTS).map((i, n) => {
            const e = graph.edges[i];
            return `<circle r="3.4" fill="${hex(EdgeColor(e))}"><animateMotion dur="1.7s" begin="${(n % 6) * 0.28}s" repeatCount="indefinite" path="${d(e.curve)}"/></circle>`;
        }).join("");
    };

    // ---- interactive: a node's links on hover / click, a group filter, link kinds on and off
    let selected: string | null = null, hover: string | null = null, filter = "all";
    const show: { [kind: string]: boolean } = { req: true, syn: true, fork: true, drop: true };
    const apply = (): void => {
        const key = hover ?? selected, on = new Set<string>(), lit: number[] = [];
        const touch = (indices: number[]): void => indices.forEach((i) => {
            const e = graph.edges[i];
            if (show[e.kind]) { lit.push(i); on.add(e.from); on.add(e.to); }
        });
        if (key) { on.add(key); touch(LinksOf(graph, key)); }
        else if (filter !== "all") {
            graph.nodes.forEach((n) => { if (n.group === filter) on.add(n.key); });
            touch(graph.edges.map((e, i) => i).filter((i) => graph.byKey[graph.edges[i].from].group === filter || graph.byKey[graph.edges[i].to].group === filter));
        }
        svg.classList.toggle("focus", on.size > 0);
        Object.entries(nodeEls).forEach(([k, n]) => { n.classList.toggle("on", on.has(k)); n.classList.toggle("sel", k === selected); });
        const litSet = new Set(lit);
        edgeEls.forEach((p, i) => { p.classList.toggle("on", litSet.has(i)); p.style.display = show[graph.edges[i].kind] ? "" : "none"; });
        dots(lit);
    };
    const select = (key: string | null): void => {
        selected = key;
        hover = null;
        apply();
        options.onSelect?.(key);
    };
    if (options.interactive) {
        const nodeAt = (e: Event): string | null => {
            const n = (e.target as Element).closest<SVGGElement>(".node");
            return n ? n.dataset.k! : null;
        };
        svg.addEventListener("click", (e) => { const k = nodeAt(e); if (k) select(k); });
        svg.addEventListener("keydown", (e) => { const k = nodeAt(e); if (k && (e.key === "Enter" || e.key === " ")) { e.preventDefault(); select(k); } });
        svg.addEventListener("mouseover", (e) => { const k = nodeAt(e); if (k !== hover) { hover = k; apply(); } });
        svg.addEventListener("mouseleave", () => { hover = null; apply(); });
    }

    // ---- live: the run's abilities and links lit, a node flashes when its ability strikes
    let taken: { [key: string]: string | undefined } = {};
    const pinged: { [key: string]: number } = {};
    const elementColor: { [key: string]: string } = {};
    Survivor.ELEMENTS.forEach((e) => { elementColor[e.key] = hex(e.color); });
    const setState = (items: Record<string, number>, elements: Record<string, string>, paths: Record<string, string>): void => {
        taken = paths;
        const view = LiveState(graph, items, paths, elements);
        Object.entries(nodeEls).forEach(([k, n]) => {
            const s = view.nodes[k];
            n.classList.toggle("on", s.on);
            n.classList.toggle("open", graph.byKey[k].path && s.open);
            n.querySelector("text.lv")!.textContent = s.level > 0 ? `level ${s.level}` : "";
            const ring = n.querySelector<SVGCircleElement>("circle.ring")!, color = s.element ? elementColor[s.element] : undefined;
            ring.style.stroke = color ?? "";
            ring.style.strokeWidth = color ? "5" : "";
        });
        const lit: number[] = [];
        edgeEls.forEach((p, i) => {
            p.classList.toggle("on", view.lit[i]);
            if (view.lit[i] && graph.edges[i].kind !== "fork") lit.push(i);
        });
        dots(lit);
    };
    const ping = (event: { kind: string; weapon?: string }): void => {
        const key = PingKey(event, taken), n = key !== undefined ? nodeEls[key] : undefined;
        if (!n || still || performance.now() - (pinged[key!] ?? 0) < PING_MS) return;
        pinged[key!] = performance.now();
        n.classList.remove("ping");
        void n.getBBox();
        n.classList.add("ping");
        setTimeout(() => n.classList.remove("ping"), 260);
    };

    if (options.interactive) apply();
    return {
        graph, select, setState, ping, apply,
        selected: (): string | null => selected,
        setFilter: (group: string): void => { filter = group; selected = null; apply(); },
        setShow: (kind: string, on: boolean): void => { show[kind] = on; apply(); },
    };
}
