-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S = ns.C, ns.S
local G = {}
ns.G = G

local sort, wipe, max, floor = table.sort, wipe, math.max, math.floor
local GetSpellName = C_Spell.GetSpellName

local roster, order = {}, {}
local dirty, builtAt, stamp = true, 0, 0
local gen = 0 -- bumped by member, level, class and note changes, not by zone or online
local noteCache = {}
G.roster = roster
G.dataGen = 0

function G.MarkDirty() dirty = true end

-- Guild color = tabard background, read again every 10 s until there is an emblemFileID
local FALLBACK = { 0.2, 0.8, 0.2 }
local color, textColor, tabard, triedAt = nil, nil, nil, -100

local function RGB(c)
    if type(c) ~= "table" then return end
    local r, g, b
    if c.GetRGB then r, g, b = c:GetRGB() else r, g, b = c.r, c.g, c.b end
    r, g, b = C.Safe(r), C.Safe(g), C.Safe(b)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then return { r, g, b } end
end

local function ReadTabard()
    local t = C_GuildInfo.GetGuildTabardInfo("player")
    if type(t) ~= "table" then return end
    return RGB(t.backgroundColor), RGB(t.emblemColor), C.Safe(t.emblemStyle), C.Safe(t.emblemFileID)
end

local function LoadTabard()
    if color or GetTime() - triedAt < 10 then return end
    triedAt = GetTime()
    local ok, bg, emblem, style, file = pcall(ReadTabard)
    if not ok or not bg or not file then return end
    local top = math.max(bg[1], bg[2], bg[3])
    if top < 0.05 then
        color = FALLBACK
    else
        local f = top < 0.45 and 0.6 / top or 1
        color = { math.min(1, bg[1] * f), math.min(1, bg[2] * f), math.min(1, bg[3] * f) }
    end
    tabard = (emblem and type(style) == "number") and { bg = bg, emblem = emblem, style = style } or nil
end

function G.Color()
    LoadTabard()
    return color or FALLBACK
end

function G.Tabard()
    LoadTabard()
    return tabard
end

function G.TextColor()
    local c = G.Color()
    if textColor and textColor.base == c then return textColor end
    local top = math.max(c[1], c[2], c[3])
    local r, g, b = c[1] / top, c[2] / top, c[3] / top
    local lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    if lum < 0.55 then
        local k = (0.55 - lum) / (1 - lum)
        r, g, b = r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
    end
    textColor = { r, g, b, base = c,
        hex = string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)) }
    return textColor
end

function G.ResetColor()
    color, textColor, tabard, triedAt = nil, nil, nil, -100
end

function G.Request()
    if IsInGuild() then pcall(C_GuildInfo.GuildRoster) end
end

local fresh = {}

