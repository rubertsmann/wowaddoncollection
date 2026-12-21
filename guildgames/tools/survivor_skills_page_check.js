// Checks docs/survivor-skills.html without a browser: runs the page scripts on a stub DOM, opens every view, selects
// every ability (and plays its preview), and fails on a script error, an "undefined" or "NaN" in the page, or a view
// that shows fewer entries than the data has. The Play tab plays a run per bot and one by always taking the first card.
//   node tools/survivor_skills_page_check.js      (run from the guildgames folder, after luajit tools/survivor_skills_page.lua)
'use strict';
const fs = require('fs');
const page = fs.readFileSync(process.argv[2] || 'docs/survivor-skills.html', 'utf8');
const scripts = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]);
const fail = message => { console.error('FAIL ' + message); process.exitCode = 1; };

function classes() {
  const set = new Set();
  return { add: c => set.add(c), remove: c => set.delete(c), contains: c => set.has(c),
    toggle: (c, on = !set.has(c)) => (on ? set.add(c) : set.delete(c), on) };
}
function element(id) {
  return { id, hidden: false, innerHTML: '', textContent: '', clientWidth: 320, clientHeight: 180, width: 0, height: 0, dataset: {}, style: { setProperty() {} },
    classList: classes(), setAttribute() {}, removeAttribute() {}, toggleAttribute() {}, dispatchEvent() {}, addEventListener() {},
    querySelector: sel => (sel.startsWith('#') ? document.getElementById(sel.slice(1)) : element('stub')), querySelectorAll: () => [],
    insertAdjacentHTML() {}, closest: () => null, getBoundingClientRect: () => ({ left: 0, top: 0, width: 320, height: 180 }),
    getContext: () => new Proxy({}, { get: (t, k) => (k in t ? t[k] : () => ({ addColorStop() {} })), set: (t, k, v) => ((t[k] = v), true) }) };
}
const elements = {};
let frames = 0, budget = 0;
global.document = { getElementById: id => elements[id] || (elements[id] = element(id)), querySelectorAll: () => [], body: element('body') };
global.Event = class { constructor(type) { this.type = type; } };
global.location = { hash: '' };
global.addEventListener = () => {};
global.matchMedia = () => ({ matches: false });
global.devicePixelRatio = 1;
global.performance = { now: () => frames * 16 };
global.requestAnimationFrame = f => { if (frames < budget) { frames++; f(frames * 16); } return 1; };
global.cancelAnimationFrame = () => {};
global.ResizeObserver = class { observe() {} };
global.MutationObserver = class { observe() {} };
global.window = { scrollTo() {}, setTimeout, clearTimeout };
global.getComputedStyle = () => ({ fontSize: '12px', getPropertyValue: () => '' });

const DATA = new Function(scripts[1] + '; return DATA;')();
let hooks;
try {
  // scripts: [1] the data, [2] the web build of the rules (SurvivorGame), [3] the page; expose select(), route() and the game
  eval(scripts[1] + '\n;' + scripts[2] + '\n;global.SurvivorGame = SurvivorGame;\n' + scripts[3].replace(/\}\s*$/, 'hooks = { select, route, game };}'));
} catch (error) {
  fail('page script: ' + error.stack);
  process.exit(1);
}
const clean = (what, html) => {
  if (html.includes('undefined')) fail(`${what} shows "undefined" near: ${html.slice(Math.max(0, html.indexOf('undefined') - 120), html.indexOf('undefined') + 20)}`);
  if (/\bNaN\b/.test(html)) fail(`${what} shows NaN`);
};
const count = (html, pattern) => (html.match(pattern) || []).length;

