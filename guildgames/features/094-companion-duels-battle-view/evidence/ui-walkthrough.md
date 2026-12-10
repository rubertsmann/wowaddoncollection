# Companion duels: UI walkthrough (design sketch, 2026-12-09)

Agreed with the user through 10 questions (answers in the Decisions of 091-094). Sketches, not pixel specs.

## 1. Nameplate button (092)
Round 24 px button right of the targeted guild member's name, catch-icon style (circle mask, dark ring), crossed swords.
| State | Look | Click |
|---|---|---|
| Ready | plain ring, shine on hover | invite |
| Out of range / in combat / other version / no companions | greyed; tooltip names the reason | nothing |
| Pending | ring fills like a clock over 30 s, gold glow | cancel the invite |
| Declined / expired | short red shake, reason in chat | |
| Friendly nameplates off | same button right of the target frame portrait | |

## 2. Invite prompt (092)
Top centre, ready-check sound, Escape declines:
```
  ⚔  <name> challenges you to a companion duel!
     Up to 6 companions · costs nothing
  [ Accept ]   [ Decline ]          ◔ 24 s
```

## 3. Team pick (093, TeamDialog in duel mode)
```
┌ Duel vs <name> ─────────────────────────── ◔ 71 s ┐
│ Your team (1-6, fighting order)                     │
│ [①Wolf][②Bear][③ + ][④ + ][⑤ + ][⑥ + ]             │
│ Roster (click to add)     Lvl  ATK DEF SPD VIT      │
│  ...                                                │
│ Opponent: ●●●○○○ picking...      [Cancel] [Ready]   │
└─────────────────────────────────────────────────────┘
```
Opponent: only the count (dots, `cnt`), then "ready". Ready -> "Waiting for <name>...". Both ready -> fade to the battle.

## 4. Battle window (094): own movable frame ~560 x 400, the addon's dark panels
```
┌──────────────────────────────────────────────────────────┐
│ ┌ <opp nick>  Lv 10 ┐                                     │
│ │ ███████████░░░    │                 (opponent, front)   │
│ │ ●●●●○ ✕  ▲def+1   │                       model         │
│ └───────────────────┘                                     │
│     model (mine, from behind)        ┌ <my nick> Lv 12 ┐   │
│                                      │ ███████░░ 241/350 │  │
│                                      │ ●●○○○○  ▲atk+2 🛡 │  │
│                                      └───────────────────┘  │
├──────────────────────────────────────────────────────────┤
│ YOUR TURN ◔ 48 s           "<opp> used Defense Up!"       │
│ [ Attack ] [ Items ] [ Switch ] [ End fight ]             │
└──────────────────────────────────────────────────────────┘
```
- Team dots: alive / fainted (✕) / active; the opponent's companions are unknown until they enter.
- Attack -> `[Attack] [Block] [Defense Up] [Attack Up] [Back]`: icon, tooltip, greyed with the reason ("Not twice in a
  row", "Already at +3").
- Switch: my 6 as small portraits with health; fainted greyed, active marked. After a faint it opens by itself (30 s).
- Items: battle items with counts ("No battle items" until 095). End fight: "Give up? <name> wins."
- Opponent's turn: menu disabled, "<name>'s turn ◔ 55 s". Last 10 s of my turn: ring red, tick sound.

## 5. Playback (always in full, no skip)
| Moment | Animation | Time |
|---|---|---|
| Intro | fade in, opponent slides in from the right, mine from the left; "<name> sends out X!", "Go, Y!" | ~2.5 s |
| Hit | attack pose + small lunge; target hit pose, shake, red number floats, bar drains | ~1.2 s |
| Blocked hit | blue shield flash, small grey number, "Blocked!" | ~1.2 s |
| Boost | gold glow, arrow pops | ~0.8 s |
| Faint | death pose, fade, dot -> ✕ | ~1.5 s |
| Switch | slide out, slide in, "Come back, X! Go, Y!" | ~1.2 s |

## 6. End
"Victory!" (gold) / "Defeat" (grey) / "Draw" / "Duel cancelled: <reason>" over the scene, the winner's model cheers,
"<nick> won the duel for you (3 of 6 standing)"; closes after 5 s. Only the two players see it.

## 7. Edge cases
| Situation | Behaviour |
|---|---|
| X / Escape | "Give up the duel?" |
| /reload, disconnect | ends without a winner; the other side sees "<name> left the duel" |
| Turn timer runs out | "Time's up: you lost" |
| Either player enters combat | the duel is cancelled, no winner ("Duel cancelled: combat") |
| UI scale changed | `ModelView.RefreshAll` |
