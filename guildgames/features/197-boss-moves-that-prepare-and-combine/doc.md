# Boss moves that prepare and combine

Status: verifying | Since version: 1.23.0 | Spec: [spec](spec.md) | Moves: [moves](moves.md) | Verification: [verify](verify.md)

## What it does
The last two bosses of every dungeon (38) each have a legendary move with a job in a plan. Some are combo moves that look at
what came before and pay off at the right moment. 15 leave something that waits:

| Kind | Moves | The enemy's answer |
|---|---|---|
| Marks on the enemy | Curse of Weakness, Intimidating Shout, Echoing Silence | switch, cleanse |
| Traps | Smoke Bomb, Crystalline Gaze | wait a turn, dispel, a move without damage |
| Build-up | Envenomed Blade, Rampage, Sandfury Bloodthirst, Change of Garb | stun, force out, dispel |
| On a side, also after a switch | Grasping Vines, Hall of Fire, Cookie's Stew, Lupine Horror | wait; dispel (stew, beast); hit twice (beast) |
| At once | Crowd Pummel (locks a move), Corrupted Blood (whole team) | cleanse |

The other 134 bosses fight with an existing common, rare or epic ability, and a catch gives its book.

## How to use
- In a duel, a card with a gold plate is at its moment; its tooltip says so.
- Dev build: `/ggd dungeon moves <dungeon>`, `/ggd dungeon book <dungeon> <n>`, `/ggd duel bot`.

## How it works
- `Core/Minigames/DuelEffects.lua`: conditions, counts, cash-in and transfer effects, `Ready` (is it the moment?). It
  reads `state.past`, the memory of each side's last turns, which is part of the duel checksum.
- `Core/Minigames/DuelWaits.lua`: what waits. Marks and preparations are statuses of a duelist, side effects are
  `side.waits` (at most 3, the oldest gives way; the same move renews). Only what lay there before an action goes off in
  it, and it sets off nothing else. All of it is in the checksum.
- `Core/Minigames/DuelBossMoves.lua`: the signature moves as data.
- `DuelBot`: a move at its moment is 3 times as likely, before it a quarter, a move that prepares one twice.
- Data (SavedVariables) and messages: no change. Books and learned moves keep their ids and become the new move.

## Localization
Names, descriptions and journal lines in English and German; only ids are stored or sent.

## Limits and known issues
- Vines never take the last health point; fire jets, echoes and bites can.
- 24 built moves of other bosses are kept for players who own them, but no longer given out.
- Some pairs of legendaries are stronger than others (up to about 85% in small samples).
- Follow-through can knock out a fresh low-level fighter in one turn.

## Changelog line
- Companion duels: the last two bosses of every dungeon teach their own legendary, many of them traps, marks and combos.
