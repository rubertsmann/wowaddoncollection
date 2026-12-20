// The browser side of the Survivor rules: the same rules module the addon gets, plus the bots and the golden sampler
// for the bench and the parity check, and the Play tab of the skills page. esbuild turns this into the global
// `SurvivorGame`.
import { Survivor } from "../rules/rules";
import { BOT_ORDER, PICKS, runSeed, seeded } from "../web/bots";
import { EVERY, SECONDS, parseLine, samples } from "../web/golden";
import { mount } from "../web/play";

export { Survivor };
export const Bots = { ORDER: BOT_ORDER, PICKS, runSeed, seeded };
export const Golden = { EVERY, SECONDS, parseLine, samples };
export const Play = { mount };
