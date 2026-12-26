---
name: guildgames-new-move
description: Use when adding, changing, balancing or retiring a GuildGames (AzeCaught) companion duel move or learnable ability (an attack, block, boost, status, field or any of the 100 catalog abilities of the turn-based duels), when changing which creature types may learn an ability, when a move needs a new effect type the duel engine does not offer yet, when tuning duel balance, or when adding a new duel event kind for the battle view.
---

# Adding a GuildGames duel move

Companion duels are turn-based fights between two guild members (features 090-096 in `guildgames/features/`). A
companion knows exactly 4 moves (`roster[uid].mv`, absent = the base moves Attack, Block, Defense Up, Attack Up).
There are two kinds of move:
- **Abilities** (the usual case): one data entry in `DuelAbilities.LIST` (`guildgames/Core/Minigames/DuelAbilities.lua`).
  Their effects come from a closed vocabulary (`DuelAbilities.EFFECTS`); one generic resolve runs them. No code.
- **Base moves**: `DuelMoves.Register{...}` in `Core/Minigames/DuelMoves.lua` with their own `resolve` (section 2b).
The engine (`Core/Minigames/Duel.lua`) runs rounds (both sides choose in secret, then act in the order of `Duel.Order`:
switch, battle item, moves with `first`, all others by companion speed x move speed), statuses' turns, statuses, cooldowns, faints and the end; it never changes for a new
move. Everything acts through the context and status helpers, so the two clients of a duel compute the same result.

