-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local ADDON, ns = ...
local C, S, L = ns.C, ns.S, ns.L

function ns.Print(fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    DEFAULT_CHAT_FRAME:AddMessage("|cffe0a040CORE BAKERS|r: " .. text)
end

function ns.OnData()
    ns.G.dataGen = ns.G.dataGen + 1
    ns.UI.MarkDirty()
end

local frame = CreateFrame("Frame")
local selfTimer, pruned, startLater
local Report

-- ns.me starts from UnitName; the roster entry with our GUID replaces it
local function AdoptSelfKey(key)
    if not key or key == ns.me then return end
    local db = S.db
    if ns.me and db.chars[ns.me] then
        if not db.chars[key] then db.chars[key] = db.chars[ns.me] end
        db.chars[ns.me] = nil
    end
    ns.me = key
end

local function Ready()
    if selfTimer then selfTimer:Cancel(); selfTimer = nil end
    if not ns.me or not ns.guild then return end
    S.Char(ns.me)
    ns.UI.UpdateTab()
    if ns.inInstance then -- wait until the instance is left
        startLater = true
        return
    end
    ns.Collect.ScanAll()
    ns.Comm.Start()
end

local function UpdateGuild()
    local name
    if IsInGuild() then name = C.Safe((GetGuildInfo("player"))) end
    if name == ns.guild then return end
    ns.guild = name
    ns.Comm.Reset()
    ns.G.ResetColor()
    pruned = nil
    if ns.me then ns.Collect.ScanMeta() end
    if not name then
        ns.UI.UpdateTab()
        return
    end
    ns.G.MarkDirty()
    if not ns.inInstance then ns.G.Request() end
    if selfTimer then selfTimer:Cancel() end
    selfTimer = C_Timer.NewTimer(20, Ready) -- in case the roster never arrives
end

local function OnRoster()
    ns.G.MarkDirty()
    if ns.guild and (selfTimer or not pruned) then
        ns.G.Rebuild()
        if ns.G.complete then
            AdoptSelfKey(ns.G.selfKey)
            if selfTimer then Ready() end
            if not pruned then
                pruned = true
                S.Prune(ns.G.roster)
            end
        end
    end
    ns.UI.MarkDirty()
end

-- Unregistered in instances, where they fire a lot or are not needed
local INSTANCE_EVENTS = { "CHAT_MSG_ADDON", "GUILD_ROSTER_UPDATE", "SKILL_LINES_CHANGED", "GROUP_ROSTER_UPDATE",
    "PLAYER_EQUIPMENT_CHANGED", "TRANSMOGRIFY_SUCCESS", "TRANSMOG_DISPLAYED_OUTFIT_CHANGED" }

local function UpdateInstance()
    local ok, inside = pcall(IsInInstance)
    inside = ok and C.Safe(inside) and true or false
    if inside == ns.inInstance then return end
    ns.inInstance = inside
    if inside then
        ns.instanceSince = S.Now()
        for _, e in ipairs(INSTANCE_EVENTS) do pcall(frame.UnregisterEvent, frame, e) end
        ns.Comm.Pause(true)
        ns.Map.Pause()
        return
    end
    for _, e in ipairs(INSTANCE_EVENTS) do pcall(frame.RegisterEvent, frame, e) end -- unknown events throw
    ns.Map.GroupChanged()
    ns.Comm.Pause(false)
    if startLater then -- start as after a login, no catch-up
        startLater, ns.instanceSince = nil, nil
        ns.G.MarkDirty()
        ns.G.Request()
        if selfTimer then selfTimer:Cancel() end
        selfTimer = C_Timer.NewTimer(20, Ready)
        return
    end
    if ns.instanceSince then
        ns.G.MarkDirty()
        ns.G.Request()
        ns.Collect.ProfsLater()
        ns.Collect.TabardLater()
        ns.Comm.CatchUp(ns.instanceSince - 60)
        ns.instanceSince = nil
    end
end

local handlers = {}

handlers.ADDON_LOADED = function(name)
    if name == ADDON then
        S.Init()
    elseif name == "Blizzard_Communities" then
        ns.UI.InitCommunities()
    elseif name == "Blizzard_WorldMap" then
        ns.Map.Init()
    end
end

handlers.PLAYER_LOGIN = function()
    C.InitRealm()
    ns.me = C.UnitKey("player")
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, ns.PREFIX)
    end
    ns.Map.Init()
    ns.UI.InitCommunities()
    for _, e in ipairs({ "PLAYER_GUILD_UPDATE", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
        "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
        frame:RegisterEvent(e)
    end
    pcall(frame.RegisterEvent, frame, "NEW_RECIPE_LEARNED")
    pcall(frame.RegisterEvent, frame, "TRADE_SKILL_DATA_SOURCE_CHANGED")
    UpdateInstance() -- registers INSTANCE_EVENTS outside instances
    C_Timer.After(2, UpdateGuild)
end

handlers.PLAYER_ENTERING_WORLD = UpdateInstance
handlers.ZONE_CHANGED_NEW_AREA = UpdateInstance

handlers.PLAYER_GUILD_UPDATE = function() UpdateGuild() end
handlers.GUILD_ROSTER_UPDATE = function()
    if not ns.guild then UpdateGuild() end
    OnRoster()
end
handlers.GROUP_ROSTER_UPDATE = function() ns.Map.GroupChanged() end
handlers.CHAT_MSG_ADDON = function(prefix, ...) -- other prefixes never reach the timed handler
    if C.Safe(prefix) == ns.PREFIX then ns.Comm.OnMessage(prefix, ...) end
end

handlers.PLAYER_LOGOUT = function() -- also on /reload
    local g = ns.guild and S.G()
    if g then g.synced = S.Now() - 120 end
    local ok, lines = pcall(Report)
    if ok and lines then S.db.diag = lines end
end

-- TRADE_SKILL_LIST_UPDATE fires on every craft: listen only until the list was read
function ns.TradeListen(on)
    if on then frame:RegisterEvent("TRADE_SKILL_LIST_UPDATE") else frame:UnregisterEvent("TRADE_SKILL_LIST_UPDATE") end
end
handlers.TRADE_SKILL_SHOW = function()
    ns.Collect.windowOpen = true
    ns.Collect.shows = (ns.Collect.shows or 0) + 1
    ns.TradeListen(true)
    ns.Collect.RecipesLater()
end
handlers.TRADE_SKILL_DATA_SOURCE_CHANGED = function() -- another profession in the same window
    if not ns.Collect.windowOpen then return end
    ns.TradeListen(true)
    ns.Collect.RecipesLater()
end
handlers.TRADE_SKILL_LIST_UPDATE = function() ns.Collect.RecipesLater() end
handlers.TRADE_SKILL_CLOSE = function()
    ns.Collect.windowOpen = false
    ns.TradeListen(false)
end
handlers.NEW_RECIPE_LEARNED = function(id) ns.Collect.RecipeLearned(id) end
handlers.SKILL_LINES_CHANGED = function() ns.Collect.ProfsLater() end
handlers.QUEST_TURNED_IN = function(questID)
    if ns.KEY_QUEST[C.Safe(questID) or 0] then C_Timer.After(1, ns.Collect.ScanKeys) end
end
handlers.PLAYER_LEVEL_UP = function() ns.Collect.ScanMeta() end
handlers.PLAYER_EQUIPMENT_CHANGED = function(slot) ns.Collect.EquipChanged(slot) end
handlers.TRANSMOGRIFY_SUCCESS = function() ns.Collect.TabardLater() end
handlers.TRANSMOG_DISPLAYED_OUTFIT_CHANGED = handlers.TRANSMOGRIFY_SUCCESS

frame:SetScript("OnEvent", function(_, event, ...)
    local h = handlers[event]
    if h then h(...) end
end)
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

-- Timings for /baker debug (Core.lua loads last)
local clock = debugprofilestop
local slowest, overMs, total, count = {}, {}, {}, {}

local function Done(name, t0, ...)
    local dt = clock() - t0
    if dt > (slowest[name] or 0) then slowest[name] = dt end
    if dt > 1 then overMs[name] = (overMs[name] or 0) + 1 end
    total[name] = (total[name] or 0) + dt
    count[name] = (count[name] or 0) + 1
    return ...
end

local function Timed(name, fn)
    if not clock or type(fn) ~= "function" then return fn end
    return function(...)
        local t0 = clock()
        return Done(name, t0, fn(...))
    end
end

ns.G.Rebuild = Timed(L["Gildenliste lesen"], ns.G.Rebuild)
ns.UI.ShowPanel = Timed(L["Seite öffnen"], ns.UI.ShowPanel)
ns.UI.Refresh = Timed(L["Seite aufbauen"], ns.UI.Refresh)
ns.Map.Refresh = Timed(L["Karte zeichnen"], ns.Map.Refresh)
ns.Comm.OnMessage = Timed(L["Addon-Nachricht"], ns.Comm.OnMessage)
ns.Collect.ScanProfs = Timed(L["Berufe lesen"], ns.Collect.ScanProfs)
ns.Collect.ScanRecipes = Timed(L["Rezepte lesen"], ns.Collect.ScanRecipes)
ns.G.SearchRecipes = Timed(L["Rezeptsuche"], ns.G.SearchRecipes)
ns.Map.Update = Timed(L["Karte aktualisieren"], ns.Map.Update)
for _, v in pairs(ns.Views.views) do
    if v.build then v.build = Timed(v.title, v.build) end
end

local function OnOff(v) return v and L["an"] or L["aus"] end

local function Yes(v) return v and L["ja"] or L["nein"] end

Report = function(fresh) -- fresh: reread the roster, not at logout
    local out = {}
    local function add(fmt, ...)
        out[#out + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    end
    local version, build = GetBuildInfo()
    add("CORE BAKERS %s | %s | Client %s (%s) %s", ns.VERSION, date("%Y-%m-%d %H:%M"), tostring(version), tostring(build),
        tostring(GetLocale()))
    local _, order = (fresh and ns.G.Roster or ns.G.Snapshot)()
    add("%s: %s | %s: %d (%s: %s)", L["Gilde"], tostring(ns.guild), L["Gildenliste"], #order, L["vollständig"], Yes(ns.G.complete))
    local n1, n2 = UnitName("player")
    add("%s: %s | UnitName: %s / %s | %s: %s | %s: %s", L["Ich"], tostring(ns.me), tostring(C.Safe(n1)), tostring(C.Safe(n2)),
        L["Gildenliste"], tostring(ns.G.selfKey), L["Echo"], tostring(ns.Comm.selfSender))
    local okI, inInst, instType = pcall(IsInInstance)
    add("%s: %s | %s: %s (%s) | %s: %s", L["Ort"], tostring(C.Safe(GetRealZoneText and GetRealZoneText())),
        L["Instanz"], Yes(okI and C.Safe(inInst)), tostring(okI and C.Safe(instType) or "-"), L["Kampf"],
        Yes(InCombatLockdown and InCombatLockdown()))
    local api = C_TradeSkillUI
    local okG, gts = pcall(function() return api and api.IsGuildTradeSkillsEnabled and api.IsGuildTradeSkillsEnabled() end)
    local lock, realm, last, counts = ns.Comm.Flags()
    add("%s: %s | %s: %s | %s: %s", L["Gilden-Berufe von Blizzard"], tostring(okG and gts), L["Chat-Sperre"],
        tostring(lock), L["Realm sperrt Addon-Chat in Kanälen"], tostring(realm))
    add("%s: %s | %s: %s | %s: %s", L["Ruhemodus (Instanz)"], Yes(ns.Comm.paused), L["letzte Sendung"], last,
        L["Antworten"], counts)
    local c = ns.me and S.db.chars[ns.me]
    if c then
        local lines = {}
        for line in pairs(c.prof) do lines[#lines + 1] = line end
        table.sort(lines)
        for _, line in ipairs(lines) do
            local pr = c.prof[line]
            local n = 0
            for _ in pairs(pr.r) do n = n + 1 end
            add("  %s (%d): %d/%d, %d %s%s", ns.ProfName(line), line, pr.rank or 0, pr.max or 0, n, L["Rezepte"],
                pr.scanned and "" or (" " .. L["(Fenster noch nicht geöffnet)"]))
        end
        local names = {}
        for _, k in ipairs(ns.KEY_LIST) do
            if S.HasBit(c.keys or 0, k.bit) then names[#names + 1] = k.short end
        end
        add("  %s: %d (%s) | Rev P/K/M: %d/%d/%d", L["Schlüssel"], c.keys or 0, table.concat(names, ", "), c.pr or 0,
            c.kr or 0, S.RevOf(ns.me, "M"))
        local t = ns.Collect.tabardInfo
        add("  %s: %s", L["Wappenrock"], t and string.format("%s | Item %s | %s | %s: %s",
            t.worn and L["sichtbar"] or L["nicht sichtbar"], tostring(t.id),
            string.format(L["Aussehen %s von Item %s"], tostring(t.look), tostring(t.src)), L["ausgeblendet"],
            t.hidden and L["ja"] or L["nein"]) or "-")
    end
    local ls = ns.Collect.lastScan
    add("  %s: %d | %s: %s", L["Berufsfenster geöffnet seit /reload"], ns.Collect.shows or 0, L["letztes Rezeptlesen"],
        ls and string.format("%s (ID %s, %s %s, %s %s, %s %s, %s %s)", ls.why, tostring(ls.id), L["Eltern"],
            tostring(ls.parent), L["Beruf"], tostring(ls.line), L["Liste"], tostring(ls.total), L["neu"],
            tostring(ls.added)) or "-")
    local g = S.G()
    local st = ns.Comm.stats
    local online = 0
    for _ in pairs(ns.Comm.online) do online = online + 1 end
    add("%s: %d | %s: %d | %s: %d | %s: %d", L["gespeichert"], g and g.n or 0, L["Addon online gehört"], online,
        L["Warteschlange"], ns.Comm.QueueSize(), L["Positionen"], ns.Map.Count())
    local function kinds(t)
        local ks = {}
        for k in pairs(t) do ks[#ks + 1] = k end
        table.sort(ks, function(a, b)
            if t[a] ~= t[b] then return t[a] > t[b] end
            return a < b
        end)
        for i, k in ipairs(ks) do ks[i] = k .. " " .. t[k] end
        return #ks > 0 and ("; " .. table.concat(ks, ", ")) or ""
    end
    add("%s: %d (%.1f KB%s) | %s: %d (%.1f KB%s) | %s: %d", L["gesendet"], st.sentN, st.sentB / 1024, kinds(st.sentT),
        L["empfangen"], st.recvN, st.recvB / 1024, kinds(st.recvT), L["verworfen"], st.drop)
    if ns.testMode then
        local members, fed = ns.Test.Info()
        add(L["Test aktiv: %d Mitglieder simuliert, %d Positionen eingespeist, Versand gesperrt"], members, fed)
    end
    -- No memory reading or collectgarbage here, both take 100+ ms
    local prof, metric = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    local cpu = "-"
    if prof and metric and prof.GetAddOnMetric then
        local okE, on = pcall(prof.IsEnabled)
        if okE and C.Safe(on) then
            local function get(fn, ...)
                local ok, v = pcall(fn, ...)
                return ok and tonumber(C.Safe(v)) or 0
            end
            local avg = get(prof.GetAddOnMetric, ADDON, metric.SessionAverageTime)
            local all = get(prof.GetOverallMetric, metric.SessionAverageTime)
            cpu = string.format(L["im Schnitt %.4f ms pro Frame, zuletzt %.4f ms, Spitze %.2f ms, %d Frames über 1 ms, Anteil an allen Addons %.1f %%"],
                avg, get(prof.GetAddOnMetric, ADDON, metric.RecentAverageTime), get(prof.GetAddOnMetric, ADDON, metric.PeakTime),
                get(prof.GetAddOnMetric, ADDON, metric.CountTimeOver1Ms), all > 0 and avg / all * 100 or 0)
        else
            cpu = L["Blizzard-Profiler aus"]
        end
    end
    add("%s: %s", L["Rechenzeit"], cpu)
    local names = {}
    for name in pairs(slowest) do names[#names + 1] = name end
    table.sort(names, function(a, b) return slowest[a] > slowest[b] end)
    for i, name in ipairs(names) do
        local extra = string.format(L["im Schnitt %.3f ms bei %d"], total[name] / count[name], count[name])
        if overMs[name] then extra = extra .. ", " .. string.format(L["%dx über 1 ms"], overMs[name]) end
        names[i] = string.format("%s %.2f ms (%s)", name, slowest[name], extra)
    end
    add("%s: %s", L["Längste Vorgänge"], #names > 0 and table.concat(names, ", ") or "-")
    add("%s: %s", L["Erstabgleich"], ns.Comm.FullState())
    local d = ns.UI.diag
    if d and d.at then
        add("%s: %s | %s: %s %s | %s: %sx%s | %s: %s | %s: %s", L["Seite zuletzt aus"], tostring(d.mode), L["Ebene"],
            tostring(d.strata), tostring(d.level), L["Größe"], tostring(d.w), tostring(d.h), L["sichtbar"], Yes(d.vis),
            L["geschlossen durch"], d.closedBy and string.format("%s (%.1f s)", d.closedBy, d.closedAfter or 0) or "-")
        if d.err then add("  %s: %s", L["Fehler"], d.err) end
    end
    local inited, tabShown, hooked, open, guildSel = ns.UI.State()
    add("%s: %s (%s: %s, %s: %s) | %s: %s | %s: %s | %s: %s", L["Gildenfenster eingerichtet"], Yes(inited), L["offen"],
        Yes(open), L["Gilde ausgewählt"], Yes(guildSel), L["Reiter sichtbar"], Yes(tabShown), L["Tooltip eingehängt"],
        Yes(hooked), L["Weltkarte eingehängt"], Yes(ns.Map.hooked))
    return out
end

local reportFrame
local function ShowReport(lines)
    local text = table.concat(lines, "\n")
    if not reportFrame then
        local f = CreateFrame("Frame", "CoreBakersReport", UIParent, "BackdropTemplate")
        f:SetSize(640, 380)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        f:SetBackdropColor(0.04, 0.04, 0.06, 0.95)
        f:SetBackdropBorderColor(0.7, 0.7, 0.7, 1)
        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText(L["CORE BAKERS - Diagnose"])
        -- Own X and Escape, not UISpecialFrames
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
        close:SetScript("OnClick", function() f:Hide() end)
        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        hint:SetPoint("BOTTOMLEFT", 14, 12)
        hint:SetPoint("BOTTOMRIGHT", -14, 12)
        hint:SetJustifyH("LEFT")
        hint:SetText(L["Der Text ist markiert: Strg+C kopiert ihn. Er wird außerdem bei jedem /reload gespeichert."])
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 14, -36)
        scroll:SetPoint("BOTTOMRIGHT", -32, 32)
        local eb = CreateFrame("EditBox", nil, scroll)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
        eb:SetWidth(580)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnTextChanged", function(self, userInput) -- read only
            if userInput then
                self:SetText(f.text or "")
                self:HighlightText()
            end
        end)
        scroll:SetScrollChild(eb)
        f.eb = eb
        reportFrame = f
    end
    reportFrame.text = text
    reportFrame.eb:SetText(text)
    reportFrame:Show()
    reportFrame.eb:SetFocus()
    reportFrame.eb:HighlightText()
end

local function MemoryCheck()
    if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
    local t0 = clock and clock()
    pcall(UpdateAddOnMemoryUsage)
    local dt = t0 and (clock() - t0) or 0
    local ok, kb = pcall(GetAddOnMemoryUsage, ADDON)
    kb = ok and tonumber(C.Safe(kb)) or 0
    ns.Print(L["Speicher: %.0f KB. Die Messung hat %.0f ms gedauert, weil sie den Speicher aller Addons durchzählt; Blizzards Profiler rechnet das CORE BAKERS als Spitze zu."],
        kb, dt)
end

local function Help()
    ns.Print(L["Befehle:"])
    print("  /baker - " .. L["Seite im Gildenfenster öffnen"])
    print("  /baker " .. L["berufe | twinks | schlüssel | optionen"])
    print("  /baker " .. L["karte"] .. " - " .. L["eigene Position teilen an/aus"])
    print("  /baker sync - " .. L["Daten jetzt abgleichen"])
    print("  /baker debug - " .. L["Diagnose"])
    print("  /baker " .. L["speicher"] .. " - " .. L["Speicher messen (kurzer Ruckler)"])
    print("  /baker reset - " .. L["gespeicherte Daten anderer löschen"])
end

SLASH_COREBAKERS1 = "/baker"
SLASH_COREBAKERS2 = "/corebakers"
SlashCmdList.COREBAKERS = function(msg)
    msg = C.Lower((msg or ""):match("^%s*(.-)%s*$"))
    if msg == "" then
        ns.UI.Open()
    elseif msg == "berufe" or msg == "professions" or msg == "prof" then
        ns.UI.Open("prof")
    elseif msg == "twinks" or msg == "alts" then
        ns.UI.Open("alts")
    elseif msg == "schlüssel" or msg == "schluessel" or msg == "keys" then
        ns.UI.Open("keys")
    elseif msg == "optionen" or msg == "options" then
        ns.UI.Open("opt")
    elseif msg == "karte" or msg == "map" then
        S.opt.sharePos = not S.opt.sharePos
        if not S.opt.sharePos then ns.Map.StopSharing() end
        ns.Print("%s: %s", L["Eigene Position teilen"], OnOff(S.opt.sharePos))
    elseif msg == "sync" then
        ns.Comm.SyncNow()
    elseif msg == "debug" then
        ns.debugMode = true
        local lines = Report(true)
        S.db.diag = lines
        ShowReport(lines)
    elseif msg == "speicher" or msg == "memory" then
        MemoryCheck()
    elseif msg == "test" or msg:match("^test%s+%d+$") then -- load test
        ns.Test.Start(msg:match("%d+"))
    elseif msg == "reset" then
        S.ClearGuild()
        ns.OnData()
        ns.Print(L["Gespeicherte Daten anderer gelöscht."])
    else
        Help()
    end
end
