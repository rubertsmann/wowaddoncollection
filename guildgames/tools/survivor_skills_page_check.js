// Checks docs/survivor-skills.html without a browser: runs the page scripts on a stub DOM, opens every view, selects
// every ability (and plays its preview), and fails on a script error, an "undefined" or "NaN" in the page, or a view
// that shows fewer entries than the data has.
//   node tools/survivor_skills_page_check.js      (run from the guildgames folder, after luajit tools/survivor_skills_page.lua)
'use strict';
const fs = require('fs');
const page = fs.readFileSync(process.argv[2] || 'docs/survivor-skills.html', 'utf8');
const scripts = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]);
const fail = message => { console.error('FAIL ' + message); process.exitCode = 1; };

function element(id) {
  return { id, hidden: false, innerHTML: '', textContent: '', clientWidth: 320, clientHeight: 180, width: 0, height: 0, dataset: {}, style: {},
    classList: { toggle() {}, add() {} }, setAttribute() {}, toggleAttribute() {}, addEventListener() {},
    querySelector: () => element('stub'), querySelectorAll: () => [],
    getContext: () => new Proxy({}, { get: (t, k) => (k in t ? t[k] : () => ({ addColorStop() {} })), set: (t, k, v) => ((t[k] = v), true) }) };
}
const elements = {};
let frames = 0, budget = 0;
global.document = { getElementById: id => elements[id] || (elements[id] = element(id)), querySelectorAll: () => [] };
global.location = { hash: '' };
global.addEventListener = () => {};
global.matchMedia = () => ({ matches: false });
global.devicePixelRatio = 1;
global.performance = { now: () => frames * 16 };
global.requestAnimationFrame = f => { if (frames < budget) { frames++; f(frames * 16); } return 1; };
global.cancelAnimationFrame = () => {};
global.ResizeObserver = class { observe() {} };
global.MutationObserver = class { observe() {} };
global.window = { scrollTo() {} };

const DATA = new Function(scripts[1] + '; return DATA;')();
let hooks;
try {
  // expose select() and route() from the page's block scope
  eval(scripts[1] + '\n;' + scripts[2].replace(/\}\s*$/, 'hooks = { select, route };}'));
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
  forks: [/class="fork"/g, DATA.items.filter(i => (i.excludes || []).length).length / 2] };
for (const [name, [pattern, wanted]] of Object.entries(expect)) {
  const got = count(paths, pattern);
  if (got !== wanted) fail(`paths and elements shows ${got} ${name}, the data has ${wanted}`);
}
if (!expect.forks[1]) fail('no split paths in the data');

// routing: each hash shows exactly its view
for (const [hash, view] of [['', 'relations'], ['#cards', 'cards'], ['#elements', 'elements'], ['#x', 'relations']]) {
  location.hash = hash;
  hooks.route();
  const shown = ['relations', 'cards', 'elements'].filter(v => !elements['v-' + v].hidden);
  if (shown.join() !== view) fail(`hash "${hash}" shows ${shown.join() || 'nothing'}, wanted ${view}`);
}

if (!process.exitCode) {
  console.log(`survivor-skills.html OK: ${DATA.items.length} abilities, ${E.list.length} elements, ${expect.forks[1]} split paths, ` +
    `${frames} preview frames`);
}
