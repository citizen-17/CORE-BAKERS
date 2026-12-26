-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local V = {}
ns.Views = V

local format, sort, concat, floor, max = string.format, table.sort, table.concat, math.floor, math.max
local GRAY, GREEN, RED = "|cff8c8c8c", "|cff40ff40", "|cffff5050"
local READY = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:14|t"
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:14:14|t "
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:14:14|t "
local INDENT = "|TInterface\\Common\\spacer:14:14|t "

local function Level(key)
    local m = ns.G.roster[key]
    return m and m.level or "?"
end

local function Name(key)
    if ns.G.Online(key) then return ns.G.ClassName(key) end
    return GRAY .. key .. "|r"
end

local function NameLevel(key)
    return Name(key) .. GRAY .. " (" .. tostring(Level(key)) .. ")|r"
end
V.NameLevel = NameLevel

-- Zone of an online member, from the last roster update
local function Where(key)
    local m = ns.G.roster[key]
    if not (m and m.online) then return L["offline"] end
    return m.zone and m.zone ~= "" and m.zone or L["online"]
end

local function OnlineFirst(a, b)
    local oa, ob = ns.G.Online(a), ns.G.Online(b)
    if oa ~= ob then return oa end
    return a < b
end

-- Rows carry on (online), sv (column value) and nm (name) for sorting
local function Asc(a, b)
    if a.sv ~= b.sv then return a.sv < b.sv end
    if a.on ~= b.on then return a.on end
    return a.nm < b.nm
end

local function Desc(a, b)
    if a.sv ~= b.sv then return a.sv > b.sv end
    if a.on ~= b.on then return a.on end
    return a.nm < b.nm
end

local function Standard(a, b)
    if a.on ~= b.on then return a.on end
    if a.sv ~= b.sv then return a.sv > b.sv end
    return a.nm < b.nm
end

local function Order(col, desc)
    if not col then return Standard end
    return desc and Desc or Asc
end

local function RosterLine(tt, key)
    local m = ns.G.roster[key]
    if not m then return end
    local line = format(L["Stufe %s"], tostring(m.level or "?"))
    if m.zone and m.zone ~= "" then line = line .. "  " .. m.zone end
    tt:AddLine(line, 1, 1, 1)
    if not m.online then tt:AddLine(L["offline"], 0.55, 0.55, 0.55) end
end
V.RosterLine = RosterLine

