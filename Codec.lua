-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C = {}
ns.C = C

local byte, char, sub, floor = string.byte, string.char, string.sub, math.floor
local concat = table.concat
local isSecret = issecretvalue or function() return false end

-- Numbers: 5 bits per char, the last char from FINAL, the others from MORE (no separators)
local FINAL = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
local MORE = "WXYZabcdefghijklmnopqrstuvwxyz<>"
local encF, encM, decV, decEnd = {}, {}, {}, {}
for i = 1, 32 do
    local f, m = sub(FINAL, i, i), sub(MORE, i, i)
    encF[i - 1], encM[i - 1] = f, m
    decV[byte(f)], decEnd[byte(f)] = i - 1, true
    decV[byte(m)] = i - 1
end
C.FINAL = FINAL

local digits = {}

function C.Put(t, n)
    n = floor(tonumber(n) or 0)
    if n < 0 then n = 0 end
    local k = 0
    repeat
        k = k + 1
        local d = n % 32
        digits[k] = d
        n = (n - d) / 32
    until n == 0
    for i = k, 2, -1 do t[#t + 1] = encM[digits[i]] end
    t[#t + 1] = encF[digits[1]]
end

function C.Num(n)
    local t = {}
    C.Put(t, n)
    return concat(t)
end

-- Returns the value and the next position, or nil
function C.Get(s, pos)
    if not pos then return nil end
    local v, len = 0, #s
    while pos <= len do
        local b = byte(s, pos)
        local d = decV[b]
        if not d then return nil end
        v = v * 32 + d
        pos = pos + 1
        if decEnd[b] then return v, pos end
        if v > 1073741824 then return nil end
    end
    return nil
end

function C.Token(len)
    local t = {}
    for i = 1, len do
        local r = math.random(1, 32)
        t[i] = sub(FINAL, r, r)
    end
    return concat(t)
end

-- Secret values become nil
function C.Safe(v)
    if v ~= nil and isSecret(v) then return nil end
    return v
end

-- Forever names are "First Last". UnitName puts the last name in the realm slot,
-- some sources add "-Realm".
local realms = {}
local memo, memoN = {}, 0

function C.InitRealm()
    wipe(realms)
    wipe(memo)
    memoN = 0
    local a = GetNormalizedRealmName and GetNormalizedRealmName()
    local b = GetRealmName and GetRealmName()
    if type(a) == "string" and a ~= "" then realms[a] = true end
    if type(b) == "string" and b ~= "" then
        realms[b] = true
        realms[(b:gsub("[%s%-]", ""))] = true
    end
end

function C.Key(name)
    if type(name) ~= "string" or isSecret(name) or name == "" then return nil end
    local k = memo[name]
    if k ~= nil then return k or nil end
    local base, suffix = name:match("^(.+)%-([^%-]+)$")
    k = (base and realms[suffix]) and base or name
    k = k:gsub("%-", " ")
    if #k > 48 or k:find("[%c:;]") then k = false end
    if memoN >= 4000 then
        wipe(memo)
        memoN = 0
    end
    memo[name] = k
    memoN = memoN + 1
    return k or nil
end

function C.UnitKey(unit)
    local name, second = UnitName(unit)
    name, second = C.Safe(name), C.Safe(second)
    if type(name) ~= "string" or name == "" then return nil end
    if type(second) == "string" and second ~= "" then
        return C.Key(name .. "-" .. second)
    end
    return C.Key(name)
end

function C.First(key)
    return key and key:match("^(%S+)") or key
end

-- UTF-8 Latin-1 capitals (C3 80-9E) to lower case (C3 A0-BE)
local function upToLow(c)
    local b = byte(c)
    if b == 151 then return nil end -- multiplication sign
    return "\195" .. char(b + 32)
end

function C.Lower(s)
    s = s:lower()
    return (s:gsub("\195([\128-\158])", upToLow))
end

function C.Words(s)
    return C.Lower(s):gmatch("[%a\128-\255]+")
end

local classColor = {}
function C.ClassColor(class)
    if not class then return "|cffb0b0b0" end
    local c = classColor[class]
    if c then return c end
    local rc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if rc then
        c = string.format("|cff%02x%02x%02x", floor(rc.r * 255 + 0.5), floor(rc.g * 255 + 0.5), floor(rc.b * 255 + 0.5))
    else
        c = "|cffffffff"
    end
    classColor[class] = c
    return c
end
