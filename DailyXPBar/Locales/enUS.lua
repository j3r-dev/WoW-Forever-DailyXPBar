-- English strings, used by default. A translation (see frFR.lua) replaces the
-- strings it defines; any string it leaves out stays in English.
local _, ns = ...

ns.L = {
    -- Number formatting: 12,345 and 47.3%
    DECIMAL_SEP   = ".",
    THOUSANDS_SEP = ",",
    PERCENT       = "%s%%",

    -- Chat messages
    PREFIX = "|cff1acc4dDailyXPBar|r: ",

    -- Reasons a game API value could not be read
    ERR_NO_FUNCTION = "function missing",
    ERR_CALL_FAILED = "call failed",
    ERR_SECRET      = "secret value",
    ERR_NOT_NUMBER  = "not a number",

    -- End of the day: "05:00 (in 9 h 12 min)"
    DAY_END_IN = "%s (in %d h %02d min)",

    -- Durations: "1 h 32 min", "42 min"
    DURATION_HOURS = "%d h %02d min",
    DURATION_MIN   = "%d min",

    -- Text on the bar: "Lvl 23 — 49.3% (+12.0% today) · rested 25.0%"
    BAR_LEVEL        = "Lvl %s — %s",
    BAR_LEVELS_TODAY = " (+%d lvl today)",
    BAR_PCT_TODAY    = " (+%s today)",
    BAR_RESTED       = " · rested %s",

    -- Tooltip: a label on the left, its value on the right ("Gained today   14,210 XP")
    TT_UNREADABLE        = "XP unreadable: type /dxp diag for details.",
    TT_XP_AMOUNT         = "%s XP",
    TT_LEVEL             = "Level %d",
    TT_XP                = "XP",
    TT_REMAINING         = "Left to level %d",
    TT_GAINED            = "Gained today",
    TT_DAY_START         = "Start of day",
    TT_DAY_START_LEVEL   = "level %d",
    TT_PACE              = "Pace (last %d min)",
    TT_PACE_VALUE        = "%s XP/h",
    TT_PACE_NONE         = "no XP",
    TT_LEVEL_IN          = "Level %d in",
    TT_LEVEL_IN_VALUE    = "about %s",
    TT_RESTED            = "Rested XP",
    TT_RESTED_VALUE      = "%s XP (%s)",
    TT_RESTED_UNREADABLE = "unreadable",
    TT_RESTED_NONE       = "none",
    TT_RESTING           = "You are resting.",
    TT_RIGHT_CLICK       = "Right-click: settings",

    -- Settings (Options > AddOns > DailyXPBar)
    OPTIONS_NEW_DAY          = "New day at %s",
    OPTIONS_NEW_DAY_TOOLTIP  = "Today's XP is counted from the daily server reset, at the time given by the game, or from midnight if the game doesn't give it.",
    OPTIONS_COLORS           = "Colors",
    COLOR_BEFORE             = "XP before today",
    COLOR_BEFORE_TOOLTIP     = "XP already earned in the level when the day started.",
    COLOR_TODAY              = "XP gained today",
    COLOR_TODAY_TOOLTIP      = "XP gained since the daily reset.",
    COLOR_RESTED             = "Rested XP",
    COLOR_RESTED_TOOLTIP     = "Available rested XP, shown after the current XP (translucent).",
    COLOR_BACKGROUND         = "Background (still to earn)",
    COLOR_BACKGROUND_TOOLTIP = "Part of the bar still to fill (semi-transparent).",
    OPTIONS_UNAVAILABLE      = "settings menu unavailable: type /dxp diag for details.",
    OPTIONS_BLOCKED          = "can't open the settings menu right now (in combat?).",
    OPTIONS_NO_API           = "Settings API missing",
    OPTIONS_REGISTER_FAILED  = "registration failed: %s",
    OPTIONS_NOT_REGISTERED   = "not registered",

    -- /dxp commands
    SUMMARY_NOT_TRACKED = "XP not tracked (XP gain disabled).",
    INACTIVE            = "inactive on this character: max level reached.",
    SUMMARY_GAINED      = "  Gained today: %s XP (start of day: level %d)",
    SUMMARY_NEW_DAY     = "  New day at %s",
    SUMMARY_COMMANDS    = "  Commands: /dxp config, /dxp reset, /dxp diag, /dxp off, /dxp on",
    RESET_UNREADABLE    = "can't reset, XP unreadable: type /dxp diag for details.",
    RESET_DONE          = "today's starting point set to the current state.",
    DISABLED            = "disabled until /dxp on or the next /reload (original Blizzard bars).",
    ENABLED             = "re-enabled.",
    STARTUP_PROBLEM     = "compatibility problem detected, type /dxp diag for details.",

    -- /dxp diag
    DIAG_HEADER         = "diagnostics (version %s)",
    DIAG_LINE           = "  %s: %s (%s)",
    OK                  = "OK",
    PROBLEM             = "PROBLEM",
    YES                 = "yes",
    NO                  = "no",
    NONE                = "none",
    FOUND               = "found",
    NOT_FOUND           = "not found",
    DIAG_RESTED         = "Rested XP (GetXPExhaustion)",
    DIAG_LEVEL          = "Level (UnitLevel)",
    DIAG_MAX_LEVEL      = "Max level (%s)",
    DIAG_XP_DISABLED    = "XP disabled (IsXPUserDisabled)",
    DIAG_AFK            = "AFK (UnitIsAFK)",
    DIAG_BLIZZARD_BAR   = "Blizzard bar (%s)",
    DIAG_OPTIONS        = "Settings menu (Settings)",
    DIAG_DAY            = "Day start (GetSecondsUntilDailyReset)",
    DIAG_DAY_RESET      = "daily reset, next at %s",
    DIAG_DAY_MIDNIGHT   = "function missing: using midnight, next at %s",
    DIAG_XP_LOCATION    = "XP location (StatusTrackingBarInfo)",
    DIAG_INFO_MISSING   = "information missing",
    DIAG_XP_NOT_SHOWN   = "not shown by Blizzard",
    DIAG_SHOWN_BAR      = "  Shown bar (%s)",
    DIAG_CONTENT        = "  Content (%s)",
    DIAG_CONTENT_DETAIL = "%d elements, %d invisible, %d hidden by DailyXPBar",
    DIAG_PLACEMENT      = "%s, hidden content: %s",
    DIAG_HIDDEN_NONE    = "none",
    DIAG_DISABLED       = "disabled (/dxp on to re-enable), %s",
    DIAG_INACTIVE       = "inactive (max level reached)",
    FALLBACK_POSITION   = "fallback position (bottom of the screen)",
    PLACED_ON           = "on the %s",
    PLACED_ABOVE        = "above the %s",
    CONTAINER           = "%s container",
    MAIN                = "main",
    SECONDARY           = "secondary",
    SHOWN               = "shown",
    HIDDEN              = "hidden",
    VISIBLE             = "visible",
    INVISIBLE           = "invisible",
    ALPHA               = "alpha %s",
    ALPHA_EFFECTIVE     = "alpha %s (effective %s)",
    UNKNOWN_POSITION    = "unknown position",
    UNKNOWN_SIZE        = "unknown size",
    STRATA              = "strata %s",

    -- Blizzard status bars (StatusTrackingBarInfo.BarsEnum)
    BAR_None       = "nothing",
    BAR_Experience = "XP",
    BAR_Reputation = "reputation",
    BAR_Honor      = "honor",
    BAR_Artifact   = "artifact",
    BAR_Azerite    = "azerite",
    BAR_HouseFavor = "house favor",
}
