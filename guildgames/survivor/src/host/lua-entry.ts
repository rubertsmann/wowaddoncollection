// The addon side of the Survivor rules: hands the rules table to the addon (the file's `local addonName, addon = ...`),
// with the pick menu description and the relation map (Survivor.View) both hosts draw from.
import { Survivor } from "../rules/rules";
import { ElementIcon, ItemIcon, MissingIcons } from "../view/icons";
import { BuildMenu, GROUP_COLORS, MENU_KEYS, MenuLayout, PATH_COLOR } from "../view/menus";
import { Canonical, Fnv, PARITY_STEPS, ParityLines } from "../view/parity";
import { Relations } from "../view/relations";

declare const addon: { Survivor: unknown };
(Survivor as unknown as { View: unknown }).View = { BuildMenu, MenuLayout, MENU_KEYS, ItemIcon, ElementIcon, MissingIcons, GROUP_COLORS,
    PATH_COLOR, Canonical, Fnv, PARITY_STEPS, ParityLines, Relations };
addon.Survivor = Survivor;
