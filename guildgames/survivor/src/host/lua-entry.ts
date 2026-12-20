// The addon side of the Survivor rules: hands the rules table to the addon (the file's `local addonName, addon = ...`).
import { Survivor } from "../rules/rules";

declare const addon: { Survivor: unknown };
addon.Survivor = Survivor;
