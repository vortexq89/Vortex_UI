local _, ns = ...

--[[ Sim export: the character as SimulationCraft text.

    Two texts come from here. X.Text is the one players copy to Raidbots or into the SimulationCraft program: the same
    text as the SimulationCraft addon writes (simulationcraft/simc-addon by Theck, navv_ and seriallos, public domain
    under the Unlicense), line for line: its header, the saved talent loadouts, each item with its name, the gear in
    the bags and the bank, the Great Vault's choices, linked items, the currencies and achievements of the upgrade
    system and the checksum. Sites know that text, so it is followed exactly; tools/sync/simc_parity.lua runs both
    exporters in the same made-up game and compares them. X.Profile is the short one the Vortex app gets: the character
    and gear lines of the same text, without comments, in the plain letters the app accepts.

    Not written, although that addon does: the lines of the Titan disc belt of 11.1.7, and the bonus roll items (it
    records those itself as they are won).

    Everything here reads plain item links and character APIs out of combat; links are checked with ns.Secret before
    they are parsed. ]]
local Secret = ns.Secret
local D = ns.SimExportData
local X = {}
ns.SimExport = X

X.FURY = 72 -- Titan's Grip: two-handers go in either hand

-- Primary professions (SkillLine, CategoryID 11).
local PROFESSIONS = {
    [164] = "blacksmithing", [165] = "leatherworking", [171] = "alchemy", [182] = "herbalism", [186] = "mining",
    [197] = "tailoring", [202] = "engineering", [333] = "enchanting", [393] = "skinning", [755] = "jewelcrafting",
    [773] = "inscription",
}

-- Equipment slot -> SimC slot (shirt and tabard are exported but never compared).
X.SLOT_NAMES = {
    [1] = "head", [2] = "neck", [3] = "shoulder", [4] = "shirt", [5] = "chest", [6] = "waist", [7] = "legs",
    [8] = "feet", [9] = "wrist", [10] = "hands", [11] = "finger1", [12] = "finger2", [13] = "trinket1",
    [14] = "trinket2", [15] = "back", [16] = "main_hand", [17] = "off_hand", [19] = "tabard",
}
X.SLOT_ORDER = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17 }

-- Item link modifier types SimC understands (ItemModification).
local MOD_DROP_LEVEL, MOD_CONTENT_TUNING, MOD_CRAFTED_1, MOD_CRAFTED_2, MOD_REDIRECTED = 9, 28, 29, 30, 64

-- A name in plain letters only: what the Vortex app lets through.
local function plain(s)
    s = tostring(s or ""):lower():gsub("%s+", "_")
    return (s:gsub("[^a-z0-9_]", ""))
end

