-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local ADDON, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local Errors = ns.Errors
local M = ns:GetModule("Bugs")

--[[ Sending without the Vortex app. An addon cannot reach the internet, but a browser can: this window shows a link and the same
    link as a QR code. The report travels inside the link, after the "#", and the page behind it (vq8s.com/phoenix/r,
    worker/phoenix/report.mjs of the website) shows all of it before the player presses Send there.
    The text in the link: base64url(deflate(records)). Records are split by \30, fields by \31. The first record: "1", install
    id, version, interface, build, locale, flavor; every other one an error of Vortex UI: session-number, hash, kind,
    count, first and last seen, source, message, stack, locals. Everything in it was cleaned when it was caught.
    M:OpenSend(report) opens the window; when Vortex itself had an error, the player is asked once (maybe). ]]
local URL = "https://vq8s.com/phoenix/r#"
local E = C_EncodingUtil
local FS, RS = "\31", "\30"
local DAYS, MOST, APP_DAYS = 7, 3, 14
local WIDTH, TEXT_W, PLATE = 620, 250, 330

local function clip(s, n) s = tostring(s or ""):gsub("[\30\31]", " "); return s:sub(1, n) end
local function lines(s, n)
    local out = {}
    for line in tostring(s or ""):gmatch("[^\n]+") do
        if #out == n then break end
        out[#out + 1] = line
    end
    return table.concat(out, "\n")
end

-- Vortex's own errors of the last days, newest first.
function M.OwnReports()
    local out, since = {}, time() - DAYS * 86400
    for _, r in ipairs(Errors:GetReports()) do
        if r.source == ADDON and r.lastSeen >= since and r.id ~= "" then out[#out + 1] = r end
    end
    table.sort(out, function(a, b) return a.lastSeen > b.lastSeen end)
    return out
end

-- size = { how many errors, letters of a message, lines and letters of a stack, letters of the locals }
function M.SendLink(list, size)
    local c = Errors.client or {}
    local out = { table.concat({ "1", Errors:GetInstallId(), ns.version, tostring(c.interface or 0), tostring(c.build or ""),
        GetLocale(), ns.flavor }, FS) }
    for i = 1, math.min(#list, size[1]) do
        local r = list[i]
        out[#out + 1] = table.concat({ r.id:match("^%x+%-(.+)$") or "0-0", r.hash, r.kind, tostring(r.count), tostring(r.firstSeen),
            tostring(r.lastSeen), r.source, clip(r.message, size[2]), clip(lines(r.stack, size[3]), size[4]), clip(r.locals, size[5]) }, FS)
    end
    local code = E.EncodeBase64(E.CompressString(table.concat(out, RS)))
    return URL .. code:gsub("%+", "-"):gsub("/", "_"):gsub("=", "")
end

local WHOLE = { MOST, 1000, 30, 2500, 1200 }
-- a phone reads only so much: the newest error, with as much of its stack as fits
local SMALL = { { 1, 500, 12, 1400, 0 }, { 1, 400, 8, 900, 0 }, { 1, 300, 5, 500, 0 }, { 1, 250, 2, 200, 0 }, { 1, 120, 0, 0, 0 } }
function M.SmallLink(list)
    for _, size in ipairs(SMALL) do
        local link = M.SendLink(list, size)
        if #link <= M.QR_MAX then return link end
    end
end

---------------------------------------------------------------- the window
local window

-- One module is a whole number of screen pixels, or its edges blur and a phone cannot tell them apart.
local function drawCode(plate, link)
    local rows, size = M.QR(link or "")
    plate.none:SetShown(not rows)
    if not rows then return end
    local px = Skin.Pixels(plate, 1)
    local side = math.max(1, math.floor(PLATE / px / (size + 8))) * px -- (four empty modules on every side belong to the code)
    local left = math.floor((PLATE - side * size) / 2 / px) * px
    for i, box in ipairs(M.QRBoxes(rows, size)) do
        local t = plate.parts[i]
        if not t then
            t = plate:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(0, 0, 0, 1)
            t:SetTexelSnappingBias(0); t:SetSnapToPixelGrid(false)
            plate.parts[i] = t
        end
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", plate, "TOPLEFT", left + box[1] * side, -(left + box[2] * side))
        t:SetSize(box[3] * side, box[4] * side)
        t:Show()
    end
end

local function build()
    local f = W:Popup(L.BUGS_LINK_TITLE, WIDTH, PLATE + 102, "upload")
    f.text = W.Text(f, "body", "text.secondary")
    f.text:SetPoint("TOPLEFT", 16, -48); f.text:SetWidth(TEXT_W - 16)
    f.text:SetWordWrap(true); f.text:SetJustifyH("LEFT")
    f.what = W.Text(f, "desc", "text.muted")
    f.what:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -14); f.what:SetWidth(TEXT_W - 16)
    f.what:SetWordWrap(true); f.what:SetJustifyH("LEFT")
    -- white on purpose, whatever the theme: a phone wants dark on light
    f.plate = CreateFrame("Frame", nil, f)
    f.plate:SetSize(PLATE, PLATE)
    f.plate:SetPoint("TOPRIGHT", -16, -44)
    f.plate.bg = f.plate:CreateTexture(nil, "BACKGROUND")
    f.plate.bg:SetAllPoints()
    f.plate.bg:SetColorTexture(1, 1, 1, 1)
    f.plate.parts = {}
    f.plate.none = W.Text(f.plate, "desc", "text.muted", "CENTER")
    f.plate.none:SetPoint("CENTER"); f.plate.none:SetText("–")
    f.link = W:Input(f, WIDTH - 32 - 138)
    f.link:SetPoint("BOTTOMLEFT", 16, 16)
    ns.HookScript(f.link, "OnEditFocusGained", function(self) self:HighlightText() end)
    ns.HookScript(f.link, "OnTextChanged", function(self, user) -- (to copy, not to change)
        if user then self:SetText(f.url); self:SetCursorPosition(0); self:HighlightText() end
    end)
    ns.HookScript(f.link, "OnEscapePressed", function() f:Hide() end)
    f.copy = W:Button(f, L.CHAT_COPY_URL, "primary", "copy", 130)
    f.copy:SetPoint("BOTTOMRIGHT", -16, 15)
    f.copy.onClick = function()
        f.link:SetFocus(); f.link:HighlightText()
        f.text:SetText(L.BUGS_LINK_COPY)
    end
    f.link:SetPoint("RIGHT", f.copy, "LEFT", -8, 0)
    f.Draw = function() drawCode(f.plate, f.small) end
    return f
end

-- report: this one first (nil: the newest); without an error of Vortex's the page takes what the player writes.
function M:OpenSend(report)
    if not Errors:Store() then Errors:Open(true); Errors:SetActive(false) end -- (the error catcher is switched off: an idea only)
    local list = M.OwnReports()
    if report and report.source == ADDON then
        for i = #list, 1, -1 do if list[i] == report then table.remove(list, i) end end
        table.insert(list, 1, report)
    end
    window = window or build()
    local f = window
    f.url = M.SendLink(list, WHOLE)
    f.link:SetValue(f.url); f.link:SetCursorPosition(0)
    f.text:SetText(L.BUGS_LINK_TEXT)
    local n = math.min(#list, MOST)
    f.what:SetText(n == 0 and L.BUGS_LINK_NONE or n == 1 and L.BUGS_LINK_ONE or L.BUGS_LINK_SOME:format(n))
    f:Show(); f:Raise()
    for _, t in ipairs(f.plate.parts) do t:Hide() end
    f.plate.none:Hide()
    f.small = M.SmallLink(list)
    ns.After(0, f.Draw) -- (the window first: the code takes about a frame of its own)
    self:MarkAsked(list)
    return f
end

---------------------------------------------------------------- asking
-- { [hash] = when }: an error is asked about once, whatever the answer.
function M:MarkAsked(list)
    local sv = Errors:Store()
    sv.asked = type(sv.asked) == "table" and sv.asked or {}
    for hash, at in pairs(sv.asked) do if time() - at > 90 * 86400 then sv.asked[hash] = nil end end
    for _, r in ipairs(list) do sv.asked[r.hash] = time() end
end

-- The app sends by itself: nobody is asked while it does. (It writes its receipt into the addon's folder.)
function M.AppSends()
    local a = ns.Health:Delivery()
    return Errors:GetShare() and a ~= nil and a.at ~= nil and time() - a.at < APP_DAYS * 86400
end

-- The error to ask about, or nil: an own one nobody was asked about, of this version, still unfixed.
function M:ToAsk()
    if not self:IsEnabled() or not self.db.askSend or not Errors:GetShare() or M.AppSends() then return nil end
    local asked = Errors:Store() and Errors:Store().asked or {}
    for _, r in ipairs(M.OwnReports()) do
        if r.kind == "error" and r.addonVersion == ns.version and not asked[r.hash] then return r end
    end
end

-- Once per session, and only where it disturbs nobody: outside of a fight, a dungeon, a raid and a battleground.
local askedNow, queued = false, false
function M:AskSend()
    if askedNow or W.Asking() or InCombatLockdown() or IsInInstance() then return false end
    local r = self:ToAsk()
    if not r then return false end
    askedNow = true
    self:MarkAsked(M.OwnReports())
    W.Ask({ title = L.BUGS_ASK_TITLE, text = L.BUGS_ASK_TEXT, ok = L.BUGS_ASK_OK, cancel = L.BUGS_ASK_NO, icon = "bugs",
        onOk = function() self:OpenSend(r) end })
    return true
end
function M:ResetAsk() askedNow, queued = false, false end -- smoke tests

local function later(delay)
    if queued or askedNow then return end
    queued = true
    ns.After(delay, function() queued = false; M:AskSend() end)
end
local watch = {}
function M:WatchAsk(on)
    local Events = ns.Events
    if not on then return Events:OffAll(watch) end
    -- an error of the last session is asked about at this login: the player may have left right after it
    Events:On("PLAYER_ENTERING_WORLD", watch, function() later(20) end)
    Events:On("PLAYER_REGEN_ENABLED", watch, function() later(3) end)
    Events:Listen("VUI_BUG", watch, function(_, _, r, isNew) if r and isNew and r.source == ADDON then later(5) end end)
end
