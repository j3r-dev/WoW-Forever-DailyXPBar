-- Settings panel (Options > AddOns > DailyXPBar): when the next day starts, then
-- one color picker per zone.
local _, ns = ...
local L = ns.L

local optionsCategory -- category registered in Blizzard's settings
local optionsError    -- why registration failed, for /dxp diag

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
    addHeader(layout, L.OPTIONS_COLORS)
    for _, entry in ipairs(ns.COLOR_SETTINGS) do
        local setting = S.RegisterAddOnSetting(category, entry.variable, entry.key, ns.settings,
            stringType, entry.name, entry.default)
        -- Called on every change, including while the color picker's cursor is
        -- being dragged: the bar changes live.
        setting:SetValueChangedCallback(ns.applyColors)
        S.CreateColorSwatch(category, setting, entry.tooltip)
    end
    S.RegisterAddOnCategory(category)
    optionsCategory = category
end

function ns.setupOptions()
    -- A damaged value would break Blizzard's color picker: back to the default.
    for _, entry in ipairs(ns.COLOR_SETTINGS) do
        if not ns.parseHexColor(ns.settings[entry.key]) then ns.settings[entry.key] = entry.default end
    end
    ns.applyColors()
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
