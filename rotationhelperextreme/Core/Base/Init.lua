-- RotationHelperExtreme: shared namespace, version and build flag. Loaded first (see RotationHelperExtreme.toc).
local ADDON_NAME, addon = ...

-- the TOC version, for a client that cannot read it; equal to "## Version:" (tests/run.lua checks it)
local fallbackVersion = "0.1.0"

local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local function metadata(field) return getMetadata and getMetadata(ADDON_NAME, field) or nil end

addon.NAME = ADDON_NAME
addon.VERSION = metadata("Version") or fallbackVersion
-- the dev build (tools/pipeline/deploy.py -> AddOns\RotationHelperExtreme-Dev) has "## X-Build: dev" in its generated TOC and
-- keeps its own SavedVariables and slash command, so it runs next to the live addon
addon.IS_DEVELOPMENT_BUILD = metadata("X-Build") == "dev"
addon.DB_NAME = addon.IS_DEVELOPMENT_BUILD and "RotationHelperExtremeDevDB" or "RotationHelperExtremeDB"
addon.SLASH = addon.IS_DEVELOPMENT_BUILD and "shhd" or "shh"

function addon.Print(...)
    print("|cff33ff99" .. ADDON_NAME .. "|r:", ...)
end
