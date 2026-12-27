local _, ns = ...
local M = ns:GetModule("Skins")

--[[ Number keys for Vortex's NPC dialogs: 1 to 9 pick the row with that number, Space takes the first one or presses the main
    button (accept, continue, complete). The keys are borrowed while such a window is open and given back when it closes or a fight
    begins; outside, 1 to 9 and Space do what they always do. ]]
local OWNER = {}
local keys, buttons, actions = nil, {}, {}
local NAMES = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "SPACE" }

local function build()
    keys = CreateFrame("Frame", nil, UIParent)
    for i, key in ipairs(NAMES) do
        local name = "VortexUI_DialogKey" .. i
        local b = CreateFrame("Button", name, keys)
        ns.Script(b, "OnClick", function() if actions[key] then ns.SafeCall(actions[key]) end end)
        buttons[key] = name
    end
end

function M.ReleaseDialogKeys()
    if not keys or InCombatLockdown() then return end
    ClearOverrideBindings(keys)
    actions = {}
end

-- list: the function of each number in order, plus list.space
function M.TakeDialogKeys(list)
    if not M.db.dialogKeys or InCombatLockdown() then return end
    if not keys then build() end
    M.ReleaseDialogKeys()
    for i = 1, math.min(9, #list) do actions[tostring(i)] = list[i] end
    actions.SPACE = list.space or list[1]
    for key in pairs(actions) do SetOverrideBindingClick(keys, true, key, buttons[key], "LeftButton") end
    ns.Events:On("PLAYER_REGEN_DISABLED", OWNER, M.ReleaseDialogKeys)
end

-- "1  " in the accent colour before the text of a row, while the keys are on
function M.DialogNumber(n) return M.db.dialogKeys and n and n <= 9 and ns.Theme:Wrap(n .. "  ", "accent.primary") or "" end
