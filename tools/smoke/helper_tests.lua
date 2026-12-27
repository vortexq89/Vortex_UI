-- Tests of the helpers added to 2.0.0: raid cooldowns, alerts, stats, crosshair, cursor and skyriding bar (Modules/Quality),
-- dungeon teleports and run summary (Vortex_UI_MythicPlus), dialog keys, containers, hearth macro, experience pace, backups and
-- chat bubbles.
return function(T)
    local env, ns, try = T.env, T.ns, T.try
    local SECRET = {}
    local RETAIL = ns.flavor == "retail"
    local Q = ns.modules.Quality

    -- Puts globals in place for fn and takes them away again; db: a settings table to restore as well.
    local function with(globals, db, fn)
        local saved, kept = {}, db and ns.Util.DeepCopy(db)
        for k, v in pairs(globals) do
            saved[k] = rawget(env, k)
            if type(v) == "table" and type(saved[k]) == "table" then v = setmetatable(v, { __index = saved[k] }) end
            rawset(env, k, v)
        end
        local is = ns.Secret.IsSecret
        ns.Secret.IsSecret = function(v) return v == SECRET end
        local ok, err = pcall(fn)
        ns.Secret.IsSecret = is
        for k in pairs(globals) do rawset(env, k, saved[k]) end
        if db then for k in pairs(db) do db[k] = nil end for k, v in pairs(kept) do db[k] = v end end
        if not ok then error(err, 0) end
    end
    local function recorder(f, method, into)
        f[method] = function(_, ...) into[#into + 1] = { ... } end
    end

    try("helpers: every one builds, shows a sample and goes away again", function()
        with({}, Q.db, function()
            Q.db.cursorRing, Q.db.ringTrail, Q.db.ringDot, Q.db.combatAlert = true, true, true, true
            for _, k in ipairs({ "deaths", "whisper", "durability" }) do Q.db.alerts[k] = true end
            Q.db.raid.battleRes, Q.db.raid.lust = true, true
            Q.db.stats.enabled, Q.db.crosshair.enabled, Q.db.skyriding.enabled = true, true, true
            Q:ShowTest(true)
            for _, name in ipairs({ "VortexUI_Stats", "VortexUI_Crosshair", "VortexUI_Alerts", RETAIL and "VortexUI_Skyriding",
                RETAIL and "VortexUI_RaidCooldowns" }) do
                if name then assert(_G[name] and _G[name]:IsShown(), name .. " has no sample") end
            end
            assert(#Q.AlertSamples() == 4, "an alert without a sample")
            for _, style in ipairs({ "cross", "crossdot", "dot", "ring" }) do Q.db.crosshair.style = style; Q:ApplyCrosshair() end
            Q:ShowTest(false)
            assert(not _G.VortexUI_Alerts:IsShown(), "the sample alerts stay")
        end)
        Q:Refresh()
        for _, name in ipairs({ "VortexUI_Stats", "VortexUI_Crosshair", "VortexUI_Skyriding", "VortexUI_RaidCooldowns" }) do
            assert(not (_G[name] and _G[name]:IsShown()), name .. " stays when it is off")
        end
        assert(not Q.CursorRing():IsShown(), "the ring stays when it is off")
    end)

    try("helpers: all that show can be moved", function()
        local movers = ns:GetModule("Movers")
        for _, key in ipairs({ "quality.alerts", "quality.stats", "quality.crosshair", "quality.flight",
            RETAIL and "quality.raid", RETAIL and "quality.skyriding" }) do
            if key then
                local e = assert(movers:GetEntry(key), key .. " is not in Layout mode")
                local old = e.store.get()
                e.store.set({ point = "CENTER", x = 11, y = -7 }); e.store.apply()
                assert(e.store.get().x == 11, key .. " does not keep its place")
                e.store.reset()
                assert(e.store.get().point == old.point and e.store.get().x == old.x, key .. " does not go back")
            end
        end
    end)

    try("helpers: Layout mode shows one that was never on the screen", function()
        local movers = ns:GetModule("Movers")
        with({ InCombatLockdown = function() return false end, IsInInstance = function() return false end, EditModeManagerFrame = { IsShown = function() return false end } }, Q.db, function()
            if RETAIL then Q.db.raid.battleRes = true end
            Q.db.stats.enabled = true
            Q:Refresh()
            movers:SetUnlocked(true)
            assert(movers.CanPlace(movers:GetEntry("quality.stats")), "no box for the stats")
            assert(not movers.CanPlace(movers:GetEntry("quality.crosshair")), "a box for what is off")
            if RETAIL then assert(movers.CanPlace(movers:GetEntry("quality.raid")), "no box for the raid cooldowns outside a raid") end
            movers:SetUnlocked(false)
            if RETAIL then assert(not _G.VortexUI_RaidCooldowns:IsShown(), "the sample stays") end
        end)
        Q:Refresh()
    end)

    try("raid cooldowns: the group's charges, secret or not", function()
        if not RETAIL then return end
        local info, text = { currentCharges = 2, maxCharges = 5, isActive = true }, {}
        with({ C_Spell = { GetSpellCharges = function() return info end, GetSpellChargeDuration = function() return { "duration" } end } },
            Q.db, function()
            Q.db.raid.battleRes, Q.db.raid.where = true, "always"
            Q:ApplyRaid()
            local res = _G.VortexUI_RaidCooldowns.res
            recorder(res.text, "SetText", text)
            Q:ApplyRaid()
            assert(text[#text][1] == 2, "the number of charges is not shown")
            info = { currentCharges = SECRET, maxCharges = 5, isActive = true }
            Q:ApplyRaid()
            assert(text[#text][1] == SECRET, "a secret number does not reach the text")
            info = nil
            Q:ApplyRaid()
            assert(text[#text][1] == "–", "no charges outside a fight: a dash")
            res.text.SetText = nil
        end)
        Q:Refresh()
    end)

    try("alerts: deaths once each, repair once until mended, whispers", function()
        local said, dead, worn = {}, true, 20
        local say = Q.Say
        Q.Say = function(_, t) said[#said + 1] = t end
        with({ UnitIsDeadOrGhost = function() return dead end, UnitIsFeignDeath = function() return false end, IsInRaid = function() return false end,
            UnitIsUnit = function(a, b) return a == b end, UnitName = function() return "Solaria" end,
            UnitClass = function() return "Priest", "PRIEST", 5 end, InCombatLockdown = function() return false end,
            GetInventoryItemDurability = function(slot) if slot == 5 then return worn, 100 end end,
            Ambiguate = function(n) return (n:gsub("%-.*", "")) end }, Q.db, function()
            local d = Q.db.alerts
            d.deaths, d.durability, d.whisper = true, true, true
            Q.WatchDeath("party1"); Q.WatchDeath("party1")
            assert(#said == 1 and said[1]:find("Solaria"), "a death is told once")
            Q.WatchDeath("nameplate3"); Q.WatchDeath("player")
            assert(#said == 1, "only others of the group count")
            dead = false; Q.WatchDeath("party1"); dead = true; Q.WatchDeath("party1")
            assert(#said == 2, "the next death counts again")
            dead = SECRET; Q.WatchDeath("party2")
            assert(#said == 2, "a secret answer is not read")
            assert(Q.LowestDurability() == 20, "the most worn piece")
            Q:ListenAlerts()
            T.fire("PLAYER_REGEN_ENABLED"); T.fire("PLAYER_REGEN_ENABLED")
            assert(#said == 3, "repair is told once")
            worn = 100; T.fire("UPDATE_INVENTORY_DURABILITY"); worn = 10; T.fire("UPDATE_INVENTORY_DURABILITY")
            assert(#said == 4, "and again after mending")
            T.fire("CHAT_MSG_WHISPER", "hello", "Bob-Realm")
            assert(said[5] and said[5]:find("Bob") and not said[5]:find("Realm"), "a whisper says who")
            T.fire("CHAT_MSG_WHISPER", SECRET, SECRET)
            assert(#said == 5, "a secret whisper is left alone")
        end)
        Q.Say = say
        Q:Refresh()
    end)

    try("stats: secret values go to the text untouched", function()
        with({ GetCritChance = function() return SECRET end, GetHaste = function() return 12.5 end, GetCombatRatingBonus = function() return SECRET end,
            GetVersatilityBonus = function() error("computed with a secret") end, GetMasteryEffect = function() return 30 end }, Q.db, function()
            Q.db.stats.enabled = true
            Q:ApplyStats()
            local got = {}
            for _, r in ipairs(_G.VortexUI_Stats.rows) do recorder(r.value, "SetFormattedText", got) end
            Q.FillStats(_G.VortexUI_Stats)
            assert(got[1][2] == SECRET and got[2][2] == 12.5, "values")
            if RETAIL then assert(got[4][2] == SECRET, "versatility from gear alone") else assert(#got == 2, "Forever has crit and haste") end
            for _, r in ipairs(_G.VortexUI_Stats.rows) do r.value.SetFormattedText = nil end
        end)
        Q:Refresh()
    end)

    try("skyriding: shown while you can glide", function()
        if not RETAIL then return end
        local can, gliding = false, false
        with({ C_PlayerInfo = { GetGlidingInfo = function() return gliding, can, 40 end } }, Q.db, function()
            Q.db.skyriding.enabled = true
            Q:ApplySkyriding()
            assert(not (_G.VortexUI_Skyriding and _G.VortexUI_Skyriding:IsShown()), "not on foot")
            can = true; T.fire("PLAYER_CAN_GLIDE_CHANGED", true)
            assert(_G.VortexUI_Skyriding:IsShown(), "on the mount")
            Q.db.skyriding.hideGround = true; Q:ApplySkyriding()
            assert(not _G.VortexUI_Skyriding:IsShown(), "hidden on the ground")
            gliding = true; T.fire("PLAYER_IS_GLIDING_CHANGED", true)
            assert(_G.VortexUI_Skyriding:IsShown(), "back in the air")
        end)
        Q:Refresh()
    end)

    try("dungeon teleports: earned ones cast, the others are grey", function()
        if not RETAIL then return end
        local K = ns.modules.MythicPlus
        local known = ns.Teleports.Known
        ns.Teleports.Known = function() return { { id = 445424, name = "Path", desc = "Teleport to the entrance of Grim Batol." } } end
        with({ C_ChallengeMode = { GetMapTable = function() return { 1, 2 } end,
                GetMapUIInfo = function(id) return id == 1 and "Grim Batol" or "Ara-Kara", id, 1800, 1, 2, nil end },
            C_MythicPlus = { GetSeasonBestForMap = function(id) if id == 1 then return { level = 12 }, { level = 14 } end end, RequestMapInfo = function() end },
            InCombatLockdown = function() return false end }, nil, function()
            local list = K.TeleportList()
            assert(list[1].name == "Ara-Kara" and not list[1].spell, "sorted, not earned")
            assert(list[2].spell.id == 445424 and list[2].best == 14, "earned, with the best key")
            local win = K:ShowTeleports()
            assert(win:IsShown() and win.cards[2].spellID == 445424 and win.cards[1].spellID == nil, "buttons")
            K:ToggleTeleports()
            assert(not win:IsShown(), "closes")
        end)
        with({ InCombatLockdown = function() return true end }, nil, function()
            assert(K:ShowTeleports() == false, "secure buttons are not set up in a fight")
        end)
        ns.Teleports.Known = known
    end)

    try("run summary: the numbers of the group", function()
        if not RETAIL then return end
        local K = ns.modules.MythicPlus
        assert(K:SampleSummary():IsShown(), "sample")
        local TYPE = env.Enum.DamageMeterType
        local sources = { [TYPE.DamageDone] = { { sourceGUID = "G-player", totalAmount = 100, amountPerSecond = 5 }, { sourceGUID = "G-party1", totalAmount = 300, amountPerSecond = 9 },
            { sourceGUID = SECRET, totalAmount = 900 } }, [TYPE.Interrupts] = { { sourceGUID = "G-party1", totalAmount = 7 } } }
        with({ UnitName = function(u) if u == "player" or u == "party1" then return "N" .. u end end,
            UnitGUID = function(u) if u == "player" or u == "party1" then return "G-" .. u end end,
            UnitClass = function() return "Mage", "MAGE", 8 end, UnitGroupRolesAssigned = function() return "DAMAGER" end,
            C_DamageMeter = { GetCombatSessionFromType = function(_, kind) return { combatSources = sources[kind] or {} } end } }, nil, function()
            local rows = K.ReadParty()
            assert(#rows == 2 and rows[1].name == "Nparty1" and rows[1].kicks == 7 and rows[2].dps == 5, "rows by damage")
            local win = K:ShowSummary({ name = "Grim Batol", level = 12, limit = 1800 },
                { time = 1700000, onTime = true, keystoneUpgradeLevels = 1, oldOverallDungeonScore = 2000, newOverallDungeonScore = 2030 })
            assert(win:IsShown(), "window")
            win:Hide()
        end)
    end)

    try("dialog keys: borrowed while the window is open", function()
        local S = ns.modules.Skins
        local bound, cleared = {}, 0
        with({ SetOverrideBindingClick = function(_, _, key, name) bound[key] = name end, ClearOverrideBindings = function() cleared = cleared + 1; bound = {} end,
            InCombatLockdown = function() return false end }, S.db, function()
            local hit
            S.db.dialogKeys = false
            S.TakeDialogKeys({ function() hit = 1 end })
            assert(next(bound) == nil, "off: no key is taken")
            S.db.dialogKeys = true
            S.TakeDialogKeys({ function() hit = 1 end, function() hit = 2 end })
            assert(bound["1"] and bound["2"] and bound.SPACE and not bound["3"], "a key for each row, and Space")
            _G[bound["2"]]:GetScript("OnClick")()
            assert(hit == 2, "the key picks its row")
            _G[bound.SPACE]:GetScript("OnClick")()
            assert(hit == 1, "Space takes the first")
            S.ReleaseDialogKeys()
            assert(next(bound) == nil and cleared > 0, "given back")
        end)
    end)

    try("containers: open what holds loot, never at a merchant", function()
        local A, opened = ns.modules.Automation, {}
        local bag = { { hasLoot = false }, { hasLoot = true, locked = true }, { hasLoot = true } }
        with({ BACKPACK_CONTAINER = 0, NUM_BAG_SLOTS = 0, LOCKED = "Locked", GetTime = function() return 1e6 end, InCombatLockdown = function() return false end, CursorHasItem = function() return false end,
            UnitIsDeadOrGhost = function() return false end, C_Timer = { After = function(_, fn) fn() end },
            C_Container = { GetContainerNumSlots = function() return 3 end, GetContainerNumFreeSlots = function() return 9, 0 end, GetContainerNumTotalSlots = function() return 9 end,
                GetContainerItemInfo = function(_, s) return bag[s] end, GetContainerItemQuestInfo = function() return {} end, UseContainerItem = function(_, s) opened[#opened + 1] = s end },
            C_CurrencyInfo = { GetBackpackCurrencyInfo = function() end, GetCoinTextureString = function() return "" end },
            C_TooltipInfo = { GetBagItem = function(_, s) return { lines = { { leftText = bag[s].locked and "Locked" or "x" } } } end } }, A.db, function()
            T.fire("BAG_UPDATE_DELAYED")
            assert(#opened == 0, "off by itself")
            A.db.openContainers = true
            T.fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
            T.fire("BAG_UPDATE_DELAYED")
            assert(#opened == 0, "a merchant would buy it")
            T.fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5)
            assert(#opened == 1 and opened[1] == 3, "the one that is not locked")
        end)
    end)

    try("hearth macro: a toy you have, modifiers only for what you own", function()
        local A = ns.modules.Automation
        assert(A.HearthMacro(166747) == "#showtooltip item:166747\n/use item:166747", "plain")
        local body = A.HearthMacro(166747, true, true)
        assert(body:find("[mod:shift] item:140192; [mod:ctrl] item:110560; item:166747", 1, true) and #body <= 255, body)
        with({ PlayerHasToy = function(id) return id == 165669 end, C_ToyBox = { IsToyUsable = function() return true end } }, nil, function()
            assert(#A.HearthToys() == 1 and A.HearthBody():find("165669"), "yours")
        end)
        with({ PlayerHasToy = function() return false end }, nil, function() assert(A.HearthBody():find("item:6948"), "none: the stone") end)
    end)

    try("experience pace: over a level, nothing in the first minutes", function()
        local D = ns.modules.DataTexts
        D.ForgetXP()
        assert(D.NoteXP(0, 500, 1000) == nil and D.NoteXP(60, 800, 1000) == nil, "too early")
        local rate, left = D.NoteXP(600, 200, 2000) -- 300, then 200 to the level and 200 after it
        assert(math.abs(rate - 700 / 600 * 3600) < 0.01 and math.abs(left - 1800 / (700 / 600)) < 0.01, tostring(rate))
        local d, shown = { kind = "xp", cur = 1, max = 4, rate = 48200, left = 2750 }, D.db.xpRate
        D.db.xpRate = false
        assert(not D.BarText(d, "percent"):find("Min") and D.BarText(d, "percent", true):find("Min"), "off: under the mouse")
        D.db.xpRate = true
        assert(D.BarText(d, "percent"):find("48") and D.BarText(d, "mouseover"):find("Min") and D.BarText(d, "current"):find("Min"), "on: always")
        D.db.xpRate = shown
        D.ForgetXP()
    end)

    try("backups: one a day, seven at most, back as a profile of its own", function()
        local B, g = ns.Backups, ns.DB.sv.global
        local kept, export, now = g.backups, ns.Profiles.Export, 1000000
        g.backups = nil
        local n = 0
        with({ GetServerTime = function() return now end }, nil, function()
            ns.Profiles.Export = function() n = n + 1; return "text" .. n, "code" .. n end
            assert(B:Make() and not B:Make() and #B:List() == 1, "once a day")
            for _ = 1, 9 do now = now + 86400; B:Make() end
            assert(#B:List() == B.KEEP and B:List()[1].text == "text10", "the last seven, newest first")
            ns.Profiles.Export = function() return "same", "code10" end
            assert(not B:Make(true) and #B:List() == B.KEEP, "nothing changed, nothing kept")
        end)
        ns.Profiles.Export = export
        g.backups = {}
        assert(B:Make(true), "a real copy")
        local before = ns.DB:GetProfileName()
        local name = assert(B:Restore(1))
        assert(name ~= before and ns.DB:GetProfileName() == name, "restored as a new profile and used")
        ns.DB:SetProfile(before)
        ns.DB:DeleteProfile(name)
        g.backups = kept
    end)

    try("chat bubbles: dressed when somebody speaks, undressed when off", function()
        local C = ns.modules.Chat
        local f = env.CreateFrame("Frame")
        f.String, f.Tail, f.Center = f:CreateFontString(), f:CreateTexture(), f:CreateTexture()
        f.IsForbidden = function() return false end
        for _, t in ipairs({ f.Tail, f.Center }) do
            t.SetAlpha = function(self, a) rawset(self, "a", a) end
            t.GetAlpha = function(self) return rawget(self, "a") or 1 end
        end
        with({ C_ChatBubbles = { GetAllChatBubbles = function() return { { GetChildren = function() return f end } } end },
            C_Timer = { After = function(_, fn) fn() end } }, C.db, function()
            C.db.bubbles = true
            C:ApplyBubbles()
            T.fire("CHAT_MSG_SAY", "hi", "Bob")
            assert(f.vui:IsShown() and f.Tail:GetAlpha() == 0, "dressed")
            C.db.bubbles = false
            C:ApplyBubbles()
            assert(not f.vui:IsShown() and f.Tail:GetAlpha() == 1, "undressed")
        end)
    end)
end
