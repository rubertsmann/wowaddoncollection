// The pick menus (level-up, element, path) as one description both hosts draw: the WoW arena (generated Lua) and the
// web Play tab / phone view (the JS bundle). BuildMenu says what is shown (title, cards, card texts, Back); MenuLayout
// says where (arena rectangles, top counting down). Text is carried as keys: each host translates them (WoW: Text[...]
// and its text tables; the web: the page data), so nothing here depends on the client language.
import { Survivor } from "../rules/rules";
import type { Choice, Run } from "../rules/types";
import { ElementIcon, Icon, ItemIcon } from "./icons";

// One piece of a text line:
//   key        a locale key, {name} placeholders filled from `params`
//   ability    an ability's name; with `path`, "Ability - Path"
//   path       a path's name
//   element    an element's name
//   about      what an ability does; with `path`, what the path does
//   elementOn  what an element does in general, or (with `on`, a target type) to that kind of ability
//   group      a group's name (Attack, Upgrade, Passive effect)
//   raw        text as is (numbers)
//   levels     the numbers of an ability per level (the web page only: WoW skips the part)
export type Part =
    | { kind: "key"; key: string; params?: { [name: string]: Part } }
    | { kind: "ability"; key: string; path?: string }
    | { kind: "path"; key: string }
    | { kind: "element"; key: string }
    | { kind: "about"; key: string; path?: string }
    | { kind: "elementOn"; key: string; on?: string }
    | { kind: "group"; group: string }
    | { kind: "raw"; text: string }
    | { kind: "levels"; key: string; level: number; path?: string };

// a line of the text box: its parts joined as they are, in one colour; `wrap` lines may break
export interface Line { color: number[]; wrap: boolean; parts: Part[] }

export type MenuKind = "item" | "element" | "target" | "pathAbility" | "path";

export interface MenuCard {
    index: number;          // 1-based, the argument of Survivor.Choose
    pick: string;           // "item", "heal", "element", "target", "pathAbility" or "path"
    key: string;            // the choice key: an ability, "heal", an element or a path
    ability?: string;       // the ability the card shows (a path card: the ability it changes)
    path?: string;          // a path card, or an ability that already took a path
    element?: string;       // an element card, or the element a target card would take
    icon: Icon;
    name: Part;             // the name on the card face
    group?: string;         // the ability's group; none on heal and element cards
    owned: number;          // levels the tower owns (filled pips)
    level: number;          // the level the card leads to (0: no level, as heal and element cards)
    maximum: number;        // pips shown (0: none)
    rim: number[];          // the card edge: the group colour, an element card its element's
    ring?: number[];        // an inner frame: the element of a target card, the path colour on path menu cards
    lines: Line[];          // the text box while the card is read
}

export interface MenuView {
    kind: MenuKind;
    title: Part;
    back: boolean;
    cards: MenuCard[];
}

export interface Rect { left: number; right: number; top: number; bottom: number }

export interface MenuRects {
    title: Rect;
    back?: Rect;
    map: Rect;              // the button that opens the relation map (WoW; the web page has its own sheet)
    text: Rect;
    cards: Rect[];          // per card, in card order; none in the element step (its orbs have their own layout)
    rows: number[];         // cards per row, top row first
    hideHud: boolean;       // the cards reach below the HUD's ability rows: hide those while the menu is open
    face: { name: Rect; icon: Rect; pips: Rect };   // in card coordinates (the same for every card of one layout)
}

// every locale key a menu part may carry: the hosts translate them (WoW's locale check counts them as used)
export const MENU_KEYS = ["Pick your first item", "Level up! Pick an item", "Pick an element", "Pick an ability for {element}",
    "Choose a path", "{ability}: choose its path", "New!", "Lv {n}", "Element"];

const WHITE = [1, 1, 1];
const GREY = [0.85, 0.85, 0.85];

// the colour of each group (card rims, the group line); the path menu's colour
export const GROUP_COLORS: { [group: string]: number[] } = {
    active: [1, 0.45, 0.25], upgrade: [1, 0.82, 0.2], passive: [0.35, 0.9, 0.45],
};
export const PATH_COLOR = [1, 0.82, 0.3];

// layout sizes in arena pixels (the WoW arena: 290 x 200)
export const CARD_WIDTH = 54;
export const CARD_HEIGHT = 66;
export const CARD_GAP = 3;
export const MARGIN = 4;
export const BACK_SIZE = 16;
export const TITLE_TOP = 3;
export const TITLE_HEIGHT = 14;
export const TEXT_TOP = 20;
export const TEXT_HEIGHT = 52;
export const CARDS_TOP = 75;
export const FOOTER = 18;       // kept free at the bottom (the tower level line)

function line(color: number[], wrap: boolean, parts: Part[]): Line { return { color: color, wrap: wrap, parts: parts }; }

// the group line: "Attack  New! 3/5" for an ability the tower does not own yet, else "Attack  Lv 2"
function groupLine(run: Run, group: string, owned: number, level: number): Line {
    const parts: Part[] = [{ kind: "group", group: group }, { kind: "raw", text: "  " }];
    if (owned === 0) {
        parts[parts.length] = { kind: "key", key: "New!" };
        parts[parts.length] = { kind: "raw", text: " " + (Survivor.GroupCounts(run)[group] + 1) + "/" + Survivor.MAXIMUM[group] };
    } else {
        parts[parts.length] = { kind: "key", key: "Lv {n}", params: { n: { kind: "raw", text: "" + level } } };
    }
    return line(GROUP_COLORS[group], false, parts);
}

function itemCard(run: Run, choice: Choice, index: number): MenuCard {
    if (choice.key === Survivor.HEAL.key) {
        return { index: index, pick: "heal", key: choice.key, ability: choice.key, icon: ItemIcon(choice.key)!,
            name: { kind: "ability", key: choice.key }, owned: 0, level: 0, maximum: 0, rim: Survivor.HEAL.color,
            lines: [line(WHITE, false, [{ kind: "ability", key: choice.key }]),
                line(GREY, true, [{ kind: "about", key: choice.key }])] };
    }
    const item = Survivor.ITEM_BY_KEY[choice.key];
    const owned = run.items[choice.key] ?? 0;
    const path = run.paths[choice.key];
    const name: Part = { kind: "ability", key: choice.key, path: path };
    return { index: index, pick: "item", key: choice.key, ability: choice.key, path: path, icon: ItemIcon(choice.key)!,
        name: name, group: item.kind, owned: owned, level: choice.level, maximum: item.maximum,
        rim: GROUP_COLORS[item.kind],
        lines: [line(WHITE, false, [name]), groupLine(run, item.kind, owned, choice.level),
            line(GREY, true, [{ kind: "about", key: choice.key, path: path }]),
            line(GREY, true, [{ kind: "levels", key: choice.key, level: choice.level, path: path }])] };
}

function elementCard(choice: Choice, index: number): MenuCard {
    const element = Survivor.ELEMENT_BY_KEY[choice.key];
    return { index: index, pick: "element", key: choice.key, element: choice.key, icon: ElementIcon(choice.key)!,
        name: { kind: "element", key: choice.key }, owned: 0, level: 0, maximum: 0, rim: element.color,
        lines: [line(WHITE, false, [{ kind: "element", key: choice.key }]),
            line(element.color, false, [{ kind: "key", key: "Element" }]),
            line(GREY, true, [{ kind: "elementOn", key: choice.key }])] };
}

function targetCard(run: Run, choice: Choice, index: number): MenuCard {
    const item = Survivor.ITEM_BY_KEY[choice.key];
    const element = Survivor.ELEMENT_BY_KEY[choice.element!];
    const path = run.paths[choice.key];
    const name: Part = { kind: "ability", key: choice.key, path: path };
    return { index: index, pick: "target", key: choice.key, ability: choice.key, path: path, element: choice.element,
        icon: ItemIcon(choice.key)!, name: name, group: item.kind, owned: choice.level, level: choice.level,
        maximum: item.maximum, rim: GROUP_COLORS[item.kind], ring: element.color,
        lines: [line(WHITE, false, [name]), line(element.color, false, [{ kind: "element", key: choice.element! }]),
            line(GREY, true, [{ kind: "elementOn", key: choice.element!, on: Survivor.ElementTargetType(choice.key) }])] };
}

function pathAbilityCard(run: Run, choice: Choice, index: number): MenuCard {
    const item = Survivor.ITEM_BY_KEY[choice.key];
    const lines: Line[] = [line(WHITE, false, [{ kind: "ability", key: choice.key }]),
        groupLine(run, item.kind, choice.level, choice.level)];
    for (const path of item.paths ?? []) lines[lines.length] = line(PATH_COLOR, false, [{ kind: "path", key: path }]);
    return { index: index, pick: "pathAbility", key: choice.key, ability: choice.key, icon: ItemIcon(choice.key)!,
        name: { kind: "ability", key: choice.key }, group: item.kind, owned: choice.level, level: choice.level,
        maximum: item.maximum, rim: GROUP_COLORS[item.kind], ring: PATH_COLOR, lines: lines };
}

function pathCard(run: Run, choice: Choice, index: number): MenuCard {
    const ability = Survivor.PATH_BY_KEY[choice.key].of;
    const item = Survivor.ITEM_BY_KEY[ability];
    const name: Part = { kind: "ability", key: ability, path: choice.key };
    return { index: index, pick: "path", key: choice.key, ability: ability, path: choice.key, icon: ItemIcon(choice.key)!,
        name: name, group: item.kind, owned: choice.level, level: choice.level, maximum: item.maximum,
        rim: GROUP_COLORS[item.kind], ring: PATH_COLOR,
        lines: [line(WHITE, false, [name]), groupLine(run, item.kind, choice.level, choice.level),
            line(GREY, true, [{ kind: "about", key: ability, path: choice.key }]),
            line(GREY, true, [{ kind: "levels", key: ability, level: choice.level, path: choice.key }])] };
}

