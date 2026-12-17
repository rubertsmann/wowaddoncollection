# Ability view without the spellbooks header

Status: final | Since version: 1.14.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The Abilities view no longer shows the "Your spellbooks (n)" text right of its Books and Items tabs. The number of
spellbooks you own shows when you hover the Books tab.

## How to use
- UI: `/gg` -> Abilities -> hover the Books tab.

## How it works
- Data (SavedVariables): no change.
- Messages: no change.
- Modules: `UI/AbilitiesView.lua` (layout rect and widget removed; the refresh sets the Books tab's `tooltip`; a tab
  shows its `tooltip` on hover).

## Localization
"Your spellbooks: {n}" (DE "Deine Zauberbücher: {n}") replaces "Your spellbooks ({n})".

## Limits and known issues
- none

## Changelog line
- Abilities view: the spellbook count moved from the text next to the tabs into the Books tab's tooltip.
