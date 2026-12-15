# Heart Medallion item

Status: draft | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A care item that gives the shown companion 1 heart (so +1 TLevel and, within the arena's +-10 cap, +1 % morale).

## How to use it
Shop > Care > Heart Medallion (200 AzeCoin). At most 2 can be bought per UTC day; the row says how many are left today.
Inventory > Care > Use gives the heart to the companion shown in the AZEcaught panel. It also works on a sleeping
companion. Medallions given as rewards (weekly task, feature 129) are not limited.

## How it works
- Catalog: `Items.CATALOG` entry `heartMedallion` (`kind = "heart"`, `hearts = 1`, `daily = 2`).
- Effect: `Items.EFFECTS.heart` -> `AzeCaught.GiveHearts(delta, reason, uid)` -> the same `changeHearts` as care and
  neglect (journal `caught.hearts` with `reason=heartMedallion`, `NotePeak` for TLevel and the board).
- Daily limit: `db.caught.bought = { day = Wallet.DayOf(now), counts = { [id] = n } }`, only today is kept;
  `Items.BoughtToday`, `Items.DailyLeft`, refusal `daily` in `Items.BuyRefusal`; sanitized in `Items.SanitizePersisted`.
- Refusals of a use (item kept): `none`, `readonly`, `maximum`.
- No message change: hearts were already in the published record.

## Limits and known issues
- The day is the UTC day (as for the casino caps), not the realm's local day.
- Buying hearts raises the TLevel board value (user decision: no restore-only rule).

## Localization
EN keys in `Core/Minigames/Items.lua` / `UI/ShopView.lua`, German in `Locales/deDE.lua`.