-- SimulationCraft's token of a name, by the rule of the SimulationCraft addon: lower case, spaces become underscores,
-- digits, plain letters and % + . _ stay, and so does every letter of another alphabet (a realm in Cyrillic or
-- Hangul keeps its name); one underscore at the end goes.
local function token(s)
    s = tostring(s or ""):lower():gsub(" ", "_")
    local out, i = {}, 1
    while i <= #s do
        local b = s:byte(i)
        local size = b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1
        if size > 1 then
            out[#out + 1] = s:sub(i, i + size - 1)
        elseif (b >= 48 and b <= 57) or (b >= 97 and b <= 122) or b == 37 or b == 43 or b == 46 or b == 95 then
            out[#out + 1] = s:sub(i, i)
        end
        i = i + size
    end
    s = table.concat(out)
    return s:sub(-1) == "_" and s:sub(1, -2) or s
end
X.Token = token

-- "item:..." -> array of numbers (empty fields are 0); nil for anything that is not a plain item link.
function X.Split(link)
    if type(link) ~= "string" or Secret.IsSecret(link) then return nil end
    local body = link:match("item:([%-%d:]+)")
    if not body then return nil end
    local out, i = {}, 0
    for field in (body .. ":"):gmatch("([^:]*):") do
        i = i + 1
        out[i] = tonumber(field) or 0
    end
    out.n = i
    return out
end

-- Bonus IDs and the index after them (the modifier count).
local BONUS_COUNT = 13
local function bonuses(f)
    local list = {}
    local n = f[BONUS_COUNT] or 0
    for i = 1, math.min(n, 40) do list[i] = f[BONUS_COUNT + i] or 0 end
    return list, BONUS_COUNT + n + 1
end

-- Stable item identity shared with the Vortex app: item ID and sorted bonus IDs ("212400:10390:11977").
function X.Key(link)
    local f = X.Split(link)
    if not f or (f[1] or 0) <= 0 then return nil end
    local list = bonuses(f)
    table.sort(list)
    local parts = { tostring(f[1]) }
    for _, b in ipairs(list) do if b > 0 then parts[#parts + 1] = tostring(b) end end
    return table.concat(parts, ":")
end

local function positive(list)
    for _, v in ipairs(list) do if v <= 0 then return false end end
    return #list > 0
end

local function gemsOf(f)
    local gems = {}
    for i = 3, 6 do gems[i - 2] = f[i] > 0 and f[i] or 0 end
    while #gems > 0 and gems[#gems] == 0 do gems[#gems] = nil end
    return gems
end

-- The modifier pairs after the bonus IDs (drop level, content tuning, crafted and redirected stats).
local function modifiers(f, at, out)
    local crafted = {}
    for i = 1, math.min(f[at] or 0, 20) do
        local kind, value = f[at + 2 * i - 1], f[at + 2 * i]
        if value and value > 0 then
            if kind == MOD_DROP_LEVEL then out[#out + 1] = "drop_level=" .. value
            elseif kind == MOD_CONTENT_TUNING then out[#out + 1] = "content_tuning=" .. value
            elseif kind == MOD_CRAFTED_1 or kind == MOD_CRAFTED_2 then crafted[#crafted + 1] = value
            elseif kind == MOD_REDIRECTED then out[#out + 1] = "redirected_base_stats=" .. value end
        end
    end
    if #crafted > 0 then out[#out + 1] = "crafted_stats=" .. table.concat(crafted, "/") end
end

-- Gem bonus IDs follow the modifiers, after the first relic's bonus count.
local function gemBonuses(f, at)
    local list = {}
    local gemAt = at + 2 * (f[at] or 0) + 2
    for i = 1, math.min(f[gemAt] or 0, 8) do
        local v = f[gemAt + i]
        if v and v > 0 then list[#list + 1] = v end
    end
    return list
end

-- SimC item options for a link: ",id=…,enchant_id=…,…" (what follows "slot=" in a profile).
function X.ItemLine(link)
    local f = X.Split(link)
    if not f or (f[1] or 0) <= 0 then return nil end
    local out = { ",id=" .. f[1] }
    if f[2] > 0 then out[#out + 1] = "enchant_id=" .. f[2] end
    local gems = gemsOf(f)
    if #gems > 0 then out[#out + 1] = "gem_id=" .. table.concat(gems, "/") end
    local list, at = bonuses(f)
    if positive(list) then out[#out + 1] = "bonus_id=" .. table.concat(list, "/") end
    modifiers(f, at, out)
    local gb = gemBonuses(f, at)
    if #gb > 0 then out[#out + 1] = "gem_bonus_id=" .. table.concat(gb, "/") end
    local quality = C_TradeSkillUI.GetItemCraftedQualityByItemInfo(link)
    if type(quality) == "number" and quality > 0 then out[#out + 1] = "crafting_quality=" .. quality end
    return table.concat(out, ",")
end

-- The race as SimulationCraft names it: the race's file name split at capitals (VoidElf -> void_elf); Scourge is
-- "undead"; the two Midnight races without a file name use SimC's skyborne names.
function X.Race()
    local _, file, raceID = UnitRace("player")
    if raceID == 95 then return "skyborne_alliance" end
    if raceID == 96 then return "skyborne_horde" end
    if file == "Scourge" then return "undead" end
    local words = {}
    for w in tostring(file or ""):gmatch("%u%l*") do words[#words + 1] = w end
    return token(table.concat(words, " "))
end

-- A Zandalari troll's loa, by the buff it gives (nothing when the game does not answer for auras right now).
local function loa()
    if Secret.AurasClosed() then return nil end
    for spellID, name in pairs(D.loas) do
        if C_UnitAuras.GetPlayerAuraBySpellID(spellID) then return name end
    end
end

-- Realm and region as LibRealmInfo knows them, when another addon brought that library: the Latin name of a Russian
-- realm, and the region of the realm instead of the region of the login (the two differ for players who switch).
local function realmInfo()
    local lib = LibStub and LibStub("LibRealmInfo", true)
    if not (lib and lib.GetRealmInfoByUnit) then return nil end
    local ok, _, realm, _, _, _, _, region, _, _, latin = pcall(lib.GetRealmInfoByUnit, lib, "player")
    if ok then return latin or realm, region end
end

local function talentText(configID)
    local s = configID and C_Traits.GenerateImportString(configID)
    if type(s) == "string" and s ~= "" then return s end
end

-- Purchased entries of a trait system (Midnight's Omnium: system 48) as entryID:rank/…
local OMNIUM_SYSTEM = 48
local function omnium()
    local configID = C_Traits.GetConfigIDBySystemID and C_Traits.GetConfigIDBySystemID(OMNIUM_SYSTEM)
    local info = configID and C_Traits.GetConfigInfo(configID)
    if not (info and info.treeIDs) then return nil end
    local out = {}
    for _, treeID in ipairs(info.treeIDs) do
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
            local node = C_Traits.GetNodeInfo(configID, nodeID)
            if node and (node.ranksPurchased or 0) > 0 and node.activeEntry then
                out[#out + 1] = node.activeEntry.entryID .. ":" .. (node.currentRank or node.ranksPurchased)
            end
        end
    end
    return #out > 0 and table.concat(out, "/") or nil
end

local function professions()
    local out = {}
    local a, b = GetProfessions()
    for _, index in ipairs({ a or false, b or false }) do
        if index then
            local _, _, rank, _, _, _, skillLine = GetProfessionInfo(index)
            if PROFESSIONS[skillLine] and rank then out[#out + 1] = PROFESSIONS[skillLine] .. "=" .. rank end
        end
    end
    return #out > 0 and table.concat(out, "/") or nil
end

function X.SpecID()
    local index = C_SpecializationInfo.GetSpecialization()
    return index and C_SpecializationInfo.GetSpecializationInfo(index), index
end

-- Who the character is, read once for both texts; nil, reason when it cannot be told yet.
local function character()
    local _, class = UnitClass("player")
    local specID, specIndex = X.SpecID()
    local specName = D.specs[specID]
    if not (class and specName) then return nil, "SIM_ERR_SPEC" end
    local race = X.Race()
    local realm, region = realmInfo()
    local lootSpec = GetLootSpecialization()
    return {
        name = UnitName("player") or "Player", class = class, level = UnitLevel("player"), race = race,
        loa = race == "zandalari_troll" and loa() or nil,
        realm = realm or GetRealmName() or "",
        region = region or (GetCurrentRegionName and GetCurrentRegionName()) or D.regions[GetCurrentRegion()] or "",
        specID = specID, specIndex = specIndex, specName = specName,
        -- a spec that addon's list of roles does not know gets an empty role, and SimulationCraft then uses its own
        role = D.roles[specID] or "",
        lootSpec = D.specs[lootSpec ~= 0 and lootSpec or specID] or specName,
        professions = professions(),
    }
end

---------------------------------------------------------------- the short text for the Vortex app
-- The character part (without gear); nil, reason when it cannot be built yet.
function X.Header()
    local c, err = character()
    if not c then return nil, err end
    local lines = { ("%s=\"%s\""):format(c.class:lower(), c.name), "level=" .. c.level, "race=" .. c.race }
    if c.loa then lines[#lines + 1] = "zandalari_loa=" .. c.loa end
    local region, server = plain(c.region), plain(c.realm)
    if region ~= "" then lines[#lines + 1] = "region=" .. region end
    if server ~= "" then lines[#lines + 1] = "server=" .. server end
    if c.role ~= "" then lines[#lines + 1] = "role=" .. c.role end
    if c.professions then lines[#lines + 1] = "professions=" .. c.professions end
    lines[#lines + 1] = "spec=" .. token(c.specName)
    local t = talentText(C_ClassTalents.GetActiveConfigID())
    if not (t and t:match("^[%w+/]+$")) then return nil, "SIM_ERR_TALENTS" end
    lines[#lines + 1] = "talents=" .. t
    local o = omnium()
    if o then lines[#lines + 1] = "omnium_talents=" .. o end
    return lines
end

-- The character and every equipped item, one option a line.
function X.Profile()
    local lines, err = X.Header()
    if not lines then return nil, err end
    for _, slot in ipairs(X.SLOT_ORDER) do
        local link = GetInventoryItemLink("player", slot)
        local line = link and X.ItemLine(link)
        if line then lines[#lines + 1] = X.SLOT_NAMES[slot] .. "=" .. line end
    end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------- the text players copy
-- The slots of that text in its order, by number: an item of the bags is listed under the number of its equip location.
local TEXT_SLOTS = { "head", "neck", "shoulder", "back", "chest", "shirt", "tabard", "wrist", "hands", "waist", "legs",
    "feet", "finger1", "finger2", "trinket1", "trinket2", "main_hand", "off_hand" }

-- The item's name as its link shows it, without icons; nil when the link has none.
local function linkName(link)
    local name = link:match("|h%[(.*)%]|")
    name = name and strtrim((name:gsub("|%a.+|%a", "")))
    return name ~= "" and name or nil
end

-- "Name (item level)" as the comment over an item's line; nil while the game has not loaded the item.
local function nameAndLevel(link)
    local name, level = linkName(link), C_Item.GetDetailedItemLevelInfo(link)
    return name and level and ("%s (%d)"):format(name, level) or nil
end

-- One loadout as a line: the active one as an option, a saved one as a comment under its name.
local function loadoutLines(out, configID, active, label, option)
    local text = talentText(configID)
    if not text then return false end
    if active then
        out[#out + 1] = "talents=" .. text
    else
        local info = C_Traits.GetConfigInfo(configID)
        -- (the game doubles a pipe in a name; the checksum is made over the text as it is pasted)
        out[#out + 1] = ("# %s: %s"):format(label, tostring(info and info.name or ""):gsub("||", "|"))
        out[#out + 1] = ("# %s=%s"):format(option, text)
    end
    return true
end

-- A loadout of another spec carries the spec it was read under: the same text with that spec's number in its place.
local HEADER_BITS, SPEC_BITS = 8, 16
local function forSpec(text, specID)
    local from, to = ExportUtil.MakeImportDataStream(text), ExportUtil.MakeExportDataStream()
    to:AddValue(HEADER_BITS, from:ExtractValue(HEADER_BITS))
    from:ExtractValue(SPEC_BITS)
    to:AddValue(SPEC_BITS, specID)
    local left = from:GetNumberOfBits() - HEADER_BITS - SPEC_BITS
    while left > 0 do
        local n = math.min(left, 6)
        to:AddValue(n, from:ExtractValue(n))
        left = left - n
    end
    return to:GetExportString()
end

-- The saved talent builds of the spec you play, without the one in use: { { name, talents }, … }
function X.Builds()
    local c = character()
    local out, active = {}, C_ClassTalents.GetActiveConfigID()
    for _, configID in ipairs(c and C_ClassTalents.GetConfigIDsBySpecID(c.specID) or {}) do
        local text = configID ~= active and talentText(configID)
        local info = text and C_Traits.GetConfigInfo(configID)
        if info then out[#out + 1] = { name = tostring(info.name or ""), talents = text } end
    end
    return out
end

local function offspecLines(out, c)
    for index = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(select(3, UnitClass("player"))) do
        local specID, specName = C_SpecializationInfo.GetSpecializationInfo(index)
        if index ~= c.specIndex and specID then
            local lines = {}
            for _, configID in ipairs(C_ClassTalents.GetConfigIDsBySpecID(specID) or {}) do
                local text = talentText(configID)
                if text then
                    local info = C_Traits.GetConfigInfo(configID)
                    lines[#lines + 1] = ("# Offspec Loadout: %s"):format(tostring(info and info.name or ""):gsub("||", "|"))
                    lines[#lines + 1] = "# offspec_talents=" .. forSpec(text, specID)
                end
            end
            if #lines > 0 then
                out[#out + 1] = ""
                out[#out + 1] = "### Offspec Loadouts: " .. tostring(specName)
                for _, line in ipairs(lines) do out[#out + 1] = line end
            end
        end
    end
end

-- Wearable items of every bag, the bank and the warband bank (the bank answers only once it was opened), in the
-- order of the paper doll.
local function bagLines(out)
    local k = Constants.InventoryConstants
    local last = 1 + k.NumBagSlots + k.NumReagentBagSlots + k.NumCharacterBankSlots + k.NumAccountBankSlots
    local found = {}
    for bag = 0, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            local slotNum = itemID and D.slots[select(4, C_Item.GetItemInfoInstant(itemID)) or ""]
            local link = slotNum and C_Container.GetContainerItemLink(bag, slot)
            local line = link and not Secret.IsSecret(link) and X.ItemLine(link)
            if line then
                found[#found + 1] = { slot = slotNum, at = #found, line = TEXT_SLOTS[slotNum] .. "=" .. line, name = nameAndLevel(link) }
            end
        end
    end
    if #found == 0 then return end
    table.sort(found, function(a, b) if a.slot ~= b.slot then return a.slot < b.slot end return a.at < b.at end)
    out[#out + 1] = ""
    out[#out + 1] = "### Gear from Bags"
    for _, it in ipairs(found) do
        out[#out + 1] = "#"
        if it.name then out[#out + 1] = "# " .. it.name end
        out[#out + 1] = "# " .. it.line
    end
end

local function vaultLines(out)
    if not (C_WeeklyRewards and C_WeeklyRewards.HasAvailableRewards()) then return end
    out[#out + 1] = ""
    out[#out + 1] = "### Weekly Reward Choices"
    for _, activity in ipairs(C_WeeklyRewards.GetActivities() or {}) do
        for _, reward in ipairs(activity.rewards or {}) do
            -- (only an item has an itemDBID: crests and other currencies are not gear)
            local link = reward.itemDBID and C_WeeklyRewards.GetItemHyperlink(reward.itemDBID)
            link = type(link) == "string" and not Secret.IsSecret(link) and link
            local slotNum = link and D.slots[select(4, C_Item.GetItemInfoInstant(reward.id)) or ""]
            local line = slotNum and X.ItemLine(link)
            if line then
                out[#out + 1] = "#"
                local name = nameAndLevel(link)
                if name then out[#out + 1] = "# " .. name end
                out[#out + 1] = ("# %s=%s"):format(TEXT_SLOTS[slotNum], line)
            end
        end
    end
    out[#out + 1] = "#"
    out[#out + 1] = "### End of Weekly Reward Choices"
end

-- Items somebody linked: nil, a reason when one of them is not gear.
local function linkedLines(out, links)
    if not (links and links[1]) then return true end
    out[#out + 1] = ""
    out[#out + 1] = ""
    out[#out + 1] = "### Linked gear"
    for _, link in ipairs(links) do
        local name, _, _, _, _, _, _, _, equipLoc = C_Item.GetItemInfo(link)
        local slotNum, line = D.slots[equipLoc or ""], X.ItemLine(link)
        if not (name and slotNum and line) then return nil, "SIM_ERR_NOT_GEAR" end
        out[#out + 1] = "#"
        out[#out + 1] = "# " .. name
        out[#out + 1] = ("# %s=%s"):format(TEXT_SLOTS[slotNum], line)
    end
    return true
end

-- What sites read to plan upgrades: the currencies and items of the upgrade system, the highest item level each slot
-- has seen, and the achievements that make upgrades cheaper.
local function upgradeLines(out)
    out[#out + 1] = ""
    out[#out + 1] = "### Additional Character Info"
    local function quantities(ids, form, onlyOwned)
        local list = {}
        for _, id in ipairs(ids) do
            local info = C_CurrencyInfo.GetCurrencyInfo(id)
            if info and (info.quantity > 0 or not onlyOwned) then list[#list + 1] = form:format(id, info.quantity) end
        end
        return list
    end
    out[#out + 1] = "#"
    out[#out + 1] = "# catalyst_currencies=" .. table.concat(quantities(D.catalystCurrencies, "%d:%d"), "/")
    local upgrade = quantities(D.upgradeCurrencies, "c:%d:%d", true)
    for _, itemID in ipairs(D.upgradeItems) do
        local count = C_Item.GetItemCount(itemID, true, true, true)
        if count > 0 then upgrade[#upgrade + 1] = ("i:%d:%d"):format(itemID, count) end
    end
    out[#out + 1] = "#"
    out[#out + 1] = "# upgrade_currencies=" .. table.concat(upgrade, "/")
    local marks = {}
    for slot = 0, 16 do -- (Enum.ItemRedundancySlot, not the slots of the paper doll)
        local mine, account = C_ItemUpgrade.GetHighWatermarkForSlot(slot)
        if mine or account then marks[#marks + 1] = ("%d:%d:%d"):format(slot, mine or 0, account or 0) end
    end
    out[#out + 1] = "#"
    out[#out + 1] = "# slot_high_watermarks=" .. table.concat(marks, "/")
    local done = {}
    for _, id in ipairs(D.upgradeAchievements) do
        if select(4, GetAchievementInfo(id)) then done[#done + 1] = id end
    end
    out[#out + 1] = "#"
    out[#out + 1] = "# upgrade_achievements=" .. table.concat(done, "/")
    out[#out + 1] = "#"
    out[#out + 1] = "# bonus_roll_currencies=" .. table.concat(quantities(D.bonusRollCurrencies, "%d:%d"), "/")
end

-- Adler-32 (RFC 1950) of the text as it is pasted: readers check it to see that nobody edited the text.
function X.Checksum(text)
    local a, b = 1, 0
    for i = 1, #text do
        a = (a + text:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return ("%x"):format(b * 65536 + a)
end

-- The whole text; nil, reason when it cannot be written now. opts.bags = false leaves the bags out, opts.offspec
-- adds the loadouts of the other specs, opts.links lists item links to add.
function X.Text(opts)
    opts = opts or {}
    if InCombatLockdown() then return nil, "SIM_ERR_COMBAT" end
    if C_Traits.GetLoadoutSerializationVersion() ~= D.loadoutVersion then return nil, "SIM_ERR_FORMAT" end
    local c, err = character()
    if not c then return nil, err end
    local version, build, _, toc = GetBuildInfo()
    local out = {
        ("# %s - %s - %s - %s%s"):format(c.name, c.specName, date("%Y-%m-%d %H:%M"), c.region,
            c.realm ~= "" and ("/" .. c.realm) or ""),
        "# SimC Addon " .. D.version,
        ("# WoW %s.%s, TOC %s"):format(version, build, toc),
        ("# Requires SimulationCraft %s or newer"):format(D.requires),
        -- the four lines above are that addon's, and readers look for them; this one says who wrote the text
        ("# Written by Vortex UI %s in the SimulationCraft addon's format"):format(ns.version or "?"),
        "",
        ("%s=\"%s\""):format(token(c.class), c.name),
        "level=" .. c.level,
        "race=" .. c.race,
    }
    if c.loa then out[#out + 1] = "zandalari_loa=" .. c.loa end
    out[#out + 1] = "region=" .. token(c.region)
    if token(c.realm) ~= "" then out[#out + 1] = "server=" .. token(c.realm) end
    out[#out + 1] = "role=" .. c.role
    out[#out + 1] = c.professions and ("professions=" .. c.professions) or ""
    out[#out + 1] = "spec=" .. token(c.specName)
    out[#out + 1] = "# loot_spec=" .. token(c.lootSpec)
    out[#out + 1] = ""
    local active = C_ClassTalents.GetActiveConfigID()
    if not loadoutLines(out, active, true) then
        out[#out + 1] = "# Unable to export talents - no talent data from the client yet, try /simc again"
    end
    out[#out + 1] = ""
    for _, configID in ipairs(C_ClassTalents.GetConfigIDsBySpecID(c.specID) or {}) do
        loadoutLines(out, configID, configID == active, "Saved Loadout", "talents")
    end
    if opts.offspec then offspecLines(out, c) end
    local o = omnium()
    if o then
        out[#out + 1] = ""
        out[#out + 1] = "omnium_talents=" .. o
    end
    out[#out + 1] = ""
    for _, slot in ipairs(X.SLOT_ORDER) do
        local link = GetInventoryItemLink("player", slot)
        local line = link and not Secret.IsSecret(link) and X.ItemLine(link)
        if line then
            local name = nameAndLevel(link)
            if name then out[#out + 1] = "# " .. name end
            out[#out + 1] = X.SLOT_NAMES[slot] .. "=" .. line
        end
    end
    if opts.bags ~= false then bagLines(out) end
    vaultLines(out)
    local ok, why = linkedLines(out, opts.links)
    if not ok then return nil, why end
    upgradeLines(out)
    out[#out + 1] = ""
    out[#out + 1] = ""
    local text = table.concat(out, "\n")
    return text .. "# Checksum: " .. X.Checksum((text:gsub("||", "|")))
end
