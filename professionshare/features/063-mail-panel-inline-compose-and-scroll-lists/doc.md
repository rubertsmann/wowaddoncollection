# Mail panel inline compose and scroll lists

Status: built, in-game check open | Since version: 1.10.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The mailbox order panel keeps one size. What it lists is picked in one dropdown, the mails scroll inside it, and
"Create mail" opens the compose view inside the panel over the list instead of a second window.

## How to use
- "Show: n/5" at the top: a checkbox menu (My requests, I claimed, I can craft, All orders, Sent).
- The list shows 7 mails at a time; mouse wheel or scroll bar for the rest.
- Create mail: the compose view covers the list. Mats and Crafted scroll in the upper area, Items to send has its own
  area below and is always shown. **Back** returns to the list.

## How it works
- Data (SavedVariables): unchanged (`db.ui.mailPanelFilter`, `mailPanelCollapsed`).
- Messages: no change.
- Modules: `UI/MailPanel.lua` (dropdown, `MailPanel.CreateScrollArea`, pooled rows), `UI/MailCompose.lua` (overlay
  child of the panel, frame level +30, mouse enabled, two scroll areas).

## Localization
"Back" added to deDE; "{n} more on the Mail tab." removed.

## Limits and known issues
- Clients without menu dropdowns get a button that switches between the default filter and everything.

## Changelog line
- Mailbox panel: filters in one dropdown, the list scrolls, Create mail opens inside the panel.
