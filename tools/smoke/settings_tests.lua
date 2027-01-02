-- Tests of settings that did not do what they say: a picked colour that is taken away again, or painted over by the game, and
-- rows without a say in the look that is picked. (Whether the samples follow is tools/follow.py's to find out.)
return function(T)
    local env, ns, try = T.env, T.ns, T.try

    local function text(...) -- a text that remembers its colour
        local color = { ... }
        return setmetatable({ GetTextColor = function() return unpack(color) end, SetTextColor = function(_, ...) color = { ... } end,
            SetVertexColor = function(_, ...) color = { ... } end, color = function() return color[1] end },
            { __index = function() return function() end end })
    end

    try("a text gets its own colour back when a picked one goes", function()
        local fs, spec = text(0.8, 0.8, 0.8), { size = 12, color = false }
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.8, "nobody picked a colour")
        spec.color = { r = 0.1, g = 0.9, b = 0.3, a = 1 }
        ns.Skin:TextSpec(fs, spec, "number")
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.1, "the picked colour")
        spec.color = false
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.8, "the picked colour stayed: " .. tostring(fs.color()))
        fs:SetTextColor(0.5, 0.5, 0.5)
        ns.Skin:TextSpec(fs, spec, "number")
        assert(fs.color() == 0.5, "its owner's next colour was written over")
    end)

    try("a lazy unit is compiled once, when it is first asked for", function()
        local Lazy, unit = ns.Lazy, "Vortex_UI_Options/Options/LazyTest.lua"
        Lazy:Text(unit, [[
            local name, private, third = ...
            private.lazyTest = { name, third, (private.lazyTest and private.lazyTest[3] or 0) + 1 }
            private:RegisterOptions("LazyTest", { { type = "toggle", key = "x", label = "ENABLE" } })
        ]], "Vortex_UI_Options", ns, "third")
        local waiting = Lazy:Waiting()
        assert(rawget(ns.options, "LazyTest") == nil and ns.lazyTest == nil, "it ran before anybody asked")
        local rows = ns.options.LazyTest
        assert(type(rows) == "table" and rows[1].key == "x", "asking for the page's settings did not compile it")
        assert(ns.lazyTest[1] == "Vortex_UI_Options" and ns.lazyTest[2] == "third", "the file's own arguments did not arrive")
        assert(Lazy:Waiting() == waiting - 1 and not Lazy:Need(unit) and ns.options.LazyTest == rows and ns.lazyTest[3] == 1, "it ran twice")
        assert(ns.options.NoSuchPage == nil and not Lazy:Need("Vortex_UI_Options/Options/NoSuchPage.lua"), "a page nobody wrote")
        ns.options.LazyTest, ns.lazyTest = nil, nil
        -- what does not compile is said once, and is not tried again
        local faults, handler = {}, env.geterrorhandler
        rawset(env, "geterrorhandler", function() return function(e) faults[#faults + 1] = tostring(e) end end)
        Lazy:Text("Vortex_UI_Options/Options/LazyBroken.lua", "local function (")
        local none, again = ns.options.LazyBroken, ns.options.LazyBroken
        rawset(env, "geterrorhandler", handler)
        assert(none == nil and again == nil and #faults == 1, #faults .. " errors for one broken unit")
        assert(faults[1]:find("Vortex_UI_Options/Options/LazyBroken.lua:1:", 1, true), "the error does not name the file: " .. faults[1])
    end)

    try("lazy units that belong together", function()
        -- the setup is four files, reached by the method that opens it and by the tables it leaves (Config/OnDemand.lua)
        local Lazy, owner, order = ns.Lazy, {}, {}
        local a, b = "Vortex_UI_Options/Config/LazyA.lua", "Vortex_UI_Options/Config/LazyB.lua"
        Lazy:Text(a, [[ local owner, order = ...; order[#order + 1] = "a"; owner.Table = { "from a" } ]], owner, order)
        Lazy:Text(b, [[
            local owner, order = ...
            order[#order + 1] = "b"
            local first = owner.Table[1] -- (what the file before it left)
            function owner:Open(x) return first, x end
        ]], owner, order)
        local both = Lazy:Together({ a, b })
        Lazy:Method(owner, "Open", both[1])
        Lazy:Behind(owner, both[1], "Table")
        local standIn, waiting = owner.Open, Lazy:Waiting()
        assert(type(standIn) == "function" and rawget(owner, "Table") == nil and #order == 0, "something ran before it was asked for")
        assert(owner.Other == nil and #order == 0, "a key that is nobody's compiled the units")
        -- somebody wraps the method before its first call (the tests of the share window do): the wrapper stays in place
        local calls = 0
        function owner:Open(...) calls = calls + 1; return standIn(self, ...) end
        local wrapper = owner.Open
        local first, x = owner:Open(7)
        assert(first == "from a" and x == 7 and table.concat(order) == "ab", "the first call did not run both files in their order")
        assert(owner.Open == wrapper and calls == 1 and Lazy:Waiting() == waiting - 2, "the wrapper was lost, or a unit is left")
        assert(select(2, standIn(owner, 8)) == 8 and #order == 2, "the stand-in does not hand over after the first call")
        -- asked for by what they leave, the second file first: still both, still in their order
        local owner2, order2 = {}, {}
        Lazy:Text(a, [[ local owner, order = ...; order[#order + 1] = "a"; owner.Table = {} ]], owner2, order2)
        Lazy:Text(b, [[ local owner, order = ...; order[#order + 1] = "b"; function owner:Open() return owner.Table end ]], owner2, order2)
        Lazy:Method(owner2, "Open", b)
        Lazy:Behind(owner2, b, "Table")
        assert(type(owner2.Table) == "table" and table.concat(order2) == "ab", "asking for the table: " .. table.concat(order2))
        assert(owner2:Open() == owner2.Table and #order2 == 2, "the method the units defined is not in place")
        -- and a stand-in somebody kept from before (the front door puts it back after the units ran) opens the real thing
        local owner3 = {}
        Lazy:Text(a, [[ local owner = ...; owner.Table = {} ]], owner3)
        Lazy:Text(b, [[ local owner = ...; function owner:Open() return "real" end ]], owner3)
        Lazy:Method(owner3, "Open", a)
        Lazy:Behind(owner3, a, "Table")
        local kept = owner3.Open
        assert(owner3.Table and owner3.Open ~= kept, "the units did not define the method")
        owner3.Open = kept
        assert(owner3:Open() == "real", "a stand-in put back after the units ran opens nothing")
        Lazy.sets[a], Lazy.sets[b] = nil, nil
    end)

    try("pages that wait", function()
        -- a built-in page in a lazy unit is listed by a name and an icon written in Config/OnDemand.lua: the same ones its file gives
        local C, n = ns.Config, 0
        for key, later in pairs(C.laterPages) do
            n = n + 1
            local info = C.pageInfo[key]
            local _ = info.desc
            assert(getmetatable(C.pageInfo[key]) == nil, key .. ": asking for what the list does not need did not bring the page")
            assert((info.object or info).key == key or key == "studio", key .. ": the page table of another page")
            assert(info.label == later.label and info.icon == later.icon,
                ("%s is listed as %s / %s, its file says %s / %s"):format(key, later.label, later.icon, tostring(info.label), tostring(info.icon)))
            assert(C:EntryInfo(key) == (ns.L[later.label] or later.label), key .. ": the name in the list")
            local page = C:Show(key)
            assert(page and C.current == key and C.pages[key] == page, key .. " does not open")
        end
        assert(n == 12, n .. " pages wait")
        -- the button to the Studio is put on a page without asking the Studio
        for key in pairs(ns.modules) do
            assert(C.HasStudio(key) == C.Studio.Has(key), key .. ": HasStudio and Studio.Has say different things")
        end
        -- what stood in for a page before its file ran still answers whoever kept it (the search does)
        local unit = "Vortex_UI_Options/Config/LazyPage.lua"
        ns.Lazy:Text(unit, [[
            local C = ...
            C:RegisterPage("lazypage", function() return "built" end, { label = "ABOUT", icon = "about", object = { key = "lazypage" } })
        ]], C)
        C:LaterPage("lazypage", unit, "ABOUT", "about")
        local info, builder = C.pageInfo.lazypage, C.builders.lazypage
        assert(rawget(info, "object") == nil and info.icon == "about" and ns.Lazy.text[unit], "the name and icon compiled the page")
        assert(builder() == "built" and not ns.Lazy.text[unit] and C.builders.lazypage ~= builder, "the builder did not run the unit")
        assert(info.object.key == "lazypage" and builder() == "built", "what was kept from before answers no more")
        C.builders.lazypage, C.pageInfo.lazypage, C.laterPages.lazypage = nil, nil, nil
        C:Show("home")
    end)

    try("the first drawing of a sample and the Studio's first part come a frame after the page", function()
        local C, P, frames, after = ns.Config, ns.Previews, {}, env.C_Timer.After
        local function frame() -- (only the timers of the two files: the others stay unrun, as everywhere in the harness)
            local now = frames
            frames = {}
            for _, timer in ipairs(now) do timer() end
            return #now
        end
        local keep = { UnitFrames = C.pages.UnitFrames, studio = C.pages.studio }
        C:Show("home")
        C.pages.UnitFrames, C.pages.studio = nil, nil
        env.C_Timer.After = function(_, timer)
            for i = 1, 4 do
                local name, fn = debug.getupvalue(timer, i)
                if name == "fn" then
                    local source = debug.getinfo(fn, "S").source
                    if source:find("Previews/Previews.lua", 1, true) or source:find("Config/Studio.lua", 1, true) then
                        frames[#frames + 1] = timer
                    end
                    return
                end
            end
        end
        local drawn, kinds = 0, P.kinds
        local def = kinds.unitframe
        local build = def.build
        def.build = function(...)
            local draw = build(...)
            return draw and function(...) drawn = drawn + 1; return draw(...) end
        end
        ns.Launcher.staged = true
        local ok, problem = pcall(function()
            local page = C:Show("UnitFrames")
            local pane = page.preview
            local function seen(frame, on) frame.IsVisible = function() return on:IsShown() end end -- (nothing is visible in the harness)
            pane:SetSize(400, 200)
            seen(pane, page)
            pane:Redraw(); pane:Redraw() -- (whoever asks meanwhile)
            assert(page:IsShown() and #page.rows > 0, "the page did not come at once")
            assert(drawn == 0, "the sample was drawn in the frame of the page")
            frame()
            assert(drawn == 1, "the frame after the page drew the sample " .. drawn .. " times")
            pane:Redraw()
            assert(drawn == 2, "after the first drawing a change is not drawn at once")
            -- left before its sample came: drawn when the page is seen again, not behind another one
            C:Show("home"); C.pages.UnitFrames = nil
            drawn = 0
            page = C:Show("UnitFrames")
            pane = page.preview
            pane:SetSize(400, 200)
            seen(pane, page)
            pane:Redraw()
            C:Show("home"); frame()
            assert(drawn == 0, "the sample of a page that was left is drawn")
            C:Show("UnitFrames"); pane:Redraw(); frame()
            assert(drawn == 1, "the sample never came after the page was left and opened again: " .. drawn)

            local studio = C:Show("studio")
            seen(studio, studio)
            studio.canvas:SetWidth(900)
            studio:Layout(); studio:Layout()
            assert(next(studio.set.stages) and not studio.set.current, "the samples are not there, or a part was opened with them")
            frame()
            assert(studio.set.current and next(studio.set.pages), "no part was opened in the frame after the samples")
            -- another kind of frames: its first part waits a frame too; seen before, it is open at once
            local first = studio.set
            studio:Pick("CastBars")
            assert(not studio.set.current, "the first part of the next kind came with its samples")
            frame()
            assert(studio.set.current, "no part of the next kind was opened")
            studio:Pick(first.kind.module)
            assert(studio.set == first and first.current, "the part that was open is lost")
        end)
        ns.Launcher.staged = false
        def.build = build
        env.C_Timer.After = after
        C:Show("home")
        C.pages.UnitFrames, C.pages.studio = keep.UnitFrames, keep.studio
        assert(ok, problem)
    end)

    try("slow things get a frame of their own", function()
        -- the memory of the plugins (the game looks through every addon) and the two long texts of the diagnostics page come
        -- in the frames after the page: the page itself is there at once
        local C, frames, after = ns.Config, {}, env.C_Timer.After
        -- a frame has its own time (what is asked twice in one is done once); it starts at the clock's own and moves by next to
        -- nothing, since whatever notes the time here would wait for a clock that was put back to catch up
        local clock, time = rawget(env, "GetTime"), env.GetTime()
        local function frame() -- one frame: what was asked for before it
            local now = frames
            frames, time = {}, time + 0.0001
            for _, fn in ipairs(now) do fn() end
            return #now
        end
        local looked, update, usage = 0, rawget(env, "UpdateAddOnMemoryUsage"), rawget(env, "GetAddOnMemoryUsage")
        rawset(env, "GetTime", function() return time end)
        local fight = rawget(env, "InCombatLockdown")
        rawset(env, "InCombatLockdown", function() return false end) -- (in a fight the game is not asked)
        rawset(env, "UpdateAddOnMemoryUsage", function() looked = looked + 1 end)
        rawset(env, "GetAddOnMemoryUsage", function() return 512 end)
        -- only what these two pages ask for is done in a frame: every other timer stays unrun, as everywhere in the harness
        -- (a timer of somebody else that ran here left the theme in a state three later tests fell over)
        env.C_Timer.After = function(_, timer)
            for i = 1, 4 do
                local name, fn = debug.getupvalue(timer, i) -- (ns.After wraps what was asked for)
                if name == "fn" then
                    local source = debug.getinfo(fn, "S").source
                    if source:find("Config/Plugins.lua", 1, true) or source:find("Config/Diagnostics.lua", 1, true) then
                        frames[#frames + 1] = timer
                    end
                    return
                end
            end
        end
        local ok, problem = pcall(function()
            C.pages.plugins, C.pages.diagnostics = nil, nil
            local page = C:Show("plugins")
            local mems = {}
            for _, row in ipairs(page.rows) do
                for _, part in pairs(row) do
                    if type(part) == "table" and part.mem and part.badge then mems[#mems + 1] = part end
                end
            end
            assert(#mems > 10 and looked == 0, ("%d plugin rows, the memory asked for %d times while the page was built"):format(#mems, looked))
            local loaded
            for _, h in ipairs(mems) do
                assert((h.mem:GetText() or "") == "", "a number before the game was asked: " .. tostring(h.mem:GetText()))
            end
            frame()
            assert(looked == 1, "the memory was asked for " .. looked .. " times in the frame after the page")
            for _, h in ipairs(mems) do loaded = loaded or h.mem:GetText() == "512 KB" end
            assert(loaded, "no plugin shows its memory")
            C:Show("home"); C:Show("plugins"); frame()
            assert(looked <= 2, "a visit asks once: " .. looked) -- (the harness shows a page without its OnShow)

            local diag = C:Show("diagnostics")
            local areas = {}
            for _, row in ipairs(diag.rows) do
                for _, part in pairs(row) do
                    if type(part) == "table" and part.edit and part.SetValue then areas[#areas + 1] = part end
                end
            end
            assert(#areas == 2, #areas .. " long texts on the diagnostics page")
            local sets = 0
            for _, area in ipairs(areas) do
                local set = area.SetValue
                area.SetValue = function(self, v) sets = sets + 1; self.text = v; return set(self, v) end
            end
            assert(sets == 0, "a long text was set with the page")
            frame(); local first = sets
            frame(); local second = sets
            frame(); frame()
            assert(first == 1 and second == 2 and sets == 2, ("the long texts: %d, %d, %d"):format(first, second, sets))
            local report
            for _, area in ipairs(areas) do report = report or (area.text or ""):find("Vortex UI", 1, true) end
            assert(report, "the report never came")
            -- shown again with nothing new: nothing is set again
            C:Show("home"); C:Show("diagnostics")
            for _ = 1, 4 do frame() end
            assert(sets <= 3, "the same texts were set again: " .. sets) -- (the performance log may have a new line)
        end)
        env.C_Timer.After = after
        rawset(env, "GetTime", clock)
        rawset(env, "InCombatLockdown", fight)
        rawset(env, "UpdateAddOnMemoryUsage", update)
        rawset(env, "GetAddOnMemoryUsage", usage)
        C.pages.plugins, C.pages.diagnostics = nil, nil
        C:Show("home")
        assert(ok, problem)
    end)

    try("a glow is measured again at another scale", function()
        local frame, scale = env.CreateFrame("Frame", nil, env.UIParent), 1
        local made, keep = {}, frame.CreateTexture
        rawset(frame, "GetEffectiveScale", function() return scale end)
        rawset(frame, "CreateTexture", function(...) local t = keep(...); made[#made + 1] = t; return t end)
        frame:SetSize(120, 50)
        ns.Skin:SetRound(frame, 4)
        ns.Skin:Glow(frame, 10, "Tight", 1, 0, 0, 1)
        local before = made[1]:GetWidth()
        scale = 0.13 -- (the corner is one pixel now, and rounder by that)
        T.fire("UI_SCALE_CHANGED")
        local after = made[1]:GetWidth()
        assert(#made == 8 and after ~= before, "the glow kept the corner of the old scale")
        ns.Skin:Glow(frame, 10, "Tight", 1, 0, 0, 1)
        assert(math.abs(made[1]:GetWidth() - after) < 0.01, "a glow drawn at the new scale looks different")
    end)

    try("a frame with a new scale repaints itself, not the whole addon", function()
        local after, inside, outside = env.C_Timer.After, 0, 0
        local root = env.CreateFrame("Frame", nil, env.UIParent)
        local within, other = env.CreateFrame("Frame", nil, root), env.CreateFrame("Frame", nil, env.UIParent)
        ns.Skin:Register(within, function() inside = inside + 1 end)
        ns.Skin:Register(other, function() outside = outside + 1 end)
        local waiting = {}
        for i = 1, 9 do -- (a timer that never ran is still waited for: nothing runs them here)
            if debug.getupvalue(ns.Skin.Reapply, i) == "waiting" then debug.setupvalue(ns.Skin.Reapply, i, nil) end
        end
        env.C_Timer.After = function(_, fn) waiting[#waiting + 1] = fn end
        ns.Skin:Reapply(root); ns.Skin:Reapply(within)
        assert(#waiting == 1, "asked twice in a frame")
        local asked, parent = 0, other.GetParent
        rawset(other, "GetParent", function(self) asked = asked + 1; return parent(self) end)
        waiting[1]()
        assert(inside == 2 and outside == 1, ("painted %d and %d times"):format(inside, outside))
        assert(asked == 0, "went through frames that are not in there")
        waiting = {}
        ns.Skin:Reapply()
        waiting[1]()
        env.C_Timer.After = after
        assert(outside == 2, "without a frame it is everything")
    end)

    try("action bars: a key keeps the colour you picked", function()
        local AB = ns.modules.ActionBars
        local db, keep = AB.db, { AB.db.hotkey.color, AB.db.feedback.target }
        local b = AB:Buttons()[1]
        local was = rawget(b, "HotKey")
        rawset(b, "HotKey", text(0, 0, 0))
        local ok, e = pcall(function()
            local function looked(checks, inRange) -- the game paints the key each time it looks at the range
                b.HotKey:SetVertexColor(checks and not inRange and 1 or 0.6, 0, 0)
                AB.OnRange(b, checks, inRange)
                return b.HotKey.color()
            end
            db.hotkey.color, db.feedback.target = { r = 0.1, g = 0.9, b = 0.3, a = 1 }, "icon"
            assert(looked(true, true) == 0.1 and looked(true, true) == 0.1, "in range")
            assert(looked(true, false) == 0.1 and looked(true, false) == 0.1, "out of range: only the icon is to change")
            db.feedback.target = "both"
            assert(looked(true, true) == 0.1, "in range again")
            local red = AB:FeedbackColor("range")
            assert(looked(true, false) == red and looked(true, false) == red, "out of range: the key too")
            assert(looked(true, true) == 0.1, "and back")
        end)
        rawset(b, "HotKey", was)
        db.hotkey.color, db.feedback.target = keep[1], keep[2]
        assert(ok, e)
    end)

    try("cast bars: whom a spell is cast at, in the colour you picked", function()
        local CB = ns.modules.CastBars
        local f = CB:BuildBar(env.UIParent, "target", { preview = true })
        f.Target = text(0, 0, 0)
        local b, s = CB:Bar("target"), { name = "Fireball", total = 2, elapsed = 1, target = "Somebody" }
        local _, class = env.UnitClass("player")
        local keep, show, colors = b.target.color, b.target.show, ns.Theme.settings.classColors
        b.target.show, b.target.color = true, { r = 0.1, g = 0.9, b = 0.3, a = 1 }
        ns.Theme.settings.classColors = { [class] = { r = 0.25, g = 0.5, b = 0.75 } }
        local ok, e = pcall(function()
            CB:StartSample(f, s)
            assert(f.Target.color() == 0.1, "another colour: " .. tostring(f.Target.color()))
            b.target.color = false
            CB:StartSample(f, s)
            assert(f.Target.color() == 0.25, "not in the colour of the class: " .. tostring(f.Target.color()))
        end)
        b.target.color, b.target.show, ns.Theme.settings.classColors = keep, show, colors
        assert(ok, e)
    end)

    try("a border's size is grey where its style has one of its own", function()
        local row = ns.Opt.Border("units.@.border")
        local size, shadow
        for _, item in ipairs(row.cog) do
            if item.key:find("%.size$") then size = item elseif item.key:find("%.shadowSize$") then shadow = item end
        end
        local border = { style = "theme", shadow = "auto" }
        local m = { db = { units = { target = { border = border } } } }
        assert(size.disabled(m, "target"), "as in Appearance: the size is Appearance's")
        border.style = "solid"
        assert(not size.disabled(m, "target") and shadow.disabled(m, "target"), "a plain line has a size and no shadow")
        border.shadow = "soft"
        assert(not shadow.disabled(m, "target"), "a shadow of its own")
        border.style, border.shadow = "shadow", "auto"
        assert(not shadow.disabled(m, "target"), "the style brings one")
    end)

    try("the look of a text is grey while the text shows nothing", function()
        local off = false
        local row = ns.Opt.Text("units.@.info", "UF_INFO_FONT", { tag = "units.@.tags.info", row = { disabled = function() return off end } })
        local m = { db = { units = { target = { tags = { info = "" } } } } }
        assert(row.disabled(m, "target"), "it shows nothing")
        m.db.units.target.tags.info = "[level]"
        assert(not row.disabled(m, "target"), "it shows the level")
        off = true
        assert(row.disabled(m, "target"), "the page's own reason does not count any more")
    end)

    try("sample buffs stand in the order you pick", function()
        local AU = ns.modules.Auras
        local h = AU:Header("buffs")
        local keep = { h.sort, h.direction, h.separateOwn }
        local function first() return AU:Samples("buffs")[1] end
        local ok, e = pcall(function()
            h.sort, h.direction, h.separateOwn = "TIME", "+", 0
            assert(first().left == 4.2, "the shortest comes first")
            h.direction = "-"
            assert(first().left == nil, "the other way round what never ends comes first")
            h.direction, h.separateOwn = "+", 1
            assert(first().mine and first().left == 28, "yours come first")
            h.sort = "INDEX"
            assert(first().mine and first().left == 3400, "yours, as they came")
        end)
        h.sort, h.direction, h.separateOwn = unpack(keep)
        assert(ok, e)
    end)

    try("damage meter: names in the colour you picked", function()
        local DM = ns.modules.DamageMeter
        local db, keep = DM.db, { DM.db.name.color, DM.db.meter.nameClassColor }
        local meter, paint = DM:BuildPreview(env.CreateFrame("Frame"))
        paint()
        local name = meter.windows[1].rows[1].name
        local got
        name.SetTextColor = function(_, r) got = r end
        local ok, e = pcall(function()
            db.name.color, db.meter.nameClassColor = { r = 0.1, g = 0.9, b = 0.3, a = 1 }, false
            paint()
            assert(got == 0.1, "another colour: " .. tostring(got))
            db.meter.nameClassColor = true
            paint()
            assert(got ~= 0.1, "the class colour is on")
        end)
        db.name.color, db.meter.nameClassColor = keep[1], keep[2]
        assert(ok, e)
    end)

    if ns.modules.Encounters then
        try("boss warnings: the icon in the line, the next one under its text", function()
            local EN = ns.modules.Encounters
            local db, keep = EN.db.warnings, EN.db.warnings.icon
            local banner = env.CreateFrame("Frame")
            local lines = {}
            for i, level in ipairs({ "high", "low" }) do
                lines[i] = EN:CreateWarningLine(banner)
                EN:StyleWarningLine(lines[i], level)
            end
            local said
            lines[1].text.SetText = function(_, t) said = t end
            db.icon = true
            EN:SetWarning(lines[1], "Searing Breath on you!", 135812)
            local withIcon = said
            db.icon = false
            EN:SetWarning(lines[1], "Searing Breath on you!", 135812)
            db.icon = keep
            assert(withIcon:find("^|T135812:") and withIcon:find("Searing Breath on you!$"), tostring(withIcon))
            assert(said == "Searing Breath on you!", "the icon is off: " .. tostring(said))
            local on
            lines[2].SetPoint = function(_, _, to) on = to end
            EN.StackWarnings(lines, banner)
            assert(on == lines[1].text, "the second line does not hang on the first one's text")
        end)
    end
    try("a sound for a buff or a debuff", function()
        local M, db = ns.modules.Auras, ns.modules.Auras.db.sounds
        local on, limited, n = {}, false, 0
        local add, remove = env.C_UnitAuras.AddAuraSound, env.C_UnitAuras.RemoveAuraSound
        local limits, after = rawget(env, "C_RestrictedActions"), env.C_Timer.After
        env.C_UnitAuras.AddAuraSound = function(trigger, info)
            assert(not limited, "asked for a sound while the game takes none")
            assert(info.soundFileName and info.throttleSeconds <= 5, "a file, five seconds of silence at most")
            n = n + 1
            on[n] = trigger .. " " .. info.unitToken .. " " .. info.spellID
            return n
        end
        env.C_UnitAuras.RemoveAuraSound = function(id) assert(on[id], "taken away twice"); on[id] = nil end
        rawset(env, "C_RestrictedActions", { IsAddOnRestrictionActive = function() return limited end })
        env.C_Timer.After = function(_, fn) fn() end
        local function all()
            local out = {}
            for _, what in pairs(on) do out[#out + 1] = what end
            table.sort(out)
            return table.concat(out, ", ")
        end
        local function set(key, v) ns.DB:Set(M, "sounds.1." .. key, v) end
        local when = env.Enum.UnitAuraSoundTrigger

        set("spells", "774")
        assert(all() == "", "a sound nobody picked")
        set("sound", ns.Media:List("sound")[3].value)
        assert(all() == when.Added .. " player 774", "yours, when it comes: " .. all())
        set("when", "ended"); set("who", "party")
        assert(all():find(when.Removed .. " party4 774", 1, true) and select(2, all():gsub("774", "")) == 4, "one for each: " .. all())
        limited = true
        set("who", "target")
        assert(all():find("party1", 1, true), "the old ones stay until the game takes new ones")
        limited = false
        T.fire("ADDON_RESTRICTION_STATE_CHANGED")
        assert(all() == when.Removed .. " target 774", "the change was forgotten: " .. all())
        M:StopSounds()
        assert(all() == "", "a sound was left behind")

        db[1].sound, db[1].spells, db[1].who, db[1].when = "", "", "player", "added"
        env.C_UnitAuras.AddAuraSound, env.C_UnitAuras.RemoveAuraSound, env.C_Timer.After = add, remove, after
        rawset(env, "C_RestrictedActions", limits)
    end)

    try("a tab whose settings count for every element says so", function()
        local page = ns.Config:Show("Auras")
        local bar, tabs = page.scope.bar, {}
        for i, tab in ipairs(page.tabList) do tabs[tab.label] = i end
        local function look(label)
            page.tabs.onChange(page.tabs, assert(tabs[ns.L[label]], label))
            page:Layout()
            return bar:IsShown(), bar.copy:IsShown(), bar.shared:IsShown()
        end
        local chips, tools, note = look("TRACKER_TAB_LAYOUT")
        assert(chips and tools and not note, "buffs and debuffs each have a place of their own")
        chips, tools, note = look("TAB_TEXT")
        assert(chips and note and not tools, "one text for both, and nothing to copy")
    end)

    try("the sample group stands like the real one", function()
        local GF, root, pool = ns.modules.GroupFrames, env.CreateFrame("Frame", nil, env.UIParent), {}
        local p, raid = GF:Profile("party"), GF:Profile("raid")
        local keep = { p.showPlayer, p.sortBy, p.sortDir, p.roleOrder, raid.groups }
        local function order(key, n)
            GF:DrawSampleGroup(root, key, n, pool)
            local out = {}
            for _, f in ipairs(pool) do if f:IsShown() then out[#out + 1] = f.sample.index end end
            return table.concat(out, " ")
        end
        p.showPlayer, p.sortBy, p.sortDir = true, "group", "ASC"
        assert(order("party", 5) == "1 2 3 4 5", "by place: " .. order("party", 5))
        p.sortDir = "DESC"
        assert(order("party", 5) == "5 4 3 2 1", "the other way round")
        p.showPlayer, p.sortDir = false, "ASC"
        assert(order("party", 5) == "1 2 4 5", "a party without you: " .. order("party", 5))
        p.showPlayer, p.sortBy, p.roleOrder = true, "role", "HEALER,TANK,DAMAGER"
        assert(order("party", 5):find("^2 1 "), "healers first: " .. order("party", 5))
        raid.groups = 2
        assert(select(2, order("raid", 20):gsub("%d+", "")) == 10, "two groups of a raid of twenty")
        assert(select(4, GF:SampleSize("raid", 20)) == 10, "and the room for them")
        p.showPlayer, p.sortBy, p.sortDir, p.roleOrder, raid.groups = unpack(keep, 1, 5)
    end)

    try("nameplates: a plate for every case a tab is about", function()
        local C, NP = ns.Config, ns.modules.NamePlates
        local page, role = C:Show("NamePlates"), NP.db.threatRole
        local function cases(tab, unit)
            page:SelectUnit(unit)
            for i, t in ipairs(page.tabList) do if t.label == ns.L[tab] then page.tabs.onChange(page.tabs, i) end end
            page.preview:Redraw()
            local on = {}
            for _, hot in ipairs(page.preview.hots) do
                if hot.key and hot:IsShown() and hot.part:GetParent():IsShown() then on[hot.key] = true end
            end
            return on
        end
        NP.db.threatRole = "dps"
        local on = cases("NP_TAB_PLATES", "enemy")
        for _, key in ipairs({ "colors.hostile", "threat.warning", "threat.aggro", "colors.neutral", "colors.tapped", "quest.color" }) do
            assert(on[key], "no plate for " .. key)
            assert(C.ItemFor(page, NP, key) or key:find("^threat"), "a click on it leads nowhere: " .. key)
        end
        assert(not on["colors.offTank"], "another tank, for a damage dealer")
        NP.db.threatRole = "tank"
        on = cases("NP_TAB_PLATES", "enemy")
        assert(on["colors.offTank"] and on["threat.safe"], "a tank's plates")
        on = cases("NP_CASTBAR", "enemy")
        assert(on["styles.@.cast.colors.interrupted"] and on["styles.@.cast.colors.notReady"], "how casts end and when you can kick")
        on = cases("NP_TAB_TARGET", "friendly")
        assert(on["focus.marker"] and on["hover.highlight"], "target, focus and the one under the mouse")
        NP.db.threatRole = role
        page:SelectUnit("enemy")
    end)

    try("a page shows what is true, and names nothing twice (24 Dec, from the real game)", function()
        local C, L = ns.Config, ns.L
        rawset(env, "GetNumShapeshiftForms", function() return 0 end)
        for _, m in ipairs(ns.moduleList) do
            local page = not m.placeholder and not m.hidden and C:Show(m.key)
            local units = page and page.scope and (page.scope.all or page.scope.values) or {}
            for _, u in ipairs(units) do
                -- (Layout mode's button for a boss frame opened the player's settings)
                assert(page:SelectUnit(u.value) and page.scope.unit == u.value, m.key .. ": " .. u.value .. " cannot be picked")
            end
            if units[1] then page:SelectUnit(units[1].value) end
            for _, row in ipairs(page and page.rows or {}) do
                local it = row.item
                if it.type == "description" and it.hidden then
                    local away = it.hidden(m, page.scope and page.scope.unit) and true or false
                    assert(row.hiddenState == away, m.key .. ": a note for another case shows: " .. tostring(it.text))
                end
            end
        end
        local page, words = C:Show("Minimap"), {}
        for _, row in ipairs(page.rows) do words[row.item.key or row.item.label or row.item.text] = (row.label or row.text):GetText() end
        assert(words.MINIMAP_CLOCK == L.MINIMAP_CLOCK and words.clock == L.SHOW and words["clockText.font"] == L.FONT, "the clock's rows")
        page = C:Show("DamageMeter")
        local last
        for _, row in ipairs(page.rows) do
            if row.isSubhead then last = row.item.label end
            if row.item.key == "meter.nameX" or row.item.key == "name.font" then assert(last == "DM_NAME_FONT", "under " .. tostring(last)) end
            if row.item.key == "meter.valueFormat" then assert(last == "DM_VALUE_FONT", "under " .. tostring(last)) end
        end
    end)

    try("hold Before: everything as it was, and back", function()
        local C, UF = ns.Config, ns.modules.UnitFrames
        local page = C:Show("UnitFrames")
        page:SelectUnit("player")
        C:ForgetUndo()
        local u = UF.db.units.player
        local width, color = u.width, ns.Util.DeepCopy(u.bar.color)
        local function set(key, value) C.SetRowValue(page, UF, assert(C.ItemFor(page, UF, key), key), value) end
        local function press(script) ns.Config.frame.footer.before:GetScript(script)(ns.Config.frame.footer.before) end
        local ok, e = pcall(function()
            C:ShowBefore(true)
            assert(u.width == width, "nothing changed yet")
            set("units.@.width", width + 10)
            set("units.@.bar.color", color == "class" and "health" or "class")
            C.undo[#C.undo].at = -10 -- (a while ago)
            set("units.@.width", width + 20)
            press("OnMouseDown")
            assert(u.width == width and u.bar.color == color, "held: " .. u.width)
            C:StopLooking()
            assert(u.width == width + 20 and u.bar.color ~= color, "a logout while it is held loses the changes")
            press("OnMouseUp")
            press("OnMouseDown"); press("OnMouseUp")
            assert(u.width == width + 20 and u.bar.color ~= color and #C.undo == 3, "let go: " .. u.width)
            press("OnMouseDown")
            T.fire("PLAYER_REGEN_DISABLED")
            assert(u.width == width + 20, "a fight begins")
            T.fire("PLAYER_REGEN_ENABLED")
            assert(C:Undo(2) and u.bar.color == color and u.width == width + 20 and #C.undo == 2, "one change out of the list")
            while C:CanUndo() do C:Undo() end
            assert(u.width == width and u.bar.color == color, "and undo still works")
            set("units.@.width", width + 10)
            C:ForgetUndo() -- (another profile)
            assert(not C:CanUndo(), "the last profile's changes could be written into this one")
        end)
        u.width, u.bar.color = width, color
        UF:Refresh()
        C:Show("home")
        assert(ok, e)
    end)

    try("a sample dresses for the setting that is being changed", function()
        local C, UF = ns.Config, ns.modules.UnitFrames
        local page = C:Show("UnitFrames")
        page:SelectUnit("player")
        local function change(key, value)
            local item = assert(C.ItemFor(page, UF, key), key)
            local was = C.GetRowValue(page, UF, item)
            C.SetRowValue(page, UF, item, value)
            page.preview:Redraw() -- (nothing is in sight in the test game)
            local f
            for _, hot in ipairs(page.preview.hots) do
                if hot.key == "units.@.width" and hot.part.unitKey == "player" then f = hot.part end
            end
            return f, function() C.SetRowValue(page, UF, item, was) end
        end
        local f, back = change("units.@.icons.ready", true)
        assert(f and f.Ready:IsShown() and f:IsShown(), "a ready check for the ready check icon")
        back()
        f, back = change("units.@.icons.resting", true)
        assert(f.Resting:IsShown() and not f.Combat:IsShown() and not f.Ready:IsShown(), "resting, for that icon")
        back()
        UF.db.resources.enabled = true
        f, back = change("resources.width", 200)
        assert(not f:IsShown(), "the resource bars, for theirs")
        back()
        UF.db.resources.enabled = false
        f, back = change("units.@.height", 50)
        assert(f:IsShown() and f.Combat:IsShown() and not f.Resting:IsShown(), "and the frame again")
        back()
    end)

    try("cooldown samples are drawn by the module, at its sizes", function()
        local T = ns.modules.Tracker
        local v, pool = T:Viewer("essential"), {}
        local holder = env.CreateFrame("Frame", nil, env.UIParent)
        local L_, keep = v.layout, { v.layout.overflow, v.layout.rows, v.position.mode, v.position.scale }
        local w, _, n = T:DrawSamples(holder, "essential", pool)
        assert(n == 10 and w == L_.size * L_.perRow + L_.spacing * (L_.perRow - 1), "a full row: " .. w)
        L_.overflow, L_.rows = "hide", 1
        T:DrawSamples(holder, "essential", pool, nil, { more = true })
        assert(pool[L_.perRow]:IsShown() and not pool[L_.perRow + 1]:IsShown(), "what does not fit in one row is left out")
        v.position.mode, v.position.scale = "mover", 2
        assert(T:DrawSamples(holder, "essential", pool) == 2 * L_.size * L_.perRow + 2 * L_.spacing * (L_.perRow - 1), "its scale")
        L_.overflow, L_.rows, v.position.mode, v.position.scale = unpack(keep)
    end)

    try("quest places that are switched off come back with one click", function()
        local Q, api = ns.modules.Quests, env.C_AddOns
        local data, err, on = Q.data, Q.dataError, false
        Q.data, Q.dataError = nil, nil
        rawset(env, "C_AddOns", setmetatable({ IsAddOnLoaded = function() return false end, EnableAddOn = function() on = true end,
            LoadAddOn = function() if on then return true end return false, "DISABLED" end }, { __index = api }))
        local page = ns.Config:Show("Quests")
        page:Refresh()
        local row
        for _, r in ipairs(page.rows) do if r.item.label == "QUESTS_DATA_OFF" then row = r end end
        assert(row and not row.hiddenState, "the page says nothing")
        rawset(env, "VortexUI_QuestData", { slices = {}, quests = {}, npcs = {}, npcNames = {}, questNames = {}, collected = {}, vignettes = {} })
        row.item.func(Q, page)
        assert(Q.data and row.hiddenState, "still off")
        rawset(env, "C_AddOns", api); rawset(env, "VortexUI_QuestData", nil)
        Q.data, Q.dataError = data, err
    end)
end
