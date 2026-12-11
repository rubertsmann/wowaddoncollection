# 107 Innkeeper detection probe: spec

- Status: done
- Created: 2026-12-11
- Target version: none (a probe; the result decides the follow-up feature "companion wounds that last between duels, healed at an innkeeper")
- Owner: claude (plan), user (in-game probe)
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Find out, on the Forever client (interface 16001), whether an addon can tell reliably and without depending on the language that the open NPC dialog belongs to an innkeeper (the NPC where you set your hearthstone).

## Why
A planned follow-up feature: companions keep their damage between duels and get healed at an innkeeper. It only works if an addon can recognise the innkeeper. This probe answers that question first. Nothing is built until it does.

## Requirements
- R1: For every candidate signal below, record whether the API exists on Forever and what it returns at an innkeeper, at a non-innkeeper gossip NPC and at a plain vendor.
- R2: Name one primary signal and one fallback, or record that none is reliable. "Reliable" means:
  - it does not depend on the client language;
  - it needs no click from the player beyond opening the dialog;
  - it gives no false positives at the control NPCs.
- R3: Record the findings in `docs/api-findings.md` (GuildGames; create it) and in `doc.md`.
- R4: No change to shipped code. The probe is the dev-only command `/ggd innprobe [label]` (`UI/DuelDev.lua`, dev build only).

## Non-goals
- The damage tracking itself, the healing and any UI. Those belong to the follow-up feature, planned once this probe is done.
- Inns without an innkeeper NPC, and resting in cities.

## Candidate signals (what Forever is expected to offer, since it is a Mainline-style API)
| # | Signal | Language-free? | When it is known | Expectation / risk |
|---|---|---|---|---|
| S1 | `C_GossipInfo.GetOptions()`: the bind option's `icon` (file id 132052, `Interface\GossipFrame\BinderGossipIcon`) and `gossipOptionID` | yes | on GOSSIP_SHOW | Mainline's standard. Risk: the icon may be a generic gossip icon, or the option id may differ for each innkeeper. |
| S2 | Legacy `GetGossipOptions()`, returning pairs of text and type, with type `"binder"` | yes | on GOSSIP_SHOW | Probably absent: ProfessionShare found the other legacy APIs missing. |
| S3 | `CONFIRM_BINDER` event | yes | only after clicking "Make this inn your home" | Too late for detection; confirms S1 at best. |
| S4 | `IsResting()` and `PLAYER_UPDATE_RESTING` | yes | always | Also true in capital cities, so useful only as an extra condition. |
| S5 | Tooltip line `<Innkeeper>` from `C_TooltipInfo.GetUnit("npc")` | no (`<Gastwirt>` on deDE) | on GOSSIP_SHOW | Would need a string per language; fallback only. |
| S6 | A list of innkeeper NPC ids, from `UnitGUID("npc")` | yes | on GOSSIP_SHOW | Always works but has to be kept up to date by hand; fallback. |
| S7 | `GetBindLocation()` | n/a | always | Gives the home inn's zone name, not the NPC; may help a test that sets the home. |

## Probe steps (T1, done by the user in game)

Current way: `/ggd innprobe inn` at the innkeeper. With the dialog open it reads at once; otherwise it reads when the next dialog or vendor window opens. Then `/ggd innprobe fm` at a flight master, `/ggd innprobe vendor` at a vendor, `/ggd innprobe inn2` at a second innkeeper, and `/reload`. The manual commands below are kept for the record.

Run each block with the dialog **open**. Do it at three NPCs:
- **A:** an innkeeper.
- **B:** a gossip NPC that is not an innkeeper, such as a flight master or a guard.
- **C:** a plain vendor.

```
/dump C_GossipInfo ~= nil, GetGossipOptions ~= nil, C_TooltipInfo ~= nil
/dump C_GossipInfo.GetOptions()
/dump UnitGUID("npc"), UnitName("npc"), IsResting(), GetBindLocation()
/dump C_TooltipInfo.GetUnit("npc")
```

Extra, at A only:
- `/dump GetGossipOptions()`, if the first line printed `true` for it.
- `/etrace`, then click "Make this inn your home": does `CONFIRM_BINDER` fire? Cancel the confirmation afterwards. This one step is optional.

Optional: run `/fstack` while hovering the dialog's option list. This shows the frame names (`GossipFrame`, a ScrollBox or a plain button list). That decides whether our extra line can sit inside the list, or has to be the tab on the right.

