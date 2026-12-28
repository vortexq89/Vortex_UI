--[[ Does Vortex write the same text as the SimulationCraft addon?

    Both exporters run here in the same made-up game: the SimulationCraft addon's own files (the reference copy in
    tools/sync/simc-addon, public domain) and Vortex_UI_Sim/Export.lua. The two texts have to agree line for line.
    Three things may differ and are checked on their own: the line in which Vortex says that it wrote the text, the
    order inside a list the other addon walks in no fixed order (currencies), and the checksum, which each text has
    to carry for itself.

        lua5.1 tools/sync/simc_parity.lua [repository root]
]]
local root = arg and arg[1] or "."
local REF = root .. "/tools/sync/simc-addon/"

---------------------------------------------------------------- the made-up game
local function link(fields, name)
    return ("|cffa335ee|Hitem:%s|h[%s]|h|r"):format(table.concat(fields, ":"), name)
end
-- id enchant gem1-4 suffix unique level spec mask context | bonus IDs | modifiers | relic bonus counts, crafter
local function item(id, name, opts)
    opts = opts or {}
    local f = { id, opts.enchant or "", opts.gem or "", opts.gem2 or "", "", "", "", "", 90, 63, "", opts.context or 13 }
    local bonus = opts.bonus or {}
    f[#f + 1] = #bonus
    for _, b in ipairs(bonus) do f[#f + 1] = b end
    local mods = opts.mods or {}
    f[#f + 1] = #mods / 2
    for _, m in ipairs(mods) do f[#f + 1] = m end
    for _ = 1, 4 do f[#f + 1] = "" end
    return link(f, name)
end

local ITEMS = { -- itemID -> equip location, item level
    [240001] = { "INVTYPE_HEAD", 272 }, [240002] = { "INVTYPE_NECK", 269 }, [240003] = { "INVTYPE_SHOULDER", 272 },
    [240004] = { "INVTYPE_CLOAK", 266 }, [240005] = { "INVTYPE_ROBE", 272 }, [240006] = { "INVTYPE_WRIST", 263 },
    [240007] = { "INVTYPE_HAND", 272 }, [240008] = { "INVTYPE_WAIST", 263 }, [240009] = { "INVTYPE_LEGS", 272 },
    [240010] = { "INVTYPE_FEET", 266 }, [240011] = { "INVTYPE_FINGER", 269 }, [240012] = { "INVTYPE_FINGER", 266 },
    [240013] = { "INVTYPE_TRINKET", 272 }, [240014] = { "INVTYPE_TRINKET", 259 }, [240015] = { "INVTYPE_WEAPON", 272 },
    [240016] = { "INVTYPE_HOLDABLE", 266 }, [240017] = { "INVTYPE_TABARD", 1 }, [240018] = { "INVTYPE_BODY", 1 },
    [240021] = { "INVTYPE_FINGER", 276 }, [240022] = { "INVTYPE_TRINKET", 276 }, [240023] = { "INVTYPE_2HWEAPON", 279 },
    [240024] = { "INVTYPE_SHIELD", 259 }, [240025] = { "INVTYPE_HEAD", 259 }, [240031] = { "INVTYPE_CHEST", 282 },
    [240032] = { "INVTYPE_FINGER", 282 }, [240041] = { "INVTYPE_LEGS", 285 },
    [6948] = { "", 1 }, [190001] = { "INVTYPE_BAG", 1 }, [211296] = { "", 1 }, [230906] = { "", 1 },
}

local function mage()
    return {
        name = "Tester", class = "MAGE", classID = 8, race = { "Void Elf", "VoidElf", 29 }, level = 90,
        realm = "Twisting Nether", region = "EU", specIndex = 2, lootSpec = 62,
        specs = { { 62, "Arcane", "DAMAGER", 4 }, { 63, "Fire", "DAMAGER", 4 }, { 64, "Frost", "DAMAGER", 4 } },
        professions = { { 197, 100 }, { 333, 87 } },
        talents = { active = 11, text = { [11] = "CABBBBfireactive", [21] = "CABBBBfiresaved1", [22] = "CABBBBfire||two", [31] = "CAAAAAarcane1" },
            names = { [21] = "Raid", [22] = "Keys || cleave", [31] = "Arcane ST" }, saved = { [63] = { 21, 22 }, [62] = { 31 }, [64] = {} } },
        omnium = { { 1001, 2 }, { 1002, 0 }, { 1003, 1 } },
        equipped = {
            [1] = item(240001, "Hood of Tests", { enchant = 7001, bonus = { 10390, 11977, 1520 }, mods = { 9, 90, 28, 2901 } }),
            [2] = item(240002, "Chain of Tests", { gem = 213743, gem2 = 213744, bonus = { 10390 } }),
            [3] = item(240003, "Mantle of Tests", { bonus = { 10390, 12000 } }),
            [15] = item(240004, "Cloak of Tests", { enchant = 7002 }),
            [5] = item(240005, "Robe of Tests", { bonus = { 10390 }, mods = { 29, 36, 30, 40, 64, 240031 } }),
            [4] = item(240018, "Plain Shirt"), [19] = item(240017, "Guild Tabard"),
            [9] = item(240006, "Cuffs of Tests", { gem = 213743 }), [10] = item(240007, "Gloves of Tests"),
            [6] = item(240008, "Cord of Tests"), [7] = item(240009, "Leggings of Tests", { enchant = 7003 }),
            [8] = item(240010, "Slippers of Tests"), [11] = item(240011, "Band of Tests", { enchant = 7004, gem = 213745 }),
            [12] = item(240012, "Seal of Tests"), [13] = item(240013, "Orb of Tests"), [14] = item(240014, "Idol of Tests"),
            [16] = item(240015, "Wand-Sword of Tests", { enchant = 7005 }), [17] = item(240016, "Tome of Tests"),
        },
        crafted = { [240005] = 5 },
        bags = {
            [0] = { { 6948 }, { 240021, item(240021, "Ring from the Backpack", { bonus = { 12001 } }) }, { 240024, item(240024, "Old Shield") } },
            [1] = { { 240022, item(240022, "Trinket from a Bag") }, { 240025, item(240025, "Old Hood") }, { 211296 } },
            [5] = { { 230906 } },
            [6] = { { 240023, item(240023, "Staff in the Bank", { enchant = 7005 }) } },
            [12] = { { 240032, item(240032, "Ring in the Warband Bank") } },
        },
        vault = { { { id = 240031, itemDBID = "A", link = item(240031, "Vault Robe", { bonus = { 13000 } }) }, { id = 3008 } },
            { { id = 240032, itemDBID = "B", link = item(240032, "Vault Ring") } } },
        links = { item(240041, "Linked Leggings", { bonus = { 14000, 14001 } }) },
        currencies = { [2813] = 0, [3116] = 3, [3269] = 1, [3378] = 7, [3465] = 0, [3008] = 1250, [3345] = 44, [3347] = 0, [3446] = 12,
            [3418] = 2, [3511] = 0 },
        counts = { [211296] = 1, [230906] = 2 },
        watermarks = { [0] = { 272, 276 }, [1] = { 269, 269 }, [10] = { 269, 282 }, [16] = { 266, 266 } },
        achievements = { [42767] = true, [42768] = true, [61809] = true },
        buffs = {},
    }
end

-- A healer the other addon's list of roles does not know, on a realm in Cyrillic, with nothing saved and no bags asked.
local function druid()
    local c = mage()
    c.name, c.class, c.classID, c.race = "Целитель", "DRUID", 11, { "Zandalari Troll", "ZandalariTroll", 31 }
    c.realm, c.region, c.specIndex, c.lootSpec = "Гордунни", "EU", 4, 0
    c.specs = { { 102, "Balance", "DAMAGER", 4 }, { 103, "Feral", "DAMAGER", 2 }, { 104, "Guardian", "TANK", 2 }, { 105, "Restoration", "HEALER", 4 } }
    c.professions = {}
    c.talents = { active = 11, text = { [11] = "CYGAAAAdruid" }, names = {}, saved = { [105] = {}, [102] = {}, [103] = {}, [104] = {} } }
    c.omnium, c.vault, c.links, c.bags = {}, nil, nil, {}
    c.buffs = { 21562, 292361 }
    c.equipped = { [1] = c.equipped[1], [16] = item(240023, "Staff of Tests") }
    return c
end

local me
local SLOT_IDS = { HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, BackSlot = 15, ChestSlot = 5, ShirtSlot = 4, TabardSlot = 19,
    WristSlot = 9, HandsSlot = 10, WaistSlot = 6, LegsSlot = 7, FeetSlot = 8, Finger0Slot = 11, Finger1Slot = 12,
    Trinket0Slot = 13, Trinket1Slot = 14, MainHandSlot = 16, SecondaryHandSlot = 17, AmmoSlot = 0 }
local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end
local function itemInfo(l)
    local id = type(l) == "number" and l or idOf(l)
    local it = ITEMS[id]
    if not it then return nil end
    return tostring(l):match("%[(.-)%]") or ("Item " .. id), l, 4, it[2], 1, "Armor", "Cloth", 1, it[1]
end

-- A stream of 6-bit letters, lowest bit first, as the game's talent text is.
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function importStream(text)
    local bits = {}
    for i = 1, #text do
        local v = B64:find(text:sub(i, i), 1, true) - 1
        for _ = 1, 6 do bits[#bits + 1] = v % 2; v = math.floor(v / 2) end
    end
    local at = 0
    return {
        ExtractValue = function(_, n)
            local v = 0
            for i = 0, n - 1 do at = at + 1; v = v + (bits[at] or 0) * 2 ^ i end
            return v
        end,
        GetNumberOfBits = function() return #bits end,
    }
end
local function exportStream()
    local bits = {}
    return {
        AddValue = function(_, n, v)
            for _ = 1, n do bits[#bits + 1] = v % 2; v = math.floor(v / 2) end
        end,
        GetExportString = function()
            local out = {}
            for i = 1, #bits, 6 do
                local v = 0
                for j = 0, 5 do v = v + (bits[i + j] or 0) * 2 ^ j end
                out[#out + 1] = B64:sub(v + 1, v + 1)
            end
            return table.concat(out)
        end,
    }
end

local function quiet() end
local game = {
    WOW_PROJECT_ID = 1,
    bit = { lshift = function(a, n) return a * 2 ^ n end, rshift = function(a, n) return math.floor(a / 2 ^ n) end,
        band = function(a, b) local r, p = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + p end
            a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2 end return r end },
    strsplit = function(sep, text)
        local out = {}
        for part in (text .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
        return unpack(out)
    end,
    strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
    gsub = string.gsub,
    date = function() return "2026-12-28 20:00" end,
    issecretvalue = function() return false end,
    InCombatLockdown = function() return false end,
    GetBuildInfo = function() return "12.1.7", "71586", "Dec 18 2026", 120107 end,
    UnitName = function() return me.name end,
    UnitClass = function() return me.class, me.class, me.classID end,
    UnitLevel = function() return me.level end,
    UnitRace = function() return unpack(me.race) end,
    GetRealmName = function() return me.realm end,
    GetCurrentRegionName = function() return me.region end,
    GetCurrentRegion = function() return 3 end,
    GetLootSpecialization = function() return me.lootSpec end,
    GetNumSpecializations = function() return #me.specs end,
    GetProfessions = function() return me.professions[1] and 1 or nil, me.professions[2] and 2 or nil end,
    GetProfessionInfo = function(i)
        local p = me.professions[i]
        if not p then return nil end
        return "Profession", 1, p[2], 100, 0, 0, p[1]
    end,
    C_SpecializationInfo = {
        GetSpecialization = function() return me.specIndex end,
        GetSpecializationInfo = function(i) local s = me.specs[i]; if s then return s[1], s[2], "", 1, s[3], s[4] end end,
        GetNumSpecializationsForClassID = function() return #me.specs end,
    },
    C_ClassTalents = {
        GetActiveConfigID = function() return me.talents.active end,
        GetConfigIDsBySpecID = function(specID) return me.talents.saved[specID] or {} end,
    },
    C_Traits = {
        GetLoadoutSerializationVersion = function() return 2 end,
        GenerateImportString = function(id) return me.talents.text[id] end,
        GetConfigInfo = function(id)
            if id == 900 then return { treeIDs = { 1 } } end
            return { name = me.talents.names[id] or "", treeIDs = {} }
        end,
        GetConfigIDBySystemID = function(system) return system == 48 and me.omnium[1] and 900 or nil end,
        GetTreeNodes = function() local out = {} for i = 1, #me.omnium do out[i] = i end return out end,
        GetNodeInfo = function(_, node)
            local n = me.omnium[node]
            return { ranksPurchased = n[2], currentRank = n[2], activeEntry = { entryID = n[1] } }
        end,
    },
    ExportUtil = { MakeImportDataStream = importStream, MakeExportDataStream = exportStream },
    GetInventorySlotInfo = function(name) return SLOT_IDS[name] end,
    GetInventoryItemLink = function(_, slot) return me.equipped[slot] end,
    GetInventoryItemID = function() return nil end,
    GetInventoryItemCount = function() return 0 end,
    GetItemInfo = itemInfo,
    C_Item = {
        GetItemInfo = itemInfo,
        GetItemInfoInstant = function(l) local id = type(l) == "number" and l or idOf(l); local it = ITEMS[id]
            return id, "Armor", "Cloth", it and it[1] or "", 1, 4, 1 end,
        GetDetailedItemLevelInfo = function(l) local it = ITEMS[idOf(l)]; return it and it[2] or nil end,
        GetItemCount = function(id) return me.counts[id] or 0 end,
    },
    C_TradeSkillUI = { GetItemCraftedQualityByItemInfo = function(l) return me.crafted[idOf(l)] end },
    Constants = { InventoryConstants = { NumBagSlots = 4, NumReagentBagSlots = 1, NumCharacterBankSlots = 6, NumAccountBankSlots = 5 } },
    C_Container = {
        GetContainerNumSlots = function(bag) return me.bags[bag] and #me.bags[bag] or 0 end,
        GetContainerItemID = function(bag, slot) local e = me.bags[bag][slot]; return e and e[1] end,
        GetContainerItemLink = function(bag, slot) local e = me.bags[bag][slot]; return e and e[2] end,
        GetContainerItemInfo = function(bag, slot) local e = me.bags[bag][slot]; return e and { itemID = e[1], hyperlink = e[2] } end,
    },
    C_WeeklyRewards = {
        HasAvailableRewards = function() return me.vault ~= nil end,
        GetActivities = function()
            local out = {}
            for i, rewards in ipairs(me.vault or {}) do out[i] = { rewards = rewards } end
            return out
        end,
        GetItemHyperlink = function(dbid)
            for _, rewards in ipairs(me.vault or {}) do
                for _, r in ipairs(rewards) do if r.itemDBID == dbid then return r.link end end
            end
        end,
    },
    GetMerchantNumItems = function() return 0 end,
    C_CurrencyInfo = { GetCurrencyInfo = function(id) return me.currencies[id] and { quantity = me.currencies[id] } or nil end },
    C_ItemUpgrade = { GetHighWatermarkForSlot = function(slot) local w = me.watermarks[slot]; if w then return w[1], w[2] end end },
    GetAchievementInfo = function(id) return id, "Achievement", 10, me.achievements[id] or false end,
    C_UnitAuras = {
        GetBuffDataByIndex = function(_, i) return { spellId = me.buffs[i] } end,
        GetPlayerAuraBySpellID = function(id) for _, b in ipairs(me.buffs) do if b == id then return { spellId = id } end end end,
    },
    C_AddOns = { GetAddOnMetadata = function(_, field)
        local toc = assert(io.open(REF .. "Simulationcraft.toc")):read("*a")
        return toc:match("## " .. field .. ":%s*(%S+)")
    end },
    Spell = { CreateFromSpellID = function() return { IsSpellEmpty = function() return true end } end },
    AddonCompartmentFrame = { RegisterAddon = quiet },
    DEFAULT_CHAT_FRAME = { AddMessage = quiet },
}
game.string = setmetatable({ join = function(sep, ...) return table.concat({ ... }, sep) end }, { __index = string })
game._G = game
setmetatable(game, { __index = _G })

local function load(path, ...)
    local chunk = assert(loadfile(path))
    setfenv(chunk, game)
    return chunk(...)
end

---------------------------------------------------------------- the SimulationCraft addon
local libs = {
    ["AceAddon-3.0"] = { NewAddon = function(_, addon) addon.RegisterChatCommand, addon.RegisterEvent = quiet, quiet; return addon end },
    ["AceDB-3.0"] = { New = function(_, _, defaults) return defaults end },
    ["LibDataBroker-1.1"] = { NewDataObject = function(_, _, object) return object end },
    ["LibDBIcon-1.0"] = { Register = quiet, Show = quiet, Hide = quiet },
    -- no realm list here: the addon falls back to what the game says, as Vortex does without that library
    ["LibRealmInfo"] = { GetRealmInfoByUnit = function() return nil end },
}
game.LibStub = setmetatable({}, { __call = function(_, name, silent)
    if game.withRealmInfo == false and name == "LibRealmInfo" and silent then return nil end
    return libs[name]
end })
local theirs = {}
load(REF .. "extras.lua", "Simulationcraft", theirs)
load(REF .. "core.lua", "Simulationcraft", theirs)
load(REF .. "bonusrolls.lua", "Simulationcraft", theirs)
theirs:OnInitialize()

---------------------------------------------------------------- Vortex
local ns = { Secret = { IsSecret = function() return false end, AurasClosed = function() return false end } }
load(root .. "/Vortex_UI_Sim/ExportData.lua", "Vortex_UI_Sim", ns)
load(root .. "/Vortex_UI_Sim/Export.lua", "Vortex_UI_Sim", ns)
local X = ns.SimExport

---------------------------------------------------------------- the comparison
local function adler32(s)
    local a, b = 1, 0
    for i = 1, #s do a = (a + s:byte(i)) % 65521; b = (b + a) % 65521 end
    return ("%x"):format(b * 65536 + a)
end
local function lines(text)
    local out = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do out[#out + 1] = line end
    return out
end
-- A list whose order the other addon leaves to chance reads the same in any order.
local function settled(line)
    local key, list = line:match("^# ([a-z_]+_currencies)=(.*)$")
    if not key then return line end
    local parts = {}
    for part in list:gmatch("[^/]+") do parts[#parts + 1] = part end
    table.sort(parts)
    return "# " .. key .. "=" .. table.concat(parts, "/")
end

local problems, compared = {}, 0
local function compare(label, make, opts)
    me = make()
    theirs.db.profile.offspecLoadouts = opts.offspec or false
    -- (the addon hands its method out as a plain function: the first argument is the addon itself)
    local a, errA = game.SimulationcraftAPI.GetSimcProfile(theirs, false, opts.bags == false, false, opts.links and me.links or nil)
    local b, errB = X.Text({ bags = opts.bags, offspec = opts.offspec, links = opts.links and me.links or nil })
    if errA or not b then
        problems[#problems + 1] = ("%s: no text (%s, %s)"):format(label, tostring(errA), tostring(errB))
        return
    end
    for name, text in pairs({ ["the SimulationCraft addon"] = a, Vortex = b }) do
        local body, sum = text:match("^(.*)# Checksum: (%x+)$")
        if not body or adler32((body:gsub("||", "|"))) ~= sum then
            problems[#problems + 1] = ("%s: the checksum of %s is not the checksum of its text"):format(label, name)
        end
    end
    local la, lb = lines(a), lines(b)
    -- Vortex says in one line of its own that it wrote the text, after the four lines of the header
    local own = table.remove(lb, 5)
    if not (own and own:find("^# Written by Vortex UI")) then
        problems[#problems + 1] = label .. ": the line that says Vortex wrote the text is missing"
        table.insert(lb, 5, own)
    end
    la[#la], lb[#lb] = nil, nil -- (the checksums, checked above)
    for i = 1, math.max(#la, #lb) do
        local ta, tb = la[i] and settled(la[i]), lb[i] and settled(lb[i])
        if ta ~= tb then
            problems[#problems + 1] = ("%s, line %d:\n    theirs: %s\n    Vortex: %s"):format(label, i, tostring(ta), tostring(tb))
            if #problems > 12 then break end
        end
    end
    compared = compared + #la
end

compare("a mage with everything", mage, { links = true })
compare("a mage, loadouts of the other specs too", mage, { offspec = true })
compare("a mage without the bags", mage, { bags = false })
compare("a healer on a Cyrillic realm", druid, { bags = false })

-- the short text for the app: plain letters only, and no role when the list of roles has none for the spec
me = druid()
local short = assert(X.Profile())
if short:find("role=", 1, true) or short:find("server=", 1, true) or not short:find("zandalari_loa=paku", 1, true)
    or not short:find('druid="Целитель"', 1, true) or short:find("#", 1, true) then
    problems[#problems + 1] = "the short text for the app is not what the app accepts:\n" .. short
end

if #problems > 0 then
    print("simc parity: " .. #problems .. " differences")
    for _, p in ipairs(problems) do print("  " .. p) end
    os.exit(1)
end
print(("simc parity: 4 characters, %d lines compared with the SimulationCraft addon %s, 0 differences"):format(compared,
    ns.SimExportData.version))
if arg and arg[2] == "--show" then
    me = mage()
    print(X.Text({ links = me.links }))
end
