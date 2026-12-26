---
name: rotationhelper-new-template
description: Use when adding or changing a RotationHelperExtreme profile template (a ready-made rule list for a class or spec, such as "Shaman healing" or a warrior tank), when a rotation wish needs information the addon does not track yet (a buff on the focus, an enemy cast, a group member's debuff), or when asked which rotation information this client lets an addon read.
---

# Adding a RotationHelperExtreme template

A template is ONE entry in `rotationhelperextreme/Core/Data/Templates.lua` `Templates.LIST`
(`{ name, class, build }`) plus its builder `build(known)`. The editor's profile menu lists every entry; the builder
returns `{ rules }` and the rank-1 ids it could not place. `known(id)` (from `Templates.Resolver`) turns ANY rank's id
into the highest rank the character knows (matched by name in the spellbook, or `IsSpellKnown` for runes).

The client hides much in combat (WoW Forever, see `rotationhelperextreme/docs/api-findings.md`). Every rule of a
template rests on information that is **readable**, **readable out of combat only**, **hidden**, or **not measured
yet**. Settle that for every wish before writing a rule.

## 1. Ask (one message, defaults in brackets)
- Class, spec, template name [`<Class> <spec>`].
- The wishes in priority order, each as a sentence: "<spell> when/unless <situation>". Which wishes share a priority
  level (`samePriority = true` on the later rule; the window borders them).
- Spell ids: the user runs `/shhd spells` (ids of the highest ranks, client names) or drops spells on `/shhd probe drop`.
  Any rank's id works in the builder.

## 2. Map every wish to information
| Situation | Condition kind | In combat | Out of combat |
|---|---|---|---|
| spell off cooldown / usable | `ready`, `usable` (or `checkReady`) | readable | readable |
| my buff (Water Shield, ...) | `buff` | own-cast timer | readable |
| my debuff on the target | `debuff` | own-cast timer, reset on target change | readable |
| totem of an element down, time left | `totem` (`slot` 1 fire, 2 earth, 3 water, 4 air) | readable | readable |
| in combat / attackable target | `combat`, `target` | readable | readable |
| target casts or channels | `casting` | readable (presence; interruptible: hidden) | readable |
| Poison/Disease/Magic/Curse on me or the group | `groupdebuff` + `dispel` | hidden: the rule waits | readable |
| Magic (purgeable) buff on the target | `targetbuff` + `dispel` | hidden: the rule waits | readable |
| my buff / HoT on my target or focus (Riptide on the selected member) | `targetmybuff`, `focusmybuff` | own casts by the target's name | readable |
| group health, range | none | hidden | hidden |

A wish with no row is new information: go to 3.

## 3. Tracking new information (in this order, stop at the first that works)
1. **Already measured readable** (api-findings.md says so): add a condition kind.
   `Core/Data/Store.lua` `KINDS` (+ defaults in `NewCondition`/`SetConditionKind`), `Core/Engine/Rules.lua`
   `CHECKS.<kind>` (returns label, true/false/**nil when hidden**, detail, source) and `Rules.Describe`,
   `Core/Game/State.lua` the fact (read through an `Api` function, only when needed), `Core/Game/Api.lua` the read
   (protected `call`, `issecretvalue` before any comparison), `Core/UI/Editor.lua` `KIND_LABELS`/`KIND_HELP` (and the
   target button if it takes a value), `Core/UI/Validation.lua` fields passed to `Describe`. Tests in
   `tests/test_engine.lua` (true, false, hidden -> nil, rule state `unknown`) and `tests/test_api.lua` (hidden,
   missing, raising, readable).
2. **Not measured yet**: extend the probe, never guess.
   `Core/Game/Api.lua` a `sample<Thing>(record, seen)` called from `Api.Sample` (record STATUS only: `recordCall`
   without `keepValue`; never keep unit names or GUIDs); events in `Core/Probe/Probe.lua` (`EVENTS`, or the cast event
   tables with the unit); a new seen list in `Core/Probe/Tally.lua` `NewRun` + `ReportLines` (old runs without it still
   report). Tests in `tests/test_api.lua`. Deploy (`python tools/pipeline/deploy.py rotationhelperextreme`), then give
   the user exact in-game steps: `/reload` (a restart if the TOC changed), `/shhd probe 300`, the situations to create
   in and out of combat, `/reload` again to write the file. Read the result from disk:
   ```
   cd rotationhelperextreme
   luajit ../.claude/skills/rotationhelper-new-template/probe-report.lua "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/RotationHelperExtreme-Dev.lua" "<pattern>"
   ```
   `<pattern>` is a Lua pattern (no `|`): leave it out and pipe through `grep -E 'a|b'` for several.
   `ok` = readable, `secret` = hidden but present (presence itself can be information), `none` = nothing there,
   `error` = the call raised (auras in combat do), `missing` = no such API. Write the result as a table into
   `docs/api-findings.md`, then continue with 3.1 or 3.3.
3. **Hidden**: pick the honest fallback and say which:
   own-cast timer (the `Tracker`: a buff or debuff the player applies; for one that can end early, such as a shield
   whose charges get used up, set `combatTrust` seconds: after that it counts as gone, source `guess`),
   out-of-combat-only rule (the check returns nil
   in combat, so the rule waits instead of guessing), or no rule.

## 4. Reporting missing trackable information
Every template change ends with this table, in the final message AND under "Open questions" in the feature's
`spec.md` (one row per wish that is not fully readable in combat):

| Wish | Information needed | Status | What the template does instead | To measure / unblock |
|---|---|---|---|---|
| Riptide on my focus | the focus unit | not measured (no focus set in the run) | `targetmybuff`: Riptide on the selected member | user: a probe run with `/focus` on a member |

Status is one of `readable`, `out of combat only`, `own-cast timer`, `hidden`, `not measured`. Spells the
character lacks are reported in game by the editor ("not in your spellbook: ..."); name them in the message too.

## 5. Build, in this order
1. Ids and the builder in `Templates.lua` (role table of rank-1 ids, comment the spell names; `add(id, conditions)`
   leaves unknown spells out and reports them); a `Templates.LIST` entry.
2. Tests: a `tests/test_engine.lua` case with a fake spellbook (rule order, kinds, slots, missing ids). The
   `Templates.LIST` guard test covers the entry shape. `luajit tests/run.lua` -> quote `N passed, 0 failed`.
3. `powershell -File tools/wow-sim.ps1 -Addon rotationhelperextreme` -> `0 Lua error(s)`; deploy.
4. User in game: Profile menu -> "New from template: <name>", the chat line, a fight with `/shhd check` open.
5. Log it in the feature folder (`feature-workflow`); CHANGELOG `## Unreleased` one line.

## Rules
- A hidden value is `nil` (unknown), never `false`: a rule must not pass or fail on a guess.
- Never store or print unit names, GUIDs or account names; probe checks record statuses only.
- Comment policy: no feature ids, dates or "user said" in code (`tests/test_comments.lua`).
- A new Lua file goes into `RotationHelperExtreme.toc` (pure data after `Core/Data/Store.lua`); then the game needs
  a restart, not a `/reload`.
