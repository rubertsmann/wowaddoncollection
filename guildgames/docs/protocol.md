# GuildGames wire protocol and stored data

Protocol **2.6**, schema **4** (2.6 since the hidden duel choices, additive: `DUEL` kind `pick`, `act.x`; 2.5 since the duel pause, additive: `DUEL` kinds `pz` and `rs`, the optional `inv.pz`; 2.4 since the creature library collection, additive: `CREQ` and `CLIB`; 2.3 since the companion duels, additive: the `DUEL` message; 2.2 since the challenges, additive: the optional `challenges` record section; 2.1 since AzeCoin and the guild boards, additive: the optional `boards` record section; 2.0 since the guild-only sync, GuildGames 1.0.0: every message on GUILD, WHISPER rejected, 1.x peers cannot sync; it carries every record section of 1.10. 1.10 since the Survivor Dash sections; 1.9 since the survivor `tower` section; 1.6 to 1.8 arena changes (see `Core/Base/Init.lua`); 1.5 since the item marks; 1.4 since the runner section; 1.3 since arena counter offers; 1.2 since the companion arena, 0.3.0; 1.1 since 0.2.0; 0.1.0 was protocol 1.0, schema 1). Source of truth in code: `Core/Base/Init.lua` (versions, prefix), `Core/Net/Sync.lua`
(messages), `Core/Data/Games.lua` (record, validation), `Core/Data/Store.lua` (schema). The transport, chunk header, compatibility
rules, guild gate and record-pull engine are LibGuildSync-1.0's (`Libs/LibGuildSync`, documented in the libguildsync repo).
Tests: `tests/test_games_sync.lua`, `tests/test_games.lua`, `tests/test_store_and_locale.lua`.

