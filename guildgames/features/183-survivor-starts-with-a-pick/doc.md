# Survivor starts with a pick

Status: final | Since version: 1.16.0 (unreleased) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A Survivor run starts with an empty tower. The cards open right away ("Pick your first item") and the run waits for
your pick; at least one card is an attack, and that stays so until the tower owns an attack.

## How it works
- `Survivor.NewRun` opens `run.choices = Survivor.Offer(run)` with no items; `Survivor.Offer` swaps the last card for an
  attack when none was drawn and the tower owns none. Runs are local: no data or message change.

## Limits and known issues
- A passive picked first (no thorns, no revenge) cannot kill: the run then has no level-ups until the tower falls.

## Changelog line
- Survivor: no fire bolt to start with; the run opens with the cards, at least one an attack.
- Player line (ChangeLog.lua, at release): Survivor: pick your first item at the start, no default fire bolt.
