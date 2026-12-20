// The browser Play tab and test bench: a run of the shared rules drawn on a canvas, the level-up and element menus as
// HTML cards, a HUD, and the bench controls (seed, same seed again, speed, pause and step, bot autopilot, event log,
// per-minute stats). Texts come from the skills page data (the names the addon shows); no betting.
import { Survivor } from "../rules/rules";
import type { Choice, Enemy, Run, SurvivorEvent } from "../rules/types";
import { BOT_ORDER, PICKS, runSeed, seeded } from "./bots";

interface PageItem { key: string; kind: string; name: string; description: string; color: string; maximum: number;
    levels: (string | { damage: number; cooldown: number; count?: number; dps: number })[] }
interface PageElement { key: string; name: string; modifier: string; color: string; on: Record<string, string> }
export interface PageData { items: PageItem[]; elements: { list: PageElement[] }; heal: number }

// what the page does with a run besides this tab (the live relation map)
export interface PlayHooks {
    onState?: (items: Record<string, number>, elements: Record<string, string>) => void;
    onEvent?: (event: SurvivorEvent) => void;
}

interface Effect { kind: string; x: number; y: number; radius: number; color: string; age: number; life: number;
    points?: number[][] }
interface LogLine { time: number; group: string; text: string }
interface MinuteRow { minute: number; level: number; kills: number; alive: number; hp: number; maxHp: number; owned: number }

const SPEEDS = [1, 4, 16, 64];
const LOG_GROUPS: [string, string][] = [["pick", "Picks"], ["element", "Elements"], ["tower", "Tower"], ["kill", "Kills"],
    ["minute", "Minutes"]];
