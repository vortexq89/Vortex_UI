local _, ns = ...

--[[ ns.Supplies — what you want to have with you: your ammunition, where the game has any, and the items on the restock list
    (Automation > Restock), each with how many there are and how many you want. For the data bar and the reminders.
        .List()   { { id, have, want, low, ammo }, … }, the ammunition first       .Low()   the first that runs low, or nil ]]
local S = {}
ns.Supplies = S
local AMMO_LOW, PART = 200, 0.25 -- fewer than that much ammunition (hunters), or that part of what the list asks for

local function plain(v) if ns.Secret.IsSecret(v) then return nil end return v end

local function ammo()
    if not (ns:Supports("ammo") and UnitUsesAmmo("player")) then return nil end -- luacheck: ignore 113 (WoW Forever only)
    local id = plain(GetInventoryItemID("player", INVSLOT_AMMO))
    local hunter = select(2, UnitClass("player")) == "HUNTER"
    if not (id or hunter) then return nil end -- (a warrior's bow is for pulling: nothing to nag about)
    local have = id and plain(GetInventoryItemCount("player", INVSLOT_AMMO)) or 0
    return { id = id, have = have, low = hunter and have < AMMO_LOW, ammo = true }
end

function S.List()
    local out = { ammo() }
    local A = ns:Loaded("Automation")
    for _, e in ipairs(A and A.db and A:IsEnabled() and A.RestockRead(A.db.restock) or {}) do
        local have = plain(C_Item.GetItemCount(e.id)) or e.want
        out[#out + 1] = { id = e.id, have = have, want = e.want, low = have == 0 or have < e.want * PART }
    end
    return out
end

function S.Low()
    for _, e in ipairs(S.List()) do if e.low then return e end end
end
