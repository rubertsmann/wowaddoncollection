# 108 Companion wounds between duels

## What it does
A companion keeps the health it ends an NPC duel with (win or loss, including a forfeit) and starts its next NPC duel
with it. It recovers 25% of its maximum per hour of play while all four needs are in their ok zone; a resting companion
recovers by the needs it went to rest with. At 0 it has fainted: it cannot fight NPCs until it is healed (innkeeper:
feature 109, items: feature 112). Guild duels and the arena always start at full health and never wound.

## Where it shows (nothing at full health)
| View | Shows |
|---|---|
| Round pet view | a thin ring between the portrait and the care gauges, empties with health; grey when fainted |
| Companion view | a "Health" bar under the four need bars, marks at 25% and 60%, tooltip: "+25%/h", "paused: a need is low" or "fainted: needs healing" |
| Abilities view | a thin bar under the type, weakness and resistance row; the portrait's hover shows the companion tooltip |
| Collection list (caught) | a thin bar under the name; fainted: grey name with a red badge |
| NPC duel team pick | a thin bar under the name; fainted: greyed, cannot be picked |
| Companion tooltip | a bar and "Health 64% · +25%/h" (or "Fainted: heal it at an innkeeper") |
| NPC duel icon | greyed "Your companions need rest at an innkeeper." when every companion has fainted |

Colour: always green; grey when fainted. The bars mark 25% and 60%.

## How it works
- `Core/Minigames/Wounds.lua` (pure): `companion.hpPct` (0 to under 100; nil = full) and `companion.hpAt` (the active
  clock when last settled). `Pct` adds the recovery since `hpAt` when the needs are ok. `AzeCaught` settles it on every
  needs tick, when a companion goes to rest and when it wakes.
- NPC duel pick (`UI/DuelPick.lua`): fainted refused; `session.startHealth.a` = the shares; `Duel.New` starts those
  duelists at `max(1, round(mhp * pct / 100))`. The end handler (`UI/NpcDuelButton.lua`) stores `hp / mhp` of my
  team when the duel has a winner.
- Nothing is sent: the start health and the uids stay on the local session; the team message is unchanged.
- Dev: `/ggd wounds [set <n> <pct> | random | heal]`.

## Limits
- Until feature 109 (innkeeper) or 112 (items) ships, a fainted companion can only be healed with the dev command.
- No lying or fainted pose for the 3D model (decision D9).

## Verification
See [verify.md](verify.md).
