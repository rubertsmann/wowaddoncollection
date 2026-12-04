# Opt-in data sharing and privacy settings

Status: verifying | Since version: 2.4.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
ProfessionShare sends none of a player's data to the guild until the player has chosen to share. The first time the
window opens, a question asks "Share my data" or "Only read". Sharing asks once more to confirm, because data guild
members already received cannot be deleted. "Only read" shows everything the guild shares but sends nothing of the
player's own, and orders, order chat and dibs are refused. While sharing, single kinds of data can be held back.

## How to use
- First window open (`/ps` or the minimap button): answer the question. It returns on each open until answered.
- `/ps options` -> Privacy: "Share my data with my guild" (turning it on asks for confirmation), then (only while
  sharing) reputation standings, dungeon keys and raid attunements, craft cooldowns, where I found recipes, recipe drops
  and answers, diagnostics for the addon developer. All are on by default.

## How it works
- `db.ui.privacy` (this account, local): `share` (nil = not asked) and the kind switches. `Core/Data/Privacy.lua`
  decides: `Shares(settings, kind)`; feedback is always allowed.
- `Sync` gets `shares(kind)`: a kind not shared has no "my record", so HELLO announces revision 0 (char) or nothing
  (optional kinds), and a WANT for me is not answered. WANTCAT is not answered without sharing (it would show which
  recipes I know). HELLO.wsp is left out without "diagnostics".
- `Communication` sends ORDER, OMSG, DROP and DROPA only while sharing; the UI refuses order, chat, mail-mark and dibs
  actions first (`UI.RequireSharing`, chat line).
- Every outgoing message passes `Sync.PrivacyFilter` in the send function: a message of a kind not shared is dropped
  there, even if it was scheduled before the switch changed. While orders are not shared, OPUSH keeps only orders the
  player takes no part in (`Orders.Involves`), so the client still relays the others' orders.
- While only reading, MailSender and MailReceiver do not record mails or pickups on orders, and the mail buttons refuse.
- Every change of a switch sends a HELLO soon, so peers see new revisions or none.
- Messages: unchanged (protocol 3.2). Schema: unchanged.

## Localization
All new UI texts in enUS (keys) and deDE.

## Limits and known issues
- No purge: records already sent stay on guild members' clients (and are shown there) until they are replaced or the
  member leaves the guild.
- Installs from before this version count as "not chosen": they stop sharing until the window is opened and the
  question answered.
- The HELLO order digests cover every held order, including the reader's own; they change only with what the guild
  already knows, since a reader's orders do not change locally.
- HELLO.ver (the build tag) is always sent.
- Dev tools: fake orders from the dev probe sit in the orders db and are relayed like the others' orders.
- One choice per account, not per character.

## Changelog line
- Opt-in sharing: a first-open question "share my data" / "only read", and a Privacy settings section with switches per
  kind of data.