function G.Rebuild()
    dirty, builtAt = false, GetTime()
    stamp = stamp + 1
    local changed = false
    local wasComplete = G.complete
    local complete = false
    wipe(fresh)
    if IsInGuild() then
        local ok, total = pcall(GetNumGuildMembers)
        total = ok and C.Safe(total) or 0
        local okO, officer = pcall(C_GuildInfo.CanViewOfficerNote)
        officer = okO and C.Safe(officer) == true
        local myGuid = C.Safe(UnitGUID("player"))
        local found = 0
        for i = 1, (type(total) == "number" and total or 0) do
            local okI, name, rankName, _, level, _, zone, note, onote, online, _, class, _, _, _, _, _, guid =
                pcall(GetGuildRosterInfo, i)
            local key = okI and C.Key(C.Safe(name))
            if key then
                local m = roster[key]
                if not m then
                    m = {}
                    roster[key] = m
                    changed = true
                end
                if m.stamp ~= stamp then
                    m.stamp = stamp
                    fresh[#fresh + 1] = key
                    found = found + 1
                end
                level, class, note, rankName = C.Safe(level), C.Safe(class), C.Safe(note), C.Safe(rankName)
                onote = officer and C.Safe(onote) or nil
                if m.level ~= level or m.class ~= class or m.note ~= note or m.onote ~= onote or m.rankName ~= rankName then
                    changed = true
                end
                m.level, m.class, m.note, m.onote, m.rankName = level, class, note, onote, rankName
                m.name = C.Safe(name)
                m.zone = C.Safe(zone)
                m.online = C.Safe(online) == true
                guid = C.Safe(guid)
                m.guid = guid
                if guid and myGuid and guid == myGuid then G.selfKey = key end
            end
        end
        complete = found > 0 and found == total
        -- Empty read (battlegrounds): keep the last roster, read again later
        if found == 0 and next(roster) then
            dirty = true
            return
        end
    end
    G.complete = complete
    wipe(order)
    for i = 1, #fresh do order[i] = fresh[i] end
    local left
    for key, m in pairs(roster) do
        if m.stamp ~= stamp then
            roster[key] = nil
            changed = true
            if wasComplete and G.complete then
                left = left or {}
                left[#left + 1] = key
            end
        end
    end
    if changed then gen = gen + 1 end
    -- Gone between two complete rosters: left the guild (too many at once: broken roster, skip)
    if left and #left <= max(10, floor(#order / 10)) then S.Forget(left) end
end

function G.Snapshot()
    return roster, order
end

-- The roster updates often while the guild window is open: rebuild at most every 2 s
function G.Roster()
    local age = GetTime() - builtAt
    if (dirty and age > 2) or age > 120 then G.Rebuild() end
    return roster, order
end

-- Seconds until G.Roster reads the latest update
function G.Wait()
    return dirty and max(0, builtAt + 2.1 - GetTime()) or 0
end

function G.Online(key)
    local m = roster[key]
    return m ~= nil and m.online
end

local function ClassName(key)
    local m = roster[key]
    return C.ClassColor(m and m.class) .. key .. "|r"
end
G.ClassName = ClassName

function G.NoteInfo(m)
    if not m then return nil end
    local text = m.note or ""
    if m.onote and m.onote ~= "" then text = text .. " " .. m.onote end
    if text == "" then return nil end
    local info = noteCache[text]
    if info == nil then
        info = { words = {} }
        for w in C.Words(text) do
            info.words[#info.words + 1] = w
            local line = ns.NOTE_PROF[w]
            if line then
                info.profs = info.profs or {}
                info.profs[line] = true
            end
        end
        noteCache[text] = info
    end
    return info
end

local firstIdx, firstGen = {}, -1
local function FirstNames()
    if firstGen == gen then return firstIdx end
    firstGen = gen
    wipe(firstIdx)
    for key in pairs(roster) do
        local f = C.Lower(C.First(key))
        if firstIdx[f] == nil then firstIdx[f] = key else firstIdx[f] = false end
    end
    return firstIdx
end

-- A note word that is another member's unique first name names the main
function G.NoteMain(key)
    local info = G.NoteInfo(roster[key])
    if not info then return nil end
    local idx = FirstNames()
    local own = C.Lower(C.First(key))
    for _, w in ipairs(info.words) do
        if w ~= own and #w >= 3 and not ns.NOTE_PROF[w] then
            local target = idx[w]
            if target and target ~= key then return target end
        end
    end
end

local groups, groupOf, groupsKey = {}, {}, nil

local function ByLevel(a, b)
    local ma, mb = roster[a], roster[b]
    local la, lb = ma and ma.level or 0, mb and mb.level or 0
    if la ~= lb then return la > lb end
    return a < b
end

local function IsAltRank(m)
    local rn = m and m.rankName
    if type(rn) ~= "string" then return false end
    rn = C.Lower(rn)
    return rn:find("twink", 1, true) ~= nil or rn == "alt" or rn == "alts"
end

function G.Groups()
    G.Roster()
    local k = gen .. ":" .. G.dataGen .. ":" .. tostring(S.opt.notes)
    if groupsKey == k then return groups, groupOf end
    groupsKey = k
    wipe(groups)
    wipe(groupOf)
    local byId = {}
    for _, key in ipairs(order) do
        local acct, main = S.Acct(key)
        if acct then
            local id = "a" .. acct
            local g = byId[id]
            if not g then
                g = { keys = {}, addon = true }
                byId[id] = g
                groups[#groups + 1] = g
            end
            g.keys[#g.keys + 1] = key
            if main then g.want = main end
            groupOf[key] = g
        end
    end
    if S.opt.notes then
        for _, key in ipairs(order) do
            if not groupOf[key] then
                local mainKey = G.NoteMain(key)
                if mainKey then
                    local g = groupOf[mainKey]
                    if not g then
                        g = { keys = { mainKey }, want = mainKey }
                        groups[#groups + 1] = g
                        groupOf[mainKey] = g
                    end
                    g.keys[#g.keys + 1] = key
                    g.note = true
                    groupOf[key] = g
                end
            end
        end
    end
    for _, g in ipairs(groups) do
        sort(g.keys, ByLevel)
        local main = g.keys[1]
        for _, key in ipairs(g.keys) do
            if not IsAltRank(roster[key]) then
                main = key
                break
            end
        end
        if g.want then
            for _, key in ipairs(g.keys) do
                if key == g.want then main = key break end
            end
        end
        g.main = main
        for i, key in ipairs(g.keys) do
            if key == main and i > 1 then
                table.remove(g.keys, i)
                table.insert(g.keys, 1, main)
                break
            end
        end
    end
    return groups, groupOf
end

function G.GroupOf(key)
    local _, of = G.Groups()
    local g = of[key]
    if g and #g.keys > 1 then return g end
end

local reach, reachKey = {}, nil

-- Member -> itself while online, else the character its player is on. Made once per roster update
function G.Reach()
    local list = G.Groups()
    local k = groupsKey .. ":" .. stamp
    if reachKey == k then return reach end
    reachKey = k
    wipe(reach)
    for _, key in ipairs(order) do
        if roster[key].online then reach[key] = key end
    end
    for _, g in ipairs(list) do
        local on
        for _, key in ipairs(g.keys) do on = on or reach[key] end
        for _, key in ipairs(g.keys) do reach[key] = reach[key] or on end
    end
    return reach
end

local idx, idxKey = { byLine = {}, known = 0 }, nil

function G.Crafters()
    G.Roster()
    local k = gen .. ":" .. G.dataGen .. ":" .. tostring(S.opt.notes)
    if idxKey == k then return idx end
    idxKey = k
    local byLine = {}
    local known = 0
    for _, key in ipairs(order) do
        local list = S.Profs(key)
        if list then
            known = known + 1
            for _, p in ipairs(list) do
                if ns.PROF_NAME[p.line] then
                    local t = byLine[p.line]
                    if not t then t = {}; byLine[p.line] = t end
                    t[#t + 1] = { key = key, rank = p.rank, max = p.max, n = #p.ids, scanned = p.scanned }
                end
            end
        elseif S.opt.notes then
            local info = G.NoteInfo(roster[key])
            if info and info.profs then
                known = known + 1
                for line in pairs(info.profs) do
                    local t = byLine[line]
                    if not t then t = {}; byLine[line] = t end
                    t[#t + 1] = { key = key, note = true }
                end
            end
        end
    end
    idx.byLine, idx.known = byLine, known
    return idx
end

local names, lower = {}, {}
function G.RecipeName(id)
    local n = names[id]
    if n == nil then
        local ok, s = pcall(GetSpellName, id)
        s = ok and C.Safe(s)
        n = type(s) == "string" and s ~= "" and s or false
        names[id] = n
        lower[id] = n and C.Lower(n) or false
    end
    return n or ("#" .. id)
end

local function ByName(a, b) return names[a] < names[b] end

-- Recipe ID -> crafters, plus the named recipe IDs, both sorted by name. Built on the first search,
-- later only the members whose recipes changed are updated.
local recipes, recipeIds, listed, recipesKey = {}, {}, {}, nil

local function IdSet(list)
    local set = {}
    for _, p in ipairs(list or {}) do
        if ns.PROF_NAME[p.line] then
            for _, id in ipairs(p.ids) do set[id] = true end
        end
    end
    return set
end

-- True if a recipe got its first crafter or lost its last one
local function UpdateCrafter(key, list)
    local old, new, changed = IdSet(listed[key]), IdSet(list), false
    for id in pairs(old) do
        if not new[id] then
            local r = recipes[id]
            for i = 1, #r do
                if r[i] == key then
                    table.remove(r, i)
                    break
                end
            end
            if #r == 0 then
                recipes[id] = nil
                changed = true
            end
        end
    end
    for id in pairs(new) do
        if not old[id] then
            local r = recipes[id]
            if not r then
                r = {}
                recipes[id] = r
                changed = true
            end
            local i = #r + 1
            while i > 1 and r[i - 1] > key do i = i - 1 end
            table.insert(r, i, key)
        end
    end
    listed[key] = list
    return changed
end

local function RecipeIndex()
    G.Roster()
    local k = gen .. ":" .. G.dataGen
    if recipesKey == k then return recipes, recipeIds end
    recipesKey = k
    local todo, changed = {}, false
    for _, key in ipairs(order) do
        if S.Profs(key) ~= listed[key] then todo[#todo + 1] = key end
    end
    for key in pairs(listed) do
        if not roster[key] then todo[#todo + 1] = key end
    end
    sort(todo) -- the first build then only appends
    for _, key in ipairs(todo) do
        if UpdateCrafter(key, roster[key] and S.Profs(key) or nil) then changed = true end
    end
    if changed then
        wipe(recipeIds)
        for id in pairs(recipes) do
            G.RecipeName(id)
            if names[id] then recipeIds[#recipeIds + 1] = id end
        end
        sort(recipeIds, ByName)
    end
    return recipes, recipeIds
end

-- Recipes of one member in a profession, by name
function G.RecipesOf(key, line)
    local byRecipe, ids = RecipeIndex()
    local out = {}
    for _, p in ipairs(S.Profs(key) or {}) do
        if p.line == line then
            local known = IdSet({ p })
            for _, id in ipairs(ids) do
                if known[id] then out[#out + 1] = { id = id, name = names[id], keys = byRecipe[id] } end
            end
        end
    end
    return out
end

local PLACES = 2 ^ 20 -- more than there are recipes

-- Returns at most limit hits and the total, in name order or by rank(place by name, crafters), lowest first.
-- Rank and place share one number, sorting numbers needs no Lua function.
function G.SearchRecipes(query, limit, rank)
    local byRecipe, ids = RecipeIndex()
    local q = C.Lower(query)
    local hits, total = {}, 0
    for i, id in ipairs(ids) do
        if lower[id]:find(q, 1, true) then
            total = total + 1
            hits[total] = rank and rank(i, byRecipe[id]) * PLACES + i or i
        end
    end
    if rank then sort(hits) end
    local out = {}
    for n = 1, math.min(total, limit) do
        local id = ids[hits[n] % PLACES]
        out[n] = { id = id, name = names[id], keys = byRecipe[id] }
    end
    return out, total
end
