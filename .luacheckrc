-- Luacheck configuration (static analysis of the Lua code, run by the CI).
-- https://luacheck.readthedocs.io/en/stable/config.html
std = "lua51" -- the Lua version of WoW
codes = true  -- warning codes in the output (W211...), for the CI annotations
max_line_length = 120

-- The addon: the game's API, read-only, plus the globals WoW requires it to create.
files["DailyXPBar/"] = {
    globals = {
        "DailyXPBarDB", "DailyXPBarSettings", -- saved variables (DailyXPBar.toc)
        "SLASH_DAILYXPBAR1", "SlashCmdList",  -- the /dxp command
    },
    read_globals = {
        -- Game functions
        "CreateFrame", "date", "time", "GetTime", "GetLocale", "hooksecurefunc", "issecretvalue",
        "UnitXP", "UnitXPMax", "UnitLevel", "UnitIsAFK", "GetXPExhaustion", "IsResting",
        "IsXPUserDisabled", "IsPlayerAtEffectiveMaxLevel", "GetMaxLevelForPlayerExpansion",
        "GetAddOnMetadata", "C_AddOns", "C_DateAndTime", "C_Timer", "C_Traits",
        -- Interface
        "UIParent", "GameTooltip", "GameFontHighlightSmall", "STANDARD_TEXT_FONT", "PixelUtil",
        "EventRegistry", "EditModeManagerFrame", "StatusTrackingBarInfo",
        "Settings", "CreateSettingsListSectionHeaderInitializer",
    },
}
-- Displayed strings: long lines.
files["DailyXPBar/Locales/"] = { max_line_length = false }

-- Tests: run by tests/run.py, which sets the two paths; long expected strings.
files["tests/"] = {
    read_globals = { "TEST_DIR", "ADDON_DIR" },
    max_line_length = false,
}