## 1. Ask (one message, each with the default in brackets)
- English name and German name (`Locales/deDE.lua`), and a one-line tooltip text (EN + DE).
- What it does, in effect terms (section 2a). Element [physical], rarity [common], power per hit [40 = the reference unit; the
  base Attack has 28], accuracy [100], cooldown in own turns [within the rarity's budget, `DuelAbilities.RARITIES`].
- Who may learn it: every companion [yes] or only some creature types (`learners`, type names).
- Speed: `quick` (x1.5: light hits), `normal` (default) or `slow` (x0.7: heavy hits, strong control). `first = true` is only
  for protection without damage (guard, counter); a data test keeps the two equal. The tooltip and the button icon show it.
- Limits: when it can't be used (`usable`), e.g. not twice in a row, a stage already at the limit.
- Icon: an `Interface\Icons\...` path that exists in WoW Forever (prefer one already used in `guildgames/Core` or
  `guildgames/UI`; otherwise ask the user to check it in game).

## 2a. An ability (data)
```lua
ability({ id = "frostNova", name = Text["Frost Nova"], icon = ICONS .. "Spell_Frost_FrostNova", element = "frost",
    rarity = "rare", power = 30, accuracy = 100, cooldown = 3, learners = { "elemental", "undead" },   -- optional
    effects = { { type = "stun", chance = 40 }, { type = "stage", who = "target", stat = "atk", stages = -1 } },
    description = Text["A ring of ice; 40% chance to freeze the target, and its attack drops by one stage."] }),
```
- Put it into its element block of `DuelAbilities.LIST` (the position gives `order = 100 + index`, a sort key only,
  never stored or sent). Keep the counts per rarity of the catalog test or change them there on purpose.
- Effects (fields exactly as in `DuelAbilities.EFFECTS`): `dot` (kind burn|bleed|poison|decay, chance, turns, pct),
  `hot`, `heal`, `teamHeal`, `lifesteal`, `recoil`, `selfDamage`, `stage` (who, stat, stages -2..+2, chance), `shield`,
  `guard` (share of the next hit, 0 = none), `stun`, `selfStun`, `sleep`, `silence`, `taunt`, `cleanse`, `dispel`,
  `multiHit` (minimum, maximum), `execute` (below, bonus | kill), `counter`, `charge`, `pierce`, `forceSwitch`,
  `field` (element, turns, bonus), `sacrifice`, `bonusVsStatus` (burn|poison|bleed|decay|control|boosted), `requires`
  (selfBelow + value | targetAsleep), `resetCooldowns`, `noRepeat`, `revive`.
- Conditions and counts (`DuelEffects.lua`): `when` (condition, value, power, effects, instead), `scale` (per, add, most),
  `rotate` (forms), and the cash-in and transfer effects next to them.
- What waits (`DuelWaits.lua`; at most 3 per side, only what lay there before an action goes off in it, nothing sets off
  anything else): marks `weaken`, `panic`, `echo`; on the user `smoke`, `crystal`, `coating`, `bloodthirst`; on a side
  `vines`, `jets`, `stew`, `pack`; at once `lock`, `plague`. A new one needs: `CARRIER`, a place in `DuelMoves.LEAVE_ENDS` and
  `CLEANSED`/`PREPARED`, `DuelWaits.Key` or the status fields of `Duel.Checksum`, a title, an icon, `WAIT_LINES`, a plan, a test.
- Boss moves: only the last two bosses of a dungeon have an own one (`DuelBossMoves.SIGNATURES` + `SIGNATURES` in
  `tools/boss_move_data.py`); every other boss gets a catalog ability in `Core/Data/BossSkillData.lua`.
- How they resolve (`resolveFor` in DuelAbilities): charge -> accuracy roll (a miss starts the cooldown) -> dispel ->
  the hits (multiHit, execute, bonuses; matchup x0.75/x1.5 by the target's type, field bonus; then block, guard,
  shield unless pierce) -> target effects (a chance rolls once per hit landed) -> lifesteal, recoil -> the user's effects
  in list order.
- `learners`: type names from `DuelAbilities.CREATURE_TYPES`. May be widened later, **never narrowed** (a learned move
  must stay valid in saved data and on the wire). Legendaries are always bound; commons never; every type in
  `LEARNER_TYPES` keeps at least one legendary (`tests/test_duel_catalog.lua`).
- Icons: `Interface\Icons\...` that exist in this client; `/ggd duel icons` (dev build) lists missing ones.
- Statuses live in `duelist.status` (one entry per kind, `DuelMoves.Status/SetStatus/ClearStatus`). Turn start of a
  side: its field, shield, dots, hot tick; stun/sleep skip the turn; a charge fires. Turn end: cooldowns, silence, taunt.
  A switch (`DuelMoves.Leave`) ends stages, block, guard, counter, charge, shield, stun.

## 2b. A base move (code)
```lua
DuelMoves.Register({
    id = "bite", order = 5, name = Text["Bite"],                -- id: camelCase letters/digits, new, wire data
    description = Text["A strong hit that lowers your defense."],
    icon = "Interface\\Icons\\Ability_Druid_Rake",
    usable = function(duelist, side, state)                     -- optional: true, or nil + a reason code
        if duelist.lastMove == "bite" then return nil, "repeat" end
        return true
    end,
    resolve = function(context)                                 -- only helpers, never the state directly
        context.Damage(55)
        context.Boost("self", "def", -1)
    end,
})
```
Base moves set `base = true`, `element = "physical"` and `power` (0 for none). `order` is the menu position and must be unique. `name` and `description` must be written as `Text["..."]` (the
locale test finds keys only in that form).

## 3. Helpers a move can use (`DuelMoves.Context`)
| Helper | Does | Event for the view |
|---|---|---|
| `context.Damage(power, options?)` | hits the other side's active duelist (attack/defense ratio clamped 0.25..4, stages, roll 85-100%, matchup, field, `bonus`%; block 25%, guard, shield unless `pierce`; wakes a sleeper unless `keepSleep`; triggers a counter); returns the damage | `hit {t, d, hp, mv, blocked?, guarded?, absorbed?, eff?}` |
| `context.Boost(who, stat, stages)` | `who` = `"self"`/`"target"`, `stat` = `"atk"`/`"def"`, clamped -3..+3 (factor 1 + 0.25 x stage, at least 0.4) | `boost {t, stat, st, now}` |
| `context.Block()` | the user's next hit taken before its next turn deals 25% | `block` |
| `context.Heal(share, slot?)` | heals my active (or `slot`) duelist by a share of its maximum | `heal {slot, d, hp}` |
| `context.HealPoints(points)` | heals my active duelist by points (lifesteal) | `heal {slot, d, hp}` |
| `context.Revive(slot, share)` | brings a fainted duelist of mine back | `revive {slot, hp}` |
| `context.Random()` | the next roll of this turn (0..1), the same on both clients | none |
| `context.Event(kind, fields)` | a custom event for the battle view | `kind` |
`context.user`, `context.target` are the two active duelists (`hp`, `mhp`, `stages`, `block`, `lastMove`, `f` = the
arena fighter snapshot: `atk`, `def`, `spd`, `vit`, `ty`, ...). Read them; change them only through helpers.

## 4. A new effect type (the vocabulary does not have it)
Add it to `DuelAbilities.EFFECTS` (its exact fields), one `APPLY.<type>` helper in DuelAbilities (or a hit shaper in
`resolveFor`), its own event kind, and:
- a new per-duelist field (a status, a counter): add it to `Duel.Duelist`, reset it where `Duel.Apply` resets the
  leaving duelist on a switch if it should not carry over, and add it to `Duel.Checksum` (else a desync goes unseen).
- a new event kind: a plan in `Core/View/DuelModel.lua` (`PLANS.<kind>`) and a journal line in `Model.DuelEventText`;
  a new status kind: `Model.DUEL_STATUS_TITLES` and `DuelView.STATUS_ICONS`; a new refusal: `Model.DuelRefusalText`.
  `tests/test_duel_view_model.lua` checks every effect has a plan and every ability event its own line.
- never use `pairs` order, `math.random`, time or anything client-specific in a resolve: both clients must agree.

## 5. Moveset by creature type
A fighter's own `mv` (exactly 4 moves its type may know, `DuelAbilities.ValidMoves`) wins. Without one:
`DuelMoves.TYPE_MOVESETS[typeID]`, else the base moves. Unknown ids in a type list are skipped.
The test fighters in `tests/test_duel.lua` are type 0 (the default moveset); a test of a type moveset sets `ty`
explicitly, so a new type moveset never changes the base tests.

## 6. Then
1. `guildgames/Locales/deDE.lua`: the new keys (the "-- companion duels" block).
2. Tests: an ability with a new effect type gets a test in `guildgames/tests/test_duel_abilities.lua` (use `rolls(addon,
   0)` to force hits and chances); the catalog test checks counts (40/30/20/10), bounds and the vocabulary.
3. Balance: `GG_TEST=balance DUEL_BALANCE=full luajit tests/run.lua` prints every rarity's mirror win shares and the
   pace (damaging turns per faint, at least 3, at most 1.25 x the base moves). Pure Attack trading takes 5.5 to 7.5
   hits per faint (`tests/test_duel.lua`): the base moves are weak on purpose (Attack power 28, Block lets half
   through), so learned abilities pay off; their power budget still counts in units of 40. A damage ability above its rarity's
   power budget needs a drawback.
4. `guildgames/CHANGELOG.md` `## Unreleased`: one line; the 096 doc table of abilities (`features/096-.../doc.md`).
5. Run `luajit tests/run.lua` in `guildgames/` (LuaJIT: `%LOCALAPPDATA%\Programs\LuaJIT\bin`). Done = `N passed, 0 failed`.
   Then deploy (`python tools/pipeline/deploy.py guildgames` from the repo root) before any in-game check: the game
   runs a copy, so an undeployed change is not in it. Tell the user: `/reload`, or a game restart after a TOC change.

## Rules
- Ids are wire data and saved data (a duel action sends `{k = "move", id}`, a companion stores `mv`): never rename or
  reuse an id. A retired ability stays in the list (a saved one that is gone becomes a base move on load).
- A move list change is a version change: duels already require the same addon version on both sides.
- Battle items use the same helpers through `DuelMoves.RegisterItemEffect` (id = the item's catalog id): the whole
  recipe (catalog entry, effect, refusals, target pick, tests) is section 3 of the `guildgames-new-item` skill.
- Code comments carry no feature ids or dates (docs/comment-policy.md).
