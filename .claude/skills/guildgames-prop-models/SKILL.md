---
name: guildgames-prop-models
description: Use when swapping, adding, removing or reviewing a game model (3D doodad, effect) that GuildGames (AzeCaught) draws as a prop, such as a Companion Surfer (Survivor Dash) obstacle (train, ramp, low barrier, high barrier); when looking for a fitting in-game model; or when a prop model looks wrong in game (wrong size, off-centre, turned, half drawn, sorted behind something, missing).
---

# GuildGames prop models: find, swap, review

Props are original-game models placed by `guildgames/UI/ModelView.lua` (the prop section: `FitProp`, `NewScene`,
`ScenePut`), one ModelScene per piece, ordered by frame level. Only models from the client are used: never ship
model files. A model that is not drawn falls back to the flat textures, so a bad id never breaks the game.

## Where the models are listed
| What | Where |
|---|---|
| Survivor Dash obstacles | `guildgames/UI/LaneRunnerView.lua` `PROPS` (one list of parts per obstacle kind) |
| Candidates in the review grid | `guildgames/UI/DevProbe.lua` `PROP_CANDIDATES` (`{ fileID, "name (use)" }`) |
| Hitbox sizes the fit uses | `guildgames/Core/Minigames/LaneRunner.lua` (`ROOF_HEIGHT`, `RAMP_LENGTH`, `LOW_TOP`, `HIGH_BOTTOM`, `HIGH_TOP`) |
| Client facts | `ModelView.ACTOR_SCALES_POSITION`, `ModelView.YAW_SIGN` (seen in game; do not flip them to fix one model) |

A part: `{ file = id, fit = {...}, long = "along"|"across", turn = radians, x = m, up = m }`.
- `fit` (meters): `length` (along the view), `width` (across), `height`, `maxWidth`, `maxLength`. The scale is the
  smallest ratio of the sizes given, then capped by the maxima. Give only the sizes that must hold; the rest follows
  the model's proportions.
- `long`: which side the model's longer side lies on (the code turns it a quarter when needed); `turn` adds more.
- `x`, `up`: offset from the lane's middle and the ground (e.g. gateposts at `x = -1.1` and `1.1`, a gate at
  `up = HIGH_BOTTOM`).
- `files = { a, b }` instead of `file`: the first one drawn within `PROP_LOAD_SECONDS` (5 s), else the next. Use
  it for effect models, which may not load or may report no box.
- `train` is special: its part is repeated as a row of cars along the obstacle's length.

## 1. Find candidates
1. Search the community listfile for original-game models (ids below 210000; newer ids are not in WoW Forever):
   ```
   powershell -File .claude/skills/guildgames-prop-models/scripts/find-model.ps1 "bench|stool"
   powershell -File .claude/skills/guildgames-prop-models/scripts/find-model.ps1 "forcefield|lightning|beam"
   ```
   The listfile is cached in `%LOCALAPPDATA%\wowaddons`; `-Refresh` downloads it again, `-All` also lists non-model
   files, `-Expansions` also lists `world/expansion0*` paths (later expansions, likely not in WoW Forever: only on request).
2. Prefer `world/generic/...` and zone doodads (`world/azeroth/<zone>/passivedoodads/...`) with a clear name. Spell
   effects (`spells/...`) are often invisible or have no box: always list a fallback in `files`.
3. Use the web (wowhead, wow.tools model viewer) to see what a path looks like before you pick it. Pick 3 to 6 per use.

## 2. Review in game (the user runs it; you read the results)
1. Add the candidates to `PROP_CANDIDATES` as `{ id, "name (use)" }` (5 per row in the grid).
2. Offline suite: `cd guildgames; luajit tests/run.lua` (LuaJIT in `%LOCALAPPDATA%\Programs\LuaJIT\bin`) must show `0 failed`.
3. Copy it into the game with `python tools/pipeline/deploy.py guildgames` (repo root; the dev install is a copy, see
   `addon-pipeline`), then ask the user to `/reload` and run the commands below. A TOC change needs a client restart.
   | Command | Shows |
   |---|---|
   | `/ggd lane props` | grid of candidates at yaw 0 as the game camera sees them; a click turns a cell a quarter; journals `lane L7` lines (file, drawn or "not drawn", box, size) after 6 s; the last cell checks placement |
   | `/ggd lane scenes` | 14 hand-made scenes (in front, beside, behind, on a roof, jumping, rolling, far rows), each 3 s with models and 3 s flat, a screenshot each; journals `lane L8` lines per drawn piece (frame level, camera-space point, size); again: stop |
   | `/ggd lane flat` | the game with textures again, to compare |
   | a normal Survivor Dash run | the real thing |
4. Read the results yourself after the user's `/reload`:
   - Journal: `C:\Program Files (x86)\World of Warcraft\_forever_\WTF\Account\<ACCOUNT>\SavedVariables\GuildGames-Dev.lua`
     (grep `lane L7` / `lane L8` / `a prop model was drawn`).
   - Screenshots: `_forever_\Screenshots\WoWScrnShot_*.jpg`, newest last. They are large: crop the panel with PIL
     (find it once by viewing one shot; the window moves between sessions) before reading many.
5. Judge each: drawn at all, whole (not half drawn: some fences and walls have one-sided faces), size against the
   hitbox, centred on the lane, right way round, sorted correctly against the runner, coins and neighbours.

## 3. Swap
1. Change the part in `PROPS` (the comment at the end of the line names the model). Keep the hitbox: the model is
   fitted to the game's sizes, never the other way round.
2. Remove candidates that were rejected from `PROP_CANDIDATES` only when the user is done choosing for that use.
3. Offline suite green, then the user checks with a run or `/ggd lane scenes`.
4. Record it in the feature's `log.md` (`DECISION` with the user's words, the ids and names) and the model table in
   `spec.md`/`doc.md` (feature-workflow skill). Commit `feat(guildgames): ...` or `fix(guildgames): ...`.

## When a model looks wrong
| Symptom | Likely cause, fix |
|---|---|
| Much too near, too big, pulled to the middle | actor position scaled by the client: `ACTOR_SCALES_POSITION` (already true) |
| Off-centre only when turned a quarter | `YAW_SIGN` or a box offset; check the journaled box (`minX..maxX`) is centred |
| Huge or tiny | box with a stray part (e.g. a 30-unit wall); fit by `height` only or pick another model |
| Half drawn | one-sided faces seen from behind: turn it (`turn = math.pi`) or pick another |
| Flickers or wrong order | two pieces in one scene; every piece needs its own scene (`pieceScene`) |
| Never drawn (`not drawn` in L7) | not in this client or an effect without a box: use `files` with a fallback |

## Rules
- Only model ids from the client (below 210000). No new files in the addon.
- Never run `tools/pipeline/build.py` into `dist/` for a model review (that is the release zip; `addon-pipeline`).
- Code comments name the model, never a feature id, date or "user said" (`tests/test_comments.lua`).
- A new kind of prop user (another minigame) goes through `ModelView.NewScene`, not its own ModelScene
  (`tests/test_model_view.lua` checks it).
