-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local K = {}
ns.Collect = K

local abs = math.abs
local pending, sendTimer = {}, nil
local scanTimer
local profTimer

local function Me()
    return ns.me and S.Char(ns.me)
end

local function Send()
    sendTimer = nil
    if ns.guild and ns.me and S.OwnInGuild(ns.me) then
        for sec in pairs(pending) do ns.Comm.Broadcast(ns.me, sec) end
    end
    wipe(pending)
end

function K.Changed(sec, significant)
    local c = Me()
    if not c then return end
    if sec == "P" then
        c.pr = S.Bump(c.pr)
        if significant then
            for _, p in pairs(c.prof) do p.sent = p.rank end
        end
    elseif sec == "K" then
        c.kr = S.Bump(c.kr)
    end
    ns.OnData(ns.me, sec)
    if significant then
        pending[sec] = true
        if not sendTimer then
            sendTimer = true
            C_Timer.After(10, Send)
        end
    end
end

function K.ScanMeta()
    local c = Me()
    if not c then return end
    local _, class = UnitClass("player")
    c.class = C.Safe(class)
    c.level = C.Safe(UnitLevel("player"))
    if c.guild ~= ns.guild then
        c.guild = ns.guild
        c.mj = nil -- fresh M revision, see S.RevOf
        return true
    end
end

local profList, present = {}, {}

function K.ScanProfs()
    local c = Me()
    if not c or not (GetProfessions and GetProfessionInfo) then return end
    local ok, a, b, d, e, f, g = pcall(GetProfessions)
    if not ok then return end
    profList[1], profList[2], profList[3], profList[4], profList[5], profList[6] = a, b, d, e, f, g
    wipe(present)
    local changed, significant = false, false
    for i = 1, 6 do
        local index = C.Safe(profList[i])
        if index then
            local okI, _, _, rank, maxRank, _, _, line = pcall(GetProfessionInfo, index)
            line, rank, maxRank = C.Safe(line), C.Safe(rank) or 0, C.Safe(maxRank) or 0
            if okI and type(line) == "number" and ns.PROF_NAME[line] then
                present[line] = true
                local p = c.prof[line]
                if not p then
                    p = { rank = 0, max = 0, r = {} }
                    c.prof[line] = p
                    significant = true
                end
                if p.rank ~= rank or p.max ~= maxRank then
                    -- Small skill gains are not broadcast; others fetch them after the next hello
                    if abs(rank - (p.sent or 0)) >= 25 or rank == maxRank or p.max ~= maxRank then significant = true end
                    p.rank, p.max = rank, maxRank
                    changed = true
                end
            end
        end
    end
    for line in pairs(c.prof) do
        if not present[line] then
            c.prof[line] = nil
            significant = true
        end
    end
    if changed or significant then K.Changed("P", significant) end
end

-- SKILL_LINES_CHANGED fires on every skill point
function K.ProfsLater()
    if profTimer then return end
    profTimer = true
    C_Timer.After(3, function()
        profTimer = nil
        K.ScanProfs()
    end)
end

local function Flag(fn)
    if type(fn) ~= "function" then return false end
    local ok, r = pcall(fn)
    return ok and C.Safe(r) == true
end

function K.ScanRecipes()
    local c, api = Me(), C_TradeSkillUI
    local scan = { why = "ok" }
    K.lastScan = scan
    if not c then scan.why = L["noch kein Charakter"] return end
    if not api or not api.GetBaseProfessionInfo then scan.why = L["keine Berufs-API"] return end
    if Flag(api.IsTradeSkillLinked) or Flag(api.IsTradeSkillGuild) or Flag(api.IsTradeSkillGuildMember) then
        scan.why = L["fremdes Berufsfenster"]
        return
    end
    if Flag(api.IsNPCCrafting) then scan.why = L["Herstellung beim NPC"] return end
    local ok, info = pcall(api.GetBaseProfessionInfo)
    if not ok or type(info) ~= "table" then scan.why = L["keine Berufsinfo"] return end
    local id1, id2 = C.Safe(info.professionID), C.Safe(info.parentProfessionID)
    if not (ns.PROF_NAME[id1 or 0] or ns.PROF_NAME[id2 or 0]) then
        scan.id, scan.parent = id1, id2
        scan.why = L["Sammel- oder Nebenberuf (wird nicht erfasst)"]
        return
    end
    local line = (id1 and c.prof[id1] and id1) or (id2 and c.prof[id2] and id2)
    if not line then
        K.ScanProfs()
        line = (id1 and c.prof[id1] and id1) or (id2 and c.prof[id2] and id2)
    end
    scan.id, scan.parent, scan.line = id1, id2, line
    if not line then scan.why = L["Beruf passt zu keinem eigenen"] return end
    local ids
    for _, fname in ipairs({ "GetFilteredRecipeIDs", "GetAllRecipeIDs" }) do
        local fn = api[fname]
        if not ids and type(fn) == "function" then
            local okR, r = pcall(fn)
            if okR and type(r) == "table" then ids = r end
        end
    end
    if not ids then scan.why = L["keine Rezeptliste"] return end
    if #ids > 0 and ns.TradeListen then ns.TradeListen(false) end
    local p = c.prof[line]
    local added = 0
    -- Only add: the window's filters hide recipes, and learned ones never go away
    for _, id in ipairs(ids) do
        id = C.Safe(id)
        if type(id) == "number" and not p.r[id] and C.Safe(IsPlayerSpell(id)) == true then
            p.r[id] = true
            added = added + 1
        end
    end
    local first = not p.scanned
    p.scanned = true
    scan.total, scan.added = #ids, added
    if added > 0 or first then K.Changed("P", true) end