// every ability: panel and a few hundred preview frames
for (const item of DATA.items) {
  try {
    budget = frames + 300;
    hooks.select(item.key);
    clean('panel of ' + item.key, elements.panel.innerHTML);
  } catch (error) { fail(`select ${item.key}: ${error.stack}`); }
}
clean('relation map', elements.g.innerHTML);
if (count(elements.g.innerHTML, /class="node/g) < DATA.items.length) fail('relation map has fewer nodes than abilities');

const cards = elements['v-cards'].innerHTML;
clean('all skills', cards);
if (count(cards, /class="card"/g) !== DATA.items.length) fail(`all skills shows ${count(cards, /class="card"/g)} of ${DATA.items.length} cards`);

const E = DATA.elements, paths = elements['v-elements'].innerHTML;
clean('paths and elements', paths);
const expect = { elements: [/class="elrow"/g, E.list.length], prompts: [/class="lvl"/g, E.slots],
  forks: [/class="fork"/g, DATA.items.filter(i => (i.paths || []).length).length] };
for (const [name, [pattern, wanted]] of Object.entries(expect)) {
  const got = count(paths, pattern);
  if (got !== wanted) fail(`paths and elements shows ${got} ${name}, the data has ${wanted}`);
}
if (!expect.forks[1]) fail('no split paths in the data');
const pathCards = count(paths, /class="ptc"/g);
if (pathCards !== DATA.paths.length) fail(`paths and elements shows ${pathCards} path cards, the data has ${DATA.paths.length} paths`);
for (const p of DATA.paths) for (const d of (Array.isArray(p.drops) ? p.drops : []))
  if (!paths.includes(`${p.name}</b>`) || !paths.includes(d.text.replace(/&/g, '&amp;'))) fail(`${p.key} does not show that it loses ${d.key}`);

// an open menu is the shared menu model's: a WoW title, the text box, one picture card (or element orb) per choice
const TITLES = [/^Pick your first item$/, /^Level up! Pick an item$/, /^Pick an element$/, /^Pick an ability for .+$/, /^Choose a path$/, /^.+: choose its path$/];
let menusChecked = 0;
function checkMenu(html, run) {
  menusChecked++;
  const title = (html.match(/<h3>([^<]*)<\/h3>/) || [])[1] || '';
  if (!TITLES.some(t => t.test(title))) fail(`play menu title "${title}" is not one of the addon's titles`);
  if (!html.includes('class="tipbox"')) fail(`play menu "${title}" has no text box`);
  const shown = count(html, /class="pcard"/g) + count(html, /class="porb"/g);
  if (shown !== run.choices.length) fail(`play menu "${title}" shows ${shown} cards for ${run.choices.length} choices`);
  if (/class="pcard"/.test(html) && !/class="pips"|class="nm"/.test(html)) fail(`play menu "${title}" cards have no face`);
}

// play: every bot plays a seed to the end (or 3000 frames at x16), then "you" take the first card of every menu
const plays = [];
let kills = 0;
const game = hooks.game, bots = [...SurvivorGame.Bots.ORDER, ''];
location.hash = '#play';
hooks.route();
game.setSpeed(16);
bots.forEach((bot, index) => {
  try {
    game.start(index + 1, bot);
    let frame = 0, cards = 0;
    for (; frame < 3000 && game.run().finished === undefined; frame++) {
      game.frame((frame + 1) * 100);
      if (game.run().choices !== undefined) {
        clean(`play menu (${bot || 'you'})`, elements['p-overlay'].innerHTML);
        if (bot === '') checkMenu(elements['p-overlay'].innerHTML, game.run());
        game.choose(1);
        cards++;
      }
    }
    const run = game.run();
    for (const id of ['p-hud', 'p-owned', 'p-minutes', 'p-log', 'p-overlay']) clean(`play ${id} (${bot || 'you'})`, elements[id].innerHTML);
    if (run.finished === undefined) fail(`play (${bot || 'you'}): seed ${index + 1} still runs after ${frame} frames`);
    if (run.time <= 0) fail(`play (${bot || 'you'}): the run never moved`);
    kills += run.kills;
    if (game.rows().length < 1) fail(`play (${bot || 'you'}): no per-minute row`);
    if (!elements['p-overlay'].innerHTML.includes('The tower fell')) fail(`play (${bot || 'you'}): no end screen`);
    plays.push(`${bot || 'you'} ${Math.round(run.time)} s lv ${run.level}`);
  } catch (error) { fail(`play ${bot || 'you'}: ${error.stack}`); }
});

if (kills === 0) fail('play: no run killed a monster');

// the Play tab and #game draw the same menu: one seed's first menus are the same HTML in both
let now = 3000 * 100 * (bots.length + 1);   // frame times keep rising after the bot runs above
const menusOf = hash => {
  location.hash = hash;
  hooks.route();
  game.setSpeed(16);   // #game starts at x1: the same speed in both
  game.start(7, '');
  const seen = [];
  for (let frame = 0; frame < 3000 && seen.length < 12 && game.run().finished === undefined; frame++) {
    game.frame(now += 100);
    if (game.run().choices !== undefined) {
      seen.push(elements['p-overlay'].innerHTML);
      checkMenu(seen[seen.length - 1], game.run());
      game.choose(SurvivorGame.Bots.PICKS['weapon-first'](game.run()));   // a bot's picks, drawn as "you"
    }
  }
  return seen;
};
const inPlay = menusOf('#play'), inGame = menusOf('#game');
if (inPlay.length === 0 || inPlay.join('\n') !== inGame.join('\n')) fail(`the Play tab and #game draw different menus (${inPlay.length} / ${inGame.length})`);
if (menusChecked < 8) fail(`play: only ${menusChecked} menus seen`);

// routing: each hash shows exactly its view
for (const [hash, view] of [['', 'relations'], ['#cards', 'cards'], ['#elements', 'elements'], ['#play', 'play'], ['#game', 'play'], ['#x', 'relations']]) {
  location.hash = hash;
  hooks.route();
  const shown = ['relations', 'cards', 'elements', 'play'].filter(v => !elements['v-' + v].hidden);
  if (shown.join() !== view) fail(`hash "${hash}" shows ${shown.join() || 'nothing'}, wanted ${view}`);
  if (document.body.classList.contains('gm') !== (hash === '#game')) fail(`hash "${hash}": game-only mode is ${hash === '#game' ? 'off' : 'still on'}`);
}

if (!process.exitCode) {
  console.log(`survivor-skills.html OK: ${DATA.items.length} abilities, ${E.list.length} elements, ${expect.forks[1]} split paths, ` +
    `${frames} preview frames; play: ${plays.join(', ')}; ${menusChecked} menus checked, Play = #game`);
}
