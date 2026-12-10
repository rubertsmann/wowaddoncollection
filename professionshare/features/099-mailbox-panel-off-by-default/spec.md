# 099 Lockboxes at the mailbox off by default (order mails separate): spec

- Status: verifying
- Created: 2026-12-10
- Target version: 2.8.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
At the mailbox, the order mails and the lockboxes are two separate options: the order mails stay on by default, the
lockbox view (Sending, Unlocking) is off by default and can be switched back on in Options > Mailbox.

## Requirements
- R1: Two options in Options > Mailbox: "Show the order mails at the mailbox" (`db.ui.mailOrders`, false = off, nil =
  on) and "Show the lockboxes at the mailbox" (`db.ui.mailBoxes`, true = on, nil = off).
- R2: Defaults: order mails on, lockboxes off, for fresh installs and existing players (no migration).
- R3: Lockboxes off: no Lockboxes view and no side tabs at the mailbox; the order mails panel shows as before.
  Order mails off: that panel is not built.
- R4: Lockboxes off: the return mail of unlocked lockboxes is not filled into the Send Mail form by itself.
- R6: Every other lockbox option is off by default too: auto-take (`db.ui.boxAutoTake`, true = on), the counts on the
  tabs (`db.ui.boxNotify`, true = on), the timeout (`db.ui.boxTimeoutMode`, nil = "off"; "recommend"/"auto" stored).
- R7: All lockbox options sit in their own Options section "Lockbox mail" (Kassetten-Post); Mailbox keeps the order
  mails options.
- R5: Side tabs only when both are on; with one on, that view shows without tabs. Toggling applies at once.

## Non-goals
- Unlock logging after Pick Lock keeps running (it only records what the rogue did).
- The Mail tab of the main window and `/ps boxes` stay.

## Design
- `Core/View/Model.lua`: `Model.MailViewOn(ui, view)`, `Model.SetMailViewOn(ui, view, isOn)` (pure).
- `UI/MailPanel.lua`: Refresh treats order mails off like a closed mailbox. `UI/LockboxPanel.lua`: same for lockboxes.
- `UI/MailTabs.lua`: `View()` falls back to the only view switched on; tabs hidden unless both are on.
- `Core/Game/BoxUnlocker.lua`: FillReturnMail returns early with lockboxes off.
- `UI/Alerts.lua`: two checkboxes, first in the Mailbox section. `Locales/deDE.lua`: four strings.
- Data: optional `db.ui.mailOrders`, `db.ui.mailBoxes`. Messages: none.

## Tasks
- [x] T1 (S): Model helpers. Verify: test_mail_panel "order mails on and lockboxes off by default".
- [x] T2 (S): gates in MailPanel, LockboxPanel, MailTabs, FillReturnMail. Verify: test_load.
- [x] T3 (S): two checkboxes + German. Verify: in game.
- [x] T4 (S): README, CHANGELOG, docs/status.md, doc.md.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: garbage values -> defaults (orders on, boxes off). Pinned by: T1 test.
2. RF2: lockboxes off while a return mail is planned -> no form fill. Pinned by: test_load.
3. RF3: `db.ui.mailPanelView = "boxes"` stored from before, lockboxes now off -> order mails show. Pinned by: test_load.
4. RF4: toggling with the mailbox open hides/shows at once. Pinned by: in-game check.

## Cross-cutting checklist (answer every line; "n/a" is fine)
- [x] Protocol: unchanged, UI only.
- [x] Stored data: `Store.SCHEMA` unchanged; two optional `db.ui` keys, no migration on purpose (R2).
- [x] Trust model: n/a, no peer data.
- [x] Localization: through `Text`, German added.
- [x] Load order / packaging: n/a, no new file.
- [x] Tests: test_mail_panel.lua, test_load.lua.
- [x] Docs: README, CHANGELOG (Unreleased), docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-10: off by default for everyone, existing players included (user: a rogue asked for it to be off by default; "fully deactivate it as default").
- 2026-12-10: "off" also stops the automatic return-mail fill, since it fills the Send Mail form for a panel the player does not see; lockbox auto-take keeps its own option (job tracking).

- 2026-12-10: DEVIATION after the first in-game try: one switch hid everything; the user: "trackable orders and trackable lockboxes are 2 different problems". Now two options; order mails on, lockboxes off by default.

- 2026-12-10: user: auto-take ("Kassetten-Post selbst herausnehmen") off by default too; then: every lockbox option off by default and grouped under "Lockbox Post". Notify counts and timeout ("never") also default off now; stored keys flipped so nil = off.

## Open questions
- none
