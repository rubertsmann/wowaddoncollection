# 081 Client probe: spec

- Status: done
- Created: 2026-12-06
- Target version: 0.1.0 (dev only; the probe stays in later builds as a diagnostic)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Find out, in the real Forever client, which combat state an addon can read (in and out of combat, world and dungeon)
and whether spells can be taken by drag and drop, so that 082 offers only conditions that work.

## Requirements
- R1: `/shh probe [seconds]` (default 120) records until the time is up or `/shh probe stop`; one sample per second plus
  one per relevant event (UNIT_AURA player/target, PLAYER_TOTEM_UPDATE, SPELL_UPDATE_COOLDOWN, UNIT_SPELLCAST_SUCCEEDED
  player, PLAYER_REGEN_DISABLED/ENABLED).
- R2: Each sample is filed under a context `<combat|idle>:<world|instance>` and counts, per check, how often the value was
  `ok`, `secret`, `missing` (nil / API absent) or `error` (the call raised). Checks:
  player buffs (spell id, expiration), target debuffs cast by the player, totem slots 1-4 (name, start, duration),
  cooldown of every spell cast during the run, spell usable, player mana, target health percent, the cast's spell id.
- R3: Every successful player cast is logged with spell id, name, context and time (no unit names or GUIDs).
- R4: It records whether Blizzard's Single-Button Assistant exists (`C_AssistedCombat` and which of its functions), and
  if so, what its next-spell function returns in each context.
- R5: `/shh probe drop` shows a small box; dropping a spell on it (from the spellbook or an action bar) prints and stores
  the spell id and name, read from the cursor. Proves the drag-and-drop editor of 082.
- R6: `/shh probe report` prints the table per context; the last 3 runs are kept in SavedVariables (`<DB>.probe`) so they
  can be read from disk after a `/reload` or logout.
- R7: A probe run never raises a Lua error, even when every value is secret or an API is missing.

## Non-goals
- No rotation, no rule engine, no window beyond the drop box (082).
- No combat log (this client shows the "reserved for the Blizzard UI" dialog for it, see guildgames `Core/Game/Api.lua`).
- No secure buttons or casting.

## Design
- Files touched:
  - `Core/Game/Api.lua` (new, after Tally): every WoW call, each wrapped in pcall, returning `status, value` (`ok|secret|missing|error`).
  - `Core/Probe/Tally.lua` (new, pure): contexts, counters, run list (keep 3), report lines. Tested offline.
  - `Core/Probe/Probe.lua` (new): event frame, 1 s ticker, sampling via Api, drop box.
  - `Core/Commands.lua` (changed): subcommands `probe`, `probe stop|report|drop`; no argument still prints the version.
  - `RotationHelperExtreme.toc`: Api, Tally, Probe after Init, before Commands.
  - `tests/test_tally.lua` (new), registered in `tests/run.lua`; `tests/test_comments.lua` per comment policy.
- Data shape: `<DB>.schema = 1`, `<DB>.probe = { runs = { { started, seconds, client = {build, interface},
  contexts = { ["combat:world"] = { [check] = {ok,secret,missing,error} } }, casts = { {id, name, context, t} },
  assisted = { present, functions = {...}, next = { [context] = {ok,secret,missing,error} } }, drops = { {id, name} } } } }`.
- Message shape: none (no addon messages).
- Pure logic lives in `Core/Probe/Tally.lua`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): `Tally.lua` + `tests/test_tally.lua` (classify, count per context, keep 3 runs, report). Verify: offline suite.
- [x] T2 (M): `Api.lua` checks (auras, totems, cooldown, usable, power, health, assisted, cursor). Verify: wow-sim load without errors.
- [x] T3 (M): `Probe.lua` sampling + events + casts + drop box; commands. Verify: `tools/wow-sim.ps1 -Addon rotationhelperextreme`.
- [x] T4 (S): In game: user runs the probe idle, open-world fight, dungeon fight, casts the five shaman spells, drops them on the box. Verify: SavedVariables file read from disk.
- [x] T4b (M): Round 2 after the first combat run: combat from three sources (InCombatLockdown, UnitAffectingCombat,
  PLAYER_REGEN_*), every UNIT_SPELLCAST_* event per context, glow events, UNIT_AURA payload fields, every field of the
  cooldown/charges/aura tables, aura by name, C_Secrets functions called per spell (plain value kept), action-slot
  usable/cooldown/current, GetTotemTimeLeft, namespace function lists, error messages, guarded handlers. Verify: offline suite, simulator.
- [x] T4c (S): User repeats the combat run with round 2. Verify: SavedVariables read from disk.
- [x] T5 (S): Write the findings into `docs/api-findings.md` and the condition list of 082.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a secret value is compared or used as a table key -> raises. Every value goes through `Api` status before use. Pinned by: T1 (fake `issecretvalue`), T2.
2. RF2: an API is missing on this client (`C_UnitAuras`, `C_Spell`, `C_AssistedCombat`) -> counted as `missing`, no error. Pinned by: T1, T2.
3. RF3: the cast spell id itself is secret in combat -> cast logged as `secret`, its cooldown is not looked up. Pinned by: T1.
4. RF4: combat starts or ends mid-run, or a loading screen hits -> samples move to the right context, the ticker survives. Pinned by: T3, T4.
5. RF5: SavedVariables grow without limit -> 3 runs, at most 200 casts per run. Pinned by: T1.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a, no addon messages.
- [x] Stored data: new `<DB>.schema = 1` with `probe`; first schema, no migration.
- [x] Trust model: n/a, no peer data; only the player's own spell ids/names are stored, no unit names or GUIDs.
- [x] Localization: spell ids stored; names only as display help. Report text is English (dev diagnostic).
- [x] Load order: Init, Probe/Tally, Game/Api (uses Tally.Classify), Probe/Probe, Commands.
- [x] Packaging: all under `Core` (already in `ship`); `features/` not shipped.
- [x] Tests: `tests/test_tally.lua` with secret, missing, error, context switch and limit cases.
- [x] Docs: README (commands), CHANGELOG (Unreleased), doc.md, `docs/api-findings.md` (new).

## Decisions (user answers and design choices, newest last)
- 2026-12-06: Addon name RotationHelperExtreme, slash `/shh` (dev `/shhd`).
- 2026-12-06: Probe first, before the rule engine: the client hides values in combat (guildgames note), and the user
  expects that only in dungeons. The probe settles it per context.
- 2026-12-06: Spells come in by drag and drop from the spellbook (user), so spell ids are read from the cursor and the
  user never types names or ids. R5 checks that this works on this client.

- 2026-12-06: The simulator's Forever UI has `C_AssistedCombat` (GetActionSpell, GetNextCastSpell, GetRotationSpells,
  IsAvailable): R4 also records GetActionSpell and the rotation spell ids.

## Open questions
- none