## 1. Transport
- Addon-message prefix `GGames` (dev build `GGamesDev`), channel `GUILD` only (protocol 2.0: the channel is built with
  LibGuildSync's `guildOnly`, nothing is whispered and an inbound `WHISPER` is rejected), guild members only. Until protocol
  1.x, pulls, answers and login replies went by whisper.
- Chunk header `<major>.<minor>|<id>|<idx>|<total>|<part>` (`2.0|...`). The payload carries `v = 2`. A peer with another
  major is dropped before anything is buffered, with one notice per session.
- The send budget (burst 5, 0.9 per second) is **shared** with every other addon that embeds LibGuildSync (ProfessionShare).

## 2. Messages
The names are kept from TalentShare 0.6.0 (protocol 2.3), where the games started. They now run on their own prefix and
protocol, so ProfessionShare and GuildGames never read each other's messages.
- `HELLO {grev?, login?}`: on GUILD. A `login` HELLO is answered by one coalesced GUILD HELLO, skipped when mine went out
  in the last 30 s. `grev` = my record's `rev`, left out while I have no record.
- `WANTG {names}`: "send me your record", on GUILD, repeated after 45 and 90 s, given up after 180 s and restarted by the
  owner's next HELLO a minute later. Only the receiver's own name is answered. (Until 1.x: whisper first, `via`.)
- `GAMES {games}`: the record, on GUILD, at most once per version per minute (every member behind reads the same answer).
  It is accepted only from its author (canonical name equal to the sender) and only when it
  is newer than the held one.
- Announce: a play sends a coalesced HELLO, at once when the last one is 30 s old, otherwise one when the 30 s are over.
  Every 15 minutes an anti-entropy HELLO goes out.

## 3. Record, validation, stored data
- **Record** (`Core/Data/Games.lua`), one per character, authored only by that character, replaced as a whole by a newer `rev`:
  `{ name, rev, total = {won, lost, wins, losses}, weeks = { ["YYYY-Www"] = {won, lost, wins, losses} } (<= 4 keys),
  recent = { {c = stake, r = "W"|"L", t = time} } (<= 20, newest first) }`. Amounts are in **base units**: 10 000 = 1 AzeCoin
  (`Games.COIN`; the old copper unit, so 1.0 records keep their value: 1 gold = 1 AzeCoin). Since 2.1 every new stake,
  price and reward is whole AzeCoin; bookkeeping only (no real gold is read or moved). Week keys are ISO 8601 weeks in UTC.
- **Slot machine section (optional) `slots = { total, weeks, recent }`:** same shape and limits as the coin section, but
  recent entries are `{c = stake, n = net, t}` with `n = -c` (a loss) or `c <= n <= c * 374` (a win; 5 paylines x 75 is the
  highest multiplier). Win totals may reach `wins * 1e9 * 374`. Every game has its own section and its own leaderboard;
  a client that does not know a section drops it (allow-list copy).
- **Survivor section (optional, protocol 1.9) `tower = { total, weeks, recent }`:** same shape as the slot section, with
  `n = -c` or `1 <= n <= c` (a won run pays 105% to 140% of the stake, endless up to 130%; a win nets at least 1c). A
  run's outcome depends on the player's item picks, so it cannot be decided up front: the stake is kept as
  `ui.survivorPending = { name, c, t, pct? }` while a run is open and booked at the next login if the run never ended: a
  loss, or for an endless run the percent it had reached (`pct`, 101..130; a mark from 0.13 carries `factor` 2..64 and
  is converted to the percent of the same minute; local only, never sent). A stake of 0 is free play: nothing pending,
  nothing stored. Peers on 1.8 or older drop the unknown `tower` field and keep the record.
- **Old survivor section (0.1.0 to 0.13) `survivor = { total, weeks, recent }`:** the runs from before 1.9, with `n = -c`
  or `c <= n <= c * 63` (endless used to double the payout every minute up to 64x). Kept and validated as history
  (game `legacySurvivor`): it still counts in the money pool, gets no new plays and has no leaderboard.
- **AzeCaught section (optional, protocol 1.1, feature 018) `caught = { c?, weeks }`:** my current companion and my
  weekly peaks. `c = { npc, n, lvl, cls, disp, h, hu, th, af, en, sl?, fs }`: NPC id (1..2^31-1), NPC name (client text,
  at most 48 bytes, UTF-8, no control characters), level 1..200, classification `normal|elite|rare|rareelite|worldboss`,
  display id (0 = unknown), hearts (-1e6..1e6), the four needs 0..100, asleep `true` or absent, fed streak.
  `weeks = { ["YYYY-Www"] = peak companion level }` (<= 4 keys, same key rules as above). Unlike the casino sections a bad
  `caught` section is **dropped alone** (the record stays). Protocol 1.0 peers drop the unknown key (allow-list copy), so
  the change is additive (minor 1.1). It is written by `Games.SetSection` with a new `rev` (at most every 30 s while the
  companion changes, at least every 5 min, at once after select/care/death) and announced like a play.
- **Arena section (optional, protocol 1.2, feature 020) `arena = { w, l, ch, an, bt }`:** my arena wins and losses
  (0..1e6) and my open entries, each table at most 20 entries keyed by the fight id `<challenger>#<time>` (a safe name,
  at most 80 bytes). `ch[id] = {to, at, wg, f, wd?}` (`wd`: stopped at, optional): my challenges only (the id names me, `at` equals the id's time, `to`
  is another safe name, wager 0..1000g in copper). `an[id] = {ok, at, f?}`: my answer to someone else's challenge
  (`f` required when `ok`). `bt[id] = {s = "a"|"b", c, o, at}`: my bet (10s..500g, odds 110..1000 hundredths).
  Fighter `f = {npc, n, cls, disp, ty, al, atk, def, spd, vit, ab}`: NPC id, name (<= 48 bytes), classification,
  display id, creature type 0..100, arena level 1..50, the four stats 1..1e6, ability (`rend|breath|burn|surge|smash|
  drain|focus|barrier|strike`). A bad `arena` section is dropped alone. Every client computes a fight from the two
  snapshots and the id (`Arena.Fight`, deterministic) and settles only its own pool; an answer counts only from the
  challenged player within 24 h of the challenge. Written by `Games.SetSection("arena")`; 1.1 peers drop it.
  Same version (`ver`, the writer's build): a fight is void (`version`, stakes back) when the two records' `ver` differ,
  checked only once the challenged player's answer or counter is visible (it arrives in the same record as their current
  `ver`; an older copy of their record must not void a waiting challenge). Accepting and betting compare the records'
  `ver` too (what every client voids by). Only my own choice to challenge (the dropdown, `Arena.Challenge`) takes the
  build the opponent announced in a HELLO this session first (`Arena.SameVersion`), then their record.
- **Arena counter offers (protocol 1.3, feature 032):** `co[id] = {wg, at, f}` in the challenged player's arena section:
  a counter offer (wager 0..1000g, the time, the counter's fighter) instead of an `an` answer; it counts when made within
  24 h of the challenge and before a stop. The challenger answers it in its own `ch[id]` with `ca` (accepted at) or
  `cd` (declined at), at most one, within 24 h of the counter. With `ca` the fight uses `co.f`, `co.wg` and
  `fightAt = ca + 5 min`. A 1.2 peer copies only `ch/an/bt` (it ignores `co`, `ca`, `cd` and keeps the section), so it
  sees the challenge as unanswered and cannot bet on a counter fight. Local only (never sent): `watched[id]`, the
  fights whose replay I watched; a fight's money is settled after that or 24 h after the fight time.
- **Runner section (optional, protocol 1.4, feature 035) `runner = { b, n, weeks, recent }`:** my best distance in
  meters (0..1e6), my run count (0..1e9), `weeks = { ["YYYY-Www"] = best meters }` (<= 4 keys, same key rules as above),
  `recent = { {d = meters, g = gold paid 0..50, t} }` (<= 10, newest first; since 2.1 runs pay nothing, `g = 0`). A bad section is dropped alone (the record
  stays); 1.3 peers drop the unknown key (allow-list copy). Written by `Games.SetSection("runner")` after every finished run.
  Local only until 2.0: `runner.day` and `runner.paid` (the old 50g daily cap; no longer used).
- **Survivor Dash sections (optional, protocol 1.10, feature 056):**
  - `lanes = { b, n, weeks, recent }`: same shape and limits as the runner section, except `recent[i].g` is the copper
    paid (0..500 000, the 50g daily cap) and there are no item marks. A bad section is dropped alone. Written by
    `Games.SetSection("lanes")` after every finished run (since 2.1 coins pay nothing, `g = 0`).
  - `dash = { total, weeks, recent }`: the staked runs, same shape and limits as `tower` (`n = -c` or `1 <= n <= c`; a
    reached target pays 110/125/150%). The stake is kept as `ui.dashPending = { name, c, t, ti }` (`ti` the target
    index; local only) while a run is open and booked as lost at the next login if the run never ended. Stake 0 is
    free play. The course comes from the server day alone (`LaneRunner.DailySeed`), so it is not sent.
  - Peers on 1.9 or older drop both unknown fields (allow-list copy) and keep the record.
- **Item marks (protocol 1.5, feature 036), all optional and additive:**
  - Arena fighter `f.bf`: the ids of the arena buffs (War Paint, Bark Skin, Swift Tonic) used for this fighter.
    - The list holds known `arenaBuff` items only, no repeats, at most 3; anything else is dropped from the list and the fighter stays.
    - The buffs are already part of `atk`/`vit`/`spd`, so a 1.4 peer that drops `bf` computes the same fight.
  - Runner section `bi = 1`: the best run used an item.
  - Runner recent entries and survivor play entries `it = 1`: the run used an item (Dash Shield, Head Start, Survivor Bomb).
  - Any other value of `bi` or `it` counts as unmarked. Peers on 1.4 or older drop these fields (allow-list copy).
- **Money pool (local only, never sent):** `balance = 20 AzeCoin + casino net (coin + slots + survivor + old survivor + dash) -
  pending survivor and dash stakes + ledger.earned - ledger.spent` (board rewards are ledger earnings, kind `board`;
  the old runner and Survivor Dash coin payouts, kinds `runner` and `lanes`, stay in old ledgers). Every casino play START (flip, spin, survivor run, staked dash run) is refused with
  `funds` when the stake is above the balance; settling a run never is. The coin flip, the slots and a staked dash run
  are refused with `run` while a survivor or dash stake is pending.
- **Daily win limit (protocol 1.9, per game since 2.1, local only, never sent):** each staked game (coin, slots,
  survivor, dash) raises the balance by at most `Wallet.DAILY_WIN_CAP[game]` (500 AzeCoin) net per server day (UTC);
  `caught.casinoDay = { d = day, n = { [game] = paid net } }` (an old number-shaped `n` resets that day once). The record keeps every
  play's real result; the part of a win above the limit left is a ledger entry of kind `cap` (spent), so the balance
  rises by what was paid only. Playing never stops at the limit, and stake 0 is free play in every house game.
- **Validation (whole record rejected on one bad entry):** safe name equal to the sender (canonical form); `rev` in
  `[0, now + 1 day]`; totals integers with `won, lost <= 2e13` copper, `wins, losses <= 1 000 000` and consistent
  (`wins <= won <= wins * 1e9`, same for losses); week keys `YYYY-Www` with year 2020..2100, week 1..53, not after the week
  of `now + 1 day`; `recent` a dense array of at most 20 flips with `c` in 1..1e9 (1c to 100 000g), `r` "W"/"L", `t` in `[0, now + 1 day]`.
  Results are self-reported (trust model): bounds and consistency are checked, truth is not.
- **Stored data (schema 2, `GuildGamesDB`):** `caught` (AzeCaught: `collection[npcId] = {n, lvl, cls, disp, seen, caught, st?, cnt?, last?, kills?, thr?, got?}`
  (<= 2000), `active` companion state, `activeSeconds`, `peaks`, `paidWeek`, `ledger = {earned, spent, entries}` (<= 60),
  `journal` (<= 400 log lines), `notify`, `verbose`, `items` (id -> count), `boosts` (id -> end time), `equipped` (the charm
  in the one slot, only while owned), `arenaBuffs` (id -> fights left, 1..3), `arena` = local arena state: per NPC `{xp, w, l, tr}`, the running
  training, my `ch`/`an`/`bt`, `settled`, `noticed`, `history` (<= 30; since 0.12.0 also `mi`/`ti` NPC ids and `mk`/`tk`
  nicknames of the first fighters)); schema 3 adds `roster[uid]`, each companion with an optional
  `info = { nick?, at?, map? }` (nickname, server time and uiMapID of the catch; the zone name is looked up from the map id
  when shown; companions from before 0.12.0 have no `at`/`map`); migration 1 -> 2 adds it empty; re-validated on every load and kept
  by `/gg clean`. `games[name]`, re-validated on every load,
  emptied by `/gg clean`, pruned with players who left the guild. A newer schema on disk is left untouched (read-only session).
- **Display:** names are escaped in `Core/View/Model.lua`. Dev-build simulated players (`/ggd game sim`) live outside the
  database and are never sent.


## Arena teams and the version gate (protocol 1.6, features 037/038)
- Every arena entry carries a team instead of a fighter: challenge `ch[id] = {to, at, wg, t, wd?, ca?, cd?}`, answer
  `an[id] = {ok, at, t?}`, counter `co[id] = {wg, at, t}`. `t` is exactly 3 fighter snapshots in fighting order (each
  validated like `f` before); a section with any entry of another size, or a one-against-one entry (`f`), is dropped.
- The arena section carries `ver`, the sender's addon version (plain string, at most 32 bytes). Challenge, Answer,
  Counter and AnswerCounter are refused (`"version"`) unless both players' `ver` match exactly; a fight whose two
  sections show different versions has the state `version`: never computed or settled, both stakes come back.
- The fight (`Arena.Fight(teamA, teamB, id)`): the first fighters duel as before; the round winner keeps its health,
  shield, damage over time, stun, focus, ability cadence and action gauge; the loser's next fighter enters fresh with a
  random head start from the same generator. Events gain `ia/ib` (current slots), `ma/mb` (their maximum health) and
  `k = "enter"`. A team of one fights exactly the old duel.
- Local only (never sent): the roster uids of my team per fight (`arena.uids[id]`), used to credit XP per companion.

## Own wagers and the pot (protocol 1.7, feature 041)
- Answer `an[id] = {ok, at, t?, wg?}`: `wg` is the accepting player's own wager (0..MAXIMUM_WAGER copper). An accept
  without `wg` (from 1.6) stakes the challenger's wager. New requests and accepts need at least `MINIMUM_WAGER` (1g).
- Bet `bt[id] = {s, c, at}`: no `o` any more. A bet that still has `o` (from 1.6, fixed odds) is validated as before and
  paid by its odds, outside the pot.
- The pot (`Arena.Pot(fight)`, computed on each client): side a = the challenger's wager plus every counted bet on a,
  side b the same for the challenged player. A bet counts when it is placed after the accept and before the fight time,
  is not from one of the two fighters, and comes from a bettor whose arena section shows the fighters' version.
  `Arena.Payout(pot, winner, name)` = own stake + floor(losing side total x own stake / winning side total); the losing
  side gets 0. Each player settles only themselves; a client that did not see a bet in time leaves it out (its own bet
  that did not count is refunded to the bettor).
- Counter offers can no longer be made: `co`, `ca` and `cd` are still read, so a 1.6 counter fight already accepted
  still fights and one still waiting expires and refunds.
- The caught section carries `rc`, the number of companions in the sender's roster (0..ROSTER_LIMIT), so the request
  dropdown can grey out members who can't field a team. Older sections without `rc` are not greyed for it.

## Companion nicknames (protocol 1.7, feature 042, additive)
- `caught.c.nk` and each arena team fighter's `nk`: the owner's nickname for that companion. 1..24 characters, at most
  96 bytes, UTF-8, no control characters, no `|`, no leading/trailing or double spaces (`AzeCaught.CleanNickname`). A bad
  `nk` is dropped alone; the companion or fighter stays. A peer without `nk` shows the species name `n`.
- Display only: `nk` is never part of the fight math, the fight id or any lookup. Companions are referred to by their
  roster `uid` (mine) or `npc` id (a peer's). The species shown on hover comes from my collection by `npc` id first,
  then from the `n` the peer sent.
- Not sent: where and when a companion was caught (`info.at`, `info.map`, below) stays on the owner's client.

## Fighter TLevel (protocol 1.8, additive)
- Each arena team fighter's optional `tl`: the companion's TLevel (NPC level + rarity bonus + hearts) when the team
  was sent, an integer within the weekly peak bounds. Display only (the card hover), never part of the fight math; a bad
  `tl` is dropped alone, and a peer without it shows no TLevel.
- The duel level ("DLvl" in every fight context, 1.6.0) is not sent: each client calculates it from the fighter's
  `atk`/`def`/`spd` (`Arena.DuelLevel`), so no field was added and `tl` stays display only.

## AzeCoin and guild boards (protocol 2.1, feature 071, additive)
- **Currency:** one integer, AzeCoin, shown without silver or copper (`Model.MoneyText`). Stored and sent amounts stay in
  base units (10 000 = 1 AzeCoin), so no record or saved field changed shape (schema stays 4). At login a balance with a
  part coin is cut to whole AzeCoin once (ledger kind `coins`); it waits while a stake is pending.
- **Record section `boards` (optional):** `boards = { [boardID] = { [periodKey] = best } }`. Board ids: `dash` (meters,
  1..1e6), `survivor` (seconds survived, 1..86400), `subway` (meters, 1..1e6), `coin` (win streak, 1..1e6), `lever`
  (multiplier, 1..375), `tlevel` (1..2e6). Period keys: `D<days since 1970>` (UTC day) and `YYYY-Www` (ISO week), not
  after the period of `now + 1 day`; at most 8 day keys and 3 week keys per board. A board with any bad entry is dropped
  alone; an unknown board id is skipped; a non-table section drops only the section. 2.0 peers drop the unknown field
  (allow-list copy) and keep the record. Written by `Games.SetSection("boards")` only when a best is raised.
- **Payout (local only):** each client pays itself. For every ended period (10 min after its end) of every board it holds
  a best in, it ranks the records it holds; places 1-3 earn daily 60/40/25 or weekly 300/200/120 AzeCoin (ledger kind
  `board`). Settled periods are kept in `caught.boards.paid["<board>:<periodKey>"] = day` (30 days), so a /reload never
  pays twice. Ties: higher value, then name. Two clients holding different records may rank differently (trust model as
  before: values are self-reported and only bounds-checked). `caught.boards.streak` is the running coin flip streak.
- **Arena matched stake:** an accept with its own wager `wg` makes both fighters stake `min(challenger wg, accept wg)`;
  the pot uses that on both sides. Whoever paid more gets the difference back on their own client once (settled key
  `x:<fightID>`, notice `refund` with `why = "matched"`). Both fighters already need the same version.

## Challenges (protocol 2.2, feature 078, additive)
- **Record section `challenges` (optional):** `challenges = { [weekKey] = { [taskID] = value, run = { id, s, f } } }`,
  `weekKey` an ISO week `YYYY-Www`, at most 3 weeks, none after the week of `now + 1 day`. `taskID` is a weekly pool id
  (`Core/Data/Challenges.lua`); `value` an integer 1..the entry's `maximum` (a goal task's count, which goes on past its
  target, a best-of task's best). `run` is my active run of that week: `id` an active pool id, `s` score 0..its maximum, `f` 1 when
  finished, 0 while running. An unknown week key, unknown id, bad value or bad run is skipped alone; a week with more
  than 16 ids is dropped; a non-table section drops only the section. 2.1 peers drop the unknown field and keep the
  record. Written by `Games.SetSection("challenges")` at most every 30 s while progress changes, at once on a
  completion, a run start and a run end.
- **Rotation:** pure: every client on the same pools picks the same 4 weekly tasks and 1 active challenge from the week
  key (position from 2026-W50, pools append-only, retired entries skipped). A client freezes the set the first time it
  sees a week (`caught.challenges.weeks`), so peers on different versions still rank every id they share.
- **Payout (local only):** goal tasks pay their reward when they reach the target (ledger kind `challenge`, note
  `<id> <weekKey>`); best-of tasks (60/40/25), goal tasks at or past their target (60/40/25 among the members at the
  target) and the run (150/100/60) are ranked like a weekly board 10 min after the week ended (note
  `<id> <weekKey> #<rank>`). Paid marks: `caught.challenges.paid["<id>:<weekKey>"] = day`, a goal's podium
  `"<id>+:<weekKey>"` (30 days). Solo only: nothing
  counts while in a party, raid, instance or follower group. Trust model as for the boards.
- **Announcements:** other members' completions are read from their synced records (no new message type), up to ~2 min
  late; the first sight of a member's record is a silent baseline.

## Companion duels (protocol 2.3, feature 091, additive)
- **Message `DUEL {to, id, k, ...}`** on GUILD. Every client but `to` (canonical name) drops it; so does every client
  that runs no duel with that `id` (except `inv`). 2.2 peers drop the unknown type. Sides: the inviter is `a`, the
  invited `b`; both build `Duel.New(teamOfInviter, teamOfInvited, id)` (the seed comes from `id`).
- `id` = `<inviter>#<server time>` (checked like the arena id, `Arena.ParseID`). An `inv` counts only from the inviter
  named in the id and only within 30 s of its time.
- Kinds (fields short and fixed; anything else is dropped):

  | `k` | fields | meaning |
  |---|---|---|
  | `inv` | `ver` (inviter's addon version, <= 32 bytes), `pz`? = 1 | invite; a different `ver` is declined with `version`; `pz` = 1: combat pauses this duel (2.5) |
  | `acc` | - | accepted, the team pick starts |
  | `dec` | `why` = `declined` \| `busy` \| `version` | declined (busy: a duel, a pick, a Survivor run or combat) |
  | `cnt` | `c` 0..6 | how many I have picked so far (never which) |
  | `team` | `f` = 1..6 fighter snapshots in order | my team, sent once; each entry passes `Arena.SanitizeFighter` (+ optional `mv`: exactly 4 distinct move ids its creature type `ty` may know, `DuelAbilities.ValidMoves`); one bad entry ends the duel as `desync` |
  | `pick` | `n` round, `h` checksum before the round, `c` 32 hex digits | I have chosen (2.6): `c` = the start of SHA-256 over `id:n:side:a:mv:sl:x`, never what |
  | `act` | `n`, `h` as in `pick`, `a` = `move` \| `switch` \| `item`, `mv` (the move or item id; `id` is the fight), `sl`? 1..6, `x` the random nonce in hex | what I chose; sent once the other side's `pick` is here, or at once when it has nothing to choose |
  | `rep` | `n`, `sl`, `h` | the free replacement after a faint |
  | `end` | `why` = `forfeit` \| `timeout` \| `left` \| `desync` \| `abort` \| `combat` | the end; `forfeit` is applied as the engine action, `timeout` in the fight loses it for the sender |
  | `pz` | `o`? 0 \| 1 | I am in combat: the duel pauses (2.5); `o` = 1 when I hold the receiver paused |
  | `rs` | `o`? 0 \| 1 | I am out of combat (2.5) |

- **Hidden choices (2.6):** both sides choose at the same time. An `act` that does not match its `pick`, or comes before
  mine, ends the duel as `desync`, so a modified client can neither read a choice early nor change its own. An
  opponent that never shows its choice runs into the timer below. `pick` and `act` also go out while the duel is paused.
- **Lockstep:** each client computes every round from the seed and the actions. `n` must equal my state's `round` and `h`
  my `Duel.Checksum`; a mismatch or an action the engine refuses ends the duel as `desync` on both (an `end desync` is
  sent). An exact repeat of an applied `pick`/`act`/`rep` is ignored; one for the next round waits for it.
- **Timers:** invite 30 s, pick 90 s, choice 60 s (one clock for both sides), replacement 30 s; each client enforces its own player's timer and
  sends `end timeout`. The other client waits the timer + 15 s, then voids the duel (`left`, no winner); so does a
  roster that shows the opponent offline. An unanswered invite expires on both sides without a message.
- **Pause (2.5):** the inviter's option decides for the whole duel (`inv.pz`; both clients follow it, never their own
  option). Without `pz`, entering combat ends the duel (`end combat`). With it, a client whose player enters combat in
  the pick or the fight pauses its side and sends `pz`; leaving combat sends `rs`. While any side is paused every timer
  keeps the seconds it had left (no `timeout`, no `left` from a timer), the local player's actions wait (a forfeit
  does not), and an action from the opponent's client is still applied (it was taken before the `pz` arrived). Lost
  messages: while paused, each client repeats its state every 10 s; a `pz`/`rs` whose `o` does not match the
  receiver's own state is answered at once with the receiver's state. 300 s paused in total end the duel on both
  clients without a winner (`combat`). Only the duel's other seat may send them (as every `DUEL`). Same-version peers
  only (`Arena.SameVersion`), so a 2.4 peer never meets them; it would drop the unknown kinds.
- **Crossed invites:** two members inviting each other at once keep the invite with the lower id (server time, then
  name); the other inviter drops its own invite and gets the prompt.
- Nothing is stored and nothing is paid: a duel changes no record, wallet or companion.
- Budget: two messages per choice; a 6-fighter `team` stays under 2 KB encoded (tests/test_duel_remote.lua).

## Duels with other guilds (own protocol 1.0, prefix `GGDuel`, feature 198)
A second LibGuildSync channel (open mode, MINOR 13), separate from `GGames`: no roster, HELLO or records. Nothing is
joined, sent or read until the player said yes. Dev build: prefix `GGDuelDev`, chat channel `GGDuelsDev`.
Players are named by `Utility.ExactName` ("First Surname", never completed from the roster).

| message | sent on | fields | meaning |
|---|---|---|---|
| `HI` | chat channel `GGDuels` | `ver`, `c` 0 \| 1 (has a companion) | I take duels; on joining and every 10 to 12 min |
| `ASK` | chat channel | `to` | do you take duels? answered with `HI`, at most once a minute |
| `BYE` | chat channel | - | I no longer do |
| `INVITE` | whisper | as `DUEL` `inv` plus `g` (guild name, <= 96 bytes) | invite; dropped after 20 s in the queue |
| `DUEL` | whisper | as in the guild, every other `k` | the duel |

- Without a working chat channel (`ECHO_WAIT` 60 s without my own `HI`, or not joined) `ASK` and `HI` go by whisper; a
  whispered `HI` counts only from a player I asked. A duel message on the chat channel is dropped.
- The hidden channel and whispers are counted apart (4000 and 300 messages a minute from all strangers together), so a
  full channel leaves room for invites; an answer to my own question always counts. `tests/test_outside_crowd.lua`
  simulates up to 5000 players.
- Not heard: guild members (they use GUILD), blocked, ignored and muted players. 40 messages a minute from one player
  mute them for 15 minutes, locally and in memory; my opponent has a limit of 120, above it the duel ends.
- Invites: 5 minutes of silence after a decline or an expiry, one window per 2 minutes over all strangers, one automatic
  refusal per player per 5 minutes.
- A creature's name `n` is replaced by the receiver's library name; `nk` is cleaned and can be hidden by an option.

## Creature library collection (protocol 2.4, feature 102, additive)
- **`CREQ {id, lib}`** on GUILD: the maintainer (`Model.IsBuildViewer`, a name hash; the sender name is the server's)
  asks for creature knowledge. `id` = its server time, `lib` = the asker's shipped data version. At most once a minute.
- **`CLIB {to, id, p, of, loc, e}`** on GUILD: one part `p` of `of` (at most 50) of an answer to request `id`. `e` = at
  most 60 creature entries (`{npc, lo, hi, cls, disp?, ty?, sex?, pw?, cb?, hl?, n? = {locale = name}, fam?}`), `loc` = the
  answering client's language. Every client but `to` drops it.
- `hl = 1` (1.6.0, additive): only a "??" level was seen, so `lo`/`hi` are a lower bound (the seeing character's level
  + 10). A real level always wins over a bound (`CreatureLibrary.MergeLevels`, the generator too); among bounds the
  highest counts. A 1.5.0 maintainer drops the field through its allow-list and keeps the bound as a level; a 1.5.0
  member sends no `hl`, so its levels count as real.
- A client answers only a request from the maintainer, not older than 120 s, at most once in 10 minutes, after a random
  0-20 s pause, and only when sharing is on (Options; default on; one chat line says it answered). It sends only what
  the shipped library lacks or knows less of (an npc, a wider level range, a look, type, sex, power type, class, a name
  in another language), from its learned part and every character's seen list; nothing new: one empty part. At most
  3000 entries.
- The maintainer's client keeps parts of its newest request only, each part once per member, every entry checked
  (`CreatureLibrary.Sanitize`: allow-listed fields, clamped numbers, names without `|` and at most 64 bytes) in
  `db.creatures.collected` (with `by` = how many members told it; at most 20000) and `db.creatures.last` (the newest
  request's summary: members, parts, counts). `tools/creature_library.lua` reads `collected` into the next shipped file;
  member names and counts never go into it.
- The dev build talks on its own prefix: only clients of the same build answer it. Collect from the live build.
