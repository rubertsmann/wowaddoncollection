# 118 Ability books from dungeon boss abilities: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 16:43 | PLAN | Feature created
- Did: scaffolded `features/118-ability-books-from-dungeon-boss-abilities/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 16:45 | PLAN | spec written (split from 114)
- Did: wrote spec.md from the user's description of the dungeon experience (114 log, 16:45 DECISION): goal,
  requirements, design, tasks, review focus, decisions, open questions.
- Result: planned; depends on 114's shipped data (`Core/Data/DungeonData.lua`, not built yet).
- Evidence: spec.md
- Next: the user answers this spec's open questions; build after 114 T4b.

## 2026-12-11 16:47 | DECISION | user answered the open questions
- Did: recorded the answers in spec.md (requirements and Decisions): 116 boss +5 / team +2, progress never resets;
  117 the first win always catches; 118 one book per boss, dropped on the first win.
- Result: no open user question left in this spec.
- Evidence: spec.md Decisions 2026-12-11 (user)
- Next: build after 114 T4b (shipped dungeon data).

## 2026-12-11 17:05 | BUILD | T1 boss move proposals; legendary books and flavor text decided
- Did: (user: "what about creating new abilities from the boss data"; mid-turn: "the abilities should also be
  available as legendary books", "with flavor text where they came from") `tools/boss_moves.py` (new, dev): Classic
  dungeon bosses from the encounter database (original rows, else the Classic table), their original-version
  abilities only (later-expansion sections and pages left out), keyword mapping onto the existing effect vocabulary
  and an element, the ability that maps best and is not taken by another boss, learners = creature type, rarity
  legendary, `last` = the dungeon's last encounter, flavor "Learned from <boss> in <dungeon>.". Fixes on the way:
  word boundaries ("Justice" was frost through "ice"), apostrophes in ids, slumber/vines as nature. Spec: R3
  (legendary, shop legendary slot), R6 (flavor), design, review focus, decisions, open questions.
- Result: 161 bosses, 151 proposals, 10 need a hand pick; 16 proposals are a plain hit; 10 ability names still
  repeat (Sleep, Renew, War Stomp, Cleave, ...). The mapping is a first draft: e.g. Taragaman gets "Uppercut" (hit
  only), Chain Heal maps a bleed. `last` follows the wiki's encounter order, not yet the reviewed order (114 T1).
- Evidence: `python -I tools/boss_moves.py ...` -> `161 bosses, 151 with a proposed move, 10 need a hand pick`;
  `evidence/selection.md`
- Next: T2 review with the user, dungeon by dungeon (start: Ragefire Chasm, Blackrock Spire); settle the legendary
  shop slot question; rerun after 114's `--roster` pass (levels, missing npc ids).

## 2026-12-11 17:16 | DECISION | split further (user: "check again if the features can be split even more")
- Did: moved parts into new features: 114 -> 119 (shipped boss data: boss list, generator, guard, SetCreature
  probe); 115 -> 120 (boss ring); 116 -> 121 (boss dialogue); 118 -> 122 (books: drop, shop slot, flavor). The
  shop doubling is 123. spec.md trimmed (goal, requirements, design, tasks, decisions); INDEX titles updated. The
  user: after this split the features stay as they are.
- Result: this spec covers only its own part; the moved requirements live in the new feature.
- Evidence: features/INDEX.md rows 114-123
- Next: as before for the remaining part (see spec.md tasks).
