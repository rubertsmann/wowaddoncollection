// Number helpers whose result is the same in Lua and in JavaScript.

// Lua's `%`: the result has the sign of the divisor (JavaScript's `%` keeps the sign of the dividend). Lua 5.1
// computes `a % b` as exactly this expression, so the generated Lua plays as the hand-written one did.
export function mod(a: number, b: number): number {
    return a - Math.floor(a / b) * b;
}

// `value` limited to [lowest, highest]; NaN counts as `lowest` (as the addon's Utility.Clamp).
export function clamp(value: number, lowest: number, highest: number): number {
    if (value !== value || value < lowest) return lowest;
    if (value > highest) return highest;
    return value;
}
