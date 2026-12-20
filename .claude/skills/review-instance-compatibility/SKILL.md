---
name: review-instance-compatibility
description: Review an addon of the wowaddons monorepo (ProfessionShare, GuildGames, LibGuildSync, RotationHelperExtreme, ...) or a change to it for dungeon, raid and combat compatibility, where the client hides information (secret values), refuses addon messages (AddOnMessageLockdown) and blocks protected actions. Use when asked to review or audit a change "for dungeons/raids/instances/combat", before releasing code that reads units, GUIDs, names, tooltips, loot, chat lines or auras, or sends addon messages, or when a Lua error mentions a "secret" value or "tainted" execution.
---

# Reviewing for dungeon / raid compatibility

Outside instances almost everything an addon reads is plain data, so offline tests and open-world play pass. Inside a
dungeon or raid, and in combat, the client **leaves information out or hides it**. Code that never expected that throws.
Because the addons run event handlers in `Log.Protected` / `RunProtected`, every such throw is a **Lua error popup for
the player** (`libguildsync/LibGuildSync/Log.lua` `WriteException` calls the error handler). This review finds those
paths before a player does.

Past bugs this skill comes from (read their `bug.md` for the full story): GuildGames B006 (`UnitCanAttack` secret),
B014 (secret `CHAT_MSG_SYSTEM` line, `text:match` raised), ProfessionShare B021 (secret creature name from a hidden
tooltip, `~= ""` raised), B022 (`AddOnMessageLockdown` logged as ERROR), B023 (secret `UnitGUID("target")` compared
in the loot reader). GuildGames feature 031 (catch refused in dungeons) is the model for "allowed when the client does
not answer".

## What the client does in instances and combat

1. **Secret values.** Some results come back as secrets. `type()` still says `"string"` / `"number"`, so
   `type(x) == "string"` is **not** a guard. With a secret, these raise an error:
   - comparing it: `==`, `~=`, `<`, `>` (also against `""` or `nil`-checks written as `x ~= ""`)
   - string methods and `string.*` on it: `:match`, `:find`, `:gsub`, `:sub`, `#x`
   - using it as a table key, storing it and comparing it later, saving it to SavedVariables, sending it in a message
     (treat these as forbidden. They fail later and far from the read, which is the hardest kind to trace.)
   Only `issecretvalue(x)` is safe, read through `rawget(_G, "issecretvalue")` because older clients don't have it.
   Seen secret so far: `UnitGUID(unit)` and `UnitName(unit)` for target/mouseover/npc/group units, lines and colours of
   unit tooltips, `CHAT_MSG_SYSTEM` text, `UnitCanAttack`, aura data in combat. **Assume any unit-, chat-, tooltip- or
   combat-derived value can be secret.** A value from the same API can be readable in one call and secret in the next
   (B023: the loot source GUID was readable, the target's GUID with the same text was not).
2. **Tainted execution sees more secrets.** Code that runs in a hook or post-call on Blizzard UI (tooltip
   `OnTooltipSetItem`/`TooltipDataProcessor`, chat `OnHyperlinkEnter`, `hooksecurefunc`) runs tainted by the addon
   ("execution tainted by 'ProfessionShare'") and gets secrets where a plain event handler would not (B021).
3. **Addon messages refused.** `C_ChatInfo.SendAddonMessage` returns `AddOnMessageLockdown` in instances and combat.
   LibGuildSync (MINOR 12+) waits it out (`Channel.Waiting` in `libguildsync/LibGuildSync/Channel.lua`): nothing is
   sent in combat in a dungeon or raid, a refused chunk waits and is tried again after 15 s, a newer HELLO replaces a
   waiting one, and a message older than its type's `maximumWaitSeconds` is dropped. The queue is in memory only. A
   refusal is expected there, not an ERROR (B022).
4. **Protected actions and restricted reads in combat.** `InCombatLockdown()`: no `Show`/`SetPoint`/`SetAttribute` on
   secure or protected frames, no `CastSpell`-like calls. Retail restricts `CheckInteractDistance` on hostile units in
   combat. These can error or return nil (feature 031 RF3).
5. **Information left out.** `IsInInstance`, `GetInstanceInfo`, `C_Map` position, unit names in group chat, loot
   source info can be nil, partial or secret inside. Map position (`C_Map.GetPlayerMapPosition`) is nil in most
   instances. Code must treat "no answer" as a normal case, not a bug.

## Review procedure

Work from the diff (`git diff`, or the files of a feature) or, for a full audit, from every client read of the addon.
Each addon has one file for client calls (`Core/Game/Api.lua`), plus event handlers and hooks elsewhere.

1. **List the sources.** Grep the scope for client reads that can be hidden:
   ```
   UnitGUID|UnitName|UnitFullName|UnitCanAttack|UnitIsFriend|UnitReaction|UnitAura|C_UnitAuras|GetLootSourceInfo|
   GetLootSlotInfo|GetLootSlotLink|IsInInstance|GetInstanceInfo|GetPlayerMapPosition|CheckInteractDistance|
   GetText\(\)|GetTextColor|TooltipDataProcessor|OnTooltipSet|hooksecurefunc|HookScript|CHAT_MSG_|COMBAT_LOG|
   CombatLogGetCurrentEventInfo|SendAddonMessage|SendChatMessage|InCombatLockdown
   ```
2. **Follow each value to its sinks.** For every read, follow the variable to every compare, string method, table key,
   store, save and send, including in other files it is returned to. A guard has to sit **between the read and the
   first sink**, normally inside `Api` so a secret never leaves it. The repo's guards:
   - GuildGames: `Api.NotSecret(value)` (`guildgames/Core/Game/Api.lua`), secrets become nil
   - ProfessionShare: local `readable(value)` (`Core/Game/Api.lua`, loot/npc reads), `scanTooltip` blanks secret
     lines
   - RotationHelperExtreme: protected `call` and `issecretvalue` before any comparison (its probe sorts results into
     ok / secret / none / error / missing)
   - LibGuildSync: `Channel.FilterSystemMessage` / `OnSystemMessage` leave secret chat lines alone
   A `type(x) == "string"` check alone is a finding. So is `x and x ~= ""` on a unit/tooltip value.
3. **Check what a hidden value turns into.** A secret or nil should degrade the feature (a drop without a name, a
   throw allowed, a line left out), never block it or drop the whole record, unless the spec says so. Check that the
   degraded value doesn't then fail a later check (a required field that is now nil, a lookup by a nil key).
4. **Check hooks and post-calls.** Every hook on Blizzard UI runs tainted (point 2 above). It needs the guards **and**
   a `pcall`/`Log.Protected` around it so one bad line doesn't break the Blizzard frame. Check it doesn't write to
   Blizzard frames (taint spreads).
5. **Check sends.** For every addon message type, decide whether it is still worth sending after a long fight: if not,
   give it a `maximumWaitSeconds` limit in the addon's channel options (ProfessionShare DROP/DROPA 900, GuildGames
   DUEL 300). Don't send addon messages around the library's queue. A refusal must not be logged at ERROR and must not show a
   message to the player. Periodic sends shouldn't pile up in the queue during a long instance.
