-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local P = {}
ns.Map = P

local GetTime, random, floor, ceil, abs = GetTime, math.random, math.floor, math.ceil, math.abs
local max, min, sort = math.max, math.min, table.sort

local PIN = 11.5 -- at 100 % as big as the game's group dots
local GATE, GATE_TEXT = 19, 12 -- symbol at an entrance and its number
local SMALL, SMALL_TEXT = 13.5, 9 -- for dungeons with less than MANY members
local MANY = 10
local GATE_MIN = 80 -- percent, below that its number is hard to read
local PIN_LEVEL = 9500 -- above every map pin, the game's own stop at 9000
local GATE_LEVEL = 9400 -- symbols lie below the dots
local SCALE_MIN, SCALE_MAX, SCALE_STEP = 50, 200, 10 -- percent
local LIST_MAX = 15 -- names in a tooltip, rows in a menu before it scrolls
local GATE_LIST = 60 -- names in the tooltip of a symbol, two columns
local STALE = 60
local WATCH = 35
local ASK_EVERY = 25
local ASK_CHECK = 5
local ROSTER_EVERY = 60
local ROSTER_WAIT = 3 -- by then the roster has arrived
local MOVE = 0.004 -- x + y on a watched map, as a share of the map

local positions = {}
local watch = {}
local sentOn = {}
local mine = {}
local lastMap -- of the last position sent
local ticker, forcePending
local asked = {}
local viewTicker, askPending
local pinOf, pinCount, pool, rects = {}, 0, {}, {}
local dirty, refreshPending, fullPending = {}, nil, nil
local entrances, raids, gates, gateCount = nil, {}, {}, 0
local rosterAsked, zonesOld = -1000, nil

local function Continent(map)
    local ok, cont = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0.5, 0.5))
    return ok and cont or nil
end

-- Where map "from" lies on map "to": from the map tree, else through world positions (cities such as Undercity)
local function MapRect(from, to)
    local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, from, to)
    if ok and l and r and t and b and r ~= l and b ~= t then return { l, r, t, b } end
    local okA, cont, a = pcall(C_Map.GetWorldPosFromMapPos, from, CreateVector2D(0, 0))
    local okZ, _, z = pcall(C_Map.GetWorldPosFromMapPos, from, CreateVector2D(1, 1))
    if not (okA and okZ and cont and a and z) or Continent(to) ~= cont then return false end
    local okP, _, p = pcall(C_Map.GetMapPosFromWorldPos, cont, a, to)
    local okQ, _, q = pcall(C_Map.GetMapPosFromWorldPos, cont, z, to)
    if not (okP and okQ and p and q) then return false end
    l, t = p:GetXY()
    r, b = q:GetXY()
    if r == l or b == t then return false end
    return { l, r, t, b }
end

local function Project(e, mapID)
    if e.m == mapID then return e.x, e.y end
    local byMap = rects[e.m]
    if not byMap then
        byMap = {}
        rects[e.m] = byMap
    end
    local r = byMap[mapID]
    if r == nil then
        r = MapRect(e.m, mapID)
        byMap[mapID] = r
    end
    if r then
        local x, y = r[1] + e.x * (r[2] - r[1]), r[3] + e.y * (r[4] - r[3])
        if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
    end
end

-- Zone name -> entrance of the dungeon or raid
local function Entrances()
    if not entrances then
        entrances = {}
        for i, d in ipairs(ns.ENTRANCES) do
            local gate = { m = d[1], x = d[2] / 1000, y = d[3] / 1000, n = 0 }
            gates[i] = gate
            for j = 4, #d do
                local name = C_Map.GetAreaInfo(abs(d[j]))
                if name then
                    entrances[name] = gate
                    if d[j] < 0 then raids[name] = true end
                end
            end
        end
    end
    return entrances
end

