// The browser Play tab and test bench: a run of the shared rules drawn on a canvas, the pick menus drawn from the shared
// menu model (the same cards, titles and text box the addon draws), a HUD, and the bench controls (seed, same seed
// again, speed, pause and step, bot autopilot, event log, per-minute stats). Texts come from the skills page data (the
// names the addon shows); no betting.
import { Survivor } from "../rules/rules";
import type { Choice, Enemy, Run, SurvivorEvent } from "../rules/types";
import { GLYPH_SHAPES } from "../view/icons";
import { BuildMenu, GROUP_COLORS, MenuLayout } from "../view/menus";
import type { MenuCard, MenuView, Part } from "../view/menus";
import { BOT_ORDER, PICKS, runSeed, seeded } from "./bots";

interface PageItem { key: string; kind: string; name: string; description: string; color: string; maximum: number;
    levels: (string | { damage: number; cooldown: number; count?: number; dps: number })[] }
interface PageElement { key: string; name: string; modifier: string; color: string; on: Record<string, string> }
interface PagePath { key: string; of: string; name: string; description: string; levels: string[] }
export interface PageData { items: PageItem[]; elements: { list: PageElement[] }; paths: PagePath[]; heal: number }

// what the page does with a run besides this tab (the live relation map)
export interface PlayHooks {
    onState?: (items: Record<string, number>, elements: Record<string, string>, paths: Record<string, string>) => void;
    onEvent?: (event: SurvivorEvent) => void;
}

interface Effect { kind: string; x: number; y: number; radius: number; color: string; age: number; life: number;
    points?: number[][] }
interface Spark { x: number; y: number; vx: number; vy: number; age: number; life: number; size: number }
// a shadow particle: streams round a black hole towards its core (`hole` set), or flies out of a burst
interface Mote { x: number; y: number; vx: number; vy: number; age: number; life: number; hole?: { x: number; y: number };
    angle: number; out: number }
interface LogLine { time: number; group: string; text: string }
interface MinuteRow { minute: number; level: number; kills: number; alive: number; hp: number; maxHp: number; owned: number }

const SPEEDS = [1, 4, 16, 64];
const LOG_GROUPS: [string, string][] = [["pick", "Picks"], ["element", "Elements"], ["path", "Paths"], ["tower", "Tower"],
    ["kill", "Kills"], ["minute", "Minutes"]];
const GROUP_NAME: Record<string, string> = { active: "Attack", upgrade: "Upgrade", passive: "Passive effect" };
// the addon's arena, in which the menu model lays out its rows (the page only takes the rows from it)
const ARENA_WIDTH = 290, ARENA_HEIGHT = 200, HUD_TOP = 141;
// a touch on a card held this long reads it instead of picking it
const HOLD_MS = 350;
const AREA = new Set(["nova", "cleave"]);
const SHADOW = "#a64ed9";
const VENOM = "#6fe24a", VINE = "#8a6a32", HOLY = "#ffd75e";
const STAR = "#c9b8ff", MARK = "#b06bff";   // starfall paths: the stuck star and its pricks, the highlight orb
const ICE = "#9fe6ff", BLOOD = "#d23a3a", EMBER = "#ff7a2a", STORM = "#8fb8ff", ARCANE = "#d98cff";   // the paths' own colours

const esc = (text: string | number): string => String(text).replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
const rgb = (color: number[]): string =>
    `rgb(${Math.round(color[0] * 255)},${Math.round(color[1] * 255)},${Math.round(color[2] * 255)})`;
const clock = (seconds: number): string =>
    `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, "0")}`;   // non-negative

