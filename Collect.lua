-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local K = {}
ns.Collect = K

local abs, floor, max = math.abs, math.floor, math.max
local pending, sendTimer = {}, nil
local scanTimer
local profTimer
local checked = {}

local function Me()
    return ns.me and S.Char(ns.me)
end

local function Send()
    sendTimer = nil
    if ns.inInstance then return end -- see K.AfterInstance
    if ns.guild and ns.me and S.OwnInGuild(ns.me) then
        for sec in pairs(pending) do ns.Comm.Broadcast(ns.me, sec) end
    end
    wipe(pending)
end

local function SendLater()
    if sendTimer then return end
    sendTimer = true
    C_Timer.After(10, Send)
end

function K.Changed(sec, significant)
    local c = Me()
    if not c then return end
    S.Touch(c, sec)
    ns.OnData(ns.me, sec)
    if not significant then return end
    if sec == "P" then
        for _, p in pairs(c.prof) do p.sent = p.rank end
    end
    pending[sec] = true
    SendLater()
end

function K.AfterInstance()
    if next(pending) then SendLater() end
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
    end
end

local profList, rankOf, maxOf = {}, {}, {}

-- Crafting professions from the profession list, Lockpicking from the skill list
local function ReadSkills()
    local ok, a, b, d, e, f, g = pcall(GetProfessions)
    if not ok then return false end
    profList[1], profList[2], profList[3], profList[4], profList[5], profList[6] = a, b, d, e, f, g
    wipe(rankOf)
    wipe(maxOf)
    for i = 1, 6 do
        local index = C.Safe(profList[i])
        if index then
            local okI, _, _, rank, maxRank, _, _, line = pcall(GetProfessionInfo, index)
            line = C.Safe(line)
            if okI and type(line) == "number" and ns.PROF_NAME[line] then
                rankOf[line], maxOf[line] = C.Safe(rank) or 0, C.Safe(maxRank) or 0
            end
        end
    end
    local okS, info = pcall(C_SkillInfo.GetSkillLineInfoByID, ns.LOCKPICKING)
    info = okS and C.Safe(info) or nil
    local maxRank = type(info) == "table" and C.Safe(info.maxRank) or 0
    if maxRank > 0 then rankOf[ns.LOCKPICKING], maxOf[ns.LOCKPICKING] = C.Safe(info.rank) or 0, maxRank end
    return true
end

function K.ScanProfs()
    local c = Me()
    if not c or not ReadSkills() then return end
    local changed, significant = false, false
    for line, rank in pairs(rankOf) do
        local maxRank = maxOf[line]
        local p = c.prof[line]
        if not p then
            -- Lockpicking has no recipes, so its list counts as read
            p = { rank = 0, max = 0, r = {}, scanned = line == ns.LOCKPICKING or nil }
            c.prof[line] = p
            significant = true
        end
        if p.rank ~= rank or p.max ~= maxRank then
            -- Small gains and Lockpicking cap changes wait for the next hello
            if abs(rank - (p.sent or 0)) >= 25 or line ~= ns.LOCKPICKING and (rank == maxRank or p.max ~= maxRank) then
                significant = true
            end
            p.rank, p.max = rank, maxRank
            changed = true
        end
    end
    for line in pairs(c.prof) do
        if not rankOf[line] then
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
    local ok, r = pcall(fn)
    return ok and C.Safe(r) == true
end

-- c.cd[group] = ready time in seconds since ns.EPOCH, 0 = ready
local function SetReady(c, group, at)
    if not c.cd then c.cd = {} end
    local old, now = c.cd[group], S.Now()
    if old and (old <= now and at <= now or abs(old - at) <= 60) then return false end
    c.cd[group] = at
    return true
end

-- The longest time left among the known recipes counts for the group
local function ReadCooldowns(c, p, line, api)
    local changed = false
    for g, e in ipairs(ns.COOLDOWNS) do
        local longest
        if e.line == line then
            for id in pairs(e.spells) do
                if p.r[id] then
                    local ok, left = pcall(api.GetRecipeCooldown, id)
                    if ok and (left == nil or type(C.Safe(left)) == "number") then
                        longest = max(longest or 0, left or 0)
                    end
                end
            end
        end
        if longest and SetReady(c, g, longest > 0 and S.Now() + floor(longest + 0.5) or 0) then changed = true end
    end
    if changed then K.Changed("C", true) end