6. **Check combat.** Frame changes on secure/protected frames wait for `PLAYER_REGEN_ENABLED`. Click handlers that call
   protected functions are refused in combat with a player-facing message, not an error.
7. **Check the error path.** Find out what the player sees if a guard is missed: a handler inside `Log.Protected` shows
   a popup, a bare handler breaks the event frame. High-traffic events in instances (`COMBAT_LOG_EVENT_UNFILTERED`,
   `UNIT_AURA`, `LOOT_OPENED`, `CHAT_MSG_*`) make a missed guard fire many times. Note the rate in the finding.

## Testing a finding offline

Plain Lua can't make a string comparison raise. These stubs prove a guard is there (see
`professionshare/tests/test_loot_secrets.lua`, `test_tooltip_secrets.lua`, `libguildsync/tests/test_channel.lua`):
- A **marker secret**: `local SECRET = "\0secret"` and `issecretvalue = function(v) return v == SECRET end`. Have the
  API return it and assert it never comes back out (`expected nil, got secret` fails the unguarded code).
- A **secret with real text** (when the value must equal another to reach the sink): have `issecretvalue` report true
  only for the value the stubbed API just returned (a flag set in the stub). Then assert that the sink's side effect
  (a `UnitName` call, a stored name) didn't happen.
- **Raising string methods** (B014): wrap `string.match`/`find`/`gsub` to raise when given the secret, then restore.
- Save and restore every global you stub, even when the test fails (`pcall` around the body).
Each test must FAIL on the unguarded code before the fix (bug-workflow rule).

## Reporting

- For each finding give `file:line` of the read, `file:line` of the sink, the instance condition (secret / lockdown /
  combat / nil), what the player sees, how often (which event), and the smallest guard.
- Rank: popup or broken event frame on a frequent event > popup on a rare action > wrong/missing data > log noise.
- A confirmed finding in released code becomes a bug (`bug-workflow`, severity S2 for a popup, S1 if it breaks the
  addon or loses data). A finding in an unreleased change is fixed in that change.
- Keep a value as "assumed secret" when no journal or test shows it. Don't claim an API is safe because no error has
  been seen yet. The journals only show the paths players happened to hit.
- What only the game can confirm goes into the bug's or feature's verification as an IN-GAME step: "loot / target /
  hover X in a dungeon, in combat, in a group; no popup; the journal (`/reload` first) shows no ERROR."