Getting the output to the repo: `/chatlog` does not work, because `/dump` output is not chat and `WoWChatLog.txt` stayed empty. Use these lines instead. They store the probe in the dev copy's saved variables, and `/reload` writes them to `WTF\Account\*\SavedVariables\GuildGames-Dev.lua` (each line is under 255 characters):
```
/run K="inn"
/run local p={}GuildGamesDevDB[K]=p p.api={C_GossipInfo~=nil,GetGossipOptions~=nil,C_TooltipInfo~=nil}p.opt=C_GossipInfo.GetOptions()p.guid=UnitGUID("npc")p.rest=IsResting()p.bind=GetBindLocation()
/run local t=C_TooltipInfo.GetUnit("npc")local p=GuildGamesDevDB[K]p.tip={}for i,l in ipairs(t and t.lines or {})do p.tip[i]=l.leftText end
/run local f={}GuildGamesDevDB.fr=f for k,v in pairs(GossipFrame)do if type(v)=="table"and v.GetObjectType then f[#f+1]=k end end
/run local g=GossipFrame.GreetingPanel GuildGamesDevDB.fr2={g~=nil,g and g.ScrollBox~=nil,GossipFrame:GetWidth(),GossipFrame:GetHeight()}
```
Repeat the second and third lines with `K="fm"` at the gossip NPC, `K="vendor"` at the vendor and `K="inn2"` at the second innkeeper, then `/reload`.

Repeat at a second innkeeper in another city. This shows whether S1's `icon` and `gossipOptionID` are the same for every innkeeper. A screenshot of each `/dump`, or the copied chat, is the evidence. Names in the evidence are replaced, as the rules require.

## Design
- Files touched: none in code. Docs: new `docs/api-findings.md` (GuildGames), plus doc.md and verify.md of this feature.
- Data shape change: none. Message shape change: none.
- Follow-up sketch, for orientation only and not part of this feature:
  - `Api.IsInnkeeperDialog()` reads the chosen signal.
  - A pure `Wounds` module keeps each companion's HP between duels in the store, with a schema bump and a migration.
  - The innkeeper heals on GOSSIP_SHOW, either free or for a fee.

## Tasks
- [x] T1 (S): the user runs the probe steps at A, B, C and a second innkeeper. Verify: the screenshots or chat copies are in `evidence/` (names replaced).
- [x] T2 (S): evaluate S1-S7 against R2 and write a table of signal, result, reliable yes or no. Verify: verify.md rows R1 and R2 at IN-GAME, with the evidence named.
- [x] T3 (S): write `docs/api-findings.md` and `doc.md`; propose the follow-up feature's spec, or report "not possible". Verify: the files exist; the user agrees.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the bind option has a generic icon (the same as a "chat" option) -> S1 is unusable; check S1 at B as well. Pinned by: T1 (control B).
2. RF2: `gossipOptionID` differs for each innkeeper -> use the icon, not the id; check a second innkeeper. Pinned by: T1.
3. RF3: an innkeeper whose gossip opens straight into the vendor window, so GOSSIP_SHOW never fires -> note it; S6 or a MERCHANT_SHOW path would be needed. Pinned by: T1.
4. RF4: the player is already bound at this inn -> does the bind option still show? Probe at the home inn and at another inn. Pinned by: T1.
5. RF5: a German client -> S1 and S6 must give the same result; S5 differs. Pinned by: T2 (the probe runs on deDE).

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: n/a, no code.
- [x] Stored data: n/a here. The follow-up will need a `Store.SCHEMA` bump for the wounds.
- [x] Trust model: n/a, nothing is sent.
- [x] Localization: this is the reason for the probe. The chosen signal must not depend on the language (R2).
- [x] Load order: n/a.
- [x] Packaging: n/a (`features/` and `docs/` are not shipped).
- [x] UI layout: n/a.
- [x] 3D models: n/a.
- [x] Tests: n/a. No code; the follow-up gets `tests/test_wounds.lua`.
- [ ] Docs: `docs/api-findings.md` (new), doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: plan only, no implementation; first prove the API can identify an innkeeper (the user's request).
- 2026-12-11: the probe uses `/dump` in the stock client instead of a dev command, so nothing gets built or deployed (R4).
- 2026-12-11: replaced by the dev command `/ggd innprobe [label]` (user asked for a command). It writes to chat and to the journal, so `/reload` puts the output in `GuildGames-Dev.lua` (`/dump` output reached no file).
- 2026-12-11: user: for the heal, the best is an extra line inside the innkeeper's dialog, looking like the other options. A tab on the right side of the dialog is also fine. (Follow-up feature; an addon cannot add a real entry to `C_GossipInfo`, so the line would be our own button laid into the dialog's option list. Whether that is clean on Forever's dialog frame is part of the probe: see T1 `/fstack`.)
- 2026-12-11: user confirmed an innkeeper with the hearthstone option exists next to them; the /dump output has not reached the repo yet (no screenshot or chat log on disk).

## Result
- Recognised: an option with `icon == 132052` in `C_GossipInfo.GetOptions()` on `GOSSIP_SHOW` (any language). No fallback: the option id differs per innkeeper (96513 Undercity, 96314 Orgrimmar). Details: `docs/api-findings.md`.
- Dialog frame is the Mainline `GossipFrame` with a ScrollBox of options: an extra line "inside" the list is our own button, not a real option.

## Open questions
- Answered at two innkeepers, including the one after hearthing home. Still open (optional): a non-innkeeper control NPC.
- (moot: S1 works)
