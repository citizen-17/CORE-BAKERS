-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local M = {}
ns.Comm = M

local GetTime, random, floor, max, min = GetTime, math.random, math.floor, math.max, math.min
local byte = string.byte
local tinsert, tremove, concat = table.insert, table.remove, table.concat

-- Addon messages, all on GUILD:
-- H<proto><session>;<version>;<name>:<P rev><K rev><M rev>;...#<C rev>... hello, one C rev per name after the #
-- S<since> asks for changes since then
-- N<name>:<sections> asks for sections, e.g. "PK"
-- D<id><part><parts><piece> data; joined pieces are <name>:<section><rev><payload>
-- Q<map> asks for positions on that map, Q alone for all maps
-- P<map><x><y> own position, P alone hides it
local PREFIX = ns.PREFIX
local BURST, RATE = 6, 1
local PIECE = 240 -- messages hold at most 255 bytes
local SEEN_FOR = 20
local MAX_RELAY = 1500
local FULL_QUIET = 90
local SECTION = "[" .. concat(S.SECS) .. "]"

local qHi, qMid, qLo = {}, {}, {} -- positions, sync, data
local tokens, lastFill = BURST, 0
local pumpAt
local session = C.Token(6) -- spots the echo of our own messages
local nextId = random(0, 1023)
local seen = {} -- key .. sec -> { rev, time }
local partial = {}
local needs = {}
local wanted, wantedTimer = {}, nil
local asked, heard -- time of the last request for changes, someone else heard since
local stats = { sentN = 0, sentB = 0, recvN = 0, recvB = 0, drop = 0, sentT = {}, recvT = {} }
M.stats = stats
M.online = {} -- key -> last time this addon user was heard of

local RES = Enum.SendAddonMessageResult
local R_THROTTLE = { [RES.AddonMessageThrottle] = true, [RES.ChannelThrottle] = true }
local resName = {}
for k, v in pairs(RES) do resName[v] = k end
local resCount = {}

-- AreOutgoingAddonChatMessagesRestricted is always true on Forever, GUILD messages still work
local function Restricted()
    return C_ChatInfo.InChatMessagingLockdown() == true
end

local function ResText(res)
    return tostring(res) .. (resName[res] and (" " .. resName[res]) or "")
end

