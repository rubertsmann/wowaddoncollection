local addonName, addon = ...

-- Inbound gate and incompatibility hints: LibGuildSync-1.0 Guard (LibGuildSync/Guard.lua). Trust model: guild members are
-- trusted, everyone else is not; only GUILD is accepted (the channel is built with guildOnly, Core/Net/Communication.lua).
---@class GuardModule
addon.Guard = LibStub("LibGuildSync-1.0").Guard