end

function K.RecipesLater()
    if scanTimer then return end
    scanTimer = true
    C_Timer.After(1.5, function()
        scanTimer = nil
        if K.windowOpen then K.ScanRecipes() end
    end)
end

function K.RecipeLearned(id)
    local c = Me()
    id = C.Safe(id)
    if not c or type(id) ~= "number" then return end
    local api, line = C_TradeSkillUI, nil
    if api and api.GetProfessionInfoByRecipeID then
        local ok, info = pcall(api.GetProfessionInfoByRecipeID, id)
        if ok and type(info) == "table" then
            local a, b = C.Safe(info.professionID), C.Safe(info.parentProfessionID)
            if a and c.prof[a] then line = a elseif b and c.prof[b] then line = b end
        end
    end
    if not line then
        if K.windowOpen then K.RecipesLater() end
        return
    end
    local p = c.prof[line]
    if not p.r[id] then
        p.r[id] = true
        K.Changed("P", true)
    end
end

function K.ScanKeys()
    local c = Me()
    local check = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if not c or not check then return end
    local mask = 0
    for _, k in ipairs(ns.KEY_LIST) do
        for _, q in ipairs(k.quests) do
            local ok, done = pcall(check, q)
            if ok and C.Safe(done) == true then
                mask = mask + 2 ^ k.bit
                break
            end
        end
    end
    if mask ~= c.keys or (c.kr or 0) == 0 then
        c.keys = mask
        K.Changed("K", true)
    end
end

local TABARD_SLOT = 19
local GUILD_TABARD = { [5976] = true, [282294] = true }
local tabardTimer

-- true: the guild tabard is shown; false: none, hidden or another look
function K.ReadTabard()
    local info = {}
    K.tabardInfo = info
    local ok, id = pcall(GetInventoryItemID, "player", TABARD_SLOT)
    info.id = ok and C.Safe(id) or nil
    if not GUILD_TABARD[info.id or 0] then
        info.worn = false
        return false
    end
    local create = ItemLocation and ItemLocation.CreateFromEquipmentSlot
    local current = C_Item and C_Item.GetCurrentItemTransmogInfo
    if create and current then
        local okL, loc = pcall(create, ItemLocation, TABARD_SLOT)
        local okT, t = false, nil
        if okL and loc then okT, t = pcall(current, loc) end
        t = okT and C.Safe(t) or nil
        if type(t) == "table" then info.look = C.Safe(t.appearanceID) end
    end
    local tc = C_TransmogCollection
    if tc and type(info.look) == "number" and info.look > 0 then
        local okH, hidden = pcall(tc.IsAppearanceHiddenVisual, info.look)
        info.hidden = okH and C.Safe(hidden) == true
        local okS, src = pcall(tc.GetSourceItemID, info.look)
        src = okS and C.Safe(src) or nil
        if type(src) == "number" and src > 0 then info.src = src end
    end
    info.worn = not info.hidden and (not info.src or GUILD_TABARD[info.src] == true)
    return info.worn
end

function K.ScanTabard()
    local c = Me()
    if not c or ns.inInstance then return end
    local worn = K.ReadTabard()
    if c.tabard ~= worn then
        c.tabard = worn
        K.Changed("K", true)
    end
end

-- Equipment and transmog events come in bursts
function K.TabardLater()
    if tabardTimer then return end
    tabardTimer = true
    C_Timer.After(1, function()
        tabardTimer = nil
        K.ScanTabard()
    end)
end

function K.EquipChanged(slot)
    if C.Safe(slot) == TABARD_SLOT then K.TabardLater() end
end

function K.ScanAll()
    if not Me() then return end
    K.ScanMeta()
    K.ScanProfs()
    K.ScanKeys()
    K.ScanTabard()
end

function K.SetMain(key)
    if not ns.guild then return end
    S.db.main[ns.guild] = key
    S.BumpMain()
    ns.OnData(ns.me, "M")
    for _, k in ipairs(S.PublishedKeys()) do ns.Comm.Broadcast(k, "M") end
end

function K.ShareAltsChanged()
    S.BumpMain()
    ns.OnData(ns.me, "M")
    if not ns.guild then return end
    -- All own chars, so turning it off also unlinks them
    for _, k in ipairs(S.OwnKeys()) do ns.Comm.Broadcast(k, "M") end
    if S.opt.shareAlts then ns.Comm.Hello() end
end
