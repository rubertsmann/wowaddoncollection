# 089 Lockboxes: unlock and send back

Replaces the rogue's half of [084](../084-lockbox-sending-to-rogues/doc.md). Sending, rogue choice, auto-take, the
timeout option and the job list are unchanged.

## What it does
A guild mate mails lockboxes to a rogue. The rogue unlocks them and mails them back; the sender opens them. The rogue
no longer opens boxes or takes the loot out, and the addon reads no loot or gold.

## How to use it (the rogue)
1. Open a mailbox. Lockbox mails sent to you go into your bags by themselves (084).
2. Lockboxes tab > **Unlocking**: every lockbox mail sent to you with its boxes; grey = still locked.
3. Each mail row has one button that walks that mail:
   - **Unlock (n)**: Pick Lock on the mail's next locked box (one click per box, not in combat). Picking a box by hand
     counts too (for the mail taken first).
   - **Create mail**: once all are unlocked, fills the mail back to the sender with them. At the mailbox this happens by
     itself when the Send Mail form is empty, so the button usually goes straight to Send.
   - **Send**: sends it. The row then shows Returned.
4. **Return** gives up on a mail and sends all its boxes back, unlocked or not. A mail past the timeout reads "Timed out".

## How it works
- Unlock entry: the job's `lt` list gets `{ b = rogue, t, x = boxItemID }` per unlocked box, the same entry 2.6.0 used
  for an opened box minus `i` and `c`. No protocol or schema change; 2.6.0 peers show "Opening k/n".
- Detection (`Core/Game/BoxUnlocker.lua`): 0.8 s after every Pick Lock cast (`UNIT_SPELLCAST_SUCCEEDED`, spell 1804) and
  2 s after the mailbox opens, the unlocked lockboxes in the bags (`Api.BagLockboxes`, no "Locked" tooltip line) are
  compared with the boxes already logged on jobs whose boxes the rogue holds (taken, unlocking, unlocked, unopened);
  each extra one is logged on the job of the row whose button cast it (`BoxUnlocker.Expect`, 10 s), else on the job
  taken first that still has such a box locked (`BoxJobs:RecordUnlocked`).
- Row button: `BoxRows.RogueAction` picks the step (unlock / fill / send); `UI/LockboxPanel.lua` holds one secure button
  per row (a macro `/cast Pick Lock` + `/use bag slot` for Unlock; Create mail and Send run in PostClick), docked by
  `UI/SecureDock.lua` so the panel can still close in combat.
- States: sent -> taken -> unlocking k/n -> unlocked (return mail next) -> returned -> done; unopened (given up),
  cancelled.
- Return mail: `MailQueue:SyncBoxes` plans the job's boxes once all are unlocked (or given up); `MailQueue.Plan` attaches
  boxes marked `sealed` (still locked) last, so the unlocked ones go back.

## Limits and known issues
- The rogue's own unlocked boxes of a kind a job waits for count for that job (only up to what the job holds). They
  are the same item, so the sender gets equal boxes.
- While a filled return mail holds boxes (they left the bags), a box of another job of the same kind unlocked at that
  moment is logged at the next check after the mail went out.
- Jobs from 2.6.0 whose boxes were already opened: the return mail lists the boxes; those no longer in the bags are
  left out.
- The fill needs real bags: the emulator scene shows the panel, not the filled form.

## Localization
New and changed texts in `Locales/deDE.lua` ("entsperren"); removed keys dropped.

## Verification
See [verify.md](verify.md). Emulator scene: `evidence/sim-rogue-unlock.lua`, screenshot `evidence/sim-rogue-unlock.webp`.
