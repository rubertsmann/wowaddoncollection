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

Shadow bolt paths (T13; /reload is enough). Own Shadow bolt and reach a path menu (or pick it at level 4+):
- [x] D1 The path menu offers "Shadow bolt - Imps" and "Shadow bolt - Void" with their texts on hover.
- [x] D2 Imps: every monster a bolt kills leaves a small purple mote that runs to the next monster and bursts purple
  on it; at most 6 at once; a bolt stops in the first monster it hits.
- [x] D3 Imps: with no monster left the motes fade after about 3 s; nothing stays behind after the run ends.
- [x] D4 Void: 10 small purple pips inside the tower light up one per bolt kill; on the 10th a black hole opens where
  that monster died: a dark disk with a purple rim and purple sparkles shrinking into it.
- [x] D5 Void: monsters within the pull slide toward the hole (slow ones less), never through the tower and never past
  the hole's centre; those in the dark core lose health every half second; after 2 s the hole collapses with a ring.
- [x] D6 Void: the pips start over after a hole; only one hole at a time; Undying clears holes and imps.
- [x] D7 Nothing overlaps: the pips keep inside the tower, clear of the health bar under it; the hole is drawn under
  the monsters; German client (optional): "Wichtel" and "Leere".

Thorns paths (T8; /reload is enough). The old "Venom spikes" and "Bramble ring" upgrades are gone from the level-up
menu. Own Thorns and reach a path menu:
- [x] V1 The path menu offers "Thorns - Venom" and "Thorns - Bramble" with their texts on hover; no level-up card
  offers Venom spikes or Bramble ring any more.
- [x] V2 Venom: the thorns ring round the tower turns bright green; monsters touching it get the green poison tint and
  keep losing health for about 3 s after they leave.
- [x] V3 Venom: when a poisoned monster dies, a green spark leaps to a monster close by (within about 40 px) and puffs
  green there; that monster then shows the poison tint. A monster that caught a leap does not pass it on when it dies.
- [x] V4 Bramble: the thorns ring turns brown and grows wider with each Thorns level (10 px a level); monsters are hurt
  as soon as they enter it, before they touch the tower.
- [x] V5 Bramble: a monster entering the ring stops for a moment with brown vines round it (0.3 s a level), once per
  monster; the vines go when it walks on.
- [x] V6 Nothing overlaps: the vines keep on their monster, the wider ring stays under the monsters and the HUD;
  German client (optional): "Gift" and "Dornenranke".

Barrier paths (T9; /reload is enough). The old "Bulwark" and "Retribution" upgrades are gone from the level-up menu.
Own Barrier and reach a path menu:
- [ ] B1 The path menu offers "Barrier - Bulwark" and "Barrier - Retribution" with their texts on hover; no level-up
  card offers Bulwark or Retribution any more.
- [ ] B2 Bulwark: taking it fills the shield; the shield is smaller (10 a level), comes back 1.5 s after the last hit
  and refills fast; each time it is full again a blue ring pulses round the tower once.
- [ ] B3 Bulwark: when a full shield breaks, a white ring flashes and the log says "Bulwark blocked a whole hit"; the
  health bar does not drop on that step.
- [ ] B4 Retribution: monsters hitting the shield get thin gold sparks back from the tower (not more than about four a
  second each) and lose health; when the shield breaks a gold burst ring goes off round the tower and hurts monsters
  close by.
- [ ] B5 Retribution: after a break the shield stays empty for about 4.5 s (a normal hit-pause is 3 s).
- [ ] B6 Nothing overlaps: the rings stay round the tower, under the HUD; the relation map ("Who affects what") still
  fits, with Barrier and Revenge side by side in one "Shield and strike back" box; German client (optional):
  "Bollwerk" and "Vergeltung".

## Accepted gaps
- <row id>: accepted by <user> on <date>, reason:
