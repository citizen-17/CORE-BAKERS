-- CORE BAKERS
-- Copyright (C) 2026 citizen-17, GPL-3.0-or-later

local _, ns = ...
local C, S, L = ns.C, ns.S, ns.L
local U = {}
ns.UI = U
U.diag = {}

local floor, max, min, format = math.floor, math.max, math.min, string.format
local ROW = 18
local BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
U.BACKDROP = BACKDROP
local MAXCOLS = 7
local TAB_ORDER = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }

local tab, panel, list, header, opts, footer, search
local viewButtons = {}
local current = "prof"
local query = ""
local dirty, refreshTimer, searchTimer = true, nil, nil
local layoutView

local function CF() return CommunitiesFrame end

function U.RowTip(row, d)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    d.tip(GameTooltip, d)
    GameTooltip:Show()
end

local function RowEnter(row)
    local d = row.d
    if d and d.tip then U.RowTip(row, d) end
end

local function HideTip() GameTooltip:Hide() end

-- Recipe rows carry a link only while a chat line is being typed, so other clicks stay with the row
local LINK = "|Hspell:%d:0|h%s|h"
local FILL = "|TInterface\\Common\\spacer:%d:%d|t"

local function Typing()
    local eb = ChatFrameUtil.GetActiveWindow()
    return eb and eb:HasFocus() or false
end

local function ListUpdate(lst)
    local typing = Typing()
    if typing ~= lst.typing then
        lst.typing = typing
        lst:Refresh()
    end
end

-- Whisper window. Forever refuses addon chat lines, so a secure macro button sends /w.
local whisper

local function HideWhisper()
    if whisper and not InCombatLockdown() then whisper:Hide() end
end

-- Anywhere out of combat, also in instances, but not during the load test
local function Blocked()
    if ns.testMode then
        ns.Print(L["Lasttest läuft noch, der Versand ist gesperrt. /reload beendet ihn."])
    elseif InCombatLockdown() then
        ns.Print(L["Flüstern geht nicht im Kampf."])
    else
        return false
    end
    return true
end

