-- DailyXPBar: an XP bar showing level progress, the XP gained today and rested XP.
--
-- Files (loaded in the order of DailyXPBar.toc), sharing the addon table `ns`:
--   Locales/*.lua     displayed strings (ns.L)
--   Core.lua          shared state, careful reads of the game API, number formatting
--   Data.lua          the day and its saved data
--   Pace.lua          XP pace over the last 30 minutes of play
--   LevelTime.lua     play time of each level, in the chat when a level is reached
--   Rest.lua          rested XP: time until full
--   Quests.lua        XP of the quests to turn in
--   Themes.lua        themes of the bar: look, and font and colors to start with
--   Bar.lua           DailyXPBar's own bar: fills, ticks, colors, text, tooltip
--   BlizzardBars.lua  placement over Blizzard's status bars, Edit Mode
--   Options.lua       settings panel (Options > AddOns > DailyXPBar)
--   Diagnostics.lua   /dxp diag
--   Main.lua          update loop, max level, /dxp commands, events
local ADDON_NAME, ns = ...
local L = ns.L

-- Saved variables, set when the addon is loaded (Main.lua):
--   ns.db       DailyXPBarDB, per character: where today started, XP gained today,
--               play clock and recent gains of the pace, start of the level
--   ns.settings DailyXPBarSettings, account-wide: colors
ns.state = {
    disabledForSession = false, -- /dxp off: original Blizzard bars until /dxp on or /reload
    asleep = false,             -- max level: inactive until the end of the session (Main.lua)
}

function ns.print(message)
    print(L.PREFIX .. message)
end

---------------------------------------------------------------------------
-- Careful reads of the game API ("secret values" restrictions)
---------------------------------------------------------------------------

local function isSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end
ns.isSecret = isSecret

-- Calls fn(...) without ever raising an error.
-- Returns (value, nil) on success, (nil, reason) otherwise.
local function safeCall(fn, ...)
    if type(fn) ~= "function" then return nil, L.ERR_NO_FUNCTION end
    local ok, value = pcall(fn, ...)
    if not ok then return nil, L.ERR_CALL_FAILED end
    if isSecret(value) then return nil, L.ERR_SECRET end
    return value, nil
end
ns.safeCall = safeCall

local function readNumber(fn, ...)
    local value, err = safeCall(fn, ...)
    if err then return nil, err end
    if type(value) ~= "number" then return nil, L.ERR_NOT_NUMBER end
    return value, nil
end
ns.readNumber = readNumber

local function readBool(fn, ...)
    local value, err = safeCall(fn, ...)
    if err then return nil, err end
    return value and true or false, nil
end
ns.readBool = readBool

-- GetXPExhaustion() returns nil when there is no rested XP.
function ns.readRested()
    local value, err = safeCall(GetXPExhaustion)
    if err then return nil, err end
    if value == nil then return 0, nil end
    if type(value) ~= "number" then return nil, L.ERR_NOT_NUMBER end
    return value, nil
end

-- Current state of the character. s.valid is false if a required value is unreadable.
function ns.readState()
    local s = {}
    s.xp, s.xpErr = readNumber(UnitXP, "player")
    s.max, s.maxErr = readNumber(UnitXPMax, "player")
    s.level, s.levelErr = readNumber(UnitLevel, "player")
    s.rested, s.restedErr = ns.readRested()
    s.valid = s.xp ~= nil and s.max ~= nil and s.level ~= nil and s.max > 0
    return s
end

-- True if the character is at the max level. Only relies on the game's level
-- functions: UnitXPMax can read 0 for a moment when entering the world.
function ns.isAtMaxLevel(s)
    local atMax = readBool(IsPlayerAtEffectiveMaxLevel)
    if atMax ~= nil then return atMax end
    local maxLevel = readNumber(GetMaxLevelForPlayerExpansion)
    return maxLevel ~= nil and s.level ~= nil and s.level >= maxLevel
end

-- True if the character doesn't gain XP right now: max level, XP disabled by the
-- player, or no XP to gain.
function ns.isXPBlocked(s)
    if s.max == 0 then return true end
    if readBool(IsXPUserDisabled) then return true end
    return ns.isAtMaxLevel(s)
end

-- Seconds since the UI started, for delays.
function ns.now()
    local t = safeCall(GetTime)
    return type(t) == "number" and t or 0
end

function ns.addonVersion()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = safeCall(getMetadata, ADDON_NAME, "Version")
    return type(version) == "string" and version or "?"
end

---------------------------------------------------------------------------
-- Number formatting (separators depend on the language)
---------------------------------------------------------------------------

-- 1234567 -> "1,234,567"
function ns.fmtInt(n)
    local str = tostring(math.floor(n))
    local sign, digits = str:match("^(-?)(%d+)$")
    if not digits then return str end
    local groups = {}
    local head = #digits % 3
    if head > 0 then groups[1] = digits:sub(1, head) end
    for i = head + 1, #digits, 3 do groups[#groups + 1] = digits:sub(i, i + 2) end
    return sign .. table.concat(groups, L.THOUSANDS_SEP)
end

-- 0.25 -> "0.3" (one decimal, rounded)
function ns.fmtDecimal(value)
    return (("%.1f"):format(value):gsub("%.", function() return L.DECIMAL_SEP end))
end

-- num/den as a percentage, truncated to one decimal: (473, 1000) -> "47.3%".
-- Truncated so that the bar never reads 100% before the level is reached.
function ns.fmtPercent(num, den)
    local tenths = math.floor(math.max(num, 0) * 1000 / den)
    local number = ("%d%s%d"):format(math.floor(tenths / 10), L.DECIMAL_SEP, tenths % 10)
    return L.PERCENT:format(number)
end

-- Rounded to the minute, at least 1 minute: 5520 -> "1 h 32 min", 2535 -> "42 min".
-- From a day on, rounded to the hour: 183600 -> "2 d 3 h".
function ns.fmtDuration(seconds)
    local minutes = math.max(math.floor(seconds / 60 + 0.5), 1)
    if minutes < 60 then return L.DURATION_MIN:format(minutes) end
    if minutes < 24 * 60 then return L.DURATION_HOURS:format(math.floor(minutes / 60), minutes % 60) end
    local hours = math.floor(seconds / 3600 + 0.5)
    return L.DURATION_DAYS:format(math.floor(hours / 24), hours % 24)
end

-- "?%" when the value is unknown.
function ns.unknownPercent()
    return L.PERCENT:format("?")
end
