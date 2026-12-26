// The element menu's first step: round element orbs that spiral out of the tower into one row, swing and glow when they
// land, lift on hover and only then show their name. Where they rest and how each is drawn at a moment, in arena units
// (top counting down); the title, Back and the text box are MenuLayout's.
export const ORB_SIZE = 40;
const GAP = 26, TOP = 84, LABEL_HEIGHT = 12;
const SPIN = 0.9, STAGGER = 0.12, TURNS = 1.5, LOOP = 34;   // seconds, seconds between orbs, turns, units the path swings out

export interface NamedRect { name: string; left: number; right: number; top: number; bottom: number }

export interface OrbPlaces { orbs: NamedRect[]; labels: NamedRect[] }

export interface OrbLook {
    x: number; y: number; size: number;
    rotation: number; alpha: number; glow: number;
    label: number;      // 0..1: how much of the name shows
    landed: boolean;
}

// Place `index` (from 1) of `count` orbs centred in a row, and the name line under it.
function place(index: number, count: number, width: number): { orb: NamedRect; label: NamedRect } {
    const total = count * ORB_SIZE + Math.max(0, count - 1) * GAP;
    const left = Math.floor((width - total) / 2) + (index - 1) * (ORB_SIZE + GAP);
    const middle = left + ORB_SIZE / 2, half = (ORB_SIZE + GAP) / 2 - 2;
    const labelTop = TOP + ORB_SIZE + 4;
    return {
        orb: { name: "orb" + index, left, right: left + ORB_SIZE, top: TOP, bottom: TOP + ORB_SIZE },
        label: { name: "label" + index, left: middle - half, right: middle + half, top: labelTop, bottom: labelTop + LABEL_HEIGHT },
    };
}

export function OrbLayout(this: void, count: number, width: number): OrbPlaces {
    const places: OrbPlaces = { orbs: [], labels: [] };
    for (let index = 1; index <= count; index++) {
        const at = place(index, count, width);
        places.orbs[index - 1] = at.orb;
        places.labels[index - 1] = at.label;
    }
    return places;
}

// Orb `index` (from 1) of `count`, `age` seconds after the menu opened, `hover` (0..1) lifted. It spirals out of the
// arena's centre, spinning and growing, each a little later than the one before; once landed it swings like a pendulum
// hanging above it (damped, then a slight sway) and glows once in its colour.
export function OrbPose(this: void, index: number, count: number, age: number, hover: number, width: number, height: number): OrbLook {
    const rest = place(index, count, width).orb;
    const restX = (rest.left + rest.right) / 2, restY = (rest.top + rest.bottom) / 2;
    const centreX = width / 2, centreY = height / 2;
    const since = age - (index - 1) * STAGGER;
    if (since <= 0) return { x: centreX, y: centreY, size: 0, rotation: 0, alpha: 0, glow: 0, label: 0, landed: false };
    const progress = Math.min(1, since / SPIN);
    const left = 1 - progress;
    const eased = 1 - left * left * left;
    const offsetX = restX - centreX, offsetY = restY - centreY;
    const radius = Math.sqrt(offsetX * offsetX + offsetY * offsetY);
    const angle = Math.atan2(offsetY, offsetX) - (1 - eased) * TURNS * 2 * Math.PI;
    const reach = radius * eased + LOOP * Math.sin(Math.PI * eased);
    let x = centreX + reach * Math.cos(angle), y = centreY + reach * Math.sin(angle);
    let rotation = -(1 - eased) * TURNS * 2 * Math.PI;
    let glow = 0.25 * eased;
    const landed = since >= SPIN;
    if (landed) {
        const swing = since - SPIN;
        const tilt = 0.35 * Math.exp(-2.6 * swing) * Math.sin(9 * swing) + 0.05 * Math.sin(1.7 * swing) * Math.min(1, swing);
        const arm = ORB_SIZE * 0.6;   // the pivot hangs this far above the orb's centre
        x = restX + arm * Math.sin(tilt);
        y = restY - arm * (1 - Math.cos(tilt));
        rotation = tilt;
        glow = 0.9 * Math.exp(-2.2 * swing) + 0.25 + 0.1 * Math.sin(2.2 * swing + index);
    }
    return { x, y: y - 6 * hover, size: ORB_SIZE * (0.15 + 0.85 * eased) * (1 + 0.12 * hover), rotation,
        alpha: Math.min(1, progress * 3), glow: Math.min(1, glow + 0.3 * hover), label: hover, landed };
}
