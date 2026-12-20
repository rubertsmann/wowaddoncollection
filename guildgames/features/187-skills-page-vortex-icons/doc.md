# 187 Vortex element orbs (game + skills page): doc

**In game:** when Survivor offers an element, the menu shows one round orb per element (its icon in a ring of its colour) instead of square cards. The orbs spiral out of the tower to a centred row (1.5 turns, icon spinning, staggered), swing as a damped pendulum and flash a glow when they land, then sway slightly. Hover lifts an orb and shows its name under it; the tooltip still gives the element text. A click opens the ability tiles as before. Code: `UI/SurvivorArena.lua` (`OrbLayout`, `OrbPose`, `showOrbs`); the web Play tab (`survivor/src/web/play.ts`) has the same orbs in CSS.

**Skills page:** on the Survivor skills page (dev tool, `docs/survivor-skills.html`, artifact "Survivor skills") the round ability icons of the All skills map and the Play tab's live map spiral out of the map centre into their places (one and a half turns, growing from a dot, staggered 28 ms per icon). Each icon then swings like a pendulum, glows once in its colour and keeps a slight sway. Hovering (or keyboard focus) lifts the icon with a shadow and shows its name (and on Play its level). Names are hidden otherwise.

**How:** template `tools/survivor_skills_page.html`; nodes are `g.node > g.in (vortex) > g.lift (hover) > g.sw (swing, sway, glow)`. The vortex is `translate(C-P) rotate(θ) scale(s) translate(P-C)` animated to θ=0, s=1, so it ends at the identity. Showing a tab restarts it (hidden sections drop their CSS animations).

**Limits:** `prefers-reduced-motion` turns all of it off. Small badges in chips and the Paths & elements sketch keep their labels.

**Verified:** [verify.md](verify.md).

**Changelog line:** Survivor: elements now spin in as glowing orbs; hover one to see its name.
