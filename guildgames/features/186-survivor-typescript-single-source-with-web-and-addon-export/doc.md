# Survivor TypeScript single source with web and addon export

Status: verifying | Since version: 1.17.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Nothing changes for the player. Companion Survivor's rules, menus and arena numbers have one source in TypeScript. The
addon plays the Lua made from it, the skills page plays the JavaScript made from it.

## How to use
- Developer: `npm run build` / `npm test` / `npm run all` in `guildgames/survivor`. Where each change goes: skill
  `guildgames-survivor-ts`.
- Web: the Play tab of the skills page (`docs/survivor-skills.html`).

## How it works
- Data (SavedVariables): no change. Messages: no change.
- `survivor/src/rules` (rules), `src/view` (menus, orbs, HUD values, icons, relation map), `src/host` (what each side
  gets), `src/web` (Play tab, bots). Output: `Core/Minigames/Survivor.lua` (generated, committed).
- `UI/SurvivorArena.lua` draws; stakes and payout stay in `Core/Minigames/SurvivorBetting.lua`.
- A stale or differing build stops `deploy.py` and `build.py` (`prebuild` in `tools/pipeline.json`), and
  `tests/test_survivor_generated.lua` fails.

## Localization
The view gives text keys; WoW translates them, the web shows English.

## Limits and known issues
- Hint and end-of-run texts stay in Lua: they show stake and payout, which the web does not have.
- The web needs to be close to the addon, not bit-exact.

## Changelog line
- Developer only: Companion Survivor's rules, menus and arena numbers are generated from TypeScript.
