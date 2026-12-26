# Boss moves that prepare and combine

Status: stage 1 of 5 built | Since version: unreleased | Spec: [spec](spec.md) | Moves: [moves](moves.md) | Verification: [verify](verify.md)

## What it does
Boss moves get a job in a plan instead of just dealing damage. Stage 1: 27 combo moves that look at what came before
(a bleeding target, a missed turn, the move used last, a fallen friend) and pay off at the right moment. 125 boss moves
still have their old effect until stages 2-5.

## How to use
- In a duel, a card with a gold plate is at its moment; its tooltip says so.
- Dev build: `/ggd dungeon moves <dungeon>`, `/ggd dungeon book <dungeon> <n>`, `/ggd duel bot`.

## How it works
- `Core/Minigames/DuelEffects.lua`: conditions, counts, cash-in and transfer effects, `Ready` (is it the moment?). It
  reads `state.past`, the memory of each side's last turns, which is part of the duel checksum.
- `Core/Minigames/DuelBossMoves.lua`: the signature moves as data.
- `DuelBot`: a move at its moment is 3 times as likely, before it a quarter, a move that prepares one twice.
- Data (SavedVariables) and messages: no change. Books and learned moves keep their ids and become the new move.

## Localization
Names, descriptions and journal lines in English and German; only ids are stored or sent.

## Limits and known issues
- Some pairs of legendaries are stronger than others (up to about 85% in small samples).
- Follow-through can knock out a fresh low-level fighter in one turn.

## Changelog line
- Companion duels: 27 more dungeon boss moves are combo moves that pay off at the right moment.