-- Tooltip lines: { text, r, g, b, wrap }
function V.MemberLines(key)
    local G = ns.G
    local out = {}
    local profs = S.Profs(key)
    local parts = {}
    for _, p in ipairs(profs or {}) do
        if ns.PROF_NAME[p.line] then parts[#parts + 1] = format("%s %d", ns.ProfName(p.line), p.rank or 0) end
    end
    if #parts > 0 then
        out[#out + 1] = { concat(parts, ", "), 1, 0.82, 0, true }
    elseif not profs and S.opt.notes then
        local info = G.NoteInfo(G.roster[key])
        if info and info.profs then
            for line in pairs(info.profs) do parts[#parts + 1] = ns.ProfName(line) end
            sort(parts)
            out[#out + 1] = { format(L["laut Notiz: %s"], concat(parts, ", ")), 0.75, 0.75, 0.75, true }
        end
    end
    local g = G.GroupOf(key)
    if g then
        local text
        if g.main == key then
            local alts = {}
            for i = 2, #g.keys do alts[#alts + 1] = NameLevel(g.keys[i]) end
            text = format(L["Twinks: %s"], concat(alts, ", "))
        else
            text = format(L["Twink von %s"], NameLevel(g.main))
        end
        if g.note and not g.addon then text = text .. GRAY .. " " .. L["(laut Notiz)"] .. "|r" end
        out[#out + 1] = { text, 0.6, 0.8, 1, true }
    end
    local mask = S.Keys(key)
    if mask and mask > 0 then
        local keys = {}
        for _, k in ipairs(ns.KEY_LIST) do
            if S.HasBit(mask, k.bit) then keys[#keys + 1] = k.short end
        end
        if #keys > 0 then
            out[#out + 1] = { format(L["Schlüssel: %s"], concat(keys, ", ")), 0.4, 1, 0.4, true }
        end
    end
    return out
end

-- /who result line, also from shift-clicking a name in chat: alts get their main
function V.WhoFilter(_, _, msg, ...)
    local guild = ns.guild
    if not guild or ns.inInstance or type(msg) ~= "string" then return false end
    local name = msg:match("^|Hplayer:([^:|]+)|h")
    if not name or not msg:find("<" .. guild .. "> - ", 1, true) then return false end
    local key = C.Key(name)
    local g = key and ns.G.GroupOf(key)
    if not g or g.main == key then return false end
    local add = " (" .. format(L["Twink von %s"], ns.G.ClassName(g.main)) .. ")"
    if g.note and not g.addon then add = add .. GRAY .. " " .. L["(laut Notiz)"] .. "|r" end
    return false, msg .. add, ...
end

-- Right-click on a row opens the whisper window (UI.lua), which skips own characters
local function Whisperable(keys)
    for _, k in ipairs(keys) do
        if not S.OwnInGuild(k) then return true end
    end
    return false
end

local function WhisperHint(tt, show)
    if show and not ns.testMode then tt:AddLine(L["Rechtsklick: anflüstern"], 0.55, 0.55, 0.55) end
end

local function MemberTip(tt, d)
    tt:AddLine(ns.G.ClassName(d.key))
    RosterLine(tt, d.key)
    for _, l in ipairs(V.MemberLines(d.key)) do tt:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    if d.unread then tt:AddLine(L["Die Rezepte kommen, sobald das Berufsfenster einmal geöffnet wurde."], 0.55, 0.55, 0.55, true) end
    if d.click then tt:AddLine(L["Klick: Rezepte auf- und zuklappen"], 0.55, 0.55, 0.55) end
    WhisperHint(tt, not S.OwnInGuild(d.key))
end

local function MemberValue(e, col)
    if col == 1 then return e.key end
    if col == 3 then return e.n or -1 end
    return e.rank or -1
end

-- First four crafters, online first; keys come sorted by name from the recipe index
local onl, off = {}, {}
local function CraftersLine(keys)
    local nOn, nOff = 0, 0
    for _, k in ipairs(keys) do
        if ns.G.Online(k) then
            if nOn < 4 then nOn = nOn + 1; onl[nOn] = k end
        elseif nOff < 4 then
            nOff = nOff + 1; off[nOff] = k
        end
    end
    local parts = {}
    for i = 1, nOn do parts[#parts + 1] = Name(onl[i]) end
    for i = 1, nOff do
        if #parts >= 4 then break end
        parts[#parts + 1] = Name(off[i])
    end
    local text = concat(parts, ", ")
    if #keys > #parts then text = text .. GRAY .. format(" +%d", #keys - #parts) .. "|r" end
    return text
end

local function OnlineCount(keys)
    local n = 0
    for _, k in ipairs(keys) do
        if ns.G.Online(k) then n = n + 1 end
    end
    return n
end

local function RecipeCells(d)
    local online = OnlineCount(d.keys)
    return { (d.sub and INDENT or "") .. d.name, CraftersLine(d.keys),
        (online > 0 and GREEN or GRAY) .. format(L["%d von %d online"], online, #d.keys) .. "|r" }
end

-- For G.SearchRecipes: by name, or by crafters or online crafters and then online first
local function RecipeRank(col, desc)
    local sign = desc and -1 or 1
    if col == 1 then return function(place) return sign * place end end
    return function(_, keys)
        local online = OnlineCount(keys)
        return sign * (col == 2 and #keys or online) * 2 + (online > 0 and 0 or 1)
    end
end

local function ToggleProf(d)
    if type(S.opt.collapsed) ~= "table" then S.opt.collapsed = {} end
    S.opt.collapsed[d.line] = not S.opt.collapsed[d.line] or nil
    ns.UI.Refresh()
end

local function Remaining(left)
    if left < 3600 then return format(L["in %d Min."], math.ceil(left / 60)) end
    return format(L["in %d h"], math.ceil(left / 3600))
end

-- Other addons add their lines here too
function V.SpellTip(tt, id)
    return pcall(tt.SetSpellByID, tt, id)
end

-- Cooldown recipes list online crafters first, then by ready time; unknown ones last
local function CrafterLines(tt, d)
    tt:AddLine(" ")
    tt:AddLine(L["Hergestellt von:"], 1, 0.82, 0)
    local group, now = ns.CD_GROUP[d.id], S.Now()
    local sorted, ready = {}, {}
    for i, k in ipairs(d.keys) do
        sorted[i] = k
        local cd = group and S.Cooldowns(k)
        if cd and cd[group] then ready[k] = max(cd[group], now) end
    end
    sort(sorted, function(a, b)
        local ra, rb = ready[a] or math.huge, ready[b] or math.huge
        if ra ~= rb and ns.G.Online(a) == ns.G.Online(b) then return ra < rb end
        return OnlineFirst(a, b)
    end)
    for i = 1, math.min(12, #sorted) do
        local k = sorted[i]
        local on = ns.G.Online(k)
        local text = Where(k)
        local r, g, b = 0.55, 0.55, 0.55
        if on then r, g, b = 0.3, 1, 0.3 end
        if group then -- green only for ready and online
            local at, state = ready[k], L["bereit"]
            if not at then
                state = L["unbekannt"]
                if on then r, g, b = 1, 1, 1 end
            elseif at > now then
                state = Remaining(at - now)
                if on then r, g, b = 1, 0.82, 0 end
            end
            text = state .. ", " .. text
        end
        tt:AddDoubleLine(ns.G.ClassName(k), text, 1, 1, 1, r, g, b)
    end
    if #sorted > 12 then tt:AddLine(format(L["und %d weitere"], #sorted - 12), 0.55, 0.55, 0.55) end
    WhisperHint(tt, Whisperable(d.keys))
    tt:AddLine(L["Shift-Klick auf den Namen: im Chat verlinken"], 0.55, 0.55, 0.55)
end

local function RecipeTip(tt, d)
    if not V.SpellTip(tt, d.id) then tt:AddLine(d.name) end
    CrafterLines(tt, d)
    -- The game fills the tooltip again once item data has loaded, without our lines
    local info = tt:GetPrimaryTooltipInfo()
    if not info then return end
    info.rebuildPostCall = function()
        CrafterLines(tt, d)
        tt:Show()
    end
end

local opened = {} -- the crafter whose recipes are listed: key and line

local function IsOpen(d) return d.key == opened.key and d.line == opened.line end

-- One crafter at a time
local function ToggleMember(d)
    opened.key, opened.line = not IsOpen(d) and d.key or nil, d.line
    ns.UI.RefreshAround(d)
end

local function MemberCells(d)
    local e, recipes = d.e, ""
    if e.note then return { Name(e.key), GRAY .. L["laut Notiz"] .. "|r", "" } end
    if e.n > 0 then
        recipes = (IsOpen(d) and MINUS or PLUS) .. format(L["%d Rezepte"], e.n)
    elseif not e.scanned then
        recipes = GRAY .. L["Rezepte unbekannt"] .. "|r"
        d.unread = true
    end
    return { Name(e.key), format("%d/%d", e.rank or 0, e.max or 0), recipes }
end

local MAX_HITS = 100

-- Searching for "slacker" lists the members who do not show the guild tabard
local function Slackers()
    local G = ns.G
    local _, order = G.Roster()
    local list, unknown, online = {}, 0, 0
    for _, key in ipairs(order) do
        local shown = S.Tabard(key)
        if shown == false then
            list[#list + 1] = key
            if G.Online(key) then online = online + 1 end
        elseif shown == nil then
            unknown = unknown + 1
        end
    end
    sort(list, OnlineFirst)
    local count = #list == 1 and L["1 Mitglied"] or format(L["%d Mitglieder"], #list)
    local data = { { header = true, c = { G.TextColor().hex .. L["Slacker"] .. "|r", count,
        (online > 0 and GREEN or GRAY) .. format(L["%d online"], online) .. "|r" } } }
    for _, key in ipairs(list) do
        data[#data + 1] = { c = { Name(key), GRAY .. L["ohne Gildenwappenrock"] .. "|r", RED .. L["kein Loot"] .. "|r" },
            key = key, tip = MemberTip }
    end
    if #list == 0 then data[#data + 1] = { c = { GRAY .. L["Keine Slacker."] .. "|r" } } end
    if unknown > 0 then
        data[#data + 1] = { c = { GRAY .. format(L["%d ohne Angabe (kein oder älteres CORE BAKERS)"], unknown) .. "|r" } }
    end
    return data
end

-- Rows have their texts in c or make them with fill once they are on screen
local function BuildProf(q, col, desc)
    local G = ns.G
    local ix = G.Crafters()
    local ql = q ~= "" and C.Lower(q) or nil
    local footer = format(L["Per Addon: %d, laut Notiz: %d"], ix.addon, ix.notes)
    if ql == "slacker" then return Slackers(), footer end
    local cmp = Order(col, desc)
    local accent = G.TextColor().hex
    local closed = type(S.opt.collapsed) == "table" and S.opt.collapsed or nil
    local data = {}
    for _, line in ipairs(ns.PROF_ORDER) do
        local list = ix.byLine[line]
        local name = list and ns.ProfName(line)
        if list and (not ql or C.Lower(name):find(ql, 1, true)) then
            local shut = closed and closed[line]
            local online = 0
            for _, e in ipairs(list) do
                e.on = G.Online(e.key) and true or false
                if e.on then online = online + 1 end
                if not shut then e.nm, e.sv = e.key, MemberValue(e, col or 2) end
            end
            local count = #list == 1 and L["1 Mitglied"] or format(L["%d Mitglieder"], #list)
            data[#data + 1] = { header = true, line = line, click = ToggleProf,
                c = { (shut and PLUS or MINUS) .. accent .. name .. "|r", count,
                    (online > 0 and GREEN or GRAY) .. format(L["%d online"], online) .. "|r" } }
            if not shut then
                sort(list, cmp)
                for _, e in ipairs(list) do
                    local d = { e = e, key = e.key, line = line, fill = MemberCells, tip = MemberTip,
                        click = (e.n or 0) > 0 and ToggleMember or nil }
                    data[#data + 1] = d
                    if d.click and IsOpen(d) then
                        data.links = true
                        for _, r in ipairs(G.RecipesOf(e.key, line)) do
                            r.sub, r.fill, r.tip = e.key, RecipeCells, RecipeTip
                            data[#data + 1] = r
                        end
                    end
                end
            end
        end
    end
    if ql then
        local res, total = G.SearchRecipes(q, MAX_HITS, col and RecipeRank(col, desc))
        if total > 0 then
            data[#data + 1] = { header = true, c = { accent .. L["Rezepte"] .. "|r", format(L["%d Treffer"], total) } }
            data.links = true
            for _, r in ipairs(res) do
                r.fill, r.tip = RecipeCells, RecipeTip
                data[#data + 1] = r
            end
            if total > MAX_HITS then
                data[#data + 1] = { c = { GRAY .. format(L["%d weitere Treffer: Suchbegriff genauer fassen"], total - MAX_HITS) .. "|r" } }
            end
        end
        if #data == 0 then data[1] = { c = { GRAY .. L["Nichts gefunden."] .. "|r" } } end
    elseif #data == 0 then
        data[1] = { c = { GRAY .. L["Noch keine Berufe bekannt."] .. "|r" } }
    end
    return data, footer
end

local function GroupTip(tt, d)
    local g = d.group
    tt:AddLine(ns.G.ClassName(g.main))
    for _, key in ipairs(g.keys) do
        tt:AddDoubleLine(NameLevel(key), Where(key), 1, 1, 1, 0.75, 0.75, 0.75)
    end
    if g.note then tt:AddLine(L["Teils aus Gildennotizen erkannt."], 0.55, 0.55, 0.55, true) end
    WhisperHint(tt, Whisperable(g.keys))
end

local function AltValue(g, col)
    if col == 1 then return g.main end
    if col == 2 then return #g.keys end
    return g.addon and 1 or 0
end

local function BuildAlts(q, col, desc)
    local groups = ns.G.Groups()
    local ql = q ~= "" and C.Lower(q) or nil
    local list, n, viaAddon, viaNote = {}, 0, 0, 0
    for _, g in ipairs(groups) do
        if #g.keys > 1 then
            n = n + 1
            if g.addon then viaAddon = viaAddon + 1 else viaNote = viaNote + 1 end
            local match = not ql
            if ql then
                for _, k in ipairs(g.keys) do
                    if C.Lower(k):find(ql, 1, true) then match = true break end
                end
            end
            if match then list[#list + 1] = g end
        end
    end
    for _, g in ipairs(list) do
        g.on, g.nm, g.sv = ns.G.GroupOnline(g), g.main, col and AltValue(g, col) or 0
    end
    sort(list, Order(col, desc))
    local data = {}
    for _, g in ipairs(list) do
        local alts = {}
        for i = 2, #g.keys do alts[#alts + 1] = NameLevel(g.keys[i]) end
        local src = g.addon and L["Addon"] or (GRAY .. L["Notiz"] .. "|r")
        if g.addon and g.note then src = src .. GRAY .. " + " .. L["Notiz"] .. "|r" end
        data[#data + 1] = { c = { NameLevel(g.main), concat(alts, ", "), src }, group = g, tip = GroupTip }
    end
    if #data == 0 then
        data[1] = { c = { GRAY .. (ql and L["Nichts gefunden."] or L["Noch keine Twinks bekannt."]) .. "|r" } }
    end
    return data, format(L["%d Spieler mit Twinks (%d per Addon, %d laut Notiz)"], n, viaAddon, viaNote)
end

local function KeysTip(tt, d)
    tt:AddLine(ns.G.ClassName(d.key))
    RosterLine(tt, d.key)
    for _, k in ipairs(ns.KEY_LIST) do
        local has = S.HasBit(d.mask, k.bit)
        tt:AddDoubleLine(k.name, has and L["ja"] or L["nein"], 1, 1, 1, has and 0.3 or 0.6, has and 1 or 0.6, has and 0.3 or 0.6)
    end
    WhisperHint(tt, not S.OwnInGuild(d.key))
end

local function KeyValue(r, col)
    if col == 1 then return r.key end
    local k = ns.KEY_LIST[col - 1]
    return (k and S.HasBit(r.mask, k.bit)) and 1 or 0
end

local function KeyCells(d)
    local c = { Name(d.key) }
    for j, k in ipairs(ns.KEY_LIST) do c[j + 1] = S.HasBit(d.mask, k.bit) and READY or (GRAY .. "-|r") end
    return c
end

local function BuildKeys(q, col, desc)
    local G = ns.G
    local _, order = G.Roster()
    local ql = q ~= "" and C.Lower(q) or nil
    local data, counts = {}, {}
    for _, key in ipairs(order) do
        local mask = S.Keys(key)
        if mask and (not ql or C.Lower(key):find(ql, 1, true)) then
            local r = { key = key, mask = mask, on = G.Online(key) and true or false, nm = key, fill = KeyCells, tip = KeysTip }
            r.sv = col and KeyValue(r, col) or 0
            data[#data + 1] = r
            for j, k in ipairs(ns.KEY_LIST) do
                if S.HasBit(mask, k.bit) then counts[j] = (counts[j] or 0) + 1 end
            end
        end
    end
    sort(data, Order(col, desc))
    if #data == 0 then
        data[1] = { c = { GRAY .. (ql and L["Nichts gefunden."] or L["Noch keine Schlüssel bekannt."]) .. "|r" } }
    end
    local parts = {}
    for j, k in ipairs(ns.KEY_LIST) do parts[#parts + 1] = format("%s %d", k.short, counts[j] or 0) end
    return data, concat(parts, ", ")
end

local BOX = 24

local function TipEnter(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
    GameTooltip:Show()
end

local function AddCheck(frame, x, y, text, tip, get, set)
    local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    cb:SetSize(BOX, BOX)
    cb:SetPoint("TOPLEFT", x, y)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    cb:SetHitRectInsets(0, -floor(label:GetStringWidth() + 8), 0, 0)
    cb.get, cb.tip = get, tip
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        V.RefreshOptions(frame)
    end)
    cb:SetScript("OnEnter", TipEnter)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.checks[#frame.checks + 1] = cb
    return y - BOX - 4
end

-- get() returns value, min, max, step
local function AddStepper(frame, x, y, text, tip, get, set, fmt)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y - 5)
    label:SetText(text)
    local minus = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    minus:SetSize(24, 20)
    minus:SetPoint("LEFT", label, "RIGHT", 10, 0)
    minus:SetText("-")
    local value = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    value:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    value:SetWidth(52)
    local plus = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    plus:SetSize(24, 20)
    plus:SetPoint("LEFT", value, "RIGHT", 4, 0)
    plus:SetText("+")
    local function change(dir)
        local v, _, _, step = get()
        set(v + dir * step)
        V.RefreshOptions(frame)
    end
    minus:SetScript("OnClick", function() change(-1) end)
    plus:SetScript("OnClick", function() change(1) end)
    for _, b in ipairs({ minus, plus }) do
        b.tip = tip
        b:SetScript("OnEnter", TipEnter)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    frame.steppers[#frame.steppers + 1] = { value = value, minus = minus, plus = plus, get = get, fmt = fmt }
    return y - BOX - 4
end

local function Heading(frame, x, y, text)
    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    frame.heads[#frame.heads + 1] = fs
    return y - 20
end

function V.BuildOptions(frame)
    frame.built = true
    frame.checks, frame.mains, frame.heads, frame.steppers = {}, {}, {}, {}
    local col2 = floor((frame:GetWidth() or 600) / 2) + 10
    if col2 < 280 then col2 = 300 end

    local y = Heading(frame, 4, -6, L["Teilen mit der Gilde"])
    y = AddCheck(frame, 4, y, L["Twinks verknüpfen"],
        L["Deine Charaktere in dieser Gilde erscheinen als ein Spieler mit Main und Twinks. Aus: jeder Charakter steht für sich."],
        function() return S.opt.shareAlts end,
        function(v) S.opt.shareAlts = v; ns.Collect.ShareAltsChanged() end)
    y = AddCheck(frame, 4, y, L["Meine Position auf der Weltkarte"],
        L["Nur solange ein Gildenmitglied die Weltkarte offen hat, nie in Instanzen."],
        function() return S.opt.sharePos end,
        function(v) S.opt.sharePos = v; if not v then ns.Map.StopSharing() end end)
    y = Heading(frame, 4, y - 8, L["Anzeigen"])
    y = AddCheck(frame, 4, y, L["Gildenmitglieder auf der Weltkarte"], nil,
        function() return S.opt.showPins end,
        function(v) ns.Map.SetShowPins(v) end)
    y = AddStepper(frame, 4 + BOX + 2, y, L["Größe der Punkte"],
        L["Wie groß die Punkte der Gildenmitglieder auf der Weltkarte sind. Geht auch mit dem Mausrad über dem CORE-BAKERS-Knopf am Kartenrand."],
        ns.Map.PinScale, ns.Map.SetPinScale, "%d %%")
    y = AddCheck(frame, 4, y, L["Zeilen im Tooltip der Gildenliste"], nil,
        function() return S.opt.tooltip end,
        function(v) S.opt.tooltip = v end)
    y = AddCheck(frame, 4, y, L["Gildennotizen auswerten"],
        L["Für Mitglieder ohne Addon: Herstellberufe (z. B. \"BS\", \"Ingi\", \"VZ\") und Twinks (Vorname des Mains in der Notiz)."],
        function() return S.opt.notes end,
        function(v) S.opt.notes = v; ns.OnData() end)

    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(160, 22)
    b:SetPoint("TOPLEFT", 8, y - 10)
    b:SetText(L["Jetzt abgleichen"])
    b:SetScript("OnClick", function() ns.Comm.SyncNow() end)

    Heading(frame, col2, -6, L["Mein Main"])
    frame.mainHint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.mainHint:SetPoint("TOPLEFT", col2, -24)
    frame.mainHint:SetWidth(max(200, (frame:GetWidth() or 600) - col2 - 10))
    frame.mainHint:SetJustifyH("LEFT")
    frame.mainHint:SetText(L["Automatisch: dein Charakter mit der höchsten Stufe."])
    frame.col2 = col2
end

local function MainChoices()
    local out = { false } -- false: automatic
    for _, key in ipairs(S.OwnKeys()) do out[#out + 1] = key end
    return out
end

function V.RefreshOptions(frame)
    local t = ns.G.TextColor()
    for _, fs in ipairs(frame.heads) do fs:SetTextColor(t[1], t[2], t[3]) end
    for _, cb in ipairs(frame.checks) do
        local ok, on = pcall(cb.get)
        cb:SetChecked(ok and on and true or false)
    end
    for _, st in ipairs(frame.steppers) do
        local v, lo, hi = st.get()
        st.value:SetText(format(st.fmt, v))
        st.minus:SetEnabled(v > lo)
        st.plus:SetEnabled(v < hi)
    end
    local choices = MainChoices()
    local current = ns.guild and S.db.main[ns.guild] or nil
    local y = -44
    for i, key in ipairs(choices) do
        local rb = frame.mains[i]
        if not rb then
            rb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
            rb:SetSize(20, 20)
            rb.label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            rb.label:SetPoint("LEFT", rb, "RIGHT", 4, 1)
            rb:SetScript("OnClick", function(self)
                ns.Collect.SetMain(self.key or nil)
                V.RefreshOptions(frame)
            end)
            frame.mains[i] = rb
        end
        rb.key = key
        rb:ClearAllPoints()
        rb:SetPoint("TOPLEFT", frame.col2, y)
        rb.label:SetText(key and NameLevel(key) or L["Automatisch"])
        rb:SetHitRectInsets(0, -floor(rb.label:GetStringWidth() + 8), 0, 0)
        rb:SetChecked((key or nil) == current)
        rb:SetEnabled(S.opt.shareAlts and true or false)
        rb.label:SetAlpha(S.opt.shareAlts and 1 or 0.5)
        rb:Show()
        rb.label:Show()
        y = y - 22
    end
    for i = #choices + 1, #frame.mains do
        frame.mains[i]:Hide()
        frame.mains[i].label:Hide()
    end
end

function V.Stats()
    local st = ns.Comm.stats
    local g = S.G()
    return format(L["Diese Sitzung: %d Nachrichten gesendet (%.1f KB), %d empfangen (%.1f KB), gespeichert: %d Mitglieder"],
        st.sentN, st.sentB / 1024, st.recvN, st.recvB / 1024, g and g.n or 0)
end

-- first: direction of the first click per column, true = descending. tips: heading tooltips.
local KEY_COLS, KEY_TITLES, KEY_FIRST, KEY_TIPS = { { x = 0, w = 0.34 } }, { L["Name"] }, { false }, { L["Name"] }
do
    local w = (1 - 0.34) / math.max(1, #ns.KEY_LIST)
    for j, k in ipairs(ns.KEY_LIST) do
        KEY_COLS[j + 1] = { x = 0.34 + (j - 1) * w, w = w, j = "CENTER" }
        KEY_TITLES[j + 1], KEY_FIRST[j + 1], KEY_TIPS[j + 1] = k.short, true, k.name
    end
end

V.order = { "prof", "alts", "keys", "opt" }
V.views = {
    prof = {
        title = L["Berufe"], build = BuildProf, search = L["Rezept eingeben, um zu sehen, wer es herstellen kann"],
        cols = { { x = 0, w = 0.38 }, { x = 0.38, w = 0.40 }, { x = 0.78, w = 0.22 } },
        titles = { L["Name / Rezept"], L["Stufe / Hersteller"], L["Rezepte / online"] },
        first = { false, true, true },
    },
    alts = {
        title = L["Twinks"], build = BuildAlts, search = L["Name suchen..."],
        cols = { { x = 0, w = 0.30 }, { x = 0.30, w = 0.56 }, { x = 0.86, w = 0.14 } },
        titles = { L["Main"], L["Twinks"], L["Quelle"] },
        first = { false, true, true },
    },
    keys = {
        title = L["Schlüssel"], build = BuildKeys, search = L["Name suchen..."],
        cols = KEY_COLS, titles = KEY_TITLES, first = KEY_FIRST, tips = KEY_TIPS,
    },
    opt = { title = L["Optionen"], options = true },
}
