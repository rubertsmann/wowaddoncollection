# 187 Vortex element orbs (game + skills page): verify

| Req | How | Level | Evidence | Result |
|---|---|---|---|---|
| R1 vortex on both maps | Chrome: vortex animation running after tab switch, all node centres at `pos` after it | OFFLINE (browser) | log.md T2 | pass |
| R2 swing + glow, then sway | Chrome: `.sw` animations swing finished, sway running | OFFLINE (browser) | log.md T2 | pass (glow looked at only in passing) |
| R3 hover lift | Chrome: hover Fireball, zoomed screenshot | OFFLINE (browser) | log.md T2 | pass |
| R4 names only on hover/focus | Chrome: text opacity 0, shown on hover | OFFLINE (browser) | log.md T2 | pass; keyboard focus READ-ONLY (CSS `:focus-visible`) |
| R5 reduced motion | CSS media rule | READ-ONLY | template | not run with the OS setting |
| R6 click/select/focus dim/ping | page check (stub DOM, every ability selected, play runs) | OFFLINE | page check line | pass; ping flash not looked at |
| RF1 identity after vortex | node centre vs `pos` | OFFLINE (browser) | ≤1.4 px (sway) | pass |
| RF3 Play map built hidden | vortex at 261 ms after switching to Play | OFFLINE (browser) | log.md T2 | pass |
| R7 game orbs replace element cards | test "survivor element menu: element orbs ..." + emulator | IN-GAME | user report 2026-12-20; 801 passed; evidence/sim-element-orbs.txt | pass |
| R8 game vortex, swing, glow | test "survivor element orbs: layout ... vortex ..." (start hidden, small near tower, lands on place, glows, swings, settles) + emulator positions | IN-GAME | user report 2026-12-20: "the game works ingame the animation plays" + tests/emulator | pass |
| R9 game hover lift, name on hover, layout apart | same tests (label alpha 0/1, lift, rects apart/inside/above HUD) | IN-GAME | user report 2026-12-20 (animation plays in game) + tests | pass; hover name in the client covered by the same report |
| R10 web orbs | Chrome: vortex frames, landed row, hover name, click to abilities | OFFLINE (browser) | log.md T5-T6 | pass; reduced motion READ-ONLY |

Remaining READ-ONLY rows (R5 reduced motion, keyboard focus of R4, R10 reduced motion) accepted by the user's release request on 2026-12-20.