const GROUP_COLOR: Record<string, string> = { active: "#ff7340", upgrade: "#ffd133", passive: "#59e673" };
const AREA = new Set(["nova", "cleave"]);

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
    const nameOf = (key: string): string => key === Survivor.HEAL.key ? "Heal" : ITEM[key] ? ITEM[key].name : key;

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
    <div class="stage"><canvas id="p-arena" aria-label="Survivor arena"></canvas>
    <div class="overlay" id="p-overlay" hidden></div></div>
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
        if (choice.pick === "element") { /* nothing yet */ }
        else if (choice.pick === "target") note("element", `${ELEMENT[choice.element!]?.name ?? choice.element} on ${nameOf(choice.key)}`);
        else note("pick", choice.key === Survivor.HEAL.key ? `Heal +${data.heal}` : `${nameOf(choice.key)} level ${choice.level}`);
        Survivor.Choose(run, index);
        drainEvents();
    }
    function botPicks(): void {
        let guard = 0;
        while (bot !== "" && run.choices !== undefined && guard++ < 20) choose(PICKS[bot](run));
    }
    function cardHtml(choice: Choice, index: number): string {
        if (choice.pick === "element") {
            const e = ELEMENT[choice.key];
            // a round orb that spirals out of the tower (see placeOrbs); its name and text show on hover
            return `<button class="porb" data-i="${index}" style="--c:${e?.color ?? "#fff"};--d:${(index - 1) * 120}ms" ` +
                `aria-label="${esc(e?.name ?? choice.key)}"><span class="ov"><span class="ol"><span class="os">` +
                `<span class="oi">${esc((e?.name ?? choice.key).charAt(0))}</span></span></span></span>` +
                `<span class="ot"><b>${esc(e?.name ?? choice.key)}</b><small>${esc(e?.modifier ?? "")}</small></span></button>`;
        }
        if (choice.pick === "target") {
            const e = ELEMENT[choice.element!], it = ITEM[choice.key];
            return `<button class="pcard" data-i="${index}" style="--c:${it.color}"><span class="k">${index}</span>` +
                `<b>${esc(it.name)}</b><small>Level ${choice.level}</small>` +
                `<small style="color:${e?.color}">${esc(e?.on[Survivor.ElementTargetType(choice.key)] ?? "")}</small></button>`;
        }
        if (choice.key === Survivor.HEAL.key) {
            return `<button class="pcard" data-i="${index}" style="--c:#59e673"><span class="k">${index}</span><b>Heal</b>` +
                `<small>Every ability is at its highest level: heal ${data.heal}.</small></button>`;
        }
        const it = ITEM[choice.key], line = it.levels[choice.level - 1];
        const text = typeof line === "string" ? line
            : line ? `Damage ${line.damage}, every ${line.cooldown} s${line.count ? `, ${line.count} at once` : ""}` : "";
        return `<button class="pcard" data-i="${index}" style="--c:${it.color}"><span class="k">${index}</span>` +
            `<i class="g" style="background:${GROUP_COLOR[it.kind]}"></i><b>${esc(it.name)}</b>` +
            `<small>${choice.level === 1 ? "New" : "Level " + choice.level} of ${it.maximum}</small>` +
            `<small>${esc(it.description)}</small><small class="lv">${esc(text)}</small></button>`;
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
        if (run.choices === shownChoices) return;
        shownChoices = run.choices;
        if (run.choices === undefined || bot !== "") { overlay.hidden = true; overlay.innerHTML = ""; return; }
        const first = run.choices[0];
        const title = first.pick === "element" ? "Element received: pick one"
            : first.pick === "target" ? `${ELEMENT[first.element!]?.name}: choose an ability` : `Level ${run.level}: pick a card`;
        overlay.hidden = false;
        overlay.innerHTML = `<div class="menu"><h3>${esc(title)}</h3><div class="${first.pick === "element" ? "porbs" : "pcards"}">` +
            run.choices.map((c, i) => cardHtml(c, i + 1)).join("") + `</div>` +
            (first.pick === "target" ? `<button class="chip" data-act="back">Back</button>` : "") + `</div>`;
        if (first.pick === "element") placeOrbs();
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
    overlay.addEventListener("click", (e) => {
        const target = e.target as HTMLElement;
        const card = target.closest<HTMLElement>("[data-i]");
        if (card) { choose(Number(card.dataset.i)); render(); return; }
        const act = target.closest<HTMLElement>("[data-act]")?.dataset.act;
        if (act === "back") { Survivor.ElementBack(run); render(); }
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
            } else if (kind === "blast") {
                effects.push({ kind: "ring", x: event.x!, y: event.y!, radius: event.radius!, color, age: 0, life: 0.35 });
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
        const status = (enemy.burn ?? 0) > 0 ? "#ff8a3a" : (enemy.poison ?? 0) > 0 ? "#6fe24a" : enemy.rooted ? "#a5793f" : "";
        if (status) { ctx.strokeStyle = status; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(x, y, r + 2, 0, Math.PI * 2); ctx.stroke(); }
        if (enemy.hp < enemy.maxHp) {
            ctx.fillStyle = "#000a"; ctx.fillRect(x - r, y - r - 5, 2 * r, 3);
            ctx.fillStyle = "#ff5a4a"; ctx.fillRect(x - r, y - r - 5, 2 * r * Math.max(0, enemy.hp / enemy.maxHp), 3);
        }
    }
    function ring(x: number, y: number, radius: number, color: string, width: number, dash?: number[]): void {
        ctx.beginPath(); ctx.setLineDash(dash ?? []); ctx.arc(x, y, Math.max(0, radius), 0, Math.PI * 2);
        ctx.strokeStyle = color; ctx.lineWidth = width; ctx.stroke(); ctx.setLineDash([]);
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
        // projectiles
        for (const shot of run.projectiles) {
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
        // effects
        effects = effects.filter((e) => (e.age += dt) < e.life);
        for (const e of effects) {
            const k = e.age / e.life;
            ctx.globalAlpha = Math.max(0, 1 - k);
            if (e.kind === "ring") ring(e.x * scale, -e.y * scale, e.radius * scale * Math.min(1, k * 1.8 + 0.2), e.color, 3);
            else if (e.kind === "sweep") { ctx.beginPath(); ctx.arc(0, 0, e.radius * scale, k * Math.PI * 2 - 1, k * Math.PI * 2); ctx.strokeStyle = e.color; ctx.lineWidth = 5; ctx.stroke(); }
            else if (e.kind === "pop") { ctx.fillStyle = e.color; for (let i = 0; i < 6; i++) { const a = i * 1.05; ctx.fillRect(e.x * scale + Math.cos(a) * k * 10, -e.y * scale + Math.sin(a) * k * 10, 2, 2); } }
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
        const items: Record<string, number> = {}, elements: Record<string, string> = {};
        let key = "";
        for (const item of Survivor.ITEMS) {
            const level = run.items[item.key] ?? 0;
            if (level > 0) { items[item.key] = level; key += item.key + level + (run.elements[item.key] ?? "") + ","; }
            if (run.elements[item.key]) elements[item.key] = run.elements[item.key]!;
        }
        if (key === shownOwned) return;
        shownOwned = key;
        hooks.onState?.(items, elements);
        const list = Survivor.ITEMS.filter((item) => items[item.key] !== undefined);
        owned.innerHTML = list.length === 0 ? `<p class="foot">Nothing yet: pick a card.</p>` : list.map((item) => {
            const it = ITEM[item.key], element = ELEMENT[run.elements[item.key] ?? ""];
            return `<div class="own" style="--c:${it.color}"><i class="g" style="background:${GROUP_COLOR[it.kind]}"></i>` +
                `<b>${esc(it.name)}</b>${element ? `<span class="tag" style="color:${element.color};border-color:${element.color}">${esc(element.name)}</span>` : ""}` +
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
        else if (e.key === "Backspace" && Survivor.ElementBack(run)) render();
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
            if (!paused && run.finished === undefined) advance(dt * speed);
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
