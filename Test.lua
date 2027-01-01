-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local T = {}
ns.Test = T

local random, floor, min, max = math.random, math.floor, math.min, math.max
local concat, sort = table.concat, table.sort

local MOVES = 7 -- positions per second
local ROUND = 25 -- seconds between full rounds
local POOL = 250 -- recipes per profession
local RAID, ONYXIA = 40, 2159 -- so many of them are in Onyxia's Lair

local members, pos = {}, {} -- pos: key -> { x, y } in 1/1000 of the map
local fed, seconds, mapID = 0, 0, nil
local raid = 0 -- the first ones in members

local function Pool(line)
    local ids, have = {}, {}
    local function add(id)
        if not have[id] then
            have[id] = true
            ids[#ids + 1] = id
        end
    end
    local keys = S.OwnKeys()
    local g = S.G()
    if g then
        for key in pairs(g.m) do keys[#keys + 1] = key end
    end
    for _, key in ipairs(keys) do
        for _, p in ipairs(S.Profs(key) or {}) do
            if p.line == line then
                for _, id in ipairs(p.ids) do add(id) end
            end
        end
    end
    for _ = 1, POOL * 4 do
        if #ids >= POOL then break end
        add(random(2000, 29999))
    end
    return ids
end

-- n distinct entries in ascending order, as S.EncodeP needs
local function Pick(pool, n)
    local copy = {}
    for i = 1, #pool do copy[i] = pool[i] end
    n = min(n, #copy)
    for i = 1, n do
        local j = random(i, #copy)
        copy[i], copy[j] = copy[j], copy[i]
    end
    local out = {}
    for i = 1, n do out[i] = copy[i] end
    sort(out)
    return out
end

-- High crafters know all recipes of a cooldown group, with a random ready time
local function AddCooldowns(profs, now)
    local cd, any = {}, false
    for _, p in ipairs(profs) do
        for g, e in ipairs(ns.COOLDOWNS) do
            if e.line == p.line and p.rank >= 250 then
                local have, longest = {}, 0
                for _, id in ipairs(p.ids) do have[id] = true end
                for id, sec in pairs(e.spells) do
                    if not have[id] then p.ids[#p.ids + 1] = id end
                    longest = max(longest, sec)
                end
                sort(p.ids)
                local r = random()
                cd[g] = r < 0.4 and 0 or r < 0.6 and now - random(60, 86400) or now + random(300, longest)
                any = true
            end
        end
    end
    return any and cd or nil
end

local function MakeData()
    local pools, crafts = {}, {}
    for _, line in ipairs(ns.PROF_ORDER) do
        if line ~= ns.LOCKPICKING then
            crafts[#crafts + 1] = line
            pools[line] = Pool(line)
        end
    end
    local now, data, i = S.Now(), {}, 1
    while i <= #members do
        local size = random(1, 3)
        local acct, main = C.Token(6), random() < 0.7 and members[i] or nil
        for j = i, min(#members, i + size - 1) do
            local a, b = random(1, #crafts), random(1, #crafts - 1)
            if b >= a then b = b + 1 end
            local profs = {}
            for _, k in ipairs({ a, b }) do
                local line, rank = crafts[k], random(1, 300)
                profs[#profs + 1] = { line = line, rank = rank, scanned = true,
                    max = rank <= 75 and 75 or rank <= 150 and 150 or rank <= 225 and 225 or 300,
                    ids = Pick(pools[line], floor(rank * 0.45) + random(0, 15)) }
            end
            local m = ns.G.roster[members[j]]
            local level = m and m.class == "ROGUE" and (m.level or 60)
            if level and level >= 16 then
                profs[#profs + 1] = { line = ns.LOCKPICKING, rank = random(1, level * 5), max = level * 5,
                    scanned = true, ids = {} }
            end
            local mask = 0
            for _, k in ipairs(ns.KEY_LIST) do
                if random() < 0.25 then mask = mask + 2 ^ k.bit end
            end
            local t = random() -- tabard: 60 % shown, 25 % slackers, 15 % unknown
            if t < 0.85 then mask = mask + 2 ^ ns.TABARD_BIT + (t < 0.6 and 2 ^ (ns.TABARD_BIT + 1) or 0) end
            local cd = AddCooldowns(profs, now)
            data[members[j]] = { P = S.EncodeP(profs), Pr = now, K = S.EncodeK(mask), Kr = now,
                M = S.EncodeM(acct, main), Mr = now, C = cd and S.EncodeC(cd), Cr = cd and now }
        end
        i = i + size
    end
    return data
end

local function Feed(key)
    local p = pos[key]
    if not p or not mapID then return end
    local t = { "P" }
    C.Put(t, mapID)
    C.Put(t, p[1])
    C.Put(t, p[2])
    fed = fed + 1
    ns.Comm.OnMessage(concat(t), "GUILD", key)
end

local function Tick()
    seconds = seconds + 1
    for _ = 1, MOVES do
        local key = members[random(raid + 1, #members)]
        local p = pos[key]
        p[1] = max(0, min(1000, p[1] + random(-8, 8)))
        p[2] = max(0, min(1000, p[2] + random(-8, 8)))
        Feed(key)
    end
    if seconds % ROUND == 0 then
        for i = raid + 1, #members do
            C_Timer.After(0.3 + random() * 1.2, function() Feed(members[i]) end)
        end
    end
    if seconds % 300 == 0 then
        ns.Print(L["Lasttest läuft noch, der Versand ist gesperrt. /reload beendet ihn."])
    end
end

local function ToRaid()
    local zone = C_Map.GetAreaInfo(ONYXIA)
    for i = 1, raid do
        local m = ns.G.roster[members[i]]
        if m then m.online, m.zone = true, zone end
    end
end

-- /baker test [n], ends with /reload
function T.Start(n)
    if ns.testMode then
        ns.Print(L["Lasttest läuft schon. /reload beendet ihn."])
        return
    end
    if not ns.guild then
        ns.Print(L["Du bist in keiner Gilde."])
        return
    end
    n = max(1, min(floor(tonumber(n) or 110), 200))
    local _, order = ns.G.Roster()
    for _, key in ipairs(order) do
        if #members >= n then break end
        if key ~= ns.me and not S.OwnInGuild(key) and not S.Member(key) then members[#members + 1] = key end
    end
    if #members == 0 then
        ns.Print(L["Kein Gildenmitglied ohne Addon-Daten für den Test gefunden."])
        return
    end
    ns.testMode = true
    ns.Comm.Lock() -- before anything else
    S.SetTestData(MakeData())
    ns.OnData()
    mapID = C.Safe(C_Map.GetBestMapForUnit("player"))
    raid = min(RAID, floor(#members / 2))
    local rebuild = ns.G.Rebuild
    function ns.G.Rebuild()
        rebuild()
        ToRaid()
    end
    ToRaid()
    for i = raid + 1, #members do
        pos[members[i]] = { random(100, 900), random(100, 900) }
        Feed(members[i])
    end
    C_Timer.NewTicker(1, Tick)
    ns.Print(L["Lasttest: %d Gildenmitglieder ohne Addon bekommen Testdaten, %d davon stehen in Onyxias Hort und die anderen auf deiner Karte. Nichts wird gesendet oder gespeichert. /reload beendet den Test."],
        #members, raid)
end

function T.Info()
    return #members, fed
end
