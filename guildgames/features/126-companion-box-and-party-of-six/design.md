# 126 Companion box: design rounds

Mockups: canvas "Companion box – design rounds" (private artifact, one page per round):
https://claude.ai/artifact/NZMNyB7pZ7mvY5tafbT9Qm

Shared vocabulary for every variant: the dark disc and gold track of the dungeon ring (`DungeonRing.NewBody`), round
3D portraits (`PetView.Portrait`) with a rarity ring colour (normal grey, elite gold, rare blue, boss orange) and a
level badge, a dashed gold socket for an empty party place, and an orange dashed "release gate". When a drop target
is valid it glows gold.

## Round 1 (2026-12-12): four directions

| Variant | Party | Box | Release | Strength | Weakness |
|---|---|---|---|---|---|
| A Twin rings | inner ring, 6 sockets around a "4/6" emblem | outer ring, 12 per page, page arrows | gate bottom left | one ring metaphor, compact, fits the dungeon ring code best | the outer ring shows only 12; a long drag across the centre |
| B Party belt + box ring | a pill "belt" of 6 sockets on top | ring of 12 around the centre | the centre of the ring becomes the gate while you drag | party always in the same place; release is where the eye already is | a release target in the middle invites misdrops (confirm needed anyway) |
| C Spinning box wheel | tray of 6 at the bottom | 3D ellipse carousel, the front portrait big, the back ones small and dim; spin with the mouse wheel or arrows | gate at the left of the tray | most "3D", no pages, fun | only the front 3-4 are readable; spinning to find one is slow with 30+ |
| D Party ring + box shelf | the dungeon ring as is (6) | a 5x4 paged grid with sort chips | a wide strip under the shelf | fastest for big boxes, clear | the box loses the ring look; the sort chips are text (ui-rules wants icons) |

Pick: **B** (user, 2026-12-12). Round 2 refines the pick (sizes, tooltips, drag ghost, empty/full states, 0 party, 200+ box).

## Round 2 (2026-12-12): variant B in four states (canvas page "Round 2")
- Idle: centre disc = box icon + count. Hover tooltip: name, rarity + type, level, then health/food/water/sleep as icons
  with values, "frozen in the box since", and a one-line action hint.
- Drag (party member): its socket turns into an empty glowing socket, the ghost follows the cursor, the whole ring
  border glows (= drop into the box), the centre becomes the orange release gate.
- Right-click menu: To the party (or "Swap..." when the party is full) / Rename / Details / Release... (separated, orange).
- Release confirm: modal with dim, portrait, "Release <name>?", rarity + level, "cannot be undone", Keep / Release.
- Party sockets: a gold dot = the shown companion (110 carousel), an hourglass badge = a running training (a move warns
  that it stops it).
- Sort: one header icon that cycles new -> level -> rarity -> type (the tooltip names the current one). Page dots
  under the ring.
- Feedback: open (needs user).

## Round 3
- pending

## Round 4 (optional)
- pending