function ownsNothing(run: Run): boolean {
    for (const item of Survivor.ITEMS) {
        if ((run.items[item.key] ?? 0) > 0) return false;
    }
    return true;
}

// The menu the run waits on, or undefined while nothing is to pick.
export function BuildMenu(run: Run): MenuView | undefined {
    const choices = run.choices;
    if (choices === undefined || choices.length === 0) return undefined;
    const pick = choices[0].pick;
    const cards: MenuCard[] = [];
    let kind: MenuKind = "item";
    let title: Part;
    if (pick === "element") {
        kind = "element";
        title = { kind: "key", key: "Pick an element" };
    } else if (pick === "target") {
        kind = "target";
        title = { kind: "key", key: "Pick an ability for {element}",
            params: { element: { kind: "element", key: choices[0].element! } } };
    } else if (pick === "pathAbility") {
        kind = "pathAbility";
        title = { kind: "key", key: "Choose a path" };
    } else if (pick === "path") {
        kind = "path";
        title = { kind: "key", key: "{ability}: choose its path",
            params: { ability: { kind: "ability", key: Survivor.PATH_BY_KEY[choices[0].key].of } } };
    } else {
        title = { kind: "key", key: ownsNothing(run) ? "Pick your first item" : "Level up! Pick an item" };
    }
    for (let index = 1; index <= choices.length; index++) {
        const choice = choices[index - 1];
        if (kind === "element") cards[cards.length] = elementCard(choice, index);
        else if (kind === "target") cards[cards.length] = targetCard(run, choice, index);
        else if (kind === "pathAbility") cards[cards.length] = pathAbilityCard(run, choice, index);
        else if (kind === "path") cards[cards.length] = pathCard(run, choice, index);
        else cards[cards.length] = itemCard(run, choice, index);
    }
    return { kind: kind, title: title, back: kind === "target" || kind === "path", cards: cards };
}

function rect(left: number, top: number, width: number, height: number): Rect {
    return { left: left, right: left + width, top: top, bottom: top + height };
}

// Where the menu goes in an arena of `width` x `height` whose HUD ability rows start at `hudTop` (top counting down).
// Back sits left in the title row, the text box under the title, the cards under it in one centred row that ends above
// the HUD rows; cards that do not fit one row wrap to two (the top row the longer one), smaller, reaching below the HUD
// rows (hideHud) but above the footer.
export function MenuLayout(view: MenuView, width: number, height: number, hudTop: number): MenuRects {
    const count = view.kind === "element" ? 0 : view.cards.length;
    const room = width - 2 * MARGIN;
    const oneRow = count * CARD_WIDTH + Math.max(0, count - 1) * CARD_GAP <= room;
    const rows: number[] = [];
    let cardWidth = CARD_WIDTH;
    let cardHeight = Math.min(CARD_HEIGHT, hudTop - CARDS_TOP);
    if (count > 0 && oneRow) {
        rows[0] = count;
    } else if (count > 0) {
        const first = Math.ceil(count / 2);
        rows[0] = first;
        rows[1] = count - first;
        cardWidth = Math.min(CARD_WIDTH, Math.floor((room - (first - 1) * CARD_GAP) / first));
        cardHeight = Math.min(CARD_HEIGHT, Math.floor((height - FOOTER - CARDS_TOP - CARD_GAP) / 2));
    }
    const cards: Rect[] = [];
    let top = CARDS_TOP;
    for (const inRow of rows) {
        const total = inRow * cardWidth + (inRow - 1) * CARD_GAP;
        const left = Math.floor((width - total) / 2);
        for (let column = 0; column < inRow; column++) {
            cards[cards.length] = rect(left + column * (cardWidth + CARD_GAP), top, cardWidth, cardHeight);
        }
        top = top + cardHeight + CARD_GAP;
    }
    const pipsTop = cardHeight - 8;
    const iconSize = Math.max(8, Math.min(cardWidth - 12, pipsTop - 2 - 16));
    const side = MARGIN + BACK_SIZE + MARGIN;
    return {
        title: rect(side, TITLE_TOP, width - 2 * side, TITLE_HEIGHT),
        back: view.back ? rect(MARGIN, TITLE_TOP - 1, BACK_SIZE, BACK_SIZE) : undefined,
        map: rect(width - MARGIN - BACK_SIZE, TITLE_TOP - 1, BACK_SIZE, BACK_SIZE),
        text: rect(2 * MARGIN, TEXT_TOP, width - 4 * MARGIN, TEXT_HEIGHT),
        cards: cards,
        rows: rows,
        hideHud: rows.length > 1,
        face: {
            name: rect(3, 3, cardWidth - 6, 11),
            icon: rect(Math.floor((cardWidth - iconSize) / 2), 16 + Math.floor((pipsTop - 2 - 16 - iconSize) / 2), iconSize, iconSize),
            pips: rect(3, pipsTop, cardWidth - 6, 5),
        },
    };
}
