-- Update loop (with the play clock of the pace), max level, /dxp commands and events.
local ADDON_NAME, ns = ...
local L = ns.L

local UPDATE_DELAY = 0.3 -- groups events that come close together (level up)
local FADE_DELAY   = 1.5 -- Blizzard's fades are over (see BlizzardBars.lua)

local bar = ns.bar
local events = CreateFrame("Frame") -- game events, registered at the end of this file
local dayTimer                      -- timer set to the end of the day
local lastLevel                     -- level seen by the previous update

---------------------------------------------------------------------------
-- Max level: DailyXPBar goes to sleep
---------------------------------------------------------------------------

-- At the max level, DailyXPBar gives Blizzard's bars back and stops until the end
-- of the session: no more events, timers or changes to Blizzard's bars. A
-- character logging in at the max level is never touched. announce: the level
-- was just reached, tell the player.
local function sleep(announce)
    ns.state.asleep = true
    events:UnregisterAllEvents()
    if dayTimer then
        dayTimer:Cancel()
        dayTimer = nil
    end
    bar:Hide()
    if ns.hasHiddenContent() then
        ns.layout(false)
        -- Blizzard rearranges its bars when the XP bar goes away: once more after
        -- its fades.
        C_Timer.After(FADE_DELAY, function() ns.layout(false) end)
    end
    if announce then ns.print(L.INACTIVE) end
end

---------------------------------------------------------------------------
-- Update loop
---------------------------------------------------------------------------

-- Reads the character, updates today's data, places the bar and redraws it.
-- checkConsistency: when entering the world (see ns.syncData).
function ns.update(checkConsistency)
    local state = ns.state
    if state.asleep or not ns.db then return end
    local s = ns.readState()
    if ns.isAtMaxLevel(s) then
        local justReached = lastLevel ~= nil and s.level ~= nil and s.level > lastLevel
        if justReached then
            ns.tickPlayTime(false)
            ns.trackLevel(s)
        end
        sleep(justReached)
        return
    end
    lastLevel = s.level or lastLevel
    ns.tickPlayTime(ns.isPlaying(s)) -- before syncData, which records the gains
    ns.trackLevel(s)
    ns.syncData(s, checkConsistency)
    local showOurs = not ns.isXPBlocked(s) and not state.inEditMode and not state.disabledForSession
    ns.layout(showOurs)
    bar:SetShown(showOurs)
    if showOurs then
        ns.render(s)
        if bar.hovered then ns.showTooltip(bar) end
    end
end

local updatePending = false
local function requestUpdate()
    if updatePending then return end
    updatePending = true
    C_Timer.After(UPDATE_DELAY, function()
        updatePending = false
        ns.update(false)
    end)
end

-- Timer set to the end of the day (daily reset), to start a new day without
-- waiting for an XP gain.
local function scheduleDayEnd()
    if ns.state.asleep then return end
    if dayTimer then dayTimer:Cancel() end
    local boundary = (ns.db and ns.db.dayEnd) or ns.nextDayBoundary()
    local delay = boundary - time()
    -- End already passed but no new day possible (XP unreadable): try again in a
    -- minute rather than in a loop.
    delay = (delay < 1) and 60 or (delay + 1)
    dayTimer = C_Timer.NewTimer(delay, function()
        dayTimer = nil
        ns.update(false)
        scheduleDayEnd()
    end)
end

---------------------------------------------------------------------------
-- /dxp commands
---------------------------------------------------------------------------

local function printSummary()
    local s = ns.readState()
    if s.valid and ns.isXPBlocked(s) then
        ns.print(L.SUMMARY_NOT_TRACKED)
    else
        ns.print(ns.buildBarText(s))
        if s.valid and ns.hasSnapshot() then
            print(L.SUMMARY_GAINED:format(ns.fmtInt(ns.db.gainedXP or 0), ns.db.startLevel))
            print(L.SUMMARY_NEW_DAY:format(ns.describeDayEnd()))
        end
    end
    print(L.SUMMARY_COMMANDS)
end

local function resetDay()
    local s = ns.readState()
    if not s.valid then
        ns.print(L.RESET_UNREADABLE)
        return
    end
    ns.startNewDay(s)
    ns.update(false)
    ns.print(L.RESET_DONE)
end

SLASH_DAILYXPBAR1 = "/dxp"
SlashCmdList.DAILYXPBAR = function(msg)
    local command = (msg or ""):match("^%s*(.-)%s*$"):lower()
    if command == "diag" then
        ns.printDiagnostics()
    elseif command == "config" or command == "options" then
        ns.openOptions() -- the colors are shared by all the characters
    elseif ns.state.asleep then
        ns.print(L.INACTIVE)
    elseif command == "reset" then
        resetDay()
    elseif command == "off" or command == "on" then
        ns.state.disabledForSession = (command == "off")
        ns.update(false)
        ns.print(ns.state.disabledForSession and L.DISABLED or L.ENABLED)
    else
        printSummary()
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
-- Registered carefully: an event unknown to the client would raise an error.
for _, event in ipairs({
    "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION",
    "PLAYER_UPDATE_RESTING", "DISABLE_XP_GAIN", "ENABLE_XP_GAIN",
    -- Tracking a reputation: Blizzard rearranges its bars. Safety net on top of
    -- the hook on ApplyPendingBarToShow.
    "UPDATE_FACTION",
    -- AFK on or off: the play clock of the pace stops or starts again.
    "PLAYER_FLAGS_CHANGED",
}) do
    pcall(events.RegisterEvent, events, event)
end

local startupChecked = false

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            DailyXPBarDB = DailyXPBarDB or {}
            ns.db = DailyXPBarDB
            DailyXPBarSettings = DailyXPBarSettings or {}
            ns.settings = DailyXPBarSettings
            ns.setupOptions()
        end
    elseif event == "PLAYER_LOGIN" then
        ns.setupContainers()
        ns.setupEditModeHooks()
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.update(true)
        if ns.state.asleep then return end
        scheduleDayEnd()
        -- Second pass: some values aren't ready yet when entering the world.
        C_Timer.After(2, function() ns.update(false) end)
        if not startupChecked then
            startupChecked = true
            C_Timer.After(3, function()
                if not ns.state.asleep and ns.hasProblem() then ns.print(L.STARTUP_PROBLEM) end
            end)
        end
    elseif event == "PLAYER_LOGOUT" then
        ns.stopPlayTime()
    elseif event ~= "PLAYER_FLAGS_CHANGED" or arg1 == "player" then
        -- PLAYER_FLAGS_CHANGED: the flags of other units (group) don't matter.
        requestUpdate()
    end
end)
