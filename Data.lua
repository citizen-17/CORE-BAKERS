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

-- Dungeon and raid entrances: map, x and y in 1/1000 of it, area IDs, those of raids negative.
-- The guild roster shows the name of the area.
-- Many coordinates are from QuestieDB (GPL-3.0).
ns.ENTRANCES = {
    { 1454, 530, 489, 2437 }, -- Ragefire Chasm
    { 1413, 460, 363, 718 }, -- Wailing Caverns
    { 1436, 425, 717, 1581 }, -- The Deadmines
    { 1421, 448, 678, 209 }, -- Shadowfang Keep
    { 1440, 145, 142, 719 }, -- Blackfathom Deeps
    { 1453, 524, 700, 717 }, -- The Stockade
    { 1426, 243, 398, 721 }, -- Gnomeregan
    { 1413, 427, 901, 491 }, -- Razorfen Kraul
    { 1420, 826, 338, 796 }, -- Scarlet Monastery
    { 1413, 490, 939, 722 }, -- Razorfen Downs
    { 1418, 442, 122, 1337 }, -- Uldaman
    { 1446, 387, 200, 1176 }, -- Zul'Farrak
    { 1443, 291, 625, 2100 }, -- Maraudon
    { 1435, 700, 529, 1477, 1417 }, -- Sunken Temple
    { 1427, 348, 853, 1584, 17803, 1583, 17804, -2717, -2677 }, -- Blackrock Depths and Spire, Molten Core, Blackwing Lair
    { 1444, 592, 451, 2557 }, -- Dire Maul
    { 1423, 265, 104, 2017 }, -- Stratholme
    { 1422, 697, 734, 2057 }, -- Scholomance
    { 1458, 723, 116, 16611 }, -- Ruins of Lordaeron
    { 1455, 276, 478, 16919 }, -- The Hall of Thanes
    { 1437, 479, 563, 16732 }, -- Excavation Site: Wetlands
    { 1416, 90, 598, 16544, 16560 }, -- City of Dalaran
    { 1434, 213, 279, 16550 }, -- The Drowned City
    { 2548, 375, 380, 16842 }, -- Krol'dok Stronghold
    { 1445, 754, 139, 16620 }, -- Alcaz Prison
    { 1447, 385, 330, 16554 }, -- Blackmaw Hold
    { 1449, 481, 60, 16667 }, -- The Shaper's Terrace
    { 1445, 523, 761, -2159 }, -- Onyxia's Lair
    { 1434, 540, 176, -1977 }, -- Zul'Gurub
    { 1451, 288, 926, -3429, -3428, -16076 }, -- Ruins and Temple of Ahn'Qiraj
    { 1423, 343, 195, -3456, -16394 }, -- Naxxramas
    { 2482, 689, 625, -16871 }, -- The Barrow Deeps
    { 2482, 898, 327, -16597 }, -- Hyjal Summit
}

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
