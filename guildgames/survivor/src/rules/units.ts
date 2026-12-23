// Friendly units the tower leaves in the arena (a volcano, a bolt of the ring, a knockout block): one list, one id
// counter, one reset. How each kind moves and what it hits is in rules.ts (moveUnits); every kind keeps its own hit
// list and a unit never makes a unit.
import type { Run, Unit } from "./types";

// Adds a unit (its id is set here) and returns it.
function Add(run: Run, unit: Unit): Unit {
    run.nextUnitID = (run.nextUnitID ?? 0) + 1;
    unit.id = run.nextUnitID;
    if (run.units === undefined) run.units = [];
    run.units[run.units.length] = unit;
    return unit;
}

// How many units of `kind` stand.
function Count(run: Run, kind: string): number {
    let count = 0;
    for (const unit of run.units ?? []) if (unit.kind === kind) count = count + 1;
    return count;
}

// Every unit goes: the tower rises again, or the run is over.
function Clear(run: Run): void {
    if (run.units !== undefined) run.units = [];
    if (run.beams !== undefined) run.beams = [];
}

export const Units = { Add, Count, Clear };
