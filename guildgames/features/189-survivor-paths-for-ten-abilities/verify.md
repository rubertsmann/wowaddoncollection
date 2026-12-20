# 189 Survivor paths for ten abilities: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> <N passed, 0 failed>

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | | | NOT-VERIFIED | | | |
| RF1 | | | NOT-VERIFIED | | | |

## In-game checklist (things only the user can do)
Deployed with `python tools/pipeline/deploy.py guildgames`; `/reload` is enough (no TOC change). `/console scriptErrors 1`.
- [ ] G1 `/ggd` -> Games -> Survivor, stake 0, Start. Take Fireball early. At the first path menu (level 9): the
  ability tiles rise out of the tower one after another (not all at once), title "Choose a path".
- [ ] G2 Click the Fireball tile: the two path cards (Napalm, Flamesnake) fly out of where the Fireball tile was, with
  golden lines drawing from it to each card, then the lines fade. Hover: "Fireball - Napalm" / "Fireball - Flamesnake".
- [ ] G3 Back, then Fireball again: the same fly-out again, no card left half-way or see-through.
- [ ] G4 Napalm: where a fireball explodes, an orange burning patch with a turning flame stays for a few seconds (at
  most 3 at once), under the monsters; it fades, it does not pop away.
- [ ] G5 Flamesnake (new run): a glowing flame head with a short bright tail waves from the tower to the arena edge;
  a row of small flames stays behind it and shrinks as it burns out. No fireball explosions any more.
- [ ] G6 Skip: once Fireball has its path and no other owned ability has a path left, the next path menu shows
  "Choose a path" above the tower, a red X drawing itself over the tower and "No abilities with a path left"; the
  monsters stop for about 2 s, then the run goes on by itself without a click.
- [ ] G7 Nothing overlaps: the notice words keep clear of the X, the HUD rows and the cards; the burning ground keeps
  inside the arena.
- [ ] G8 German client (optional): "Wähle einen Pfad" and "Keine Fähigkeit mit freiem Pfad übrig".

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
