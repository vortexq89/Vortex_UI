local _, ns = ...

--[[ What the SimulationCraft addon's export names by number or by a fixed word.

    Made by tools/sync/simc_export.py from the SimulationCraft addon 12.1.7-01 (simulationcraft/simc-addon by Theck,
    navv_ and seriallos, public domain under the Unlicense): do not edit, run the tool. Vortex writes the same text as
    that addon (Export.lua), so sites and programs that read it get what they expect; these lists are the part of it
    that changes with every season. ]]
ns.SimExportData = {
    version = "12.1.7-01",
    requires = "1000-01", -- the oldest SimulationCraft that reads this text, as the addon states it
    loadoutVersion = 2, -- the version of the game's talent text this export is written for
    -- role by spec: healers are simmed as damage dealers
    roles = {
        [62] = "spell", [63] = "spell", [64] = "spell", [65] = "attack", [66] = "tank", [70] = "attack",
        [71] = "attack", [72] = "attack", [73] = "tank", [102] = "spell", [103] = "attack", [104] = "tank",
        [250] = "tank", [251] = "attack", [252] = "attack", [253] = "attack", [254] = "attack", [255] = "attack",
        [256] = "spell", [257] = "attack", [258] = "spell", [259] = "attack", [260] = "attack", [261] = "attack",
        [262] = "spell", [263] = "attack", [264] = "attack", [265] = "spell", [266] = "spell", [267] = "spell",
        [268] = "tank", [269] = "attack", [270] = "attack", [577] = "attack", [581] = "tank", [1467] = "spell",
        [1468] = "attack", [1480] = "spell",
    },
    specs = {
        [62] = "Arcane", [63] = "Fire", [64] = "Frost", [65] = "Holy", [66] = "Protection",
        [70] = "Retribution", [71] = "Arms", [72] = "Fury", [73] = "Protection", [102] = "Balance",
        [103] = "Feral", [104] = "Guardian", [105] = "Restoration", [250] = "Blood", [251] = "Frost",
        [252] = "Unholy", [253] = "Beast Mastery", [254] = "Marksmanship", [255] = "Survival", [256] = "Discipline",
        [257] = "Holy", [258] = "Shadow", [259] = "Assassination", [260] = "Outlaw", [261] = "Subtlety",
        [262] = "Elemental", [263] = "Enhancement", [264] = "Restoration", [265] = "Affliction", [266] = "Demonology",
        [267] = "Destruction", [268] = "Brewmaster", [269] = "Windwalker", [270] = "Mistweaver", [577] = "Havoc",
        [581] = "Vengeance", [1467] = "Devastation", [1468] = "Preservation", [1473] = "Augmentation", [1480] = "Devourer",
    },
    regions = { [1] = "us", [2] = "kr", [3] = "eu", [4] = "tw", [5] = "cn", [72] = "tr" },
    -- the buff of each Zandalari loa
    loas = {
        [292359] = "akunda", [292360] = "bwonsamdi", -- spellIDs(retail): Embrace of Akunda, Embrace of Bwonsamdi
        [292361] = "paku", [292362] = "gonk", -- spellIDs(retail): Embrace of Pa'ku, Embrace of Gonk
        [292363] = "kimbul", [292364] = "kragwa", -- spellIDs(retail): Embrace of Kimbul, Embrace of Krag'wa
    },
    -- equip location -> the slot it is listed under (rings under the first ring, weapons under the main hand)
    slots = {
        INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 4, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
        INVTYPE_BODY = 6, INVTYPE_TABARD = 7, INVTYPE_WRIST = 8, INVTYPE_HAND = 9, INVTYPE_WAIST = 10, INVTYPE_LEGS = 11,
        INVTYPE_FEET = 12, INVTYPE_FINGER = 13, INVTYPE_TRINKET = 15, INVTYPE_2HWEAPON = 17, INVTYPE_RANGED = 17,
        INVTYPE_RANGEDRIGHT = 17, INVTYPE_THROWN = 17, INVTYPE_WEAPON = 17, INVTYPE_WEAPONMAINHAND = 17, INVTYPE_HOLDABLE = 18,
        INVTYPE_SHIELD = 18, INVTYPE_WEAPONOFFHAND = 18,
    },
    upgradeCurrencies = {
        1191, 1792, 1813, 1931, 2122, 3008, 3284, 3286, 3288, 3290, 3341, 3343, 3345, 3347,
        3383, 3442, 3443, 3444, 3445, 3446,
    },
    upgradeItems = {
        173381, 180055, 180057, 180058, 180059, 180060, 204276, 204681, 204682, 204697, 206366, 210221,
        210232, 210233, 211296, 224069, 224072, 224073, 228338, 228339, 228368, 229388, 229389, 229390,
        230285, 230286, 230287, 230906, 230935, 230936, 230937, 231756, 231767, 231768, 231769, 232875,
        239146, 239203, 251993, 251994, 256559, 256607, 256608, 268552, 274476, 275380, 275383, 275385,
        280562,
    },
    catalystCurrencies = { 2813, 3116, 3269, 3378, 3465 },
    bonusRollCurrencies = { 3418, 3511 },
    upgradeAchievements = {
        19326, 19397, 19398, 19577, 19578, 19579, 40107, 40115, 40118, 40939, 40942, 40943, 40944, 40945,
        41886, 41887, 41888, 41892, 42767, 42768, 42769, 42770, 61809, 62410, 62411, 62412, 62414, 62416,
    },
}