export function mount(root: HTMLElement, data: PageData, hooks: PlayHooks = {}) {
    const ITEM: Record<string, PageItem> = {};
    data.items.forEach((item) => { ITEM[item.key] = item; });
    const ELEMENT: Record<string, PageElement> = {};
    data.elements.list.forEach((element) => { ELEMENT[element.key] = element; });
    const PATH: Record<string, PagePath> = {};
    data.paths.forEach((path) => { PATH[path.key] = path; });
    // an ability that took a path is shown as "<ability> - <path>" with the path's description from then on
    const pathName = (key: string): string => `${ITEM[PATH[key].of]?.name ?? PATH[key].of} - ${PATH[key].name}`;
    const nameOf = (key: string): string => key === Survivor.HEAL.key ? "Heal" : run.paths[key] !== undefined
        ? pathName(run.paths[key]!) : ITEM[key] ? ITEM[key].name : key;

    root.innerHTML = `
<div class="bar pbar" role="toolbar" aria-label="Run">
  <label class="seed">Seed <input id="p-seed" type="number" min="1" step="1" value="1"></label>
  <button class="chip" id="p-new">New run</button>
  <button class="chip" id="p-again" title="The same seed: the same monsters and the same cards">Same seed again</button>
  <span class="sep"></span>
  ${SPEEDS.map((s) => `<button class="chip" data-speed="${s}" aria-pressed="${s === 1}">x${s}</button>`).join("")}
  <button class="chip" id="p-pause" aria-pressed="false">Pause</button>
  <button class="chip" id="p-step" title="One step of 1/30 s (while paused)">Step</button>
  <span class="sep"></span>
  <label class="seed">Picks <select id="p-bot"><option value="">You</option>
    ${BOT_ORDER.map((b) => `<option value="${b}">Bot: ${b}</option>`).join("")}</select></label>
  <span class="sep"></span>
  <button class="chip" id="p-bomb">Bomb</button>
  <button class="chip" id="p-giveup">Give up</button>
</div>
<div class="play">
  <div class="arena">
    <div class="hud" id="p-hud"></div>
    <div class="stage"><canvas id="p-arena" aria-label="Survivor arena"></canvas></div>
    <div class="overlay" id="p-overlay" hidden></div>
  </div>
  <aside class="panel">
    <h3>Tower</h3><div id="p-owned" class="owned"></div>
    <h3 style="margin-top:14px">Per minute</h3><div id="p-minutes"></div>
  </aside>
</div>
<div class="plog">
  <div class="bar" role="toolbar" aria-label="Event log filter"><b>Event log</b>
    ${LOG_GROUPS.map(([g, n]) => `<button class="chip" data-log="${g}" aria-pressed="true">${n}</button>`).join("")}</div>
  <ol id="p-log" class="log"></ol>
</div>`;
    const $ = <T extends HTMLElement>(id: string): T => root.querySelector("#" + id) as T;
    const canvas = $<HTMLCanvasElement>("p-arena"), ctx = canvas.getContext("2d")!;
    const hud = $("p-hud"), overlay = $("p-overlay"), owned = $("p-owned"), minutes = $("p-minutes"), log = $("p-log");
    const seedInput = $<HTMLInputElement>("p-seed"), botSelect = $<HTMLSelectElement>("p-bot");

    let run: Run = undefined as unknown as Run;
    let seed = 1, bot = "", speed = 1, paused = false, bombs = 1;
    let effects: Effect[] = [], lines: LogLine[] = [], rows: MinuteRow[] = [];
    let killBatch = 0, killSecond = 0, hurtFlash = 0, bombFlash = 0;
    // a path menu with no ability left still opens as "Choose a path", shows a red X and "no abilities" and closes
    // by itself; while you pick, the run waits for it (bots go on)
    const SKIP_NOTICE = 1.8;
    let skipNotice = 0, shownSkip = false;
    let pickedFrom: DOMRect | undefined;
    // fire look only (never read by the rules): embers in arena units, the last places of each flamesnake head,
    // and the burning patches already lit once
    let sparks: Spark[] = [];
    let motes: Mote[] = [];
    let tails = new WeakMap<object, number[][]>(), lit = new WeakSet<object>();
    let shownChoices: Choice[] | undefined | null = null, shownOwned = "", logDirty = true, shownRows = -1, ended = false;
    const logShown: Record<string, boolean> = {};
    LOG_GROUPS.forEach(([g]) => { logShown[g] = true; });

    function note(group: string, text: string): void {
        lines.push({ time: run.time, group, text });
        if (lines.length > 600) lines = lines.slice(-500);
        logDirty = true;
    }

    function start(newSeed: number, newBot?: string): void {
        seed = Math.max(1, Math.floor(newSeed) || 1);
        if (newBot !== undefined) bot = newBot;
        seedInput.value = String(seed);
        botSelect.value = bot;
        run = Survivor.NewRun("web", 0, seeded(runSeed(seed)));
        effects = []; lines = []; rows = []; killBatch = 0; killSecond = 0; bombs = 1; hurtFlash = 0; bombFlash = 0;
        skipNotice = 0; shownSkip = false;
        sparks = []; motes = []; tails = new WeakMap(); lit = new WeakSet();
        shownChoices = null; shownOwned = ""; shownRows = -1; ended = false;
        note("pick", `Seed ${seed}, picks by ${bot === "" ? "you" : "bot " + bot}`);
        botPicks();
        render();
    }

    // ------------------------------------------------------------------ choices
    function choose(index: number): void {
        const choice = run.choices?.[index - 1];
        if (choice === undefined) return;
        // an element is logged once its ability is chosen: Back can still undo the element pick
        // the path menu's second step grows out of the ability card that was picked: remember where it was
        if (choice.pick === "pathAbility") pickedFrom = overlay.querySelector(`[data-i="${index}"]`)?.getBoundingClientRect();
        if (choice.pick === "element" || choice.pick === "pathAbility") { /* nothing yet */ }
        else if (choice.pick === "path") note("path", pathName(choice.key))
        else if (choice.pick === "target") note("element", `${ELEMENT[choice.element!]?.name ?? choice.element} on ${nameOf(choice.key)}`);
        else note("pick", choice.key === Survivor.HEAL.key ? `Heal +${data.heal}` : `${nameOf(choice.key)} level ${choice.level}`);
        Survivor.Choose(run, index);
        drainEvents();
    }
    function botPicks(): void {
        let guard = 0;
        while (bot !== "" && run.choices !== undefined && guard++ < 20) choose(PICKS[bot](run));
    }
    // ------------------------------------------------------------------ menus (the shared menu model, in page words)
    function levelLine(key: string, level: number, path?: string): string {
        const line = path !== undefined ? PATH[path]?.levels[level - 1] : ITEM[key]?.levels[level - 1];
        return typeof line === "string" ? line
            : line ? `Damage ${line.damage}, every ${line.cooldown} s${line.count ? `, ${line.count} at once` : ""}` : "";
    }
    function partText(part: Part): string {
        switch (part.kind) {
            case "key":
                return part.key.replace(/\{(\w+)\}/g, (all, name: string) => part.params?.[name] ? partText(part.params[name]) : all);
            case "ability":
                if (part.key === Survivor.HEAL.key) return "Heal";
                return part.path !== undefined ? pathName(part.path) : ITEM[part.key]?.name ?? part.key;
            case "path": return PATH[part.key]?.name ?? part.key;
            case "element": return ELEMENT[part.key]?.name ?? part.key;
            case "about":
                if (part.key === Survivor.HEAL.key) return `Heals the tower by ${data.heal}.`;
                return part.path !== undefined ? PATH[part.path]?.description ?? "" : ITEM[part.key]?.description ?? "";
            case "elementOn": {
                const element = ELEMENT[part.key];
                return part.on !== undefined ? element?.on[part.on] ?? "" : element?.modifier ?? "";
            }
            case "group": return GROUP_NAME[part.group] ?? part.group;
            case "raw": return part.text;
            case "levels": return levelLine(part.key, part.level, part.path);
        }
        return "";
    }
    // the text box lines of a card, as HTML: the first line bold, a line without words left out
    function cardText(card: MenuCard): string {
        return card.lines.map((line, i) => {
            const text = line.parts.map(partText).join("");
            if (text === "") return "";
            const tag = i === 0 ? "b" : "small";
            return `<${tag} style="color:${rgb(line.color)}">${esc(text)}</${tag}>`;
        }).join("");
    }
    const glyphSvg = (card: MenuCard, r: number): string => {
        const body = card.ability !== undefined && ITEM[card.ability] ? ITEM[card.ability].color
            : card.element !== undefined && card.pick === "element" ? ELEMENT[card.element]?.color ?? rgb(card.rim) : rgb(card.rim);
        const ring = rgb(card.ring ?? card.rim);
        return `<svg viewBox="${-r - 3} ${-r - 3} ${2 * r + 6} ${2 * r + 6}" aria-hidden="true">` +
            `<circle class="body" r="${r}" fill="${body}"/><circle class="ring${card.ring ? " on" : ""}" r="${r}" stroke="${ring}"/>` +
            `<path transform="translate(${-r * 0.62},${-r * 0.62}) scale(${r * 1.24 / 24})" ` +
            `d="${GLYPH_SHAPES[card.icon.glyph] ?? GLYPH_SHAPES.star}"/></svg>`;
    };
    // a picture card: name on top, the glyph, level pips (filled up to the level the card leads to); the rim in the
    // group colour, a ring in the element or path colour
    function cardHtml(card: MenuCard): string {
        const pips = card.maximum > 0 ? `<span class="pips">${Array.from({ length: card.maximum },
            (_, i) => `<i${i < card.level ? ' class="on"' : ""}></i>`).join("")}</span>` : "";
        const label = card.lines.map((line) => line.parts.map(partText).join("")).filter((t) => t !== "").join(". ");
        return `<button class="pcard" data-i="${card.index}" style="--c:${rgb(card.rim)}" aria-label="${esc(label)}">` +
            `<span class="nm">${esc(partText(card.name))}</span><span class="pic">${glyphSvg(card, 22)}</span>${pips}</button>`;
    }
    // an element orb spirals out of the tower (see placeOrbs); it reads in the text box like a card
    function orbHtml(card: MenuCard, i: number): string {
        const element = ELEMENT[card.key];
        const name = partText(card.name);
        return `<button class="porb" data-i="${card.index}" style="--c:${element?.color ?? rgb(card.rim)};--d:${i * 120}ms" ` +
            `aria-label="${esc(name)}"><span class="ov"><span class="ol"><span class="os">` +
            `<svg class="oi" viewBox="0 0 24 24" aria-hidden="true"><path d="${GLYPH_SHAPES[card.icon.glyph] ?? GLYPH_SHAPES.star}"/></svg>` +
            `</span></span></span></button>`;
    }
    let menuView: MenuView | undefined;
    function menuHtml(view: MenuView): string {
        if (view.kind === "element") return `<div class="porbs">${view.cards.map(orbHtml).join("")}</div>`;
        const layout = MenuLayout(view, ARENA_WIDTH, ARENA_HEIGHT, HUD_TOP);
        let at = 0;
        return layout.rows.map((count) => {
            const row = view.cards.slice(at, at + count);
            at += count;
            return `<div class="pcards">${row.map(cardHtml).join("")}</div>`;
        }).join("");
    }
    // the text box above the cards: a card's lines while it is hovered, focused or held; empty otherwise
    function showText(el: HTMLElement | null): void {
        const box = overlay.querySelector<HTMLElement>(".tipbox");
        if (!box) return;
        const card = el ? menuView?.cards[Number(el.dataset.i) - 1] : undefined;
        box.innerHTML = card ? cardText(card) : "";
        box.style.borderColor = card && el ? getComputedStyle(el).getPropertyValue("--c") : "";
    }
    function renderOverlay(): void {
        if (run.finished !== undefined) {
            overlay.hidden = false;
            overlay.innerHTML = `<div class="end"><h3>The tower fell</h3><p>${clock(run.time)}, level ${run.level}, ` +
                `${run.kills} monsters</p><div class="bar"><button class="chip" data-act="again">Same seed again</button>` +
                `<button class="chip" data-act="new">New run</button></div></div>`;
            shownChoices = null;
            return;
        }
        if (skipNotice > 0) {
            if (shownSkip) return;
            shownSkip = true; shownChoices = null;
            overlay.hidden = false;
            overlay.innerHTML = `<div class="menu pskip" role="status"><h3>Choose a path</h3>` +
                `<svg class="px" viewBox="0 0 60 60" aria-hidden="true"><path pathLength="1" d="M14 14 46 46"/>` +
                `<path pathLength="1" d="M46 14 14 46"/></svg><p>No abilities with a path left</p></div>`;
            return;
        }
        if (shownSkip) { shownSkip = false; shownChoices = null; overlay.hidden = true; overlay.innerHTML = ""; }
        if (run.choices === shownChoices) return;
        shownChoices = run.choices;
        if (run.choices === undefined || bot !== "") { overlay.hidden = true; overlay.innerHTML = ""; return; }
        const view = BuildMenu(run)!;
        menuView = view;
        const pathStep = view.kind === "pathAbility" || view.kind === "path";
        const of = view.kind === "path" ? ITEM[PATH[view.cards[0].key].of] : undefined;
        overlay.hidden = false;
        overlay.innerHTML = `<div class="menu${pathStep ? " pmenu" : ""}">` +
            (view.kind === "pathAbility" ? FORK_GLYPH : "") + `<h3>${esc(partText(view.title))}</h3>` +
            `<div class="tipslot"><div class="tipbox" aria-live="polite"></div></div>` +
            (of ? `<div class="pstem" style="--c:${of.color}"><i></i></div><svg class="pfork" aria-hidden="true"></svg>` : "") +
            menuHtml(view) +
            (view.back ? `<button class="chip" data-act="back">Back</button>` : "") + `</div>`;
        fitNames();
        if (view.kind === "element") placeOrbs();
        if (pathStep) stagePathMenu(of !== undefined);
        if (view.kind !== "path") pickedFrom = undefined;
    }
    // the path menu comes in stages: the ability cards one after another; after a pick, a node in the ability's
    // colour flies from its card to the top of the fork, the fork grows out of it, and the path cards appear one
    // after another at its ends
    const FORK_GLYPH = `<svg class="pglyph" viewBox="0 0 40 32" aria-hidden="true"><path pathLength="1" d="M20 30V17"/>` +
        `<path pathLength="1" d="M20 17C20 10 9 10 7 3"/><path pathLength="1" d="M20 17C20 10 31 10 33 3"/></svg>`;
    function stagePathMenu(paths: boolean): void {
        const first = paths ? 0.8 : 0.3, step = 0.16;
        const cards = overlay.querySelectorAll<HTMLElement>(".pmenu .pcard");
        cards.forEach((card, i) => card.style.setProperty("--d", `${first + i * step}s`));
        overlay.querySelector<HTMLElement>(".pmenu > .chip")?.style.setProperty("--d", `${first + cards.length * step}s`);
        if (!paths) return;
        const from = pickedFrom;
        // measured a frame later, once the cards have their size
        requestAnimationFrame(() => {
            const stem = overlay.querySelector<HTMLElement>(".pstem"), fork = overlay.querySelector<SVGSVGElement>(".pfork");
            if (!stem || !fork) return;
            const s = stem.querySelector("i")!.getBoundingClientRect();
            if (from) {
                stem.style.setProperty("--fx", `${from.left + from.width / 2 - (s.left + s.width / 2)}px`);
                stem.style.setProperty("--fy", `${from.top + from.height / 2 - (s.top + s.height / 2)}px`);
            }
            stem.classList.add("fly");
            const box = fork.getBoundingClientRect(), x0 = s.left + s.width / 2 - box.left, h = box.height;
            fork.setAttribute("viewBox", `0 0 ${box.width} ${h}`);
            fork.innerHTML = Array.from(overlay.querySelectorAll<HTMLElement>(".pmenu .pcard")).map((card) => {
                const r = card.getBoundingClientRect(), x = r.left + r.width / 2 - box.left;
                const color = getComputedStyle(card).getPropertyValue("--c").trim();
                return `<path pathLength="1" style="stroke:${color};color:${color}" ` +
                    `d="M${x0} 0C${x0} ${h * 0.6} ${x} ${h * 0.4} ${x} ${h}"/>`;
            }).join("");
        });
    }
    // each orb's spiral starts at the arena centre (the tower): its offset from there, for the CSS vortex
    function placeOrbs(): void {
        const box = canvas.getBoundingClientRect();
        const cx = box.left + box.width / 2, cy = box.top + box.height / 2;
        overlay.querySelectorAll<HTMLElement>(".porb .ov").forEach((orb) => {
            const r = orb.getBoundingClientRect();
            orb.style.setProperty("--vx", `${cx - (r.left + r.width / 2)}px`);
            orb.style.setProperty("--vy", `${cy - (r.top + r.height / 2)}px`);
        });
    }
    // a long word gets a smaller font until it fits the card, never a break inside the word
    function fitNames(): void {
        overlay.querySelectorAll<HTMLElement>(".pcard .nm").forEach((n) => {
            let size = parseFloat(getComputedStyle(n).fontSize) || 12;
            while (n.scrollWidth > n.clientWidth + 0.5 && size > 8) n.style.fontSize = (size -= 0.5) + "px";
            if (n.scrollWidth > n.clientWidth + 0.5) n.style.overflowWrap = "anywhere";
        });
    }
    // reading a card: hover with the mouse, keyboard focus, or a touch held for HOLD_MS (the click after a hold is
    // swallowed: the hold only read the card)
    let holdTimer = 0, held: HTMLElement | null = null, swallow = false;
    const cardAt = (e: Event): HTMLElement | null => (e.target as HTMLElement).closest?.<HTMLElement>(".pcard, .porb") ?? null;
    overlay.addEventListener("pointerover", (e) => { const c = cardAt(e); if (c && e.pointerType === "mouse") showText(c); });
    overlay.addEventListener("pointerout", (e) => {
        const c = cardAt(e);
        if (c && e.pointerType === "mouse" && !c.contains(e.relatedTarget as Node | null)) showText(null);
    });
    overlay.addEventListener("focusin", (e) => { const c = cardAt(e); if (c) showText(c); });
    overlay.addEventListener("pointerdown", (e) => {
        const c = cardAt(e);
        if (!c || e.pointerType === "mouse") return;
        clearTimeout(holdTimer);
        holdTimer = window.setTimeout(() => { held = c; c.classList.add("hold"); showText(c); }, HOLD_MS);
    });
    const release = (): void => {
        clearTimeout(holdTimer);
        if (!held) return;
        held.classList.remove("hold");
        held = null;
        swallow = true;
        showText(null);
        window.setTimeout(() => { swallow = false; }, 400);
    };
    overlay.addEventListener("pointerup", release);
    overlay.addEventListener("pointercancel", release);
    overlay.addEventListener("click", (e) => { if (swallow) { swallow = false; e.stopPropagation(); e.preventDefault(); } }, true);
    overlay.addEventListener("contextmenu", (e) => { if (cardAt(e)) e.preventDefault(); });
    overlay.addEventListener("click", (e) => {
        const target = e.target as HTMLElement;
        const card = target.closest<HTMLElement>("[data-i]");
        if (card) { choose(Number(card.dataset.i)); render(); return; }
        const act = target.closest<HTMLElement>("[data-act]")?.dataset.act;
        if (act === "back") { if (!Survivor.ElementBack(run)) Survivor.PathBack(run); render(); }
        else if (act === "again") start(seed);
        else if (act === "new") start(seed + 1);
    });

    // ------------------------------------------------------------------ events
    function drainEvents(): void {
        for (const event of Survivor.TakeEvents(run)) {
            hooks.onEvent?.(event);
            const kind = event.kind;
            const color = event.element ? ELEMENT[event.element]?.color ?? "#fff"
                : event.weapon && ITEM[event.weapon] ? ITEM[event.weapon].color : "#fff";
            if (kind === "kill") {
                const enemy = Survivor.ENEMY_BY_KEY[event.enemy!];
                effects.push({ kind: "pop", x: event.x!, y: event.y!, radius: 10, color: enemy ? rgb(enemy.color) : "#fff", age: 0, life: 0.4 });
                killBatch++;
            } else if (kind === "zap") {
                effects.push({ kind: "zap", x: 0, y: 0, radius: 0, color, age: 0, life: 0.18, points: event.points });
            } else if (kind === "blast" && event.weapon === "imp") {   // an imp blows up: a purple burst
                effects.push({ kind: "ring", x: event.x!, y: event.y!, radius: event.radius!, color: SHADOW, age: 0, life: 0.3 });
                burst(event.x!, event.y!, 10, 50);
            } else if (kind === "poisonjump") {   // the poison leaps on: a green drop arcs to the next monster
                effects.push({ kind: "drop", x: 0, y: 0, radius: 0, color: VENOM, age: 0, life: 0.35, points: event.points });
            } else if (kind === "prick") {   // prickly: a short pale spark from the stuck star to the pricked monster
                effects.push({ kind: "zap", x: 0, y: 0, radius: 0, color: STAR, age: 0, life: 0.15, points: event.points });
            } else if (kind === "shieldspark") {   // retribution: a thin gold spark back at the attacker
                effects.push({ kind: "zap", x: 0, y: 0, radius: 0, color: HOLY, age: 0, life: 0.2, points: event.points });
            } else if (kind === "shieldfull") {   // bulwark: a short blue pulse when the shield is full again
                effects.push({ kind: "ring", x: 0, y: 0, radius: Survivor.TOWER_RADIUS + 9, color: "#8fc8ff", age: 0, life: 0.3 });
            } else if (kind === "shieldblock") {   // bulwark: the breaking hit is blocked whole
                effects.push({ kind: "ring", x: 0, y: 0, radius: Survivor.TOWER_RADIUS + 6, color: "#ffffff", age: 0, life: 0.35 });
                note("tower", "Bulwark blocked a whole hit");
            } else if (kind === "tesla" || kind === "bite" || kind === "drag") {   // segments: [x1, y1, x2, y2] each
                effects.push({ kind: "segs", x: 0, y: 0, radius: 0, color: kind === "tesla" ? STORM : kind === "bite" ? ICE : "#d9d9d9",
                    age: 0, life: kind === "drag" ? 0.4 : 0.2, points: event.points });
            } else if (kind === "surge") {   // every monster struck at once: a spoke from the tower to each
                effects.push({ kind: "segs", x: 0, y: 0, radius: 0, color: STORM, age: 0, life: 0.3,
                    points: (event.points ?? []).map((p) => [0, 0, p[0], p[1]]) });
            } else if (kind === "glacier") {
                effects.push({ kind: "ring", x: event.x!, y: event.y!, radius: event.radius!, color: ICE, age: 0, life: 0.3 });
            } else if (kind === "wind") {
                effects.push({ kind: "collapse", x: event.x!, y: event.y!, radius: Survivor.FORCES.wind.radius!, color: "#cfe9e0", age: 0, life: 0.5 });
            } else if (kind === "volcano") {
                effects.push({ kind: "ring", x: event.x!, y: event.y!, radius: 18, color: EMBER, age: 0, life: 0.5 });
                burst(event.x!, event.y!, 14, 60);
            } else if (kind === "knockout") {
                effects.push({ kind: "sweep", x: 0, y: 0, radius: event.radius!, color: ITEM.cleave.color, age: 0, life: Survivor.KNOCKOUT_LAP });
            } else if (kind === "arcaneblast") {
                effects.push({ kind: "ring", x: 0, y: 0, radius: event.radius!, color: ARCANE, age: 0, life: 0.4 });
            } else if (kind === "banish") {
                effects.push({ kind: "collapse", x: event.x!, y: event.y!, radius: event.radius! + 10, color: HOLY, age: 0, life: 0.45 });
            } else if (kind === "retaliate") {
                effects.push({ kind: "ring", x: 0, y: 0, radius: Survivor.TOWER_RADIUS + 14, color: BLOOD, age: 0, life: 0.3 });
            } else if (kind === "blast") {
                effects.push({ kind: "ring", x: event.x!, y: event.y!, radius: event.radius!,
                    color: event.weapon === "retribution" ? HOLY : color, age: 0, life: 0.35 });
            } else if (kind === "fieldend" && event.field === "void") {   // the hole collapses
                effects.push({ kind: "collapse", x: event.x!, y: event.y!, radius: event.radius!, color: SHADOW, age: 0, life: 0.35 });
                burst(event.x!, event.y!, 18, 70);
                motes = motes.filter((m) => m.hole === undefined || m.hole.x !== event.x || m.hole.y !== event.y);
            } else if (AREA.has(kind)) {
                effects.push({ kind: kind === "nova" ? "ring" : "sweep", x: 0, y: 0, radius: event.radius!,
                    color: ELEMENT[run.elements[kind] ?? ""]?.color ?? ITEM[kind].color, age: 0, life: 0.35 });
            } else if (kind === "hurt") {
                hurtFlash = 0.25;
            } else if (kind === "levelup") {
                effects.push({ kind: "ring", x: 0, y: 0, radius: 40, color: "#e8b04a", age: 0, life: 0.6 });
            } else if (kind === "shieldbreak") {
                effects.push({ kind: "ring", x: 0, y: 0, radius: Survivor.TOWER_RADIUS + 12, color: "#8fc8ff", age: 0, life: 0.4 });
                note("tower", "Barrier broke");
            } else if (kind === "revive") {
                effects.push({ kind: "ring", x: 0, y: 0, radius: 70, color: "#ffd34d", age: 0, life: 0.8 });
                note("tower", "The tower rose again");
            } else if (kind === "pathSkip") {
                skipNotice = SKIP_NOTICE;
                note("path", "Path menu skipped: no ability with a path left");
            } else if (kind === "bomb") {
                bombFlash = 0.5;
                note("tower", "Bomb");
            } else if (kind === "milestone" || kind === "capped") {
                note("minute", `${clock(run.time)} reached`);
            } else if (kind === "lost") {
                note("tower", `The tower fell at ${clock(run.time)}`);
            }
        }
        const second = Math.floor(run.time);
        if (killBatch > 0 && (second !== killSecond || run.finished !== undefined)) {
            note("kill", `${killBatch} killed (${run.kills} in all)`);
            killBatch = 0;
            killSecond = second;
        }
        while (rows.length < Math.floor(run.time / 60)) snapshot(rows.length + 1);
        if (run.finished !== undefined && !ended) { ended = true; snapshot(run.time / 60); }
    }
    function snapshot(minute: number): void {
        let count = 0;
        for (const key in run.items) count += run.items[key]! > 0 ? 1 : 0;
        rows.push({ minute, level: run.level, kills: run.kills, alive: run.enemies.length, hp: Math.ceil(Math.max(0, run.hp)),
            maxHp: run.maxHp, owned: count });
    }

    // ------------------------------------------------------------------ simulation
    function advance(seconds: number): void {
        let left = seconds;
        while (left > 1e-9 && run.finished === undefined) {
            if (run.choices !== undefined) {
                if (bot === "") break;
                botPicks();
            }
            const chunk = Math.min(0.2, left);
            Survivor.Advance(run, chunk);
            left -= chunk;
            drainEvents();
        }
        botPicks();
    }
    function stepOnce(): void {
        if (run.choices !== undefined && bot !== "") botPicks();
        Survivor.Advance(run, Survivor.STEP + 1e-9);
        drainEvents();
        botPicks();
        render();
    }

    // ------------------------------------------------------------------ drawing
    function drawEnemy(enemy: Enemy, scale: number): void {
        const kind = Survivor.ENEMY_BY_KEY[enemy.kind], x = enemy.x * scale, y = -enemy.y * scale, r = enemy.radius * scale;
        const slowed = enemy.slow > 0 || (enemy.chill ?? 0) > 0;
        ctx.fillStyle = enemy.flash > 0 ? "#fff" : slowed ? "#8fc8ff" : rgb(kind.color);
        ctx.beginPath();
        if (enemy.kind === "wolf") {   // a wedge pointing at the tower
            const a = Math.atan2(-y, -x);
            ctx.moveTo(x + Math.cos(a) * r * 1.3, y + Math.sin(a) * r * 1.3);
            ctx.lineTo(x + Math.cos(a + 2.4) * r, y + Math.sin(a + 2.4) * r);
            ctx.lineTo(x + Math.cos(a - 2.4) * r, y + Math.sin(a - 2.4) * r);
        } else if (enemy.kind === "bear") {
            ctx.rect(x - r, y - r, 2 * r, 2 * r);
        } else {
            ctx.arc(x, y, r, 0, Math.PI * 2);
        }
        ctx.fill();
        if (enemy.kind === "spider") {
            ctx.strokeStyle = ctx.fillStyle; ctx.lineWidth = 1; ctx.beginPath();
            for (let i = 0; i < 4; i++) { const a = i * Math.PI / 4 + Math.PI / 8; ctx.moveTo(x - Math.cos(a) * r * 1.6, y - Math.sin(a) * r * 1.6); ctx.lineTo(x + Math.cos(a) * r * 1.6, y + Math.sin(a) * r * 1.6); }
            ctx.stroke();
        }
        const status = (enemy.burn ?? 0) > 0 ? "#ff8a3a" : (enemy.poison ?? 0) > 0 ? "#6fe24a" : "";
        if (status) { ctx.strokeStyle = status; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(x, y, r + 2, 0, Math.PI * 2); ctx.stroke(); }
        if ((enemy.root ?? 0) > 0) {   // rooted: vines curl up round the monster
            ctx.strokeStyle = VINE; ctx.lineWidth = 1.5; ctx.beginPath();
            for (let i = 0; i < 4; i++) {
                const a = i * Math.PI / 2 + 0.4;
                ctx.moveTo(x + Math.cos(a) * (r + 4), y + Math.sin(a) * (r + 4));
                ctx.quadraticCurveTo(x + Math.cos(a + 0.6) * (r + 1), y + Math.sin(a + 0.6) * (r + 1), x + Math.cos(a + 1.1) * r * 0.4, y + Math.sin(a + 1.1) * r * 0.4);
            }
            ctx.stroke();
        }
        if ((enemy.star ?? 0) > 0) {   // prickly: a small four-point star stuck in the monster
            const s = Math.max(3, r * 0.7);
            ctx.fillStyle = STAR; ctx.beginPath();
            for (let i = 0; i < 8; i++) {
                const a = i * Math.PI / 4 + run.time * 3, d = i % 2 === 0 ? s : s * 0.35;
                ctx.lineTo(x + Math.cos(a) * d, y + Math.sin(a) * d);
            }
            ctx.closePath(); ctx.fill();
        }
        if ((enemy.mark ?? 0) > 0) {   // highlight: a glowing violet orb above the monster, fading in its last second
            const fade = Math.min(1, enemy.mark!), oy = y - r - 11, pulse = 1 + 0.15 * Math.sin(run.time * 8);
            ctx.globalAlpha = 0.35 * fade; ctx.fillStyle = MARK;
            ctx.beginPath(); ctx.arc(x, oy, 5 * pulse, 0, Math.PI * 2); ctx.fill();
            ctx.globalAlpha = fade; ctx.fillStyle = "#e6d4ff";
            ctx.beginPath(); ctx.arc(x, oy, 2.2, 0, Math.PI * 2); ctx.fill();
            ctx.globalAlpha = 1;
        }
        if ((enemy.iced ?? 0) > 0) ring(x, y, r + 1.5, ICE, 2);   // iced: a pale blue rim
        if ((enemy.scorch ?? 0) > 0 && Math.random() < 0.3) {   // scorch: embers rise
            sparks.push({ x: enemy.x + (Math.random() - 0.5) * enemy.radius, y: enemy.y, vx: 0, vy: 25, age: 0, life: 0.5, size: 2 });
        }
        if ((enemy.bleed ?? 0) > 0) {   // bleed: a red drop per stack under the monster
            ctx.fillStyle = BLOOD;
            for (let i = 0; i < Math.min(5, enemy.bleedStacks ?? 0); i++) ctx.fillRect(x - 6 + i * 3, y + r + 2, 2, 3);
        }
        if ((enemy.stun ?? 0) > 0) {   // stun: three small stars circling over the head
            ctx.fillStyle = "#fff2a0";
            for (let i = 0; i < 3; i++) { const a = run.time * 6 + i * 2.1; ctx.fillRect(x + Math.cos(a) * r - 1, y - r - 6 + Math.sin(a) * 2 - 1, 2.5, 2.5); }
        }
        if (enemy.hp < enemy.maxHp) {
            ctx.fillStyle = "#000a"; ctx.fillRect(x - r, y - r - 5, 2 * r, 3);
            ctx.fillStyle = "#ff5a4a"; ctx.fillRect(x - r, y - r - 5, 2 * r * Math.max(0, enemy.hp / enemy.maxHp), 3);
        }
    }
    function ring(x: number, y: number, radius: number, color: string, width: number, dash?: number[]): void {
        ctx.beginPath(); ctx.setLineDash(dash ?? []); ctx.arc(x, y, Math.max(0, radius), 0, Math.PI * 2);
        ctx.strokeStyle = color; ctx.lineWidth = width; ctx.stroke(); ctx.setLineDash([]);
    }
    function burst(x: number, y: number, count: number, speed: number): void {
        for (let i = 0; i < count && motes.length < 400; i++) {
            const a = Math.random() * Math.PI * 2, v = speed * (0.4 + 0.6 * Math.random());
            motes.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v, age: 0, life: 0.3 + Math.random() * 0.3, angle: 0, out: 0 });
        }
    }
    function spark(x: number, y: number, vx: number, vy: number, life: number, size: number): void {
        if (sparks.length < 500) sparks.push({ x, y, vx, vy, age: 0, life, size });
    }
    // one flame tongue standing on (x, y) in canvas pixels: a teardrop, white-yellow at the root, red at the tip
    function flame(x: number, y: number, height: number, width: number, alpha: number): void {
        if (height < 0.5 || alpha <= 0) return;
        const g = ctx.createLinearGradient(x, y, x, y - height);
        g.addColorStop(0, `rgba(255,240,170,${0.85 * alpha})`);
        g.addColorStop(0.45, `rgba(255,140,30,${0.7 * alpha})`);
        g.addColorStop(1, "rgba(200,30,10,0)");
        ctx.fillStyle = g; ctx.beginPath();
        ctx.moveTo(x - width, y);
        ctx.quadraticCurveTo(x - width, y - height * 0.55, x, y - height);
        ctx.quadraticCurveTo(x + width, y - height * 0.55, x + width, y);
        ctx.arc(x, y, width, 0, Math.PI);
        ctx.fill();
    }
    // a flamesnake: a tapered, glowing body through the head's last places and a bright head that sheds sparks
    // the split paths' own shapes: fields (zero disc, ice blocks, whirlwinds), the endless 8, the beams, the units
    function drawPaths(scale: number, now: number): void {
        for (const field of run.fields ?? []) {
            const x = field.x * scale, y = -field.y * scale, radius = Survivor.Motion.Reach(field) * scale;
            if (field.key === "zero") {   // colder towards the tower
                const glow = ctx.createRadialGradient(0, 0, 0, 0, 0, radius);
                glow.addColorStop(0, "rgba(160,230,255,0.28)"); glow.addColorStop(1, "rgba(160,230,255,0.04)");
                ctx.fillStyle = glow; ctx.beginPath(); ctx.arc(0, 0, radius, 0, Math.PI * 2); ctx.fill();
                ring(0, 0, radius, "rgba(160,230,255,0.5)", 1, [3, 4]);
            } else if (field.key === "glacier") {   // a block of ice that shrinks as it melts
                ctx.fillStyle = "rgba(170,230,255,0.55)"; ctx.beginPath(); ctx.arc(x, y, radius, 0, Math.PI * 2); ctx.fill();
                ring(x, y, radius, ICE, 1.5);
            } else if (field.key === "wind") {   // a whirl of three arcs turning
                ctx.strokeStyle = "rgba(210,240,230,0.7)"; ctx.lineWidth = 1.5;
                for (let i = 0; i < 3; i++) {
                    const a = now * 9 + i * 2.1;
                    ctx.beginPath(); ctx.arc(x, y, radius * (0.4 + 0.2 * i), a, a + 1.6); ctx.stroke();
                }
            }
        }
        if (run.paths.cleave === "infinite" && run.blade !== undefined) {   // the 8 faintly, the blade running along it
            ctx.beginPath();
            for (let i = 0; i <= 48; i++) {
                const t = i / 48 * Math.PI * 2, d = 1 + Math.sin(t) ** 2;
                const px = run.blade.lobe * Math.cos(t) / d, py = run.blade.lobe * Math.sin(t) * Math.cos(t) / d;
                if (i === 0) ctx.moveTo(px * scale, -py * scale); else ctx.lineTo(px * scale, -py * scale);
            }
            ctx.strokeStyle = "rgba(220,220,230,0.2)"; ctx.lineWidth = run.blade.width * scale; ctx.stroke();
            for (let i = 0; i < 6; i++) {
                const t = run.blade.phase - i * 0.07, d = 1 + Math.sin(t) ** 2;
                const px = run.blade.lobe * Math.cos(t) / d, py = run.blade.lobe * Math.sin(t) * Math.cos(t) / d;
                ctx.globalAlpha = 1 - i / 6; ctx.fillStyle = ITEM.cleave.color;
                ctx.beginPath(); ctx.arc(px * scale, -py * scale, Math.max(2, 4 * scale), 0, Math.PI * 2); ctx.fill();
            }
            ctx.globalAlpha = 1;
        }
        for (const beam of run.beams ?? []) {   // a flickering violet line to the farthest monster
            ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(beam.x * scale, -beam.y * scale);
            ctx.strokeStyle = ARCANE; ctx.lineWidth = Math.max(1.5, Survivor.BEAM_WIDTH * scale * (0.4 + 0.2 * Math.sin(now * 30)));
            ctx.stroke();
        }
        for (const unit of run.units ?? []) {
            const x = unit.x * scale, y = -unit.y * scale;
            if (unit.kind === "volcano") {   // a dark cone with a glowing mouth
                ctx.fillStyle = "#5a2a1a"; ctx.beginPath(); ctx.moveTo(x - 9 * scale, y + 5 * scale); ctx.lineTo(x, y - 7 * scale);
                ctx.lineTo(x + 9 * scale, y + 5 * scale); ctx.fill();
                ctx.fillStyle = EMBER; ctx.beginPath(); ctx.arc(x, y - 6 * scale, Math.max(1.5, 2.5 * scale), 0, Math.PI * 2); ctx.fill();
            } else if (unit.kind === "ringbolt") {
                ctx.fillStyle = ITEM.bolt.color; ctx.beginPath(); ctx.arc(x, y, Math.max(2, 4 * scale), 0, Math.PI * 2); ctx.fill();
            } else {   // a knockout block
                ctx.save(); ctx.translate(x, y); ctx.rotate(-unit.angle);
                ctx.fillStyle = ITEM.cleave.color; ctx.fillRect(-4 * scale, -7 * scale, 8 * scale, 14 * scale);
                ctx.restore();
            }
        }
    }
    function drawSnake(shot: Run["projectiles"][number], scale: number, now: number, dt: number): void {
        let tail = tails.get(shot);
        if (!tail) { tail = []; tails.set(shot, tail); }
        const head = tail[tail.length - 1];
        if (!head || Math.hypot(head[0] - shot.x, head[1] - shot.y) > 1.5) {
            tail.push([shot.x, shot.y]);
            if (tail.length > 14) tail.shift();
        }
        const r = Math.max(2, shot.radius * scale);
        ctx.lineCap = "round";
        for (let i = 1; i < tail.length; i++) {
            const k = i / (tail.length - 1);
            ctx.strokeStyle = `rgb(${Math.round(150 + 105 * k)},${Math.round(30 + 190 * k * k)},${Math.round(10 + 110 * k * k * k)})`;
            ctx.lineWidth = r * (0.25 + 0.75 * k) * (0.85 + 0.15 * Math.sin(now * 30 + i));
            ctx.beginPath();
            ctx.moveTo(tail[i - 1][0] * scale, -tail[i - 1][1] * scale); ctx.lineTo(tail[i][0] * scale, -tail[i][1] * scale);
            ctx.stroke();
        }
        ctx.lineCap = "butt";
        const x = shot.x * scale, y = -shot.y * scale;
        ctx.globalCompositeOperation = "lighter";
        const glow = ctx.createRadialGradient(x, y, 0, x, y, r * 1.5);
        glow.addColorStop(0, "rgba(255,250,220,.9)"); glow.addColorStop(0.4, "rgba(255,170,50,.55)"); glow.addColorStop(1, "rgba(255,60,10,0)");
        ctx.fillStyle = glow; ctx.beginPath(); ctx.arc(x, y, r * 1.5, 0, Math.PI * 2); ctx.fill();
        ctx.globalCompositeOperation = "source-over";
        if (Math.random() < dt * 25) {
            const back = shot.snake!.angle + Math.PI + (Math.random() - 0.5) * 1.2, v = 15 + Math.random() * 20;
            spark(shot.x, shot.y, Math.cos(back) * v, Math.sin(back) * v + 6, 0.3 + Math.random() * 0.3, 0.8 + Math.random() * 0.7);
        }
    }
    function draw(dt: number): void {
        const ratio = devicePixelRatio || 1, width = canvas.clientWidth || 580;
        const height = width * Survivor.HALF_HEIGHT / Survivor.HALF_WIDTH;
        if (canvas.width !== Math.round(width * ratio)) { canvas.width = Math.round(width * ratio); canvas.height = Math.round(height * ratio); }
        const scale = width / (2 * Survivor.HALF_WIDTH);
        ctx.setTransform(ratio, 0, 0, ratio, width * ratio / 2, height * ratio / 2);
        const g = ctx.createRadialGradient(0, 0, 10, 0, 0, width / 1.6);
        g.addColorStop(0, "#2b2117"); g.addColorStop(1, "#100d0a");
        ctx.fillStyle = g; ctx.fillRect(-width / 2, -height / 2, width, height);
        const defense = Survivor.DefenseStats(run), tower = Survivor.TOWER_RADIUS * scale;
        if (defense.frostRadius > 0) {
            ctx.beginPath(); ctx.arc(0, 0, (defense.frostRadius + Survivor.TOWER_RADIUS) * scale, 0, Math.PI * 2);
            ctx.fillStyle = "rgba(140,200,255,.10)"; ctx.fill();
        }
        if (defense.thorns > 0) ring(0, 0, tower + (4 + defense.bramble) * scale, defense.venom > 0 ? "#76e04f" : "#7fbf4a", 2, [2, 3]);
        if (defense.root > 0) {   // bramble: a vine ring with thorns pointing out
            const v = tower + (4 + defense.bramble) * scale;
            ctx.strokeStyle = VINE; ctx.lineWidth = 2; ctx.beginPath();
            for (let i = 0; i <= 72; i++) {
                const a = i * Math.PI / 36, w = v + Math.sin(i * 1.7) * 1.5 * scale;
                if (i === 0) ctx.moveTo(Math.cos(a) * w, Math.sin(a) * w); else ctx.lineTo(Math.cos(a) * w, Math.sin(a) * w);
            }
            for (let i = 0; i < 24; i++) {
                const a = i * Math.PI / 12 + 0.1;
                ctx.moveTo(Math.cos(a) * v, Math.sin(a) * v);
                ctx.lineTo(Math.cos(a + 0.05) * (v + 4 * scale), Math.sin(a + 0.05) * (v + 4 * scale));
            }
            ctx.stroke();
        }
        // burning ground (fireball paths): a napalm patch is scorched ground with flame tongues licking round its rim,
        // a flamesnake trail is a line of small flames that shrink as they burn out; both throw up embers
        const now = performance.now() / 1000;
        for (const zone of run.zones) {
            const x = zone.x * scale, y = -zone.y * scale, r = zone.radius * scale;
            const fade = Math.min(1, zone.life / 0.4), burn = zone.life / zone.maxLife;
            const seedA = zone.x * 0.7 + zone.y * 1.3;
            if (!lit.has(zone)) {
                lit.add(zone);
                const burst = zone.kind === "napalm" ? 16 : 2;
                for (let i = 0; i < burst; i++) {
                    const a = Math.random() * Math.PI * 2, v = (zone.kind === "napalm" ? 30 : 10) * (0.5 + Math.random());
                    spark(zone.x, zone.y, Math.cos(a) * v, Math.sin(a) * v + 8, 0.5 + Math.random() * 0.4, 1.2 + Math.random());
                }
            }
            if (zone.kind === "napalm") {
                ctx.fillStyle = `rgba(24,10,2,${0.5 * fade})`;
                ctx.beginPath(); ctx.ellipse(x, y, r, r * 0.8, 0, 0, Math.PI * 2); ctx.fill();
            }
            ctx.globalCompositeOperation = "lighter";
            const flicker = 0.75 + 0.25 * Math.sin(now * 22 + seedA);
            const glow = ctx.createRadialGradient(x, y, 0, x, y, r);
            glow.addColorStop(0, `rgba(255,${zone.kind === "trail" ? 170 : 120},40,${0.5 * fade * flicker})`);
            glow.addColorStop(0.6, `rgba(220,60,10,${0.25 * fade * flicker})`);
            glow.addColorStop(1, "rgba(200,40,10,0)");
            ctx.fillStyle = glow; ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
            if (zone.kind === "napalm") {
                const tongues = Math.max(6, Math.min(14, Math.round(r / 3)));
                for (let i = 0; i < tongues; i++) {
                    const a = i / tongues * Math.PI * 2 + now * 0.4 + seedA;
                    const h = r * 0.5 * (0.55 + 0.45 * Math.sin(now * 9 + i * 2.3 + seedA)) * fade;
                    flame(x + Math.cos(a) * r * 0.72, y + Math.sin(a) * r * 0.58, h, r * 0.12, fade);
                }
                for (let i = 0; i < 3; i++) {
                    const a = i * 2.1 + seedA;
                    flame(x + Math.cos(a) * r * 0.3, y + Math.sin(a) * r * 0.25, r * 0.6 * (0.6 + 0.4 * Math.sin(now * 11 + i)) * fade, r * 0.16, fade);
                }
                if (Math.random() < dt * zone.radius * 0.5)
                    spark(zone.x + (Math.random() - 0.5) * zone.radius * 1.4, zone.y + (Math.random() - 0.5) * zone.radius,
                        (Math.random() - 0.5) * 6, 14 + Math.random() * 14, 0.6 + Math.random() * 0.6, 0.8 + Math.random() * 0.8);
            } else {
                const h = r * (0.9 + 1.3 * burn) * (0.7 + 0.3 * Math.sin(now * 14 + seedA));
                flame(x, y + r * 0.3, h, r * 0.35 * (0.5 + 0.5 * burn), fade);
                if (Math.random() < dt * 1.5)
                    spark(zone.x, zone.y, (Math.random() - 0.5) * 4, 10 + Math.random() * 10, 0.4 + Math.random() * 0.4, 0.6 + Math.random() * 0.6);
            }
            ctx.globalCompositeOperation = "source-over";
        }
        // black holes (shadow bolt - void): a faint edge where the pull reaches, particles streaming inward in a spiral
        // over the whole area, and a dark core with a purple rim
        for (const field of run.fields ?? []) {
            if (field.key !== "void") continue;
            const x = field.x * scale, y = -field.y * scale, fade = Math.min(1, field.life / 0.3, (field.seconds - field.life) / 0.15);
            ctx.globalAlpha = 0.35 * fade;
            ring(x, y, field.radius * scale, SHADOW, 1, [2, 5]);
            ctx.globalAlpha = 1;
            for (let i = 0; i < Math.ceil(dt * 90) && motes.length < 400; i++) {
                motes.push({ x: 0, y: 0, vx: 0, vy: 0, age: 0, life: 1.2, hole: { x: field.x, y: field.y },
                    angle: Math.random() * Math.PI * 2, out: field.radius * (0.75 + 0.25 * Math.random()) });
            }
            const core = (field.core ?? 0) * scale * (0.85 + 0.15 * Math.sin(now * 9));
            const glow = ctx.createRadialGradient(x, y, 0, x, y, core * 1.5);
            glow.addColorStop(0, `rgba(0,0,0,${0.95 * fade})`);
            glow.addColorStop(0.6, `rgba(20,0,30,${0.9 * fade})`);
            glow.addColorStop(0.68, `rgba(166,78,217,${0.8 * fade})`);
            glow.addColorStop(1, "rgba(120,40,180,0)");
            ctx.fillStyle = glow; ctx.beginPath(); ctx.arc(x, y, core * 1.5, 0, Math.PI * 2); ctx.fill();
        }
        motes = motes.filter((m) => (m.age += dt) < m.life && (m.hole === undefined || m.out > 2));
        ctx.globalCompositeOperation = "lighter";
        for (const m of motes) {
            let px: number, py: number;
            if (m.hole !== undefined) {   // inward and round: faster the closer it gets
                m.out = m.out - dt * (30 + 900 / (m.out + 10));
                m.angle = m.angle + dt * (1.5 + 60 / (m.out + 10));
                px = m.hole.x + Math.cos(m.angle) * m.out; py = m.hole.y + Math.sin(m.angle) * m.out;
            } else {
                m.x += m.vx * dt; m.y += m.vy * dt; m.vx *= 1 - dt * 4; m.vy *= 1 - dt * 4;
                px = m.x; py = m.y;
            }
            const k = m.hole !== undefined ? Math.min(1, m.age * 4) : 1 - m.age / m.life;
            ctx.fillStyle = `rgba(190,110,255,${0.8 * k})`;
            const size = Math.max(2, 1.2 * scale);
            ctx.fillRect(px * scale - size / 2, -py * scale - size / 2, size, size);
        }
        ctx.globalCompositeOperation = "source-over";
        drawPaths(scale, now);
        for (const enemy of run.enemies) if (enemy.hp > 0) drawEnemy(enemy, scale);
        // tower
        ctx.beginPath(); ctx.arc(0, 0, tower, 0, Math.PI * 2);
        ctx.fillStyle = run.hp <= 0 ? "#555" : hurtFlash > 0 ? "#ff6a4a" : "#e8b04a"; ctx.fill();
        ctx.fillStyle = "#fff6d8"; ctx.beginPath(); ctx.moveTo(0, -tower * 0.5); ctx.lineTo(tower * 0.35, 0);
        ctx.lineTo(0, tower * 0.5); ctx.lineTo(-tower * 0.35, 0); ctx.fill();
        if (defense.armor > 0) ring(0, 0, tower + 2, "#c9c9cf", 2, [5, 3]);
        if (run.shield > 0) ring(0, 0, tower + 6, "rgba(110,180,255,.8)", 2.5);
        if (run.overgrowth > 0) { ctx.beginPath(); ctx.arc(0, 0, tower + 9, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, run.overgrowth / run.maxHp * 4)); ctx.strokeStyle = "#59e673"; ctx.lineWidth = 2; ctx.stroke(); }
        if (run.invulnerable > 0) ring(0, 0, tower + 4, "#ffd34d", 2);
        if (run.paths.shadow === "void" && (run.items.shadow ?? 0) > 0) {   // the count toward the next hole, inside the tower
            ctx.beginPath(); ctx.arc(0, 0, tower * 0.78, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (run.voidKills ?? 0) / Survivor.VOID_KILLS);
            ctx.strokeStyle = SHADOW; ctx.lineWidth = 3; ctx.stroke();
        }
        // projectiles
        for (const shot of run.projectiles) {
            if (shot.snake) { drawSnake(shot, scale, now, dt); continue; }
            if (shot.delay !== undefined && shot.delay > 0) continue;   // the dog still waits at the tower
            if (shot.look === "bone" || shot.look === "dog" || shot.look === "fireball" || shot.look === "retaliate") {
                const lx = shot.x * scale, ly = -shot.y * scale, lr = Math.max(2, shot.radius * scale);
                ctx.fillStyle = shot.look === "bone" ? "#f2ead8" : shot.look === "dog" ? "#a0703a" : shot.look === "fireball" ? EMBER : BLOOD;
                if (shot.look === "bone") { ctx.fillRect(lx - lr, ly - lr / 3, 2 * lr, lr * 2 / 3); }
                else { ctx.beginPath(); ctx.arc(lx, ly, lr, 0, Math.PI * 2); ctx.fill(); }
                if (shot.look === "dog") { ctx.fillStyle = "#3a2410"; ctx.fillRect(lx + lr * 0.3, ly - lr, lr * 0.5, lr * 0.6); }
                continue;
            }
            const it = ITEM[shot.weapon], x = shot.x * scale, y = -shot.y * scale, r = Math.max(1.5, shot.radius * scale);
            const element = run.elements[shot.weapon];
            ctx.fillStyle = it ? it.color : "#fff";
            if (shot.weapon === "arrows" || shot.weapon === "knives" || shot.weapon === "icelance") {
                const speed = Math.hypot(shot.vx, shot.vy) || 1;
                ctx.strokeStyle = ctx.fillStyle; ctx.lineWidth = 2; ctx.beginPath();
                ctx.moveTo(x - shot.vx / speed * r * 3, y + shot.vy / speed * r * 3); ctx.lineTo(x, y); ctx.stroke();
            } else {
                ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
            }
            if (element) ring(x, y, r + 1.5, ELEMENT[element]?.color ?? "#fff", 1);
        }
        // imps: a small purple mote running with a short fading trail
        for (const imp of run.imps ?? []) {
            const trail = tails.get(imp) ?? [];
            trail.push([imp.x, imp.y]); if (trail.length > 8) trail.shift();
            tails.set(imp, trail);
            for (let i = 0; i < trail.length - 1; i++) {
                ctx.globalAlpha = (i + 1) / trail.length * 0.6;
                ctx.fillStyle = SHADOW;
                ctx.beginPath(); ctx.arc(trail[i][0] * scale, -trail[i][1] * scale, Math.max(1.2, (1 + i * 0.25) * scale), 0, Math.PI * 2); ctx.fill();
            }
            ctx.globalAlpha = 1;
            const r = Math.max(3, 3.5 * scale);
            ctx.fillStyle = "#d9a6ff"; ctx.beginPath(); ctx.arc(imp.x * scale, -imp.y * scale, r, 0, Math.PI * 2); ctx.fill();
            ring(imp.x * scale, -imp.y * scale, r + 1.5, SHADOW, 1.5);
        }
        // embers rise, slow down and fade from yellow to deep red
        sparks = sparks.filter((p) => (p.age += dt) < p.life);
        ctx.globalCompositeOperation = "lighter";
        for (const p of sparks) {
            p.x += p.vx * dt; p.y += p.vy * dt; p.vx *= 1 - dt * 1.5; p.vy *= 1 - dt * 0.8;
            const k = p.age / p.life;
            ctx.fillStyle = `rgba(255,${Math.round(220 - 170 * k)},${Math.round(80 - 70 * k)},${(1 - k) * 0.9})`;
            const size = p.size * scale * (1 - k * 0.5);
            ctx.fillRect(p.x * scale - size / 2, -p.y * scale - size / 2, size, size);
        }
        ctx.globalCompositeOperation = "source-over";
        // effects
        effects = effects.filter((e) => (e.age += dt) < e.life);
        for (const e of effects) {
            const k = e.age / e.life;
            ctx.globalAlpha = Math.max(0, 1 - k);
            if (e.kind === "ring") ring(e.x * scale, -e.y * scale, e.radius * scale * Math.min(1, k * 1.8 + 0.2), e.color, 3);
            else if (e.kind === "drop" && e.points) {
                const [from, to] = e.points, t = Math.min(1, k * 1.25), lift = Math.sin(t * Math.PI) * 14;
                const dx = from[0] + (to[0] - from[0]) * t, dy = from[1] + (to[1] - from[1]) * t + lift;
                ctx.globalAlpha = 1; ctx.fillStyle = e.color; ctx.beginPath();
                ctx.arc(dx * scale, -dy * scale, Math.max(2.5, 2.5 * scale), 0, Math.PI * 2); ctx.fill();
                if (t >= 1) ring(to[0] * scale, -to[1] * scale, 8 * scale * (k - 0.8) * 5, e.color, 2);
            }
            else if (e.kind === "collapse") ring(e.x * scale, -e.y * scale, e.radius * scale * (1 - k), e.color, 2.5);
            else if (e.kind === "sweep") { ctx.beginPath(); ctx.arc(0, 0, e.radius * scale, k * Math.PI * 2 - 1, k * Math.PI * 2); ctx.strokeStyle = e.color; ctx.lineWidth = 5; ctx.stroke(); }
            else if (e.kind === "pop") { ctx.fillStyle = e.color; for (let i = 0; i < 6; i++) { const a = i * 1.05; ctx.fillRect(e.x * scale + Math.cos(a) * k * 10, -e.y * scale + Math.sin(a) * k * 10, 2, 2); } }
            else if (e.kind === "segs" && e.points) {
                ctx.beginPath();
                for (const p of e.points) { ctx.moveTo(p[0] * scale, -p[1] * scale); ctx.lineTo(p[2] * scale, -p[3] * scale); }
                ctx.strokeStyle = e.color; ctx.lineWidth = 2; ctx.stroke();
            }
            else if (e.kind === "zap" && e.points) { ctx.beginPath(); e.points.forEach((p, i) => i ? ctx.lineTo(p[0] * scale, -p[1] * scale) : ctx.moveTo(p[0] * scale, -p[1] * scale)); ctx.strokeStyle = e.color; ctx.lineWidth = 2; ctx.stroke(); }
            ctx.globalAlpha = 1;
        }
        if (bombFlash > 0) { ctx.fillStyle = `rgba(255,200,120,${bombFlash})`; ctx.fillRect(-width / 2, -height / 2, width, height); }
        hurtFlash = Math.max(0, hurtFlash - dt);
        bombFlash = Math.max(0, bombFlash - dt);
    }

    // ------------------------------------------------------------------ panels
    function renderHud(): void {
        const hp = Math.max(0, run.hp) / run.maxHp, xp = run.xp / run.xpNext;
        hud.innerHTML = `<span><b>${clock(run.time)}</b> time</span><span><b>${run.level}</b> level ` +
            `<i class="meter"><i style="width:${Math.round(xp * 100)}%;background:var(--gold)"></i></i></span>` +
            `<span><b>${Math.ceil(Math.max(0, run.hp))}</b>/${run.maxHp} health <i class="meter"><i style="width:${Math.round(hp * 100)}%;` +
            `background:${hp < 0.35 ? "#ff5a4a" : "#59e673"}"></i></i></span><span><b>${run.kills}</b> killed</span>` +
            `<span><b>${run.enemies.length}</b> alive</span>`;
        ($("p-bomb") as HTMLButtonElement).disabled = bombs <= 0 || run.finished !== undefined;
        ($("p-bomb")).textContent = `Bomb (${bombs})`;
        ($("p-giveup") as HTMLButtonElement).disabled = run.finished !== undefined;
    }
    function renderOwned(): void {
        const items: Record<string, number> = {}, elements: Record<string, string> = {}, paths: Record<string, string> = {};
        let key = "";
        for (const item of Survivor.ITEMS) {
            const level = run.items[item.key] ?? 0;
            if (level > 0) {
                items[item.key] = level;
                key += item.key + level + (run.elements[item.key] ?? "") + (run.paths[item.key] ?? "") + ",";
            }
            if (run.elements[item.key]) elements[item.key] = run.elements[item.key]!;
            if (run.paths[item.key]) paths[item.key] = run.paths[item.key]!;
        }
        if (key === shownOwned) return;
        shownOwned = key;
        hooks.onState?.(items, elements, paths);
        const list = Survivor.ITEMS.filter((item) => items[item.key] !== undefined);
        owned.innerHTML = list.length === 0 ? `<p class="foot">Nothing yet: pick a card.</p>` : list.map((item) => {
            const it = ITEM[item.key], element = ELEMENT[run.elements[item.key] ?? ""];
            return `<div class="own" style="--c:${it.color}"><i class="g" style="background:${rgb(GROUP_COLORS[it.kind])}"></i>` +
                `<b>${esc(nameOf(item.key))}</b>${element ? `<span class="tag" style="color:${element.color};border-color:${element.color}">${esc(element.name)}</span>` : ""}` +
                `<span class="lvd">${"<i></i>".repeat(items[item.key])}${"<i class=\"off\"></i>".repeat(it.maximum - items[item.key])}</span></div>`;
        }).join("");
    }
    function renderMinutes(): void {
        minutes.innerHTML = rows.length === 0 ? `<p class="foot">A row per minute of the run.</p>` :
            `<table><thead><tr><th>Min</th><th>Lv</th><th>Killed</th><th>Alive</th><th>Health</th></tr></thead><tbody>` +
            rows.map((r) => `<tr><td>${Number.isInteger(r.minute) ? r.minute : clock(r.minute * 60)}</td><td class="n">${r.level}</td>` +
                `<td class="n">${r.kills}</td><td class="n">${r.alive}</td><td class="n">${r.hp}/${r.maxHp}</td></tr>`).join("") +
            `</tbody></table>`;
    }
    function renderLog(): void {
        if (!logDirty) return;
        logDirty = false;
        log.innerHTML = lines.filter((l) => logShown[l.group]).slice(-150).reverse()
            .map((l) => `<li class="lg-${l.group}"><span>${clock(l.time)}</span>${esc(l.text)}</li>`).join("");
    }
    function render(): void {
        renderHud();
        renderOverlay();
        renderOwned();
        if (rows.length !== shownRows) { shownRows = rows.length; renderMinutes(); }
        renderLog();
    }

    // ------------------------------------------------------------------ controls
    $("p-new").addEventListener("click", () => start(Math.floor(Math.random() * 99999) + 1));
    $("p-again").addEventListener("click", () => start(Number(seedInput.value)));
    seedInput.addEventListener("change", () => start(Number(seedInput.value)));
    botSelect.addEventListener("change", () => { bot = botSelect.value; shownChoices = null; botPicks(); render(); });
    const setSpeed = (value: number): void => {
        speed = value;
        root.querySelectorAll<HTMLElement>("[data-speed]").forEach((b) => b.setAttribute("aria-pressed", String(Number(b.dataset.speed) === value)));
    };
    root.querySelectorAll<HTMLElement>("[data-speed]").forEach((b) => b.addEventListener("click", () => setSpeed(Number(b.dataset.speed))));
    const setPaused = (value: boolean): void => { paused = value; $("p-pause").setAttribute("aria-pressed", String(value)); };
    $("p-pause").addEventListener("click", () => setPaused(!paused));
    $("p-step").addEventListener("click", () => { setPaused(true); stepOnce(); });
    $("p-bomb").addEventListener("click", () => {
        if (bombs <= 0 || run.finished !== undefined) return;
        bombs--;
        Survivor.Bomb(run);
        drainEvents();
        render();
    });
    $("p-giveup").addEventListener("click", () => {
        if (run.finished !== undefined) return;
        run.finished = "lost";
        note("tower", `Given up at ${clock(run.time)}`);
        drainEvents();
        render();
    });
    root.querySelectorAll<HTMLElement>("[data-log]").forEach((b) => b.addEventListener("click", () => {
        const group = b.dataset.log!;
        logShown[group] = !logShown[group];
        b.setAttribute("aria-pressed", String(logShown[group]));
        logDirty = true;
        renderLog();
    }));
    addEventListener("keydown", (e: KeyboardEvent) => {
        if (root.hidden || (e.target as HTMLElement)?.tagName === "INPUT" || (e.target as HTMLElement)?.tagName === "SELECT") return;
        if (/^[1-9]$/.test(e.key) && run.choices !== undefined && bot === "") { choose(Number(e.key)); render(); }
        else if (e.key === "Backspace" && (Survivor.ElementBack(run) || Survivor.PathBack(run))) render();
        else if (e.key === "p") setPaused(!paused);
        else return;
        e.preventDefault();
    });

    // ------------------------------------------------------------------ loop
    let last = 0;
    function frame(now: number): void {
        const dt = last === 0 ? 0 : Math.min(0.1, (now - last) / 1000);
        last = now;
        if (!root.hidden) {
            if (skipNotice > 0) skipNotice = Math.max(0, skipNotice - dt);
            if (!paused && run.finished === undefined && !(skipNotice > 0 && bot === "")) advance(dt * speed);
            draw(dt);
            render();
        }
        requestAnimationFrame(frame);
    }
    start(1);
    requestAnimationFrame(frame);
    // the bench and the page check drive a run through these
    return { start, setSpeed, setPaused, frame, step: stepOnce, choose, run: () => run, lines: () => lines, rows: () => rows };
}