local function MyPos()
    local okI, inInstance = pcall(IsInInstance)
    if okI and C.Safe(inInstance) then return nil end
    local m = C.Safe(C_Map.GetBestMapForUnit("player"))
    if not m then return nil end
    local pos = C_Map.GetPlayerMapPosition(m, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    x, y = C.Safe(x), C.Safe(y)
    if not x or not y or (x == 0 and y == 0) then return nil end
    return m, floor(x * 1000 + 0.5), floor(y * 1000 + 0.5)
end

local function SeenOn(map)
    local m, x, y = MyPos()
    if not m then return false end
    mine.m, mine.x, mine.y = m, x / 1000, y / 1000
    return Project(mine, map) ~= nil
end

local function Watching(now)
    local any = false
    for map, untilT in pairs(watch) do
        if untilT > now then
            any = true
        else
            watch[map], sentOn[map] = nil, nil
        end
    end
    return any
end

-- force: send even if the dot did not move
local function Tick(force)
    local now = GetTime()
    if not S.opt.sharePos or not ns.guild or not Watching(now) then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    local m, x, y = MyPos()
    local seen, moved = false, force == true or (m ~= nil and m ~= lastMap)
    if m then
        mine.m, mine.x, mine.y = m, x / 1000, y / 1000
        for map in pairs(watch) do
            local vx, vy = Project(mine, map)
            if vx then
                seen = true
                local s = sentOn[map]
                if not s or abs(vx - s[1]) + abs(vy - s[2]) >= MOVE then moved = true end
            end
        end
    end
    if not seen then
        if lastMap then
            lastMap = nil
            ns.Comm.Hi("P")
        end
        return
    end
    if not moved then return end
    lastMap = m
    for map in pairs(watch) do
        local vx, vy = Project(mine, map)
        if vx then
            local s = sentOn[map]
            if s then s[1], s[2] = vx, vy else sentOn[map] = { vx, vy } end
        end
    end
    local t = { "P" }
    C.Put(t, m)
    C.Put(t, x)
    C.Put(t, y)
    ns.Comm.Hi(table.concat(t))
end

function P.OnQuery(text, isSelf)
    local map, now = C.Get(text, 2), GetTime()
    if not map then return end
    if S.opt.showPins then asked[map] = now end -- else ask again when they are shown
    if isSelf or not S.opt.sharePos then return end
    watch[map] = now + WATCH
    if not ticker then ticker = C_Timer.NewTicker(4, Tick) end
    if not forcePending and SeenOn(map) then
        forcePending = true
        C_Timer.After(0.3 + random() * 1.2, function()
            forcePending = nil
            Tick(true)
        end)
    end
end

function P.StopSharing()
    wipe(watch)
    wipe(sentOn)
    if ticker then ticker:Cancel(); ticker = nil end
    if lastMap then
        lastMap = nil
        ns.Comm.Hi("P")
    end
end

local function Schedule()
    if refreshPending or not WorldMapFrame or not WorldMapFrame:IsShown() then return end
    refreshPending = true
    C_Timer.After(1, function()
        refreshPending = nil
        if fullPending then P.Refresh() else P.Update() end
    end)
end

local function Touch(key)
    dirty[key] = true
    Schedule()
end

local function Changed()
    fullPending = true
    Schedule()
end

function P.OnPos(text, sender, isSelf)
    -- Hidden dots stay up to date while the map is open
    if isSelf or not S.opt.showPins and not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    local key = C.Key(sender)
    if not key then return end
    if #text == 1 then
        positions[key] = nil
        Touch(key)
        return
    end
    local m, p = C.Get(text, 2)
    local x, y
    x, p = C.Get(text, p)
    y, p = C.Get(text, p)
    if not (m and x and y) or x > 1000 or y > 1000 then return end
    local e = positions[key]
    if not e then
        e = {}
        positions[key] = e
    end
    e.m, e.x, e.y, e.t = m, x / 1000, y / 1000, GetTime()
    Touch(key)
end

-- The game already shows party and raid members on the map
local inGroup, groupDirty = {}, true

function P.GroupChanged()
    groupDirty = true
    Changed()
end

local function GroupKeys()
    if not groupDirty then return inGroup end
    groupDirty = false
    wipe(inGroup)
    local n = C.Safe(GetNumGroupMembers()) or 0
    if type(n) ~= "number" or n <= 0 then return inGroup end
    local raid = C.Safe(IsInRaid())
    local prefix, count = raid and "raid" or "party", raid and n or n - 1 -- party units exclude the player
    for i = 1, count do
        local key = C.UnitKey(prefix .. i)
        if key then inGroup[key] = true end
    end
    return inGroup
end

local function SomeoneToAsk()
    local roster, group = ns.G.Roster(), GroupKeys()
    for key, m in pairs(roster) do
        if m.online and key ~= ns.me and not group[key] and (S.HasData(key) or ns.Comm.online[key]) then
            return true
        end
    end
    return false
end

-- Ask when the last Q for this map, from anyone, is ASK_EVERY - ASK_CHECK seconds old
local function Ask()
    if not S.opt.showPins or not ns.guild or ns.inInstance then return end
    local map = WorldMapFrame:GetMapID()
    if not map then return end
    local now = GetTime()
    if now - (asked[map] or -100) < ASK_EVERY - ASK_CHECK then return end
    if not SomeoneToAsk() then return end
    asked[map] = now
    ns.Comm.Hi("Q" .. C.Num(map))
end

-- Members in a dungeon or raid send nothing, but the guild roster names their zone, as of the last request.
-- If that was too long ago, the symbols wait for the answer.
local function AskRoster()
    local now = GetTime()
    if now - rosterAsked < ROSTER_EVERY then return end
    if now - rosterAsked > ROSTER_EVERY * 2 then zonesOld = true end
    rosterAsked = now
    ns.G.Request()
    C_Timer.After(ROSTER_WAIT, function()
        zonesOld = nil
        if not viewTicker then return end
        ns.G.Roster()
        P.Update()
    end)
end

local function Poll()
    AskRoster()
    Ask()
end

local function CanvasScale()
    local sc = WorldMapFrame.ScrollContainer
    local s = sc and sc.GetCanvasScale and sc:GetCanvasScale() or 1
    if not s or s <= 0 then s = 1 end
    return s
end

function P.PinScale()
    local s = tonumber(S.opt.dotScale) or 100
    if s < SCALE_MIN then s = SCALE_MIN elseif s > SCALE_MAX then s = SCALE_MAX end
    return s
end

local function PinSize()
    return PIN * P.PinScale() / 100 / CanvasScale()
end

local function GateScale()
    return max(P.PinScale(), GATE_MIN) / 100 / CanvasScale()
end

-- For members in the zone of a dungeon by the guild roster. A position they sent themselves is newer.
local function IsInside(key, m, now)
    if not m.online or key == ns.me then return false end
    local e = positions[key]
    return not e or now - e.t > STALE
end

local function Overlap(p, q, size, shift)
    local dx, dy = q.px - p.px + shift, q.py - p.py + shift
    return dx * dx + dy * dy < size * size
end

local function ByZone(a, b)
    return a.zone < b.zone
end

-- Members under a pin by name: one list for overlapping dots, one per dungeon for overlapping symbols
local function Lists(p)
    local lists = {}
    if p.gate then
        local now, half = GetTime(), GateScale() / 2
        for key, m in pairs(ns.G.roster) do
            local gate = entrances[m.zone]
            local q = gate and gate.pin
            if q and q:IsShown() and Overlap(p, q, (p.size + q.size) * half, (q.size - p.size) * half)
                and IsInside(key, m, now) then
                local list = lists[m.zone]
                if not list then
                    list = { zone = m.zone }
                    lists[m.zone] = list
                    lists[#lists + 1] = list
                end
                list[#list + 1] = key
            end
        end
        sort(lists, ByZone)
    else
        local list, size = {}, PinSize()
        for key, q in pairs(pinOf) do
            if Overlap(p, q, size, 0) then list[#list + 1] = key end
        end
        lists[1] = list
    end
    for _, list in ipairs(lists) do sort(list) end
    return lists
end

local function MemberTip(key)
    GameTooltip:AddLine(ns.G.ClassName(key))
    ns.Views.RosterLine(GameTooltip, key)
    for _, l in ipairs(ns.Views.MemberLines(key)) do
        GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5])
    end
    local e = pinOf[key] and positions[key]
    if e then
        GameTooltip:AddLine(string.format(L["Position vor %d s"], floor(GetTime() - e.t)), 0.55, 0.55, 0.55)
    end
end

local function DotTip(list)
    local t = ns.G.TextColor()
    GameTooltip:AddLine(string.format(L["%d Mitglieder"], #list), t[1], t[2], t[3])
    for i = 1, min(#list, LIST_MAX) do GameTooltip:AddLine(ns.Views.NameLevel(list[i])) end
    return #list - LIST_MAX
end

local function GateTip(lists)
    local t, left, more = ns.G.TextColor(), GATE_LIST, 0
    for _, list in ipairs(lists) do
        local n = min(#list, left)
        local rows = floor((n + 1) / 2)
        GameTooltip:AddDoubleLine(list.zone, #list > 1 and string.format(L["%d Mitglieder"], #list) or "",
            t[1], t[2], t[3], 1, 1, 1)
        for i = 1, rows do
            GameTooltip:AddDoubleLine(ns.G.ClassName(list[i]), i + rows <= n and ns.G.ClassName(list[i + rows]) or "")
        end
        left, more = left - n, more + #list - n
    end
    return more
end

local function PinEnter(self)
    if self.gate then P.Update() end -- so the names match the number
    local lists = Lists(self)
    if not lists[1] or not self:IsShown() then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local more = 0
    if #lists == 1 and #lists[1] == 1 then
        MemberTip(lists[1][1])
    elseif self.gate then
        more = GateTip(lists)
    else
        more = DotTip(lists[1])
    end
    if more > 0 then GameTooltip:AddLine(string.format(L["und %d weitere"], more), 0.55, 0.55, 0.55) end
    if not ns.testMode then GameTooltip:AddLine(L["Rechtsklick: anflüstern oder einladen"], 0.55, 0.55, 0.55) end
    GameTooltip:Show()
end

local function PinLeave()
    GameTooltip:Hide()
end

-- Like the menu on a name in chat, but whispers through our window
local INVITES = { INVITE = PARTY_INVITE, SUGGEST_INVITE = SUGGEST_INVITE, REQUEST_INVITE = REQUEST_INVITE }

local function MemberMenu(desc, key)
    local m = ns.G.roster[key]
    desc:CreateButton(WHISPER, function() ns.UI.Whisper({ key }) end)
    if GroupKeys()[key] then return end
    local ok, kind = pcall(GetDisplayedInviteType, m and m.guid)
    kind = ok and C.Safe(kind)
    if not INVITES[kind] then -- the game's rule without its group data
        kind = IsInGroup() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) and "SUGGEST_INVITE"
            or "INVITE"
    end
    local name = m and m.name or key
    desc:CreateButton(INVITES[kind], function()
        if kind == "REQUEST_INVITE" then
            C_PartyInfo.RequestInviteFromUnit(name)
        else
            C_PartyInfo.InviteUnit(name)
        end
    end)
end

-- Several members: one submenu each
local function PinMenu(_, root, lists)
    local first, n = lists[1], 0
    if #lists == 1 and #first == 1 then
        root:CreateTitle(ns.G.ClassName(first[1]))
        MemberMenu(root, first[1])
        return
    end
    for _, list in ipairs(lists) do
        root:CreateTitle(list.zone or string.format(L["%d Mitglieder"], #list))
        for _, key in ipairs(list) do MemberMenu(root:CreateButton(ns.Views.NameLevel(key)), key) end
        n = n + #list
    end
    if n > LIST_MAX then root:SetScrollMode(LIST_MAX * 20) end
end

local function PinClick(self, button)
    if button ~= "RightButton" or ns.testMode then return end
    GameTooltip:Hide()
    local lists = Lists(self)
    -- A menu goes 500 levels above its owner, so a pin would push it past the 10000 cap
    if lists[1] then MenuUtil.CreateContextMenu(WorldMapFrame, PinMenu, lists) end
end

local function Drop(key)
    local p = pinOf[key]
    if not p then return end
    p:Hide()
    p:ClearAllPoints()
    pinOf[key] = nil
    pinCount = pinCount - 1
    pool[#pool + 1] = p
end

local function Release()
    for key in pairs(pinOf) do Drop(key) end
    for _, gate in ipairs(gates) do
        if gate.pin then gate.pin:Hide() end
    end
    gateCount = 0
end

-- White circle with a soft edge, 64 x 64
local DOT = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

-- Mipmapped and off the pixel grid, so it stays round when drawn small
local function Disc(p, sub)
    local t = p:CreateTexture(nil, "ARTWORK", nil, sub)
    t:SetTexture(DOT, nil, nil, "TRILINEAR")
    t:SetSnapToPixelGrid(false)
    t:SetTexelSnappingBias(0)
    return t
end

local function NewPin(canvas)
    local p = CreateFrame("Button", nil, canvas)
    p.edge = Disc(p, 0)
    p.edge:SetAllPoints()
    p.edge:SetVertexColor(0, 0, 0, 0.9)
    p.ring = Disc(p, 1)
    p.ring:SetPoint("CENTER")
    p.inner = Disc(p, 2)
    p.inner:SetPoint("CENTER")
    p.inner:SetVertexColor(0, 0, 0, 0.9)
    p:RegisterForClicks("RightButtonUp")
    p:SetScript("OnClick", PinClick)
    p:SetScript("OnEnter", PinEnter)
    p:SetScript("OnLeave", PinLeave)
    return p
end

local function SizePin(p, size)
    p:SetSize(size, size)
    p.ring:SetSize(size * 0.86, size * 0.86)
    p.inner:SetSize(size * 0.62, size * 0.62)
    p.dot:SetSize(size * 0.46, size * 0.46)
end

local function Acquire(canvas)
    local p = table.remove(pool)
    if not p then
        p = NewPin(canvas)
        p.dot = Disc(p, 3)
        p.dot:SetPoint("CENTER")
    end
    if p:GetParent() ~= canvas then p:SetParent(canvas) end
    return p
end

-- With room around it, or the pixel grid cuts more off one side of the disc than off the other
local function GateDisc(t, size)
    t:SetTexture(DOT, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR")
    t:SetTexCoord(-0.1, 1.1, -0.1, 1.1)
    t:ClearAllPoints()
    t:SetPoint("CENTER")
    t:SetSize(size * 1.2, size * 1.2)
end

local function NewGate(gate, canvas)
    local p = NewPin(canvas)
    p.red = Disc(p, 3)
    p.red:SetVertexColor(0.85, 0, 0, 1)
    p.num = p:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    p.gate, gate.pin = gate, p
    return p
end

-- Edge, ring and gap as on a dot, a little wider because these discs are softer
local function SizeGate(p, big)
    p.big, p.size, p.textSize = big, big and GATE or SMALL, big and GATE_TEXT or SMALL_TEXT
    p:SetSize(p.size, p.size)
    GateDisc(p.edge, p.size)
    GateDisc(p.ring, p.size - 2)
    GateDisc(p.inner, p.size - 5)
    GateDisc(p.red, p.size - 7)
    local font, _, flags = p.num:GetFont()
    p.num:SetFont(font, p.textSize, flags)
end

-- The game draws the view of the map from whole pixel to whole pixel, which moves everything in it by up to half
-- a pixel, except text. Returns the place that ends up on pixel n.
local function InView(n, low, size)
    local first, last = floor(low + 0.5), floor(low + size + 0.5)
    return last > first and low + (n - first) * size / (last - first) or n
end

-- Where the digits end in the font, which is 2048 high
local RIGHT = { [0] = 851, 623, 845, 855, 851, 864, 854, 855, 858, 858 }

-- Text is drawn on whole pixels. Returns how far the middle of a number is right of and above the pixel it is put on.
local function Middle(n, px)
    local left = (n == 1 or n > 9 and n < 20) and 0.125 or 0.03 -- the tip of a 1 is thin
    local right = floor(RIGHT[n % 10] * px / 32 + 0.5) / 64
    local step = n > 9 and floor(0.456 * px) + 1 or 0
    return (step + left * px + right) / 2 - floor((step + ceil(right)) / 2) - 1, 0.355 * px - floor(0.8153 * px + 0.5)
end

-- Symbols are scaled as a whole because of the number and have the entrance at their top left corner.
local function FitGates()
    if gateCount == 0 then return end
    local view, canvas, scale = WorldMapFrame.ScrollContainer, WorldMapFrame:GetCanvas(), GateScale()
    local _, height = GetPhysicalScreenSize()
    local all, one = height / 768 * view:GetEffectiveScale(), height / 768 * canvas:GetEffectiveScale() * scale
    local left, bottom, w, h = view:GetRect()
    if not left then left, bottom, w, h = 0, 0, 0, 0 end
    local x0, y0 = (canvas:GetLeft() or 0) / scale * one, (canvas:GetTop() or 0) / scale * one
    for _, gate in ipairs(gates) do
        local p = gate.pin
        if p and p:IsShown() then
            local dx, dy = Middle(gate.n, floor(p.textSize * one + 0.5))
            local x = floor(x0 + (p.px / scale + p.size / 2) * one - dx + 0.5)
            local y = floor(y0 - (p.py / scale + p.size / 2) * one - dy + 0.5)
            local cx, cy = InView(x + dx, left * all, w * all), InView(y + dy, bottom * all, h * all)
            p:SetScale(scale)
            p:SetPoint("CENTER", canvas, "TOPLEFT", (cx - x0) / one, (cy - y0) / one)
            p.num:SetPoint("CENTER", (x + 0.5 - cx) / one, (y + 0.5 - cy) / one - p.textSize / 2)
        end
    end
end

local ctx = {}
local function Context()
    if ns.inInstance or not WorldMapFrame or not WorldMapFrame:IsShown() or not S.opt.showPins or not ns.guild then
        return nil
    end
    local mapID, canvas = WorldMapFrame:GetMapID(), WorldMapFrame:GetCanvas()
    if not mapID or not canvas then return nil end
    ctx.mapID, ctx.canvas = mapID, canvas
    ctx.w, ctx.h = canvas:GetWidth(), canvas:GetHeight()
    ctx.size = PinSize()
    ctx.roster, ctx.group, ctx.gc, ctx.now = ns.G.roster, GroupKeys(), ns.G.Color(), GetTime()
    Entrances()
    return ctx
end

local function Place(key, c)
    local e = positions[key]
    local x, y
    if e and c.now - e.t <= STALE and not c.group[key] then x, y = Project(e, c.mapID) end
    if not x then
        Drop(key)
        return
    end
    local p = pinOf[key]
    if not p then
        p = Acquire(c.canvas)
        p.key = key
        local m = c.roster[key]
        local rc = m and m.class and RAID_CLASS_COLORS[m.class]
        if rc then
            p.dot:SetVertexColor(rc.r, rc.g, rc.b, 1)
        else
            p.dot:SetVertexColor(0.75, 0.75, 0.75, 1)
        end
        p.ring:SetVertexColor(c.gc[1], c.gc[2], c.gc[3], 1)
        SizePin(p, c.size)
        p:SetFrameLevel(PIN_LEVEL)
        p:Show()
        pinOf[key] = p
        pinCount = pinCount + 1
    end
    p.px, p.py = x * c.w, y * c.h
    p:SetPoint("CENTER", c.canvas, "TOPLEFT", p.px, -p.py)
end

-- One symbol per entrance with the number of members inside, big and red as soon as one of them is in a raid
local function PlaceGates(c)
    gateCount = 0
    for _, gate in ipairs(gates) do gate.n, gate.raid = 0, false end
    if not zonesOld then
        for key, m in pairs(c.roster) do
            local gate = entrances[m.zone]
            if gate and IsInside(key, m, c.now) then
                gate.n, gate.raid = gate.n + 1, raids[m.zone] or gate.raid
            end
        end
    end
    for i, gate in ipairs(gates) do
        local x, y
        if gate.n > 0 then x, y = Project(gate, c.mapID) end
        if x then
            local p, big = gate.pin or NewGate(gate, c.canvas), gate.raid or gate.n >= MANY
            if p.big ~= big then SizeGate(p, big) end
            p.px, p.py = x * c.w, y * c.h
            p.num:SetText(gate.n)
            p.ring:SetVertexColor(c.gc[1], c.gc[2], c.gc[3], 1)
            p.red:SetShown(gate.raid)
            p:SetFrameLevel(GATE_LEVEL + i) -- one each, so overlapping symbols do not mix
            p:Show()
            gateCount = gateCount + gate.n
        elseif gate.pin then
            gate.pin:Hide()
        end
    end
    FitGates()
end

function P.Refresh()
    Release()
    wipe(dirty)
    fullPending = nil
    local c = Context()
    if not c then return end
    for key, e in pairs(positions) do
        if c.now - e.t > STALE * 2 then positions[key] = nil else Place(key, c) end
    end
    PlaceGates(c)
end

function P.Update()
    local c = Context()
    if not c then return end
    for key in pairs(dirty) do Place(key, c) end
    wipe(dirty)
    for key in pairs(pinOf) do
        local e = positions[key]
        if not e or c.now - e.t > STALE then Drop(key) end
    end
    PlaceGates(c)
end

function P.Rescale()
    local size = PinSize()
    for _, p in pairs(pinOf) do SizePin(p, size) end
    FitGates()
end

function P.SetPinScale(v)
    v = floor((tonumber(v) or 100) / SCALE_STEP + 0.5) * SCALE_STEP
    if v < SCALE_MIN then v = SCALE_MIN elseif v > SCALE_MAX then v = SCALE_MAX end
    if v == S.opt.dotScale then return end
    S.opt.dotScale = v
    P.Rescale()
end

local EMBLEMS = "Interface\\GuildFrame\\GuildEmblemsLG_01" -- 16 x 16 emblems
local button, stack

local function PinButton() -- Blizzard's map pin button
    local mixin = WorldMapTrackingPinButtonMixin
    if not mixin or not WorldMapFrame.overlayFrames then return end
    for _, f in ipairs(WorldMapFrame.overlayFrames) do
        if f.OnLoad == mixin.OnLoad then return f end
    end
end

local function Paint()
    local t = ns.G.Tabard()
    local e = button.emblem
    if t then
        local x, y = (t.style % 16) / 16, floor(t.style / 16) / 16
        e:SetTexture(EMBLEMS)
        e:SetTexCoord(x, x + 1 / 16, y, y + 1 / 16)
        e:SetSize(22, 25) -- as in Blizzard's guild portrait: 56 x 64 on a 60 disc
    else
        e:SetTexture(ns.ICON)
        e:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        e:SetSize(19, 19)
    end
    if S.opt.showPins then
        local bg = t and t.bg or ns.G.Color()
        button.bg:SetVertexColor(bg[1], bg[2], bg[3], 1)
        if t then e:SetVertexColor(t.emblem[1], t.emblem[2], t.emblem[3], 1) else e:SetVertexColor(1, 1, 1, 1) end
        e:SetDesaturated(false)
    else
        button.bg:SetVertexColor(0.22, 0.22, 0.22, 1)
        e:SetVertexColor(0.6, 0.6, 0.6, 1)
        e:SetDesaturated(true)
    end
end

local function ButtonEnter(self)
    local t = ns.G.TextColor()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("CORE BAKERS", t[1], t[2], t[3])
    GameTooltip:AddLine(L["Gildenmitglieder auf der Weltkarte"] .. ": " .. (S.opt.showPins and L["an"] or L["aus"]), 1, 1, 1)
    if S.opt.showPins then
        GameTooltip:AddLine(string.format(L["Auf dieser Karte: %d"], pinCount + gateCount), 0.75, 0.75, 0.75)
    end
    GameTooltip:AddLine(L["Klicken: ein- oder ausblenden"], 0.55, 0.55, 0.55)
    GameTooltip:AddLine(string.format(L["Mausrad: Punkte größer oder kleiner (%d %%)"], P.PinScale()), 0.55, 0.55, 0.55)
    GameTooltip:Show()
end

local function ButtonWheel(self, delta)
    P.SetPinScale(P.PinScale() + delta * SCALE_STEP)
    if GameTooltip:GetOwner() == self then ButtonEnter(self) end
end

local function ButtonClick(self)
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    P.SetShowPins(not S.opt.showPins)
    if GameTooltip:GetOwner() == self then ButtonEnter(self) end
end

local function PlaceAlone()
    local anchor = GatherLiteWorldmapButton
    if not (anchor and anchor:IsShown()) then anchor = PinButton() end
    button:ClearAllPoints()
    if anchor and anchor:IsShown() then
        button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    else
        button:SetPoint("TOPLEFT", WorldMapFrame:GetCanvasContainer(), "TOPLEFT", 3, 0)
    end
end

local function MakeButton()
    stack = LibStub and LibStub("Krowi_WorldMapButtons-1.4", true)
    if stack and type(stack.Add) == "function" then
        local ok, b = pcall(stack.Add, stack, nil, "Button")
        if ok and b then button = b else stack = nil end
    else
        stack = nil
    end
    local b = button or CreateFrame("Button", nil, WorldMapFrame)
    button = b
    b.Refresh = function() end -- called by the button stack on map changes
    b:SetSize(32, 32)
    b:SetFrameStrata("HIGH")
    local pin = PinButton()
    if pin then b:SetFrameLevel(pin:GetFrameLevel()) end
    -- Disc from the guild portrait; (17, -16) is the center of the border ring
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetTexture("Interface\\GuildFrame\\GuildFrame")
    b.bg:SetTexCoord(0.63183594, 0.69238281, 0.61914063, 0.74023438)
    b.bg:SetSize(24, 24)
    b.bg:SetPoint("CENTER", b, "TOPLEFT", 17, -16)
    b.emblem = b:CreateTexture(nil, "ARTWORK")
    b.emblem:SetPoint("CENTER", b, "TOPLEFT", 17, -16)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    b:SetScript("OnClick", ButtonClick)
    b:SetScript("OnEnter", ButtonEnter)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", ButtonWheel)
    b:SetScript("OnLeave", PinLeave)
end

local function UpdateButton()
    if not button then
        if not ns.guild then return end
        MakeButton()
    end
    local show = ns.guild ~= nil
    if button:IsShown() ~= show then
        button:SetShown(show)
        if stack then pcall(stack.SetPoints) end
    end
    if not show then return end
    if not stack then PlaceAlone() end
    Paint()
end

function P.SetShowPins(v)
    S.opt.showPins = v and true or false
    if button then Paint() end
    if not v then
        if viewTicker then viewTicker:Cancel(); viewTicker = nil end
    elseif WorldMapFrame and WorldMapFrame:IsShown() and not ns.inInstance then
        Poll()
        if not viewTicker then viewTicker = C_Timer.NewTicker(ASK_CHECK, Poll) end
    end
    P.Refresh()
    ns.UI.MarkDirty()
end

local function MapChanged()
    if not S.opt.showPins or ns.inInstance then return end
    P.Refresh()
    if askPending then return end
    askPending = true
    C_Timer.After(1, function()
        askPending = nil
        if WorldMapFrame:IsShown() then Ask() end
    end)
end

local function OnShow()
    UpdateButton()
    if ns.inInstance or not S.opt.showPins then return end
    Poll()
    if not viewTicker then viewTicker = C_Timer.NewTicker(ASK_CHECK, Poll) end
    ns.G.Roster()
    P.Refresh()
end

local function OnHide()
    if viewTicker then viewTicker:Cancel(); viewTicker = nil end
    Release()
end

function P.Init()
    if P.hooked or not WorldMapFrame then return end
    P.hooked = true
    WorldMapFrame:HookScript("OnShow", OnShow)
    WorldMapFrame:HookScript("OnHide", OnHide)
    hooksecurefunc(WorldMapFrame, "OnMapChanged", MapChanged)
    hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", P.Rescale)
    hooksecurefunc(WorldMapFrame, "OnCanvasPanChanged", FitGates)
end

function P.Pause()
    wipe(watch)
    wipe(sentOn)
    lastMap = nil
    if ticker then ticker:Cancel(); ticker = nil end
    if viewTicker then viewTicker:Cancel(); viewTicker = nil end
    Release()
end

function P.Count()
    local n, now = 0, GetTime()
    for _, e in pairs(positions) do
        if now - e.t <= STALE then n = n + 1 end
    end
    return n
end