function M.Flags()
    local last = M.lastResult
    local counts = {}
    for res, n in pairs(resCount) do counts[#counts + 1] = ResText(res) .. " x" .. n end
    table.sort(counts)
    return Restricted(), last == nil and "-" or ResText(last), #counts > 0 and concat(counts, ", ") or "-"
end

-- Returns true when sent, "throttle" or "lock" to retry later, false when dropped
local function SendRaw(msg)
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD")
    if not ok then res = "error" end
    M.lastResult = res
    resCount[res] = (resCount[res] or 0) + 1
    if res == RES.Success then
        stats.sentN = stats.sentN + 1
        stats.sentB = stats.sentB + #msg
        local kind = msg:sub(1, 1)
        stats.sentT[kind] = (stats.sentT[kind] or 0) + 1
        return true
    end
    if R_THROTTLE[res] then return "throttle" end
    if res == RES.AddOnMessageLockdown or Restricted() then return "lock" end
    return false
end

local function MarkSeen(key, sec, rev)
    local k = key .. sec
    local s = seen[k]
    if not s then
        seen[k] = { rev, GetTime() }
    elseif rev >= s[1] then
        s[1], s[2] = rev, GetTime()
    end
end

-- When someone last sent this revision or a newer one
local function SentAt(key, sec, rev)
    local s = seen[key .. sec]
    return s and s[1] >= rev and s[2] or 0
end

local function Chunks(job)
    local rev, payload = S.Section(job.key, job.sec)
    if not rev or not payload then return nil end
    if job.after and SentAt(job.key, job.sec, rev) >= job.after then return nil end
    MarkSeen(job.key, job.sec, rev)
    S.Sent(job.key, job.sec, rev)
    local t = { job.key, ":", job.sec }
    C.Put(t, rev)
    t[#t + 1] = payload
    local full = concat(t)
    local n = floor((#full + PIECE - 1) / PIECE)
    if n < 1 or n > 60 then return nil end
    nextId = (nextId + 1) % 1024
    local head = "D" .. C.Num(nextId)
    local nn = C.Num(n)
    local out = {}
    for i = 1, n do
        out[i] = head .. C.Num(i) .. nn .. full:sub((i - 1) * PIECE + 1, i * PIECE)
    end
    return out
end

local function NextMessage()
    if qHi[1] then return tremove(qHi, 1), qHi end
    if qMid[1] then return tremove(qMid, 1), qMid end
    while qLo[1] do
        local item = tremove(qLo, 1)
        if type(item) == "string" then return item, qLo end
        local parts = Chunks(item)
        if parts then
            for i = #parts, 2, -1 do tinsert(qLo, 1, parts[i]) end
            return parts[1], qLo
        end
    end
end

local function HasWork()
    return qHi[1] ~= nil or qMid[1] ~= nil or qLo[1] ~= nil
end

local Pump
local function Schedule(delay)
    if M.paused then return end
    local at = GetTime() + delay
    if pumpAt and pumpAt <= at then return end
    pumpAt = at
    C_Timer.After(delay, function()
        if pumpAt and GetTime() + 0.01 >= pumpAt then Pump() end
    end)
end

Pump = function()
    pumpAt = nil
    if M.paused then return end
    if not ns.guild then
        wipe(qHi); wipe(qMid); wipe(qLo)
        return
    end
    local now = GetTime()
    tokens = min(BURST, tokens + (now - lastFill) * RATE)
    lastFill = now
    while tokens >= 1 do
        local msg, q = NextMessage()
        if not msg then break end
        local r = SendRaw(msg)
        if r == true then
            tokens = tokens - 1
        elseif r == "throttle" or r == "lock" then
            tinsert(q, 1, msg)
            tokens = 0
            Schedule(r == "lock" and 15 or 3)
            return
        else
            stats.drop = stats.drop + 1
        end
    end
    if HasWork() then Schedule(max(0.2, (1 - tokens) / RATE)) end
end

function M.Hi(msg)
    if not ns.guild then return end
    qHi[#qHi + 1] = msg
    Schedule(0)
end

function M.Mid(msg)
    if not ns.guild then return end
    qMid[#qMid + 1] = msg
    Schedule(0)
end

-- after: time of the request this answers, dropped if someone else sends the section first
local function QueueJob(key, sec, after)
    if not ns.guild then return end
    qLo[#qLo + 1] = { key = key, sec = sec, after = after }
    Schedule(0)
end

-- Load test: nothing is sent until /reload
function M.Lock()
    M.locked = true
    local function Drop() return false end
    M.Hi, M.Mid, QueueJob, Schedule, SendRaw = Drop, Drop, Drop, Drop, Drop
    pumpAt = nil
    wipe(qHi); wipe(qMid); wipe(qLo)
end

function M.Broadcast(key, sec)
    QueueJob(key, sec)
end

function M.QueueSize()
    return #qHi + #qMid + #qLo
end

local function Ask(since)
    asked, heard = GetTime(), false
    M.Mid("S" .. C.Num(since))
end

-- At logout and before instances. While the last request may be unanswered, g.synced stays
-- as it is, so the next request covers that time too.
function M.MarkSynced()
    local g = S.G()
    if g and asked and heard and GetTime() - asked > 30 then g.synced = S.Now() - 120 end
    asked = nil
end

function M.Pause(on)
    M.paused = on
    if on then
        M.MarkSynced()
        for i = #qLo, 1, -1 do -- others answer the open requests
            if type(qLo[i]) == "table" and qLo[i].after then tremove(qLo, i) end
        end
    elseif HasWork() then
        Schedule(1)
    end
end

-- Older clients stop reading at the #, which has no colon
function M.Hello()
    if not ns.guild or not ns.me then return end
    local head = "H" .. C.Num(ns.PROTO) .. session .. ";" .. ns.VERSION .. ";"
    local parts, crevs, size, anyC = {}, {}, #head + 1, false
    local function flush()
        M.Mid(head .. concat(parts) .. (anyC and ("#" .. concat(crevs)) or ""))
        wipe(parts)
        wipe(crevs)
        size, anyC = #head + 1, false
    end
    for _, key in ipairs(S.PublishedKeys()) do
        local t = { key, ":" }
        C.Put(t, S.RevOf(key, "P"))
        C.Put(t, S.RevOf(key, "K"))
        C.Put(t, S.RevOf(key, "M"))
        t[#t + 1] = ";"
        local e = concat(t)
        local cr = S.RevOf(key, "C")
        local ce = C.Num(cr)
        if size + #e + #ce > 250 and #parts > 0 then flush() end
        parts[#parts + 1] = e
        crevs[#crevs + 1] = ce
        if cr > 0 then anyC = true end
        size = size + #e + #ce
    end
    flush()
end

-- Initial sync is complete when data came in, followed by FULL_QUIET seconds of silence
local fullWatch
local function WatchFull()
    local startedAt, askedAt = GetTime(), S.Now()
    M.fullGot, M.lastData = 0, nil
    if fullWatch then return end
    fullWatch = true
    local function check()
        local g = S.G()
        if not g or M.paused then fullWatch = nil return end -- nothing is heard in instances
        local now = GetTime()
        if M.fullGot > 0 and now - (M.lastData or startedAt) >= FULL_QUIET then
            g.full, g.synced = true, askedAt - 120
            fullWatch = nil
            return
        end
        if M.fullGot == 0 and now - startedAt >= 2 * FULL_QUIET then
            fullWatch = nil
            return
        end
        C_Timer.After(30, check)
    end
    C_Timer.After(30, check)
end

function M.SyncRequest()
    local g = S.G()
    if not g then return end
    if g.full then
        Ask(g.synced or 0)
    else
        Ask(0)
        WatchFull()
    end
end

-- /baker sync and the options button
function M.SyncNow()
    if not ns.guild then
        ns.Print(L["Du bist in keiner Gilde."])
    elseif M.paused or M.locked then
        ns.Print(L["In Instanzen und im Lasttest wird nichts gesendet."])
    else
        M.Hello()
        M.SyncRequest()
        ns.Print(L["Abgleich angefragt."])
    end
end

function M.FullState()
    local g = S.G()
    if g and g.full then return L["vollständig"] end
    if fullWatch then return string.format(L["läuft (%d Datenblöcke empfangen)"], M.fullGot or 0) end
    return L["noch offen"]
end

function M.Start()
    if M.started or not ns.guild or not ns.me then return end
    M.started = true
    C_Timer.After(2 + random() * 4, function()
        if not ns.guild then return end
        M.Hello()
        C_Timer.After(4, function() M.SyncRequest() end)
    end)
end

function M.Reset()
    M.started, asked = false, nil
    wipe(qHi); wipe(qMid); wipe(qLo)
    wipe(partial); wipe(needs); wipe(wanted); wipe(M.online)
end

local function Union(a, b)
    for i = 1, #b do
        local ch = b:sub(i, i)
        if not a:find(ch, 1, true) then a = a .. ch end
    end
    return a
end

function M.Need(key, secs)
    if needs[key] then
        needs[key] = Union(needs[key], secs)
        return
    end
    needs[key] = secs
    C_Timer.After(0.5 + random() * 2.5, function()
        local cur = needs[key]
        needs[key] = nil
        if cur and cur ~= "" then M.Mid("N" .. key .. ":" .. cur) end
    end)
end

local function ParseVersion(v)
    local a, b, c = (v or ""):match("^(%d+)%.(%d+)%.?(%d*)$")
    if not a then return nil end
    return tonumber(a) * 1000000 + tonumber(b) * 1000 + (tonumber(c) or 0)
end

local function NoteVersion(v)
    local theirs, mine = ParseVersion(v), ParseVersion(ns.VERSION)
    if theirs and mine and theirs > mine and not M.notified then
        M.notified = true
        ns.Print(L["Bei Gildenmitgliedern ist eine neuere Version unterwegs (%s, du hast %s)."], v, ns.VERSION)
    end
end

local function OnHello(text, sender, isSelf)
    local proto, pos = C.Get(text, 2)
    if not proto then return end
    local token = text:sub(pos, pos + 5)
    if token == session then
        M.selfSender = sender
        return
    end
    if isSelf or text:sub(pos + 6, pos + 6) ~= ";" then return end
    local vEnd = text:find(";", pos + 7, true)
    if not vEnd then return end
    NoteVersion(text:sub(pos + 7, vEnd - 1))
    local now = GetTime()
    local senderKey = C.Key(sender)
    if senderKey then M.online[senderKey] = now end
    local p = vEnd + 1
    local keys, n = {}, 0
    while p <= #text do
        if text:sub(p, p) == "#" then
            p = p + 1
            for i = 1, n do
                local cr
                cr, p = C.Get(text, p)
                if not cr then return end
                if keys[i] and cr > S.RevOf(keys[i], "C") then M.Need(keys[i], "C") end
            end
            return
        end
        local colon = text:find(":", p, true)
        if not colon then return end
        local key = C.Key(text:sub(p, colon - 1))
        local pr, kr, mr, q
        pr, q = C.Get(text, colon + 1)
        kr, q = C.Get(text, q)
        mr, q = C.Get(text, q)
        if not mr or text:sub(q, q) ~= ";" then return end
        p = q + 1
        n = n + 1
        if key and not S.OwnInGuild(key) then
            keys[n] = key
            M.online[key] = now
            local want = ""
            if pr > S.RevOf(key, "P") then want = want .. "P" end
            if kr > S.RevOf(key, "K") then want = want .. "K" end
            if mr > S.RevOf(key, "M") then want = want .. "M" end
            if want ~= "" then M.Need(key, want) end
        end
    end
end

local function FlushWanted()
    wantedTimer = nil
    for key, secs in pairs(wanted) do
        if S.OwnInGuild(key) then
            for sec in pairs(secs) do QueueJob(key, sec) end
        end
    end
    wipe(wanted)
end

local function OnNeed(text, _, isSelf)
    if isSelf then return end
    local colon = text:find(":", 2, true)
    if not colon then return end
    local key = C.Key(text:sub(2, colon - 1))
    if not key then return end
    local secs = text:sub(colon + 1)
    if S.OwnInGuild(key) then
        if not S.opt.shareAlts and key ~= ns.me then return end
        local w = wanted[key] or {}
        for sec in secs:gmatch(SECTION) do w[sec] = true end
        wanted[key] = w
        if not wantedTimer then
            wantedTimer = true
            C_Timer.After(1, FlushWanted)
        end
        return
    end
    local mine = needs[key] -- someone asked the same
    if mine then
        local rest = ""
        for i = 1, #mine do
            local ch = mine:sub(i, i)
            if not secs:find(ch, 1, true) then rest = rest .. ch end
        end
        needs[key] = rest ~= "" and rest or nil
    end
end

local function Shuffle(t)
    for i = #t, 2, -1 do
        local j = random(1, i)
        t[i], t[j] = t[j], t[i]
    end
end

local function Hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + byte(s, i)) % 2147483647 end
    return h
end

-- Rendezvous hash: every client ranks the members the same way. They answer in that order,
-- because most of them may be in an instance.
local function Rank(reqKey)
    local mine, better = Hash(ns.me .. reqKey), 0
    for key, m in pairs(ns.G.Roster()) do
        if m.online and key ~= ns.me and key ~= reqKey and (S.HasData(key) or M.online[key])
            and Hash(key .. reqKey) > mine then
            better = better + 1
        end
    end
    return better
end

-- Members whose data we pass on, except for the characters of whoever asks
local function Others(reqKey)
    local g, keys = S.G(), {}
    if not g then return keys end
    local acct = S.Acct(reqKey)
    local roster, check = ns.G.Roster(), ns.G.complete
    for key in pairs(g.m) do
        if key ~= reqKey and not (acct and S.Acct(key) == acct) and (not check or roster[key]) then
            keys[#keys + 1] = key
        end
    end
    return keys
end

-- Sends what changed since then, except for what someone has sent after the request. What was sent
-- shortly before the request follows later, because several members may ask for it.
local function Answer(keys, since, after)
    if M.paused then return end
    local now, jobs, later = GetTime(), {}, {}
    for _, key in ipairs(keys) do
        local wait
        for _, sec in ipairs(S.SECS) do
            local rev = S.RevOf(key, sec)
            local at = rev > since and SentAt(key, sec, rev)
            if at and at < after then
                if now - at < SEEN_FOR then wait = true else jobs[#jobs + 1] = { key, sec } end
            end
        end
        if wait then later[#later + 1] = key end
    end
    Shuffle(jobs)
    for i = 1, min(#jobs, MAX_RELAY) do QueueJob(jobs[i][1], jobs[i][2], after) end
    if later[1] then C_Timer.After(SEEN_FOR, function() Answer(later, since, after) end) end
end

local function OnSync(text, sender, isSelf)
    if isSelf or not ns.me then return end
    local since, reqKey, after = C.Get(text, 2), C.Key(sender), GetTime()
    if not since or not reqKey then return end
    C_Timer.After(0.2 + random() * 1.3, function() Answer(S.PublishedKeys(), since, after) end)
    C_Timer.After(3 + Rank(reqKey) * 2 + random(), function() Answer(Others(reqKey), since, after) end)
end

local function Complete(full)
    local colon = full:find(":", 1, true)
    if not colon or colon < 2 then return end
    local key = C.Key(full:sub(1, colon - 1))
    local sec = full:sub(colon + 1, colon + 1)
    if not key or not sec:find(SECTION) then return end
    local rev, pos = C.Get(full, colon + 2)
    if not rev then return end
    M.lastData, M.fullGot = GetTime(), (M.fullGot or 0) + 1
    if S.OwnInGuild(key) then return end
    if needs[key] then
        local rest = needs[key]:gsub(sec, "")
        needs[key] = rest ~= "" and rest or nil
    end
    if S.Store(key, sec, rev, full:sub(pos)) then ns.OnData(key, sec) end
end

local function OnData(text, sender, isSelf)
    local id, p = C.Get(text, 2)
    local i, n
    i, p = C.Get(text, p)
    n, p = C.Get(text, p)
    if not (id and i and n) or i < 1 or i > n or n > 60 or isSelf then return end
    local piece = text:sub(p)
    -- The first part names the section: mark it seen so others skip it
    if i == 1 then
        local colon = piece:find(":", 1, true)
        if colon then
            local key = C.Key(piece:sub(1, colon - 1))
            local rev = C.Get(piece, colon + 2)
            if key and rev then MarkSeen(key, piece:sub(colon + 1, colon + 1), rev) end
        end
    end
    if n == 1 then return Complete(piece) end
    local now = GetTime()
    local bySender = partial[sender]
    if not bySender then
        bySender = {}
        partial[sender] = bySender
    end
    local e = bySender[id]
    if e and (e.n ~= n or now - e.t > 60) then e = nil end
    if not e then
        for k, v in pairs(bySender) do
            if now - v.t > 60 then bySender[k] = nil end
        end
        e = { n = n, got = 0, parts = {}, t = now }
        bySender[id] = e
    end
    if not e.parts[i] then
        e.parts[i] = piece
        e.got = e.got + 1
    end
    e.t = now
    if e.got == n then
        bySender[id] = nil
        Complete(concat(e.parts, "", 1, n))
    end
end

local HANDLERS = {
    H = OnHello, S = OnSync, N = OnNeed, D = OnData,
    Q = function(text, _, isSelf) ns.Map.OnQuery(text, isSelf) end,
    P = function(text, sender, isSelf) ns.Map.OnPos(text, sender, isSelf) end,
}

function M.OnMessage(prefix, text, channel, sender)
    if C.Safe(prefix) ~= PREFIX or C.Safe(channel) ~= "GUILD" or not ns.guild then return end
    text, sender = C.Safe(text), C.Safe(sender)
    if type(text) ~= "string" or type(sender) ~= "string" or text == "" then return end
    local senderKey = C.Key(sender)
    local isSelf = (M.selfSender ~= nil and sender == M.selfSender) or (ns.me ~= nil and senderKey == ns.me)
    local kind = text:sub(1, 1)
    if not isSelf then
        heard = true
        stats.recvN = stats.recvN + 1
        stats.recvB = stats.recvB + #text
        stats.recvT[kind] = (stats.recvT[kind] or 0) + 1
        if senderKey then M.online[senderKey] = GetTime() end
    end
    local h = HANDLERS[kind]
    if h then
        local ok, err = pcall(h, text, sender, isSelf)
        if not ok and ns.debugMode then ns.Print("|cffff6060%s|r", tostring(err)) end
    end
end
