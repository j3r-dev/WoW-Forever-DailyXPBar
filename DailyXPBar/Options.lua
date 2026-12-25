-- Settings panel (Options > AddOns > DailyXPBar): when the next day starts, the
-- settings of the bar, then one color picker per zone.
local _, ns = ...
local L = ns.L

local optionsCategory -- category registered in Blizzard's settings
local optionsError    -- why registration failed, for /dxp diag
local registered = {} -- [key] = setting registered in the panel

-- A theme was chosen: its font, text size, ticks, height and colors, or the
-- defaults for those it doesn't give. Set through the panel's settings, so that
-- their controls show the new values; each of them refreshes the bar.
local function applyThemePreset(_, theme)
    local preset = ns.THEMES[theme] and ns.THEMES[theme].preset or {}
    for _, key in ipairs(ns.THEME_PRESET_KEYS) do
        local value = preset[key]
        if value == nil then value = ns.settingDefault(key) end
        if registered[key] then
            registered[key]:SetValue(value)
        else
            ns.settings[key] = value
        end
    end
end

-- "New day at 05:00 (in 9 h 12 min)"
local function newDayText()
    return L.OPTIONS_NEW_DAY:format(ns.describeDayEnd())
end

-- Section header of the panel. nameFunc: the text is computed again each time
-- the panel shows it. Without the game's section headers, or if they fail, the
-- panel goes without them.
local function addHeader(layout, name, tooltip, nameFunc)
    pcall(function()
        local initializer = CreateSettingsListSectionHeaderInitializer(name, tooltip)
        initializer.customNameUpdateFunc = nameFunc
        layout:AddInitializer(initializer)
    end)
end

-- Value of a slider as a percentage: "50%".
local function formatPercent(value)
    return L.PERCENT:format(("%d"):format(math.floor(value + 0.5)))
end

-- One control per setting of the bar: a list, a slider or a checkbox. A control the
-- game can't create is left out; the others and the colors remain.
local function addBarControl(S, category, entry)
    local varType = type(entry.default)
    pcall(function()
        local setting = S.RegisterAddOnSetting(category, entry.variable, entry.key, ns.settings,
            (S.VarType and S.VarType[varType == "boolean" and "Boolean" or varType == "number" and "Number"
                or "String"]) or varType,
            entry.name, entry.default)
        registered[entry.key] = setting
        setting:SetValueChangedCallback(entry.key == "theme" and applyThemePreset or ns.refreshBar)
        if entry.values then
            S.CreateDropdown(category, setting, function()
                local container = S.CreateControlTextContainer()
                for _, value in ipairs(entry.values) do container:Add(value, entry.labels[value]) end
                return container:GetData()
            end, entry.tooltip)
        elseif entry.min then
            local options = S.CreateSliderOptions(entry.min, entry.max, entry.step or 1)
            pcall(options.SetLabelFormatter, options, MinimalSliderWithSteppersMixin.Label.Right,
                entry.percent and formatPercent or nil)
            S.CreateSlider(category, setting, options, entry.tooltip)
        else
            S.CreateCheckbox(category, setting, entry.tooltip)
        end
    end)
end

local function registerOptions()
    local S = Settings
    if type(S) ~= "table" or type(S.RegisterVerticalLayoutCategory) ~= "function"
            or type(S.RegisterAddOnSetting) ~= "function" or type(S.CreateColorSwatch) ~= "function"
            or type(S.RegisterAddOnCategory) ~= "function" then
        optionsError = L.OPTIONS_NO_API
        return
    end
    local stringType = (S.VarType and S.VarType.String) or "string"
    local category, layout = S.RegisterVerticalLayoutCategory("DailyXPBar")
    addHeader(layout, newDayText(), L.OPTIONS_NEW_DAY_TOOLTIP, newDayText)
    addHeader(layout, L.OPTIONS_BAR)
    for _, entry in ipairs(ns.BAR_SETTINGS) do
        if not entry.underColors then addBarControl(S, category, entry) end
    end
    addHeader(layout, L.OPTIONS_COLORS)
    for _, entry in ipairs(ns.COLOR_SETTINGS) do
        local setting = S.RegisterAddOnSetting(category, entry.variable, entry.key, ns.settings,
            stringType, entry.name, entry.default)
        registered[entry.key] = setting
        -- Called on every change, including while the color picker's cursor is
        -- being dragged: the bar changes live.
        setting:SetValueChangedCallback(ns.applyColors)
        S.CreateColorSwatch(category, setting, entry.tooltip)
    end
    for _, entry in ipairs(ns.BAR_SETTINGS) do
        if entry.underColors then addBarControl(S, category, entry) end
    end
    S.RegisterAddOnCategory(category)
    optionsCategory = category
end

function ns.setupOptions()
    -- A damaged value would break Blizzard's color picker: back to the default.
    for _, entry in ipairs(ns.COLOR_SETTINGS) do
        if not ns.parseHexColor(ns.settings[entry.key]) then ns.settings[entry.key] = entry.default end
    end
    for _, entry in ipairs(ns.BAR_SETTINGS) do
        if not ns.isValidBarSetting(entry, ns.settings[entry.key]) then ns.settings[entry.key] = entry.default end
    end
    ns.applyColors()
    ns.applyBarStyle()
    local ok, err = pcall(registerOptions)
    if not ok then
        optionsCategory, optionsError = nil, L.OPTIONS_REGISTER_FAILED:format(tostring(err))
    end
end

function ns.openOptions()
    local id = optionsCategory and ns.safeCall(optionsCategory.GetID, optionsCategory)
    if not (id and Settings and type(Settings.OpenToCategory) == "function") then
        ns.print(L.OPTIONS_UNAVAILABLE)
    elseif not pcall(Settings.OpenToCategory, id) then
        ns.print(L.OPTIONS_BLOCKED)
    end
end

-- For /dxp diag: true if the panel is registered, otherwise false and the reason.
function ns.getOptionsStatus()
    if optionsCategory then return true end
    return false, optionsError or L.OPTIONS_NOT_REGISTERED
end
