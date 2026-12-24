-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C = ns.C
local S = {}
ns.S = S

local floor, max, sort, concat = math.floor, math.max, table.sort, table.concat
local db

-- Sections per character, each with its own revision in seconds since ns.EPOCH:
-- P professions and recipes, K key bit mask, M account token and main, C recipe cooldowns
local SECS = { "P", "K", "M", "C" }
S.SECS = SECS
local MAX_MEMBERS = 2000
local MAX_PAYLOAD = 6000

local DEFAULT_OPT = { shareAlts = true, sharePos = true, showPins = true, tooltip = true, notes = false, dotScale = 100 }

function S.Init()
    if type(CoreBakersDB) ~= "table" then CoreBakersDB = {} end
    db = CoreBakersDB
    for _, k in ipairs({ "opt", "chars", "main", "mrev", "g" }) do
        if type(db[k]) ~= "table" then db[k] = {} end
    end
    if db.v ~= 3 then
        if db.v ~= 2 then
            db.opt.pinScale = nil -- no longer used
            db.opt.notes = nil -- reset to the default
        end
        db.v = 3
        for _, g in pairs(db.g) do g.full = nil end -- ask for everything once more, 0.3 lost some changes
    end
    for k, v in pairs(DEFAULT_OPT) do
        if db.opt[k] == nil then db.opt[k] = v end
    end
    if type(db.acct) ~= "string" or not db.acct:match("^[0-9A-V]+$") or #db.acct ~= 6 then
        db.acct = C.Token(6)
    end
    S.db, S.opt = db, db.opt
end

function S.Now()
    return GetServerTime() - ns.EPOCH
end

function S.Bump(old)
    local n = S.Now()
    if old and n <= old then n = old + 1 end
    return n
end

local REV = { P = "pr", K = "kr", C = "cr" }

-- Members ask for what changed since their last sync, so a change counts from when it was first sent
function S.Touch(c, sec)
    c[REV[sec]] = S.Bump(c[REV[sec]])
    if not c.late then c.late = {} end
    c.late[sec] = true
end

function S.Sent(key, sec, rev)
    local c = S.OwnInGuild(key) and db.chars[key]
    if c and c.late and c.late[sec] then
        c[REV[sec]], c.late[sec] = rev, nil
    end
end

function S.HasBit(mask, i)
    return floor((mask or 0) / 2 ^ i) % 2 == 1
end

function S.Char(key)
    local c = db.chars[key]
    if not c then
        c = { prof = {}, keys = 0, pr = 0, kr = 0 }
        db.chars[key] = c
    end
    return c
end

function S.OwnInGuild(key)
    local c = key and db.chars[key]
    return c ~= nil and ns.guild ~= nil and c.guild == ns.guild
end

