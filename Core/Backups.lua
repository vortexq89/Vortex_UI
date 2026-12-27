local _, ns = ...
local DB, Profiles = ns.DB, ns.Profiles

--[[ ns.Backups: the profile in use, kept once a day by itself. A copy is the same text as an exported profile, compressed, and is
    taken a while after login, when nobody waits for it; one that holds the same settings as the last is not kept twice.
    Restoring makes a profile of its own out of a copy and switches to it, so nothing you have now is lost. ]]
local B = { KEEP = 7 }
ns.Backups = B
local DAY, DELAY = 20 * 3600, 25 -- (a little less than a day: who logs in every evening gets one every evening)

function B:List()
    local g = DB.sv.global
    if type(g.backups) ~= "table" then g.backups = {} end
    return g.backups
end

-- Newest first. force: from the button, whatever the time.
function B:Make(force)
    local list = self:List()
    local last = list[1]
    if not force and last and GetServerTime() - (tonumber(last.at) or 0) < DAY then return false end
    local text, code = Profiles:Export()
    if last and last.code == code then last.at = GetServerTime(); return false end
    table.insert(list, 1, { at = GetServerTime(), name = DB:GetProfileName(), code = code, text = text })
    for i = #list, self.KEEP + 1, -1 do list[i] = nil end
    return true
end

function B.Label(e) return ("%s  ·  %s"):format(date("%Y-%m-%d %H:%M", e.at), tostring(e.name)) end

-- The name of the profile the copy became, or nil and why not.
function B:Restore(index)
    local e = self:List()[index]
    if not e then return nil, "IMPORT_ERR_EMPTY" end
    local payload, err = Profiles:Decode(e.text)
    if not payload then return nil, err end
    return Profiles:Import(payload, ("%s %s"):format(tostring(e.name), date("%d.%m.", e.at)))
end

ns.Events:On("PLAYER_LOGIN", B, function()
    C_Timer.After(DELAY, function() ns.Combat:Run("backups", function() B:Make() end) end)
end)