local function ShowTarget()
    local w = whisper
    local key = w.targets[w.index]
    -- The /w line must fit the 255 bytes of a chat line, links included
    w.prefix = SLASH_WHISPER1 .. " " .. key .. " "
    w.edit:SetMaxBytes(255 - #w.prefix)
    local name = ns.G.ClassName(key)
    if not ns.G.Online(key) then name = name .. " |cff8c8c8c(" .. L["offline"] .. ")|r" end
    w.title:SetText(format(L["Flüstern an %s"], name))
    local many = #w.targets > 1
    w.prev:SetShown(many)
    w.next:SetShown(many)
    w.count:SetText(many and format("%d/%d", w.index, #w.targets) or "")
end

local function Arrow(w, step, tex)
    local b = CreateFrame("Button", nil, w)
    b:SetSize(24, 24)
    b:SetNormalTexture(tex .. "Up")
    b:SetPushedTexture(tex .. "Down")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function()
        w.index = (w.index - 1 + step) % #w.targets + 1
        ShowTarget()
    end)
    return b
end

local function SendPreClick(self)
    if InCombatLockdown() then return end
    local w = whisper
    local key = w.targets[w.index]
    local text = (w.edit:GetText() or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local line
    if not Blocked() and key and text ~= "" then
        line = w.prefix .. text
        if #line > 255 then
            ns.Print(L["Die Nachricht ist zu lang."])
            line = nil
        end
    end
    self:SetAttribute("macrotext", line)
end

local function SendPostClick(self)
    if InCombatLockdown() then return end
    local sent = self:GetAttribute("macrotext") ~= nil
    self:SetAttribute("macrotext", nil)
    if sent then whisper:Hide() end
end

local SEND = "CoreBakersWhisperSend"

-- Enter cannot click a secure button, a binding can: the second Enter sends
local function EnterPressed(edit)
    if InCombatLockdown() then return end
    if not (edit:GetText() or ""):find("%S") then
        HideWhisper()
        return
    end
    edit:ClearFocus()
    SetOverrideBindingClick(whisper, true, "ENTER", SEND)
    SetOverrideBindingClick(whisper, true, "NUMPADENTER", SEND)
    whisper.send:LockHighlight()
end

local function EnterOff()
    if InCombatLockdown() then return end
    ClearOverrideBindings(whisper)
    whisper.send:UnlockHighlight()
end

local function BuildWhisper()
    local w = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    whisper = w
    w:SetSize(400, 96)
    w:SetFrameStrata("FULLSCREEN_DIALOG") -- above a full screen world map
    w:SetToplevel(true)
    w:SetClampedToScreen(true)
    w:EnableMouse(true)
    w:SetBackdrop(BACKDROP)
    w:SetBackdropColor(0.03, 0.03, 0.04, 1)
    w:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)
    w:Hide()

    local close = CreateFrame("Button", nil, w, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", HideWhisper)
    w.next = Arrow(w, 1, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-")
    w.next:SetPoint("RIGHT", close, "LEFT", -2, 0)
    w.count = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.count:SetPoint("RIGHT", w.next, "LEFT", -2, 0)
    w.prev = Arrow(w, -1, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-")
    w.prev:SetPoint("RIGHT", w.count, "LEFT", -2, 0)
    w.title = w:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    w.title:SetPoint("TOPLEFT", 12, -12)
    w.title:SetWidth(250)
    w.title:SetJustifyH("LEFT")
    w.title:SetWordWrap(false)

    local edit = CreateFrame("EditBox", nil, w, "InputBoxTemplate")
    edit:SetHeight(20)
    edit:SetPoint("TOPLEFT", 20, -40)
    edit:SetPoint("TOPRIGHT", -14, -40)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEditFocusGained", EnterOff) -- also keeps the cursor at the end, nothing selected
    edit:SetScript("OnEnterPressed", EnterPressed)
    edit:SetScript("OnEscapePressed", HideWhisper)
    w.edit = edit

    local send = CreateFrame("Button", SEND, w, "UIPanelButtonTemplate, SecureActionButtonTemplate")
    w.send = send
    send:SetSize(100, 22)
    send:SetPoint("BOTTOMRIGHT", -12, 10)
    send:SetText(L["Senden"])
    send:RegisterForClicks("LeftButtonUp")
    send:SetAttribute("useOnKeyDown", false)
    send:SetAttribute("type", "macro")
    send:SetScript("PreClick", SendPreClick)
    send:SetScript("PostClick", SendPostClick)

    -- Combat lockdown starts right after PLAYER_REGEN_DISABLED, so hide while still allowed
    w:SetScript("OnShow", function(self) self:RegisterEvent("PLAYER_REGEN_DISABLED") end)
    w:SetScript("OnHide", function(self)
        self:UnregisterEvent("PLAYER_REGEN_DISABLED")
        if not InCombatLockdown() then send:SetAttribute("macrotext", nil) end
        EnterOff()
    end)
    w:SetScript("OnEvent", HideWhisper)
end

-- keys: whom to whisper, online first; recipeID adds a request with its link; first: whom to start with
function U.Whisper(keys, recipeID, recipeName, first)
    if Blocked() then return end
    local targets, index = {}, 1
    for pass = 1, 2 do
        for _, k in ipairs(keys) do
            if not S.OwnInGuild(k) and (ns.G.Online(k) and 1 or 2) == pass then
                targets[#targets + 1] = k
                if k == first then index = #targets end
            end
        end
    end
    if #targets == 0 then return end
    if not whisper then BuildWhisper() end
    local w = whisper
    w.targets, w.index = targets, index
    ShowTarget()
    local text = ""
    if recipeID then
        local ok, link = pcall(C_Spell.GetSpellLink, recipeID)
        link = ok and C.Safe(link) or nil
        text = format(L["Hi! Kannst du mir %s machen?"], link or recipeName or "?")
    end
    w.edit:SetText(text)
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    w:ClearAllPoints()
    w:SetPoint("TOP", UIParent, "BOTTOMLEFT", x / s, y / s - 10)
    w:Show()
    w.edit:SetFocus()
end

local function RowClick(row, button)
    local d = row.d
    if not d or (d.id and IsModifiedClick("CHATLINK")) then return end
    if button == "RightButton" and not d.header then
        local keys = d.keys or (d.group and d.group.keys) or (d.key and { d.key })
        if keys then
            U.Whisper(keys, d.id, d.name, d.sub)
            return
        end
    end
    if d.click then
        d.click(d, button)
        HideTip() -- another entry can be under the mouse now
        RowEnter(row)
    end
end

local function NewRow(lst, i)
    -- Link clicks run the template's Blizzard handler, so Shift-click links never taint the chat box
    local row = CreateFrame("Button", nil, lst, "InlineHyperlinkFrameTemplate")
    row:SetScript("OnHyperlinkEnter", nil)
    row:SetScript("OnHyperlinkLeave", nil)
    row:SetHeight(ROW)
    row:SetPoint("TOPLEFT", lst, "TOPLEFT", 0, -(i - 1) * ROW)
    row:SetPoint("RIGHT", lst.bar, "LEFT", -4, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local gc = ns.G.Color()
    row.bg:SetColorTexture(gc[1], gc[2], gc[3], 0.12)
    row.bg:Hide()
    row.cols = {}
    for c = 1, MAXCOLS do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        fs:SetHeight(ROW)
        row.cols[c] = fs
    end
    -- Invisible link across the whole name cell
    row.hit = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.hit:SetPoint("LEFT", row.cols[1], "LEFT")
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", HideTip)
    row:SetScript("OnClick", RowClick)
    return row
end

-- cols: { { x = share, w = share, j = justify }, ... } of the width
local function PlaceCols(fsList, frame, cols, width)
    for c = 1, MAXCOLS do
        local fs, spec = fsList[c], cols[c]
        if spec then
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", frame, "LEFT", floor(spec.x * width) + 4, 0)
            fs:SetWidth(max(10, floor(spec.w * width) - 6))
            fs:SetJustifyH(spec.j or "LEFT")
            fs:Show()
        else
            fs:SetText("")
            fs:Hide()
        end
    end
end

local function NewList(parent)
    local lst = CreateFrame("Frame", nil, parent)
    lst.rows, lst.data, lst.offset, lst.typing = {}, {}, 0, false
    lst:EnableMouseWheel(true)
    local bar = CreateFrame("Slider", nil, lst, "BackdropTemplate")
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(10)
    bar:SetPoint("TOPRIGHT", lst, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", lst, "BOTTOMRIGHT", 0, 0)
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    bar:SetBackdropColor(1, 1, 1, 0.05)
    bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = bar:GetThumbTexture()
    if thumb then
        thumb:SetVertexColor(1, 0.82, 0, 0.5)
        thumb:SetSize(10, 28)
    end
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    lst.bar = bar

    function lst:Refresh()
        local n, vis = #self.data, #self.rows
        local maxOff = max(0, n - vis)
        if self.offset > maxOff then self.offset = maxOff end
        self.syncing = true
        self.bar:SetMinMaxValues(0, maxOff)
        self.bar:SetValue(self.offset)
        self.syncing = nil
        self.bar:SetShown(maxOff > 0)
        local fill = self.typing and vis > 0 and format(FILL, ROW, floor(self.rows[1].cols[1]:GetWidth()))
        for i = 1, vis do
            local row, d = self.rows[i], self.data[self.offset + i]
            if d then
                row.d = d
                d.c = d.c or d.fill(d)
                for c = 1, MAXCOLS do row.cols[c]:SetText(d.c[c] or "") end
                row.hit:SetText(fill and d.id and format(LINK, d.id, fill) or "")
                row.bg:SetShown(d.header and true or false)
                row:Show()
            else
                row.d = nil
                row:Hide()
            end
        end
    end

    function lst:SetOffset(o)
        o = max(0, min(o, max(0, #self.data - #self.rows)))
        if o ~= self.offset then
            self.offset = o
            self:Refresh()
        end
    end

    function lst:Layout(cols)
        local h = self:GetHeight() or 0
        if h < ROW * 2 then return false end
        local need = floor(h / ROW)
        for i = #self.rows + 1, need do self.rows[i] = NewRow(self, i) end
        for i = need + 1, #self.rows do self.rows[i]:Hide() end
        for i = #self.rows, need + 1, -1 do self.rows[i] = nil end
        local width = (self:GetWidth() or 400) - 18
        for _, row in ipairs(self.rows) do PlaceCols(row.cols, row, cols, width) end
        return true
    end

    function lst:SetData(data, keepOffset)
        self.data = data
        if not keepOffset then self.offset = 0 end
        self.typing = data.links and Typing() or false
        self:SetScript("OnUpdate", data.links and ListUpdate or nil)
        self:Refresh()
    end

    lst:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(self.offset - delta * 3) end)
    bar:SetScript("OnValueChanged", function(_, v)
        if not lst.syncing then lst:SetOffset(floor(v + 0.5)) end
    end)
    return lst
end

-- The arrow uses the left 9 of 16 pixels, flipped for descending
local SORT_ARROW = "Interface\\Buttons\\UI-SortArrow"

-- S.opt.sort[view] = { col, desc }
local function SortState(v)
    local all = S.opt.sort
    local st = type(all) == "table" and all[current]
    if type(st) == "table" and v.first and v.first[st.col] ~= nil then return st.col, st.desc and true or false end
end

local function HeaderClick(b)
    local v = ns.Views.views[current]
    local first = v and v.first and v.first[b.col]
    if first == nil then return end
    if type(S.opt.sort) ~= "table" then S.opt.sort = {} end
    local col, desc = SortState(v)
    if col ~= b.col then
        S.opt.sort[current] = { col = b.col, desc = first }
    elseif desc == first then
        S.opt.sort[current].desc = not first
    else
        S.opt.sort[current] = nil
    end
    list.offset = 0
    U.Refresh()
end

local function HeaderEnter(b)
    local v = ns.Views.views[current]
    if not v or not v.first or v.first[b.col] == nil then return end
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:SetText((v.tips and v.tips[b.col]) or v.titles[b.col] or "", 1, 1, 1)
    GameTooltip:AddLine(L["Klicken sortiert nach dieser Spalte, nochmal klicken dreht die Reihenfolge um, ein dritter Klick zeigt wieder online zuerst."],
        0.75, 0.75, 0.75, true)
    GameTooltip:Show()
end

local function NewHeaderButton(parent, c)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(16)
    b.col = c
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetAllPoints()
    b.text:SetWordWrap(false)
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetTexture(SORT_ARROW)
    b.arrow:SetSize(9, 8)
    b.arrow:SetDesaturated(true) -- so the guild color tint shows
    b.arrow:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    b:SetScript("OnClick", HeaderClick)
    b:SetScript("OnEnter", HeaderEnter)
    b:SetScript("OnLeave", HideTip)
    b:Hide()
    return b
end

local function PlaceHeader(cols, width)
    for c = 1, MAXCOLS do
        local b, spec = header.btns[c], cols[c]
        b:ClearAllPoints()
        if spec then
            b:SetPoint("LEFT", header, "LEFT", floor(spec.x * width) + 4, 0)
            b:SetWidth(max(10, floor(spec.w * width) - 6))
            b.text:SetJustifyH(spec.j or "LEFT")
            b.center = spec.j == "CENTER"
        end
    end
end

local function UpdateHeader(v, col, desc)
    for c = 1, MAXCOLS do
        local b, title = header.btns[c], v.cols[c] and v.titles[c]
        if title then
            b.text:SetText(title)
            if c == col then
                local tw = min(b.text:GetStringWidth() or 0, max(0, (b:GetWidth() or 0) - 12))
                b.arrow:ClearAllPoints()
                b.arrow:SetPoint("LEFT", b, b.center and "CENTER" or "LEFT", floor((b.center and tw / 2 or tw) + 3), 0)
                b.arrow:SetTexCoord(0, 0.5625, desc and 1 or 0, desc and 0 or 1)
                b.arrow:Show()
            else
                b.arrow:Hide()
            end
            b:Show()
        else
            b:Hide()
        end
    end
end

-- Not anchored to the Inset: Blizzard hides it in some modes
local function Place()
    local f = CF()
    panel:ClearAllPoints()
    local cl = f.CommunitiesList
    if cl then
        panel:SetPoint("TOPLEFT", cl, "TOPRIGHT", 24, -4)
    else
        panel:SetPoint("TOPLEFT", f, "TOPLEFT", 200, -60)
    end
    panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 26)
end

local scratch = {}
local function Fill(t, ...)
    local n = select("#", ...)
    for i = 1, n do t[i] = (select(i, ...)) end
    for i = n + 1, #t do t[i] = nil end
    return n
end
local function Children(frame, slot)
    local t = scratch[slot]
    if not t then
        t = {}
        scratch[slot] = t
    end
    return t, Fill(t, frame:GetChildren())
end

local function Visible(c)
    if c:IsForbidden() then return false end
    local ok, shown = pcall(c.IsShown, c)
    return ok and shown
end

local function Scan(frame, depth, acc)
    local kids, n = Children(frame, depth)
    for i = 1, n do
        local c = kids[i]
        if c ~= panel and c ~= tab and Visible(c) then
            if c:GetFrameStrata() == "HIGH" then
                local l = c:GetFrameLevel()
                if l > acc.l then acc.l = l end
            end
            if depth > 1 then Scan(c, depth - 1, acc) end
        end
    end
end

local function Relevel(frame, level, depth)
    frame:SetFrameLevel(level)
    if depth <= 0 then return end
    local kids, n = Children(frame, 10 + depth)
    for i = 1, n do Relevel(kids[i], level + 1, depth - 1) end
end

-- Always HIGH: CommunitiesFrame is toplevel and lifts its MEDIUM children over a
-- MEDIUM panel on every click
local function RaiseAbove()
    local f = CF()
    local acc = { l = f:GetFrameLevel() }
    Scan(f, 6, acc)
    panel:SetFrameStrata("HIGH")
    Relevel(panel, min(acc.l + 10, 9000), 3)
end

local function ApplyAccent()
    local c, t = ns.G.Color(), ns.G.TextColor()
    if panel.accent == t then return end
    panel.accent = t
    local r, g, b = t[1], t[2], t[3]
    panel.title:SetTextColor(r, g, b)
    panel.line:SetColorTexture(r, g, b, 0.3)
    local thumb = list.bar:GetThumbTexture()
    if thumb then thumb:SetVertexColor(r, g, b, 0.5) end
    for _, btn in ipairs(header.btns) do
        btn.text:SetTextColor(r, g, b)
        btn.arrow:SetVertexColor(r, g, b)
    end
    for _, row in ipairs(list.rows) do row.bg:SetColorTexture(c[1], c[2], c[3], 0.12) end
end

local function ClearSearch()
    local had = query ~= ""
    search:SetText("")
    query = ""
    search:ClearFocus()
    if had then U.Refresh() end
end

local function MarkViewButtons()
    for key, b in pairs(viewButtons) do
        if key == current then b:LockHighlight() else b:UnlockHighlight() end
    end
end

function U.Refresh()
    if not panel or not panel:IsShown() then
        dirty = true
        return
    end
    dirty = false
    local V = ns.Views
    local v = V.views[current]
    MarkViewButtons()
    if v.options then
        list:Hide()
        header:Hide()
        search:Hide()
        if not opts.built then V.BuildOptions(opts) end
        opts:Show()
        V.RefreshOptions(opts)
        footer:SetText(V.Stats())
        return
    end
    opts:Hide()
    list:Show()
    header:Show()
    search:Show()
    if layoutView ~= current then
        if not list:Layout(v.cols) then -- the panel gets its size on the next frame
            if not U.retry and (U.retries or 0) < 5 then
                U.retry, U.retries = true, (U.retries or 0) + 1
                C_Timer.After(0, function()
                    U.retry = nil
                    U.Refresh()
                end)
            end
            return
        end
        U.retries = 0
        PlaceHeader(v.cols, (header:GetWidth() or 400) - 18)
    end
    local col, desc = SortState(v)
    UpdateHeader(v, col, desc)
    local data, status = v.build(query, col, desc)
    list:SetData(data, layoutView == current)
    layoutView = current
    footer:SetText(status or "")
end

-- Refresh after a click on row d, which keeps its place on the screen. A row that has opened moves up
-- if needed, so that at least five rows below it are visible.
function U.RefreshAround(d)
    local function Index()
        for i, r in ipairs(list.data) do
            if r.key == d.key and r.line == d.line then return i end
        end
    end
    local at = Index() - list.offset
    U.Refresh()
    local i = Index()
    if not i then return end
    local below = list.data[i + 1]
    if below and below.sub then at = min(at, #list.rows - 5) end
    list:SetOffset(i - at)
end

function U.MarkDirty()
    dirty = true
    if panel and panel:IsShown() and not refreshTimer then
        refreshTimer = true
        C_Timer.After(0.5, function()
            refreshTimer = nil
            if dirty then U.Refresh() end
        end)
    end
end

function U.Select(view)
    local views = ns.Views.views
    if not views[view] then view = "prof" end
    current = view
    layoutView = nil
    -- A recipe finds nothing on the pages that search for names, so a new prompt starts empty
    local prompt = views[view].search
    if prompt and prompt ~= search.Instructions:GetText() then
        search.Instructions:SetText(prompt)
        search:SetText("")
        query = ""
    end
    U.Refresh()
end

local function BuildPanel()
    local f = CF()
    panel = CreateFrame("Frame", "CoreBakersPanel", f, "BackdropTemplate")
    panel:EnableMouse(true)
    panel:SetBackdrop(BACKDROP)
    panel:SetBackdropColor(0.03, 0.03, 0.04, 1)
    panel:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -12)
    title:SetText("CORE BAKERS")
    panel.title = title

    local x = 12 + floor(title:GetStringWidth() + 0.5) + 14
    for _, key in ipairs(ns.Views.order) do
        local v = ns.Views.views[key]
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetText(v.title)
        local fs = b:GetFontString()
        local w = max(72, floor((fs and fs:GetStringWidth() or 50) + 24))
        b:SetSize(w, 22)
        b:SetPoint("TOPLEFT", x, -8)
        b:SetScript("OnClick", function() U.Select(key) end)
        viewButtons[key] = b
        x = x + w + 4
    end

    search = CreateFrame("EditBox", nil, panel, "SearchBoxTemplate")
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 15, -40)
    search:SetPoint("TOPRIGHT", -10, -40)
    search:SetMaxLetters(40)
    search:SetFontObject(GameFontHighlight)
    search.Instructions:SetFontObject(GameFontHighlight)
    search.Instructions:SetTextColor(0.7, 0.7, 0.7)
    search:HookScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        query = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if searchTimer then return end
        searchTimer = true
        C_Timer.After(0.25, function()
            searchTimer = nil
            U.Refresh()
        end)
    end)
    search:SetScript("OnEscapePressed", ClearSearch)
    search.clearButton:HookScript("OnClick", ClearSearch)

    local line = panel:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 10, -36)
    line:SetPoint("TOPRIGHT", -10, -36)
    panel.line = line

    header = CreateFrame("Frame", nil, panel)
    header:SetHeight(16)
    header:SetPoint("TOPLEFT", 10, -61)
    header:SetPoint("TOPRIGHT", -10, -61)
    header.btns = {}
    for c = 1, MAXCOLS do header.btns[c] = NewHeaderButton(header, c) end

    list = NewList(panel)
    list:SetPoint("TOPLEFT", 10, -78)
    list:SetPoint("BOTTOMRIGHT", -10, 24)

    opts = CreateFrame("Frame", nil, panel)
    opts:SetPoint("TOPLEFT", 10, -40)
    opts:SetPoint("BOTTOMRIGHT", -10, 24)
    opts:Hide()

    footer = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footer:SetPoint("BOTTOMLEFT", 14, 8)
    footer:SetPoint("BOTTOMRIGHT", -14, 8)
    footer:SetJustifyH("LEFT")

    panel:SetScript("OnShow", function() layoutView = nil end)
    panel:HookScript("OnHide", HideWhisper)
end

local function ModeName()
    local mode = CF():GetDisplayMode()
    for name, t in pairs(COMMUNITIES_FRAME_DISPLAY_MODES) do
        if t == mode then return name end
    end
    return tostring(mode)
end

local function SetBlizzardTabsUnchecked()
    local f = CF()
    for _, k in ipairs(TAB_ORDER) do
        local t = f[k]
        if t then t:SetChecked(false) end
    end
end

function U.ShowPanel(view)
    local f = CF()
    if not f or not tab or not tab:IsShown() then return end
    if not panel then BuildPanel() end
    Place()
    ApplyAccent()
    if ns.testMode then
        panel.title:SetText("TEST")
        panel.title:SetTextColor(1, 0.25, 0.25)
    end
    local ok, err = pcall(RaiseAbove)
    if not ok then panel:SetFrameLevel(f:GetFrameLevel() + 100) end
    panel:Show()
    local d = U.diag
    d.at, d.mode, d.err, d.closedBy, d.closedAfter = GetTime(), ModeName(), (not ok) and tostring(err) or nil, nil, nil
    d.strata, d.level = panel:GetFrameStrata(), panel:GetFrameLevel()
    C_Timer.After(0, function()
        d.w, d.h, d.vis = floor((panel:GetWidth() or 0) + 0.5), floor((panel:GetHeight() or 0) + 0.5), panel:IsVisible()
    end)
    tab:SetChecked(true)
    SetBlizzardTabsUnchecked()
    ns.G.Request()
    U.Select(view or current)
end

function U.HidePanel(reason)
    if panel and panel:IsShown() then
        panel:Hide()
        if U.diag.at then U.diag.closedBy, U.diag.closedAfter = reason or "?", GetTime() - U.diag.at end
    end
    if tab then tab:SetChecked(false) end
end

function U.State()
    local f = CF()
    return U.inited and true or false, (tab ~= nil and tab:IsShown()) and true or false,
        U.entriesHooked and true or false, (f ~= nil and f:IsShown()) and true or false,
        (f ~= nil and f.GuildInfoTab ~= nil and f.GuildInfoTab:IsShown()) and true or false
end

local function UpdateTab()
    local f = CF()
    if not f or not tab then return end
    local info = f.GuildInfoTab
    local show = info ~= nil and info:IsShown() and ns.guild ~= nil
    tab:SetShown(show and true or false)
    if not show then
        U.HidePanel(L["Reiter weg"])
        return
    end
    local last
    for _, k in ipairs(TAB_ORDER) do
        local t = f[k]
        if t and t:IsShown() then last = t end
    end
    tab:ClearAllPoints()
    if last then
        tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -20)
    else
        tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -36)
    end
end
U.UpdateTab = UpdateTab

local function TabClick()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    U.ShowPanel()
end

local function EntryEnterInner(entry)
    local info = C.Safe(entry.memberInfo) -- secret in instances
    if type(info) ~= "table" and entry.GetMemberInfo then
        local ok, i = pcall(entry.GetMemberInfo, entry)
        info = ok and C.Safe(i) or nil
    end
    if type(info) ~= "table" then return end
    local key = C.Key(C.Safe(info.name))
    if not key then return end
    local roster = ns.G.Roster()
    if not roster[key] then return end -- a community, not our guild
    local lines = ns.Views.MemberLines(key)
    if #lines == 0 then return end
    if GameTooltip:GetOwner() ~= entry or not GameTooltip:IsShown() then
        GameTooltip:SetOwner(entry, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.G.ClassName(key))
    end
    for _, l in ipairs(lines) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    GameTooltip:Show()
end

-- Must never throw inside Blizzard's OnEnter
local function EntryEnter(entry)
    if ns.inInstance or not S.opt.tooltip or not ns.guild or (panel and panel:IsShown()) then return end
    pcall(EntryEnterInner, entry)
end

local function HookEntries()
    if U.entriesHooked then return end
    U.entriesHooked = true
    -- The mixin covers new rows; existing rows have their own copy of OnEnter
    hooksecurefunc(CommunitiesMemberListEntryMixin, "OnEnter", EntryEnter)
    local f = CF()
    local sb = f and f.MemberList and f.MemberList.ScrollBox
    if sb and sb.ForEachFrame then
        pcall(sb.ForEachFrame, sb, function(frame)
            if frame.OnEnter then hooksecurefunc(frame, "OnEnter", EntryEnter) end
        end)
    end
end

function U.InitCommunities()
    local f = CF()
    if U.inited or not f then return end
    U.inited = true
    tab = CreateFrame("CheckButton", "CoreBakersTab", f, "RightSideTabTemplate")
    tab.tooltip = "CORE BAKERS"
    tab.Icon:SetTexture(ns.ICON)
    tab:SetScript("OnClick", TabClick)
    tab:Hide()
    -- Hooks only: calling SetDisplayMode from addon code would taint the frame
    hooksecurefunc(f, "UpdateCommunitiesTabs", UpdateTab)
    hooksecurefunc(f, "SetDisplayMode", function() U.HidePanel("SetDisplayMode") end)
    f:HookScript("OnShow", function()
        ns.G.Request()
        UpdateTab()
    end)
    f:HookScript("OnHide", function() U.HidePanel(L["Fenster zu"]) end)
    HookEntries()
    UpdateTab()
end

function U.Open(view)
    if not ns.guild then
        ns.Print(L["Du bist in keiner Gilde."])
        return
    end
    if not CF() then C_AddOns.LoadAddOn("Blizzard_Communities") end
    local f = CF()
    if not f then return end
    if not f:IsShown() then ToggleCommunitiesFrame() end
    C_Timer.After(0, function()
        UpdateTab()
        if tab and tab:IsShown() then
            U.ShowPanel(view)
        else
            ns.Print(L["Links im Fenster die Gilde auswählen, dann rechts den Reiter CORE BAKERS anklicken."])
        end
    end)
end