function S.OwnKeys()
    local out = {}
    if not ns.guild then return out end
    for key, c in pairs(db.chars) do
        if c.guild == ns.guild then out[#out + 1] = key end
    end
    sort(out)
    return out
end

function S.PublishedKeys()
    if not ns.me or not S.OwnInGuild(ns.me) then return {} end
    if S.opt.shareAlts then return S.OwnKeys() end
    return { ns.me }
end

local function SoloToken(c)
    if type(c.solo) ~= "string" or #c.solo ~= 6 then c.solo = C.Token(6) end
    return c.solo
end

function S.MainRev()
    local g = ns.guild
    if not g then return 0 end
    if not db.mrev[g] then db.mrev[g] = S.Now() end
    return db.mrev[g]
end

function S.BumpMain()
    if ns.guild then db.mrev[ns.guild] = S.Bump(db.mrev[ns.guild]) end
end

-- list: { { line, rank, max, scanned, ids = { ascending } }, ... }
function S.EncodeP(list)
    local t = {}
    C.Put(t, 1)
    C.Put(t, #list)
    for _, p in ipairs(list) do
        C.Put(t, p.line)
        C.Put(t, p.rank or 0)
        C.Put(t, p.max or 0)
        C.Put(t, p.scanned and 1 or 0)
        C.Put(t, #p.ids)
        local prev = 0
        for _, id in ipairs(p.ids) do
            C.Put(t, id - prev)
            prev = id
        end
    end
    return concat(t)
end

function S.DecodeP(s)
    local v, pos = C.Get(s, 1)
    if v ~= 1 then return nil end
    local n
    n, pos = C.Get(s, pos)
    if not n or n > 16 then return nil end
    local out = {}
    for i = 1, n do
        local line, rank, mx, fl, cnt
        line, pos = C.Get(s, pos)
        rank, pos = C.Get(s, pos)
        mx, pos = C.Get(s, pos)
        fl, pos = C.Get(s, pos)
        cnt, pos = C.Get(s, pos)
        if not cnt or cnt > 3000 then return nil end
        local ids, prev = {}, 0
        for j = 1, cnt do
            local d
            d, pos = C.Get(s, pos)
            if not d then return nil end
            prev = prev + d
            ids[j] = prev
        end
        out[i] = { line = line, rank = rank, max = mx, scanned = fl % 2 == 1, ids = ids }
    end
    if pos ~= #s + 1 then return nil end
    return out
end

function S.EncodeK(mask)
    local t = {}
    C.Put(t, 1)
    C.Put(t, mask or 0)
    return concat(t)
end

function S.DecodeK(s)
    local v, pos = C.Get(s, 1)
    if v ~= 1 then return nil end
    local mask
    mask, pos = C.Get(s, pos)
    if not mask or pos ~= #s + 1 then return nil end
    return mask
end

function S.EncodeM(acct, main)
    return C.Num(1) .. acct .. ":" .. (main or "")
end

function S.DecodeM(s)
    local v, pos = C.Get(s, 1)
    if v ~= 1 then return nil end
    local acct = s:sub(pos, pos + 5)
    if #acct ~= 6 or not acct:match("^[0-9A-V]+$") or s:sub(pos + 6, pos + 6) ~= ":" then return nil end
    local main = s:sub(pos + 7)
    if main == "" then main = nil elseif #main > 48 or main:find("[%c:;]") then return nil end
    return acct, main
end

-- cd: group -> ready time in seconds since ns.EPOCH, 0 = ready
function S.EncodeC(cd)
    local groups = {}
    for g in pairs(cd) do groups[#groups + 1] = g end
    sort(groups)
    local t = {}
    C.Put(t, 1)
    C.Put(t, #groups)
    for _, g in ipairs(groups) do
        C.Put(t, g)
        C.Put(t, cd[g])
    end
    return concat(t)
end

function S.DecodeC(s)
    local v, pos = C.Get(s, 1)
    if v ~= 1 then return nil end
    local n
    n, pos = C.Get(s, pos)
    if not n or n > 32 then return nil end
    local out = {}
    for _ = 1, n do
        local g, at
        g, pos = C.Get(s, pos)
        at, pos = C.Get(s, pos)
        if not at then return nil end
        out[g] = at
    end
    if pos ~= #s + 1 then return nil end
    return out
end

local DECODE = { P = S.DecodeP, K = S.DecodeK, M = S.DecodeM, C = S.DecodeC }
local cache = { P = {}, C = {} } -- decoded sections of other members
local ownP = {}
local enc = {}

function S.G()
    local name = ns.guild
    if not name then return nil end
    local g = db.g[name]
    if not g then
        g = { synced = 0, m = {}, n = 0 }
        db.g[name] = g
    end
    return g
end

function S.Member(key)
    local g = S.G()
    return g and g.m[key]
end

-- Member data for the pages; the load test replaces it
local Data = S.Member

function S.SetTestData(t)
    Data = function(key) return t[key] or S.Member(key) end
end

local gone = {}

function S.Store(key, sec, rev, payload)
    local g = S.G()
    if not g or #payload > MAX_PAYLOAD then return false end
    if gone[key] and not ns.G.roster[key] then return false end
    local m = g.m[key]
    local rk = sec .. "r"
    if m and (m[rk] or -1) >= rev then return false end
    local ok, data = pcall(DECODE[sec], payload)
    if not ok or not data then return false end
    if not m then
        if (g.n or 0) >= MAX_MEMBERS then return false end
        m = {}
        g.m[key] = m
        g.n = (g.n or 0) + 1
    end
    m[sec], m[rk] = payload, rev
    if cache[sec] then cache[sec][key] = { rev = rev, data = data } end
    return true
end

-- inRoster must be a complete roster
function S.Prune(inRoster)
    local g = S.G()
    if not g then return 0 end
    local removed, count = 0, 0
    for key in pairs(g.m) do
        if inRoster[key] then
            count = count + 1
        else
            g.m[key] = nil
            cache.P[key], cache.C[key] = nil, nil
            gone[key] = true
            removed = removed + 1
        end
    end
    g.n = count
    for key, c in pairs(db.chars) do
        if c.guild == ns.guild and not inRoster[key] then c.guild = nil end
    end
    return removed
end

function S.Forget(keys)
    local g = S.G()
    if not g then return end
    for _, key in ipairs(keys) do
        gone[key] = true
        cache.P[key], cache.C[key] = nil, nil
        if g.m[key] then
            g.m[key] = nil
            g.n = math.max(0, (g.n or 1) - 1)
        end
        local c = db.chars[key]
        if c and c.guild == ns.guild then c.guild = nil end
    end
    ns.OnData()
end

function S.ClearGuild()
    if ns.guild then db.g[ns.guild] = nil end
    wipe(cache.P)
    wipe(cache.C)
end

local function OwnProfs(key, c)
    local d = ownP[key]
    if d and d.rev == c.pr then return d.list end
    local list = {}
    for line, p in pairs(c.prof) do
        local ids = {}
        for id in pairs(p.r) do ids[#ids + 1] = id end
        sort(ids)
        list[#list + 1] = { line = line, rank = p.rank, max = p.max, scanned = p.scanned, ids = ids }
    end
    sort(list, function(a, b) return a.line < b.line end)
    ownP[key] = { rev = c.pr, list = list }
    return list
end

function S.RevOf(key, sec)
    if S.OwnInGuild(key) then
        local c = db.chars[key]
        if REV[sec] then
            local rev = c[REV[sec]] or 0
            return c.late and c.late[sec] and max(rev, S.Now()) or rev
        end
        -- Not older than this character's join (c.mj), so syncs include new alts
        if not c.mj then c.mj = S.Now() end
        return max(S.MainRev(), c.mj)
    end
    local m = S.Member(key)
    return m and m[sec .. "r"] or 0
end

-- Key bits plus the tabard state bits
local function OwnKeyMask(c)
    local mask = c.keys or 0
    if c.tabard ~= nil then
        mask = mask + 2 ^ ns.TABARD_BIT
        if c.tabard then mask = mask + 2 ^ (ns.TABARD_BIT + 1) end
    end
    return mask
end

function S.Section(key, sec)
    if S.OwnInGuild(key) then
        local c = db.chars[key]
        local rev = S.RevOf(key, sec)
        if rev <= 0 then return nil end
        local ck = key .. sec
        local e = enc[ck]
        if not e or e.rev ~= rev or (sec == "M" and e.share ~= S.opt.shareAlts) then
            local p
            if sec == "P" then
                p = S.EncodeP(OwnProfs(key, c))
            elseif sec == "K" then
                p = S.EncodeK(OwnKeyMask(c))
            elseif sec == "C" then
                p = S.EncodeC(c.cd or {})
            else
                if S.opt.shareAlts then
                    p = S.EncodeM(db.acct, db.main[ns.guild])
                else
                    p = S.EncodeM(SoloToken(c), nil)
                end
            end
            e = { rev = rev, p = p, share = S.opt.shareAlts }
            enc[ck] = e
        end
        return rev, e.p
    end
    local m = S.Member(key)
    if m and m[sec] then return m[sec .. "r"], m[sec] end
end

-- Decoded again only when the revision changes
local function Decoded(key, sec)
    local m = Data(key)
    if not m or not m[sec] then return nil end
    local rev, d = m[sec .. "r"], cache[sec][key]
    if not d or d.rev ~= rev then
        local ok, data = pcall(DECODE[sec], m[sec])
        d = { rev = rev, data = ok and data or false }
        cache[sec][key] = d
    end
    return d.data or nil
end

function S.Profs(key)
    if not S.OwnInGuild(key) then return Decoded(key, "P") end
    local c = db.chars[key]
    return (c.pr or 0) > 0 and OwnProfs(key, c) or nil
end

function S.Keys(key)
    if S.OwnInGuild(key) then
        local c = db.chars[key]
        if (c.kr or 0) == 0 then return nil end
        return c.keys or 0
    end
    local m = Data(key)
    return m and m.K and S.DecodeK(m.K) or nil
end

-- group -> ready time, nil without data
function S.Cooldowns(key)
    if not S.OwnInGuild(key) then return Decoded(key, "C") end
    local c = db.chars[key]
    return (c.cr or 0) > 0 and c.cd or nil
end

-- true: shows the guild tabard, false: does not, nil: unknown
function S.Tabard(key)
    if S.OwnInGuild(key) then return db.chars[key].tabard end
    local mask = S.Keys(key)
    if mask and S.HasBit(mask, ns.TABARD_BIT) then return S.HasBit(mask, ns.TABARD_BIT + 1) end
end

function S.Acct(key)
    if S.OwnInGuild(key) then
        if S.opt.shareAlts then return db.acct, db.main[ns.guild] end
        return SoloToken(db.chars[key]), nil
    end
    local m = Data(key)
    if m and m.M then return S.DecodeM(m.M) end
end

function S.HasData(key)
    if S.OwnInGuild(key) then return true end
    local m = Data(key)
    return m ~= nil and (m.P ~= nil or m.K ~= nil or m.M ~= nil)
end
