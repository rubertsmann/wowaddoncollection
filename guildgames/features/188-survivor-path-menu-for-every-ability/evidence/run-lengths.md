# Seeded bot run lengths: old rules vs path menus

The 600 runs of `tests/test_survivor.lua` "frenzy ... all end" (3 strategies: first, last and second card; seeds
1..200), seconds survived. Old = HEAD 0018860 rules.

| Rules | Median | p95 | Three longest |
|---|---|---|---|
| old (elements 5, 13, 21, 29; four path items as cards) | 65 | 115 | 334, 337, 390 |
| paths, menus every 3 (element 5, path 8, element 11 ...) | 66 | 117 | 377, 493, **1800** (seed 23, never ends) |
| paths, menus every 4, no slow floor | 66 | 118 | 369, 845, **1800** (seed 97) |
| paths, menus every 4, path menus switched off | - | - | seeds 97 and 38 never end |
| paths, menus every 3 + slow floor 0.4 | 66 | 117 | 377, 1128, 1631 |
| **paths, menus every 4 + slow floor 0.4 (shipped)** | 66 | 118 | 340, 347, 369 |

The endless runs hold every monster ~80 px out: the nova slow (0.45) times the frost aura (0.68) left 31% of their
speed, and the earth element's kill pushes kept them out. Taking the four path items out of the card pool reshuffles
the bots' cards, which finds these builds; they were possible before. `SLOW_FLOOR = 0.4` stops the stacking below 40%.

Cap test (`tests/test_survivor_cap.lua`, full build, picks the first card): its path menu at level 9 takes
Heartwood. With Heartwood at 10 + 2 per tower level the run lasted 974 s (bound 960 s): an upgrade, not a sidegrade.
At 0 + 1.5 per tower level (break even with Vitality's 25 + 1 at level 50) the test passes.
