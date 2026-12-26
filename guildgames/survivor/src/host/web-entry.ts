// The browser side of the Survivor rules: the same rules module the addon gets, plus the bots and the golden sampler
// for the bench and the parity check, the pick menu description (View), and the Play tab of the skills page. esbuild turns this into the global
// `SurvivorGame`.
import { Survivor } from "../rules/rules";
import { BOT_ORDER, PICKS, runSeed, seeded } from "../web/bots";
import { EVERY, SECONDS, parseLine, samples } from "../web/golden";
import { mount } from "../web/play";
import { ELEMENT_GLYPHS, ElementIcon, GLYPH_SHAPES, ITEM_GLYPHS, ItemIcon, MissingIcons } from "../view/icons";
import { Clock, Hud } from "../view/hud";
import { BuildMenu, GROUP_COLORS, MENU_KEYS, MenuLayout, PATH_COLOR } from "../view/menus";
import { Canonical, Fnv, PARITY_STEPS, ParityLines } from "../view/parity";
import { Relations } from "../view/relations";
import { mountMap } from "../web/relmap";

export { Survivor };
export const Bots = { ORDER: BOT_ORDER, PICKS, runSeed, seeded };
export const Golden = { EVERY, SECONDS, parseLine, samples };
export const Play = { mount, mountMap };
export const View = { BuildMenu, MenuLayout, MENU_KEYS, ItemIcon, ElementIcon, MissingIcons, GROUP_COLORS, PATH_COLOR, GLYPH_SHAPES,
    ITEM_GLYPHS, ELEMENT_GLYPHS, Canonical, Fnv, PARITY_STEPS, ParityLines, Relations, Clock, Hud };
