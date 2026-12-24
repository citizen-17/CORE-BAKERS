-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local ADDON, ns = ...
local L = ns.L

ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version")
ns.PREFIX = "CoreBakers"
ns.PROTO = 1
ns.EPOCH = 1767225600 -- 2026-01-01 00:00 UTC
ns.ICON = 133968 -- Freshly Baked Bread

-- A completed quest or the item in bags or bank means the key. The position is the bit in the K section: only append.
-- hidden: not on Forever yet, the bit stays reserved.
ns.KEYS = {
    { short = "UBRS", name = L["Siegel des Aufstiegs (Obere Schwarzfelsspitze)"], quests = { 4743 } },
    { short = "Scholo", name = L["Skelettschlüssel (Scholomance)"], quests = { 5505, 5511 } },
    { short = "Ony", name = L["Drachenfeueramulett (Onyxias Hort)"], quests = { 6502, 6602 } },
    { short = "MC", quests = { 7848 }, hidden = true },
    { short = "BWL", quests = { 7761 }, hidden = true },
    { short = "Vord'anaar", name = L["Brosche der Wächterinnen (Vord'anaargefängnis)"], quests = { 96266 }, item = 277136 },
}
ns.KEY_LIST = {}
ns.KEY_QUEST = {}
for i, k in ipairs(ns.KEYS) do
    k.bit = i - 1
    if not k.hidden then
        ns.KEY_LIST[#ns.KEY_LIST + 1] = k
        for _, q in ipairs(k.quests) do ns.KEY_QUEST[q] = true end
    end
end
ns.TABARD_BIT = 20 -- K section: bit 20 = tabard state known, bit 21 = guild tabard shown

-- Recipe cooldowns in seconds by spell. The spells of a group share one, the last cast sets its length.
-- The position is the group in the C section: only append.
ns.COOLDOWNS = {
    { line = 171, spells = { -- transmutes, spell category 310
        [17187] = 169200, [1317279] = 169200, -- Arcanite, Legionite
        [17559] = 82800, [17560] = 82800, [17561] = 82800, [17562] = 82800, -- essences
        [17563] = 82800, [17564] = 82800, [17565] = 82800, [17566] = 82800,
        [22430] = 7200, [25146] = 600, -- Refined Scale of Onyxia, Elemental Fire
    } },
    { line = 197, spells = { [18560] = 342000 } }, -- Mooncloth
}
ns.CD_GROUP = {}
for i, e in ipairs(ns.COOLDOWNS) do
    for id in pairs(e.spells) do ns.CD_GROUP[id] = i end
end

-- Crafting professions and Lockpicking by skill line ID
ns.LOCKPICKING = 633
ns.PROF_NAME = {
    [164] = L["Schmiedekunst"], [165] = L["Lederverarbeitung"], [197] = L["Schneiderei"],
    [171] = L["Alchemie"], [202] = L["Ingenieurskunst"], [333] = L["Verzauberkunst"],
    [633] = L["Schlossknacken"],
}
ns.PROF_ORDER = { 164, 165, 197, 171, 202, 333, 633 }

function ns.ProfName(line)
    return ns.PROF_NAME[line] or string.format(L["Beruf %d"], line)
end

-- Lower-case words in guild notes -> profession
ns.NOTE_PROF = {
    alchi = 171, alchie = 171, alchemie = 171, alchemy = 171, alchemist = 171, alchimist = 171, alch = 171,
    bs = 164, schmied = 164, schmiedekunst = 164, blacksmith = 164, blacksmithing = 164,
    waffenschmied = 164, ["rüstungsschmied"] = 164,
    vz = 333, verzauberer = 333, verzauberkunst = 333, enchanter = 333, enchanting = 333,
    enchant = 333, ench = 333, enchi = 333,
    ingi = 202, inge = 202, ingenieur = 202, ingenieurskunst = 202, engi = 202, engineer = 202,
    engineering = 202,
    lw = 165, lederer = 165, lederverarbeitung = 165, lederverarbeiter = 165, leatherworking = 165,
    leatherworker = 165,
    schneider = 197, schneiderei = 197, tailor = 197, tailoring = 197,
}
