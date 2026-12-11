# 113 Sleeping bed trinket: documentation

## What it does
The **Sleeping Bed** (Shop > Trinkets, 700 AzeCoin, owned once) is the first **trinket**. Trinkets are worn in their
own Inventory slot, beside the charm slot (Put on / Take off, free, never used up). While the bed is worn, every active
companion whose energy turns critical goes to sleep for the normal hour by itself: chat says
"<name> lies down on the Sleeping Bed." and the Companion view plays the sleep burst when it shows that companion.

## Rules
- Free, no hearts, no care streak: putting a companion to sleep yourself in time still earns hearts.
- Never interrupts: a companion in a training, or while a companion duel runs, waits; it lies down at the first tick
  after. Read-only data: nothing.
- Once per critical stretch: a companion you wake stays awake until its energy was above critical once.
- Taking the bed off stops it at once; a companion already asleep sleeps on.

## How it works
- `Items`: kind `trinket` (field `trinket = "autoSleep"`), group `trinkets`; `Items.Worn()`, `Items.Wear(id)`,
  `Items.TrinketActive(trinket)`; slot in `db.caught.trinket`, checked by `Items.SanitizePersisted`, cleared by a reset
  with the wallet.
- `AzeCaught.AutoSleep(companion, busy)` runs in every companion's tick after the zones are updated; it shares the sleep
  start with the manual Sleep. `CompanionState.bedDone` marks a companion that slept (or was asleep) in its current
  critical stretch; it is cleared when the energy leaves critical and kept through a reload.
- `AzeCaught.Tick(elapsed, now, busy)`: the client passes `Duels.Busy()`; `TickResult.autoSlept` lists the companions
  put to sleep, `Catcher.OnTick` prints the chat line and calls `AzeCaughtPanel.AutoSlept`.
- Nothing is sent to the guild; no protocol or schema change (two optional fields).

## Limits
- `/ggd caught time` fast-forwards without the chat line (the companions still lie down).

## Verification
See [verify.md](verify.md).
