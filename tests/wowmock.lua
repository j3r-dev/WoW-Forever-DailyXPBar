-- Simulated WoW API, just enough to load and drive DailyXPBar outside the game.
local M = {}

local KNOWN_EVENTS = {
    ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true,
    PLAYER_XP_UPDATE = true, PLAYER_LEVEL_UP = true, UPDATE_EXHAUSTION = true,
    PLAYER_UPDATE_RESTING = true, DISABLE_XP_GAIN = true, ENABLE_XP_GAIN = true,
    UPDATE_FACTION = true, PLAYER_FLAGS_CHANGED = true, PLAYER_LOGOUT = true,
}

local SECRET = setmetatable({}, {
    __tostring = function() return "<secret>" end,
    __lt = function() error("comparing a secret value") end,
    __le = function() error("comparing a secret value") end,
    __add = function() error("arithmetic on a secret value") end,
    __sub = function() error("arithmetic on a secret value") end,
    __div = function() error("arithmetic on a secret value") end,
    __concat = function() error("concatenating a secret value") end,
})
M.SECRET = SECRET

local function deepcopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = deepcopy(v) end
    return c
end
M.deepcopy = deepcopy

-- Files listed in the addon's .toc, in load order.
function M.tocFiles(addonDir)
    local files = {}
    for line in io.lines(addonDir .. "/DailyXPBar.toc") do
        line = line:gsub("\r$", ""):match("^%s*(.-)%s*$")
        if line ~= "" and not line:find("^#") then
            files[#files + 1] = addonDir .. "/" .. line:gsub("\\", "/")
        end
    end
    return files
end

-- Runs a Lua file the way WoW runs an addon file: in env, with (addonName, ns) as `...`.
function M.loadAddonFile(path, env, ns)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("DailyXPBar", ns)
end

function M.newWorld(opts)
    opts = opts or {}
    local env = setmetatable({}, { __index = _G })
    env._G = env -- in WoW, _G is the addon's global environment
    local W = {
        env = env, ns = {}, timers = {}, printed = {}, eventFrames = {},
        now = opts.now or os.time({ year = 2026, month = 12, day = 9, hour = 15, min = 0, sec = 0 }),
        state = { xp = 9325, max = 25000, level = 23, rested = nil, resting = false,
                  atMax = false, disabled = false, maxLevel = 60, afk = false, perkRank = 0 },
        secretFields = {},
        unknownEvents = opts.unknownEvents or {},
    }
    if opts.state then for k, v in pairs(opts.state) do W.state[k] = v end end

    -- Output, locale, date, timers -----------------------------------------
    env.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        W.printed[#W.printed + 1] = table.concat(parts, " ")
    end
    env.GetLocale = function() return opts.locale or "enUS" end
    env.date = function(fmt, t) return os.date(fmt, t or math.floor(W.now)) end
    env.time = function(t) if t then return os.time(t) end return math.floor(W.now) end
    -- Daily server reset at 05:00 (simulated local time), unless opts.noResetApi.
    W.resetHour = opts.resetHour or 5
    if not opts.noResetApi then
        env.C_DateAndTime = {
            GetSecondsUntilDailyReset = function()
                local now = math.floor(W.now)
                local t = os.date("*t", now)
                local reset = os.time({ year = t.year, month = t.month, day = t.day, hour = W.resetHour, min = 0, sec = 0 })
                if reset <= now then
                    reset = os.time({ year = t.year, month = t.month, day = t.day + 1, hour = W.resetHour, min = 0, sec = 0 })
                end
                return reset - now
            end,
        }
    end
    -- Simulated local time: W.at(2026, 12, 10, 5, 0) -> seconds since 1970.
    function W.at(y, mo, d, h, mi) return os.time({ year = y, month = mo, day = d, hour = h, min = mi or 0, sec = 0 }) end

    local function addTimer(delay, fn)
        local t = { at = W.now + delay, fn = fn }
        W.timers[#W.timers + 1] = t
        return t
    end
    env.C_Timer = {
        After = function(delay, fn) addTimer(delay, fn) end,
        NewTimer = function(delay, fn)
            local t = addTimer(delay, fn)
            return { Cancel = function() t.cancelled = true end }
        end,
    }
    -- Moves time forward, running due timers in order.
    function W.advance(seconds)
        local target = W.now + seconds
        while true do
            local best, index
            for i, t in ipairs(W.timers) do
                if not t.cancelled and t.at <= target and (not best or t.at < best.at) then
                    best, index = t, i
                end
            end
            if not best then break end
            table.remove(W.timers, index)
            if best.at > W.now then W.now = best.at end
            best.fn()
        end
        W.now = target
    end

    -- Character API ----------------------------------------------------------
    env.issecretvalue = function(v) return v == SECRET end
    local function val(name)
        if W.secretFields[name] then return SECRET end
        if W.outOfWorld then return name ~= "rested" and 0 or nil end
        return W.state[name]
    end
    env.UnitXP = function(unit) assert(unit == "player"); return val("xp") end
    env.UnitXPMax = function(unit) assert(unit == "player"); return val("max") end
    env.UnitLevel = function(unit) assert(unit == "player"); return val("level") end
    env.GetXPExhaustion = function() return val("rested") end
    env.IsResting = function() return W.state.resting and not W.outOfWorld end
    env.IsXPUserDisabled = function() return W.state.disabled end
    if not opts.noAfkApi then
        env.UnitIsAFK = function(unit) return unit == "player" and val("afk") end
    end
    if not opts.noAtMaxApi then
        env.IsPlayerAtEffectiveMaxLevel = function() return W.state.atMax end
    end
    -- Legacy tree: rank of the Well Rested perk (W.state.perkRank). Without
    -- opts.noLegacyTree, the account has a tree; W.perkNode replaces the node's data.
    if not opts.noTraitsApi then
        env.C_Traits = {
            GetConfigIDByTreeID = function(treeID)
                assert(treeID == 1188)
                if opts.noLegacyTree then return end
                return 77
            end,
            GetNodeInfo = function(configID, nodeID)
                assert(configID == 77)
                if W.perkNode then return W.perkNode end
                if nodeID ~= 110301 then return { ID = 0, currentRank = 0 } end
                return { ID = nodeID, currentRank = val("perkRank"), maxRanks = 5 }
            end,
        }
    end
    env.GetMaxLevelForPlayerExpansion = function() return W.state.maxLevel end
    -- Quest log: W.quests, in the order of the log. A quest is
    -- { questID, ready = true/false, xp = reward }, a header { isHeader = true }.
    W.quests = {}
    if not opts.noQuestApi then
        local function quest(questID)
            for _, q in ipairs(W.quests) do
                if q.questID == questID then return q end
            end
        end
        env.C_QuestLog = {
            GetNumQuestLogEntries = function() return #W.quests end,
            GetInfo = function(i)
                local q = W.quests[i]
                return q and { questID = q.questID, isHeader = q.isHeader or false, title = "Quest" }
            end,
            ReadyForTurnIn = function(questID) return quest(questID).ready end,
        }
        env.GetQuestLogRewardXP = function(questID)
            local xp = quest(questID).xp
            return xp, xp
        end
    end

    -- Frames -----------------------------------------------------------------
    local Frame = {}
    Frame.__index = Frame
    local function runScript(frame, name, ...)
        if frame.scripts[name] then frame.scripts[name](frame, ...) end
        for _, hook in ipairs(frame.hooks[name] or {}) do hook(frame, ...) end
    end
    function Frame:Show() if not self.shown then self.shown = true; runScript(self, "OnShow") end end
    function Frame:Hide() if self.shown then self.shown = false; runScript(self, "OnHide") end end
    function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
    function Frame:IsShown() return self.shown end
    function Frame:EnableMouse(v) self.mouse = v end
    function Frame:SetAllPoints() self.points = { "ALL" } end
    function Frame:ClearAllPoints() self.points = {} end
    function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function Frame:SetSize(w, h) self.width, self.height = w, h end
    function Frame:SetHeight(h) self.height = h end
    function Frame:GetHeight() return self.height end
    function Frame:GetWidth() return self.width end
    function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function Frame:GetEffectiveAlpha() return self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
    function Frame:GetFrameStrata() return self.strata end
    function Frame:GetLeft() return self.left end
    function Frame:GetBottom() return self.bottom end
    function Frame:SetFrameLevel(l) self.level = l end
    function Frame:GetFrameLevel() return self.level end
    function Frame:SetFrameStrata(s) self.strata = s end
    function Frame:SetScript(name, fn) self.scripts[name] = fn end
    function Frame:GetScript(name) return self.scripts[name] end
    function Frame:HookScript(name, fn)
        self.hooks[name] = self.hooks[name] or {}
        table.insert(self.hooks[name], fn)
    end
    function Frame:SetAlpha(a)
        self.setAlphaCalls = (self.setAlphaCalls or 0) + 1
        self.alpha = a
    end
    function Frame:GetAlpha() return self.alpha end
    function Frame:GetRegions() return unpack(self.regions) end
    function Frame:GetChildren() return unpack(self.children) end
    function Frame:RegisterEvent(event)
        if not KNOWN_EVENTS[event] or W.unknownEvents[event] then
            error("Attempt to register unknown event \"" .. event .. "\"")
        end
        W.eventFrames[event] = W.eventFrames[event] or {}
        table.insert(W.eventFrames[event], self)
    end
    function Frame:UnregisterAllEvents()
        for _, frames in pairs(W.eventFrames) do
            for i = #frames, 1, -1 do
                if frames[i] == self then table.remove(frames, i) end
            end
        end
    end
    function Frame:SetStatusBarTexture(t) self.barTexture = t end
    function Frame:SetStatusBarColor(r, g, b, a) self.color = { r, g, b, a } end
    function Frame:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
    function Frame:SetValue(v)
        assert(type(v) == "number", "SetValue expects a number")
        self.value = v
    end
    function Frame:GetValue() return self.value end
    local function addAlpha(region, parent)
        region.alpha = 1
        function region:SetAlpha(a) self.alpha = a end
        function region:GetAlpha() return self.alpha end
        parent.regions[#parent.regions + 1] = region
    end
    -- Shown, hidden (both frames and their regions).
    local function addShown(region)
        region.shown = true
        function region:Show() self.shown = true end
        function region:Hide() self.shown = false end
        function region:SetShown(v) self.shown = v and true or false end
        function region:IsShown() return self.shown end
    end
    function Frame.CreateTexture(frame, _, layer)
        local tex = { layer = layer, points = {} }
        addAlpha(tex, frame)
        addShown(tex)
        function tex:SetAllPoints() self.points = { "ALL" } end
        function tex:ClearAllPoints() self.points = {} end
        function tex:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function tex:SetWidth(w) self.width = w end
        function tex:SetHeight(h) self.height = h end
        function tex:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
        function tex:SetTexture(path) self.texture = path end
        function tex:SetBlendMode(mode) self.blend = mode end
        -- Vertical gradient: min = bottom color, max = top color (ColorMixin).
        function tex:SetGradient(orientation, minColor, maxColor)
            assert(orientation == "VERTICAL" and minColor.GetRGBA and maxColor.GetRGBA, "SetGradient expects colors")
            self.gradient = { bottom = { minColor:GetRGBA() }, top = { maxColor:GetRGBA() } }
        end
        return tex
    end
    function Frame.CreateFontString(frame)
        local fs = { text = nil }
        addAlpha(fs, frame)
        addShown(fs)
        function fs:SetFont(path, size, flags) self.font = path; self.size = size; self.flags = flags end
        function fs:GetFont() return self.font, self.size, self.flags end
        function fs:SetFontObject(o) self.fontObject = o end
        function fs:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
        function fs:SetShadowOffset(x, y) self.shadowOffset = { x, y } end
        function fs:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
        fs.SetPoint = function() end
        function fs:SetText(t) self.text = t end
        function fs:GetText() return self.text end
        frame.fontStrings[#frame.fontStrings + 1] = fs
        return fs
    end

    env.CreateFrame = function(frameType, name, parent, template)
        -- Backdrops (BackdropTemplate), unless opts.noBackdrop: the game doesn't
        -- know the template.
        if template == "BackdropTemplate" and opts.noBackdrop then
            error("Couldn't find inherited node \"BackdropTemplate\"")
        end
        local f = setmetatable({
            frameType = frameType, name = name, parent = parent, children = {},
            regions = {}, fontStrings = {}, scripts = {}, hooks = {}, points = {},
            shown = true, alpha = 1, level = parent and (parent.level + 1) or 0,
        }, Frame)
        if name then env[name] = f end
        if parent then table.insert(parent.children, f) end
        if template == "BackdropTemplate" then
            function f:SetBackdrop(backdrop) self.backdrop = backdrop end
            function f:SetBackdropBorderColor(r, g, b, a) self.borderColor = { r, g, b, a } end
        end
        return f
    end

    env.hooksecurefunc = function(t, name, hook)
        local orig = t[name]
        t[name] = function(...)
            local results = { orig(...) }
            hook(...)
            return unpack(results)
        end
    end

    env.EventRegistry = { callbacks = {} }
    function env.EventRegistry:RegisterCallback(event, fn, owner)
        self.callbacks[event] = self.callbacks[event] or {}
        table.insert(self.callbacks[event], { fn = fn, owner = owner })
    end
    function env.EventRegistry:TriggerEvent(event, ...)
        for _, c in ipairs(self.callbacks[event] or {}) do c.fn(c.owner, ...) end
    end

    -- Tooltip lines as text: "left | right" for a double line. colors: the
    -- colors of each line, { r, g, b } or { left = {...}, right = {...} }.
    env.GameTooltip = { lines = {}, colors = {}, shown = false }
    function env.GameTooltip:SetOwner(owner, anchor) self.owner = owner; self.anchor = anchor end
    function env.GameTooltip:ClearLines() self.lines = {}; self.colors = {} end
    function env.GameTooltip:AddLine(text, r, g, b)
        assert(type(text) == "string", "AddLine expects a string")
        table.insert(self.lines, text)
        table.insert(self.colors, { r, g, b })
    end
    function env.GameTooltip:AddDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
        assert(type(left) == "string" and type(right) == "string", "AddDoubleLine expects two strings")
        table.insert(self.lines, left .. " | " .. right)
        table.insert(self.colors, { left = { lr, lg, lb }, right = { rr, rg, rb } })
    end
    function env.GameTooltip:Show() self.shown = true end
    function env.GameTooltip:Hide() self.shown = false end

    env.GetTime = function() return W.now end
    env.C_AddOns = {
        GetAddOnMetadata = function(addon, field)
            if addon == "DailyXPBar" and field == "Version" then return "test" end
        end,
    }
    -- Blizzard's settings (Blizzard_Settings_Shared), simplified.
    W.settings = {}       -- [variable] = setting registered by the addon
    W.openedCategory = nil
    if not opts.noSettingsApi then
        local nextID = 100
        env.Settings = { VarType = { String = "string", Boolean = "boolean", Number = "number" } }
        -- A category comes with its layout: the rows of the panel, in order.
        function env.Settings.RegisterVerticalLayoutCategory(name)
            nextID = nextID + 1
            local id = nextID
            local layout = { initializers = {} }
            function layout:AddInitializer(initializer) table.insert(self.initializers, initializer) end
            W.layout = layout
            return { name = name, GetID = function() return id end, layout = layout }, layout
        end
        function env.Settings.RegisterAddOnSetting(category, variable, key, tbl, varType, name, default)
            assert(type(default) == varType, "setting type " .. tostring(varType) .. " for " .. variable)
            if tbl[key] == nil then tbl[key] = default end
            local setting = { category = category, variable = variable, key = key, tbl = tbl, name = name, default = default }
            function setting:SetValueChangedCallback(fn) self.callback = fn end
            -- What Blizzard does when the player picks a color: write, then call back.
            function setting:SetValue(value)
                self.tbl[self.key] = value
                if self.callback then self.callback(self, value) end
            end
            W.settings[variable] = setting
            return setting
        end
        function env.Settings.CreateColorSwatch(category, setting, tooltip)
            setting.swatch = { tooltip = tooltip }
            category.layout:AddInitializer({ setting = setting })
        end
        -- Other controls: setting.control = { kind, tooltip, options }.
        local function addControl(kind, varType)
            return function(category, setting, options, tooltip)
                if kind == "checkbox" then options, tooltip = nil, options end
                assert(type(setting.default) == varType, kind .. " for a " .. type(setting.default) .. " setting")
                setting.control = { kind = kind, tooltip = tooltip, options = options }
                category.layout:AddInitializer({ setting = setting })
            end
        end
        env.Settings.CreateCheckbox = addControl("checkbox", "boolean")
        env.Settings.CreateSlider = addControl("slider", "number")
        env.Settings.CreateDropdown = function(category, setting, options, tooltip)
            assert(type(options) == "function", "dropdown options: a function")
            setting.control = { kind = "dropdown", tooltip = tooltip, options = options }
            category.layout:AddInitializer({ setting = setting })
        end
        function env.Settings.CreateSliderOptions(minValue, maxValue, rate)
            local options = { minValue = minValue, maxValue = maxValue, steps = (maxValue - minValue) / rate }
            function options:SetLabelFormatter(labelType, formatter)
                self.labelType, self.formatter = labelType, formatter
            end
            return options
        end
        function env.Settings.CreateControlTextContainer()
            local container = { data = {} }
            function container:Add(value, label) table.insert(self.data, { value = value, label = label }) end
            function container:GetData() return self.data end
            return container
        end
        env.MinimalSliderWithSteppersMixin = { Label = { Right = 2 } }
        function env.Settings.RegisterAddOnCategory(category) W.registeredCategory = category end
        function env.Settings.OpenToCategory(id) W.openedCategory = id end
        if not opts.noSectionHeaders then
            function env.CreateSettingsListSectionHeaderInitializer(name, tooltip)
                return { data = { name = name, tooltip = tooltip } }
            end
        end
    end
    -- Rows of the settings panel, as shown when it opens: "# header" or the
    -- setting's name. A header's text comes from customNameUpdateFunc if set
    -- (SettingsListSectionHeaderMixin:Init).
    function W.panelRows()
        local rows = {}
        for _, init in ipairs(W.layout and W.layout.initializers or {}) do
            if init.setting then
                rows[#rows + 1] = init.setting.name
            else
                local name = init.customNameUpdateFunc and init.customNameUpdateFunc() or init.data.name
                rows[#rows + 1] = "# " .. name
            end
        end
        return rows
    end
    -- Tooltip of a header of the settings panel.
    function W.panelHeaderTooltip(index)
        local init = W.layout.initializers[index]
        return init and init.data and init.data.tooltip
    end
    env.DailyXPBarSettings = deepcopy(opts.savedSettings)

    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    if not opts.noCreateColor then
        env.CreateColor = function(r, g, b, a)
            return { GetRGBA = function() return r, g, b, a end }
        end
    end
    env.GameFontHighlightSmall = { name = "GameFontHighlightSmall" }
    env.SlashCmdList = {}
    env.DailyXPBarDB = deepcopy(opts.savedDB)

    env.CreateFrame("Frame", "UIParent")

    -- Blizzard's bar containers (Blizzard_StatusTrackingBar, Forever version):
    -- each container has its own bar of each type, a frame and dividers;
    -- shownBarIndex tells which bar is shown.
    local BarsEnum = { None = -1, Reputation = 1, Honor = 2, Experience = 4 }
    if not opts.noBarInfo then
        env.StatusTrackingBarInfo = { BarsEnum = BarsEnum }
    end
    W.BarsEnum = BarsEnum
    local function newContainer(name, shownBarIndex)
        local c = env.CreateFrame("Frame", name, env.UIParent)
        c.level = 2
        c.height = 17
        c.left, c.bottom = 364, (name == "MainStatusTrackingBarContainer") and 0 or 17
        c.shownBarIndex = shownBarIndex
        c.BarFrameTexture = c:CreateTexture()
        c.bars = {}
        for _, index in ipairs({ BarsEnum.Reputation, BarsEnum.Honor, BarsEnum.Experience }) do
            local b = env.CreateFrame("Frame", nil, c)
            b.width, b.height, b.strata = 1189, 14, "LOW"
            c.bars[index] = b
        end
        c.divider = env.CreateFrame("Frame", nil, c)
        -- Seen in game: at launch, the alpha of the container's elements reads 0
        -- during Blizzard's fade-in.
        if opts.contentAlphaAtLogin then
            for _, element in ipairs(c.regions) do element.alpha = opts.contentAlphaAtLogin end
            for _, element in ipairs(c.children) do element.alpha = opts.contentAlphaAtLogin end
        end
        function c:ApplyPendingBarToShow()
            self.shownBarIndex = self.pendingBarToShowIndex
            self.pendingBarToShowIndex = nil
        end
        c.setAlphaCalls = nil
        return c
    end
    if not opts.noContainer then
        newContainer("MainStatusTrackingBarContainer", opts.mainShows or BarsEnum.Experience)
        newContainer("SecondaryStatusTrackingBarContainer", opts.secondaryShows or BarsEnum.None)
    end
    -- Simulates Blizzard assigning bars to the two containers.
    function W.showBars(mainIndex, secondaryIndex)
        for c, index in pairs({ [env.MainStatusTrackingBarContainer] = mainIndex,
                                [env.SecondaryStatusTrackingBarContainer] = secondaryIndex }) do
            c.pendingBarToShowIndex = index
            c:ApplyPendingBarToShow()
        end
        W.advance(0.1)
    end
    -- Alpha of a container's content (frame, bars, divider).
    function W.contentAlphas(c)
        return { frame = c.BarFrameTexture.alpha, rep = c.bars[BarsEnum.Reputation].alpha,
                 xp = c.bars[BarsEnum.Experience].alpha, divider = c.divider.alpha }
    end
    local edit = env.CreateFrame("Frame", "EditModeManagerFrame", env.UIParent)
    edit.shown = false

    -- Driving the world ------------------------------------------------------
    function W.fire(event, ...)
        for _, frame in ipairs(W.eventFrames[event] or {}) do
            frame.scripts.OnEvent(frame, event, ...)
        end
    end
    function W.login()
        W.fire("ADDON_LOADED", "DailyXPBar")
        W.fire("PLAYER_LOGIN")
        W.fire("PLAYER_ENTERING_WORLD", true, false)
        W.advance(5)
    end
    -- AFK on or off, as the game tells it (PLAYER_FLAGS_CHANGED).
    function W.setAFK(afk)
        W.state.afk = afk
        W.fire("PLAYER_FLAGS_CHANGED", "player")
    end
    -- Logout or /reload: the saved data, as written by the game. PLAYER_LOGOUT
    -- comes once the character has left the world: the game no longer gives its XP,
    -- nor says it is resting.
    function W.logout()
        W.outOfWorld = true
        W.fire("PLAYER_LOGOUT")
        W.outOfWorld = nil
        return deepcopy(env.DailyXPBarDB)
    end
    function W.slash(msg) env.SlashCmdList.DAILYXPBAR(msg) end
    function W.db() return env.DailyXPBarDB end
    function W.bar() return env.DailyXPBarFrame end
    -- Current colors: { before, today, rested, background }, each { r, g, b, a }.
    function W.colors()
        local bar = env.DailyXPBarFrame
        return { rested = bar.children[1].color, today = bar.children[2].color,
                 before = bar.children[3].color, background = bar.regions[1].color,
                 text = bar.children[4].fontStrings[1].textColor }
    end
    function W.fills() -- rested, today, before today
        local c = env.DailyXPBarFrame.children
        return c[1].value, c[2].value, c[3].value
    end
    function W.text() return env.DailyXPBarFrame.children[4].fontStrings[1].text end
    -- Ticks: textures of the text frame (the font string excluded).
    function W.ticks()
        local out = {}
        for _, region in ipairs(env.DailyXPBarFrame.children[4].regions) do
            if region.SetColorTexture and region.shown then out[#out + 1] = region end
        end
        return out
    end
    -- Decoration: relief (shine, shade), border lines, spark.
    function W.decor()
        local out = { borders = {} }
        for _, region in ipairs(env.DailyXPBarFrame.children[5].regions) do
            if region.blend then out.spark = region
            elseif region.layer == "ARTWORK" then out.borders[#out.borders + 1] = region
            elseif region.gradient and region.gradient.top[4] > 0 then out.shine = region
            elseif region.gradient then out.shade = region end
        end
        return out
    end
    -- Simulates the bar changing size (anchoring, Edit Mode).
    function W.resize(width, height)
        local bar = env.DailyXPBarFrame
        bar:SetSize(width, height or bar.height or 14)
        bar.scripts.OnSizeChanged(bar, bar.width, bar.height)
    end
    function W.container() return env.MainStatusTrackingBarContainer end
    function W.secondary() return env.SecondaryStatusTrackingBarContainer end
    function W.hover()
        local bar = env.DailyXPBarFrame
        bar.scripts.OnEnter(bar)
        return env.GameTooltip.lines
    end
    function W.lastPrints(n)
        local out = {}
        for i = math.max(1, #W.printed - n + 1), #W.printed do out[#out + 1] = W.printed[i] end
        return out
    end

    for _, path in ipairs(M.tocFiles(M.ADDON_DIR)) do
        M.loadAddonFile(path, env, W.ns)
    end
    return W
end

return M
