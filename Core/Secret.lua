local _, ns = ...

--[[ ns.Secret — the single gate for Midnight secret values (Patch 12.0.0, "Secret values" on warcraft.wiki.gg).
    A value reported secret may be passed to display sinks (SetText, SetValue, SetTexture …) but never
    compared, tested, used in arithmetic or stored. ]]
ns.Secret = {
    -- Forever 1.60.1 has issecretvalue too; the fallback keeps an older or stripped client from erroring
    IsSecret = issecretvalue or function() return false end,
}

-- In a fight, an encounter, a Mythic+ run and a PvP match auras are closed to addons: asking for one by its number is an error, and
-- a question for a certain spell gets no answer, which looks like "not there". (To show auras then: UI/Auras/Set.lua.)
function ns.Secret.AurasClosed() return C_Secrets.ShouldAurasBeSecret() end
-- Whether the game takes no orders about auras (and other things) just now: the same times, and on some maps.
local LIMITS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map" }
function ns.Secret.Restricted()
    for _, kind in ipairs(LIMITS) do
        if C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType[kind]) then return true end
    end
    return InCombatLockdown()
end
function ns.Secret.AuraClosed(spellID) return C_Secrets.ShouldSpellAuraBeSecret(spellID) end -- (a few spells never are)

--[[ Patch 12.2.0: a secret says what it may be used for (Enum.SecretCapability). What is read through a number curve may fill a bar, and
    no longer be an opacity; only what comes out of a colour curve may. Before 12.2.0 it is the other way round: only the game itself
    may put a secret into a colour curve. So both are kept, and the client decides.
        NewAlpha({ { x, alpha }, … })      steps: that alpha from x (0 to 1) up
        SetAlpha(region, steps, read, …)   read(curve, …) asks the game: with the curve, or for the plain share when it is nil
        ShowWhen(region, yes)              yes may be secret
        CurveColor(curve, read, …)         the colour of a colour curve; nil when the game does not answer ]]
local function capped() return rawget(Enum, "SecretCapability") ~= nil end
ns.Secret.Capped = capped

function ns.Secret.NewAlpha(steps)
    local ok, out = pcall(function()
        local color = capped()
        local curve = color and C_CurveUtil.CreateColorCurve() or C_CurveUtil.CreateCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        for _, p in ipairs(steps) do curve:AddPoint(p[1], color and CreateColor(1, 1, 1, p[2]) or p[2]) end
        return curve
    end)
    return ok and out or nil
end

local function alpha(curve, read, ...)
    if not capped() then return read(curve, ...) end
    return (select(4, curve:EvaluateUnpacked(read(nil, ...))))
end

function ns.Secret.SetAlpha(region, curve, read, ...)
    local ok, a = pcall(alpha, curve, read, ...)
    return ok and pcall(region.SetAlpha, region, a)
end

-- Shown when yes. A yes or no the game does not let us use (12.2.0 names none for "this cast is at you") leaves it hidden.
function ns.Secret.ShowWhen(region, yes)
    local ok = pcall(region.SetAlphaFromBoolean, region, yes, 1, 0)
    if not ok then region:SetAlpha(0) end
    return ok
end

function ns.Secret.CurveColor(curve, read, ...)
    local ok, color
    if capped() then
        local okX, x = pcall(read, nil, ...)
        if okX then ok, color = pcall(curve.Evaluate, curve, x) end
    else
        ok, color = pcall(read, curve, ...)
    end
    return ok and type(color) == "table" and color.GetRGB and color or nil
end
-- The two that are read so.
function ns.Secret.HealthShare(curve, unit) return UnitHealthPercent(unit, true, curve) end
function ns.Secret.PowerShare(curve, unit, kind) return UnitPowerPercent(unit, kind, false, curve) end