end

local function RecipeLines(id)
    local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoByRecipeID, id)
    if ok and type(info) == "table" then return C.Safe(info.professionID), C.Safe(info.parentProfessionID) end
end

local function Foreign(id, line)
    local a, b = RecipeLines(id)
    return type(a) == "number" and a > 0 and a ~= line and b ~= line
end

function K.ScanRecipes()
    local c, api = Me(), C_TradeSkillUI
    local scan = { why = "ok" }
    K.lastScan = scan
    if not c then scan.why = L["noch kein Charakter"] return end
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
    local okR, ids = pcall(api.GetFilteredRecipeIDs)
    if not okR or type(ids) ~= "table" then scan.why = L["keine Rezeptliste"] return end
    if #ids > 0 then ns.TradeListen(false) end
    local p = c.prof[line]
    local added, own, foreign = 0, false, false
    -- Only add: the window's filters hide recipes, and learned ones never go away
    for _, id in ipairs(ids) do
        id = C.Safe(id)
        if id and p.r[id] then
            own = true
        elseif type(id) == "number" and C.Safe(IsPlayerSpell(id)) == true then
            if Foreign(id, line) then
                foreign = true
            else
                p.r[id] = true
                added = added + 1
            end
        end
    end
    if foreign and not own and added == 0 then -- right after a switch, still the list of the last profession
        scan.why = L["Liste noch vom vorigen Beruf"]
        K.RecipesLater()
        return
    end
    local changed = added > 0 or not p.scanned
    p.scanned = true
    scan.total, scan.added = #ids, added
    if not checked[line] then -- up to 0.3.3 recipes could end up in another profession
        checked[line] = true
        for id in pairs(p.r) do
            if Foreign(id, line) then
                p.r[id] = nil
                changed = true
            end
        end
    end
    if changed then K.Changed("P", true) end
    if #ids > 0 then ReadCooldowns(c, p, line, api) end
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
    if ns.CD_GROUP[id] and not K.watching then K.WatchCasts() end
    local a, b = RecipeLines(id)
    local line = a and c.prof[a] and a or b and c.prof[b] and b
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

-- A cast starts the cooldown of its group
function K.Cast(id)
    id = C.Safe(id)
    local g = id and ns.CD_GROUP[id]
    local c = g and Me()
    if c and SetReady(c, g, S.Now() + ns.COOLDOWNS[g].spells[id]) then K.Changed("C", true) end
end

-- Only characters with a cooldown recipe watch their casts, in instances only while the window is open
function K.WatchCasts()
    local on = false
    if not ns.inInstance or K.windowOpen then
        for id in pairs(ns.CD_GROUP) do
            if C.Safe(IsPlayerSpell(id)) == true then
                on = true
                break
            end
        end
    end
    K.watching = on
    ns.CastListen(on)
end

local function HasKey(k)
    if k.item then
        local ok, n = pcall(C_Item.GetItemCount, k.item, true)
        if ok and (C.Safe(n) or 0) > 0 then return true end
    end
    for _, q in ipairs(k.quests) do
        local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, q)
        if ok and C.Safe(done) == true then return true end
    end
    return false
end

function K.ScanKeys()
    local c = Me()
    if not c then return end
    local mask = 0
    for _, k in ipairs(ns.KEY_LIST) do
        if HasKey(k) then mask = mask + 2 ^ k.bit end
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
    local okL, loc = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, TABARD_SLOT)
    local okT, t = false, nil
    if okL and loc then okT, t = pcall(C_Item.GetCurrentItemTransmogInfo, loc) end
    t = okT and C.Safe(t) or nil
    if type(t) == "table" then info.look = C.Safe(t.appearanceID) end
    if type(info.look) == "number" and info.look > 0 then
        local okH, hidden = pcall(C_TransmogCollection.IsAppearanceHiddenVisual, info.look)
        info.hidden = okH and C.Safe(hidden) == true
        local okS, src = pcall(C_TransmogCollection.GetSourceItemID, info.look)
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
    K.WatchCasts()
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
