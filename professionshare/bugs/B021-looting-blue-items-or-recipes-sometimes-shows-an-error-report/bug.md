# B021 Looting blue items or recipes sometimes shows an error report

- Status: fixed
- Severity: S2
- Reported: 2026-12-18
- Found in: live 2.16.0 (code since 2.13.0, feature 175 "Drops in" line)
- Fixed in: 2.16.1
- Links: [log](log.md)

## Report
- Who saw it: the user ("we": possibly guild members too)
- Build / version: live, exact version unknown
- Where: while looting (zone type, solo/group unknown)
- What happened (their words): "when grabbing blue items or recipes sometimes we get a bug report"
- Expected: looting is silent; at most the recipe drop chat line / count of observed drops (features 175, 178)
- How often: sometimes

## Reproduction
- Steps: loot a blue item (or recipe) from a creature, hover it (loot window or bags) -> Lua error popup
- Offline repro: `tests/test_tooltip_secrets.lua` (issecretvalue stub marks a tooltip line as secret)
- Prod journal after /reload, 2026-12-18 18:26:01 (repeated 4 times), evidence/prod-journal.txt
- Prod journal (ProfessionShareDB.debug, 2026-12-16 15:01 .. 2026-12-18 14:47, 2.11.0-2.15.0): no ERROR line at all,
  no `drops.*` failure; the dev journal neither. Every handler on the loot path (LOOT_OPENED, CHAT_MSG_LOOT, the
  tooltip post-call) runs in `Log.Protected`, which writes an ERROR line AND passes the error to the game's error
  handler (the popup). So a popup from those handlers would have left an ERROR line.

## Hypotheses (not shown yet)
- H1: an error in 2.16.0 code after the last save (14:55, game still running at 17:36): not on disk yet
- H2: not a Lua error but a blocked-action / taint message (BoP blue items and recipes open the "bind on pickup"
  confirm, a StaticPopup) - taint.log is not being written (newest entry 2026-11-16)
- H3: the popup comes from another addon or from a guild member's client, not this one
- H4: the unwrapped chat `OnHyperlinkEnter` hook `Core/Game/Drops.lua:301` (hover on a loot link in chat) throws outside `Log.Protected`

## Root cause
`Core/Game/Api.lua:1054` (`Api.CreatureName`): the item tooltip post-call (`Core/Game/Drops.lua` onTooltipItem ->
AddSourceLine -> ItemSources.TooltipLine -> placeLookups.npcName, `Drops.lua:254`) runs tainted by ProfessionShare;
the hidden unit tooltip then returns the creature name as a SECRET string, and `creatureName ~= ""` on a secret raises.
`Log.Protected` caught it, logged ERROR and passed it to the error handler: the popup. Only items with an observed
drop at a creature get a "Drops in" line, which is why it was blue items and recipes, and only "sometimes" (secret
in combat/instances, and a creature not yet in the name cache).
H1 (not on disk yet) was right; H2-H4 refuted.

## Fix
- Change: `Core/Game/Api.lua` scanTooltip: a line whose text or colour `issecretvalue` reports secret reads as "" with
  no colour, so no tooltip reader (creature, item, quest, spell text) can get a secret; CreatureName then returns nil
  (unknown, retried after 60 s by the name cache) and the "Drops in" line shows the place without the creature name.
- Regression test: `tests/test_tooltip_secrets.lua`: FAIL before (`expected nil, got secret`), pass after
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: hovering a looted item (blue items, recipes) no longer shows a Lua error ..." under Unreleased

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `743 passed, 0 failed` | pass | 2026-12-18 |
| reported symptom gone | hover the Dark Rune (Dunkelrune) in the dev version | IN-GAME | the user: "no error when hovering in the dev version" (dev SavedVariables not yet written, no journal line) | pass | 2026-12-18 |

## Open questions
- none (answered by the prod journal)

## Accepted gaps
- none yet
