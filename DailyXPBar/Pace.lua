-- XP pace: the XP gained over the last 30 minutes of play, AFK time excluded.
--
-- DailyXPBar keeps its own play clock per character (DailyXPBarDB.playTime): it
-- only runs while the character is online, not AFK, and can gain XP. Each gain is
-- recorded with the clock time it happened at (DailyXPBarDB.recentGains); gains
-- older than the window are dropped. Offline time is like AFK time: the window
-- carries on across /reload and logouts.
local _, ns = ...

local WINDOW       = 30 * 60 -- seconds of play the pace is measured over
local MIN_MEASURED = 5 * 60  -- below this, too little play time to tell

local lastTick        -- ns.now() at the last tick; nil until the first update
local running = false -- whether the time since lastTick counts as play

-- Play clock of the character, live.
local function playTime()
    local saved = ns.db.playTime
    local t = type(saved) == "number" and saved or 0
    if running and lastTick then t = t + math.max(ns.now() - lastTick, 0) end
    return t
end

-- True if the time from now on counts as play: not AFK, and XP can be gained.
function ns.isPlaying(s)
    return not ns.readBool(UnitIsAFK, "player") and not ns.isXPBlocked(s)
end

-- Adds the time since the last tick to the play clock, then sets whether the time
-- from now on counts. Called by every update, which starts the clock.
function ns.tickPlayTime(counting)
    ns.db.playTime = playTime()
    lastTick = ns.now()
    running = counting and true or false
end

-- Logout or /reload: the play clock up to now, before the saved variables are
-- written. Saved rounded to the second, like the gains: at most half a second
-- off per session.
function ns.stopPlayTime()
    if not (lastTick and ns.db) then return end
    ns.tickPlayTime(false)
    ns.db.playTime = math.floor(ns.db.playTime + 0.5)
end

-- True if the gain (saved data) is a valid one, within the window ending at now.
local function inWindow(gain, now)
    return type(gain) == "table" and type(gain.at) == "number" and type(gain.xp) == "number"
        and gain.at > now - WINDOW
end

-- Records an XP gain at the current time of the play clock, rounded to the second.
function ns.recordGain(xp)
    local db = ns.db
    if type(db.recentGains) ~= "table" then db.recentGains = {} end
    local gains, now = db.recentGains, playTime()
    gains[#gains + 1] = { at = math.floor(now + 0.5), xp = xp }
    -- Gains are in clock order: the ones out of the window are at the start.
    while gains[1] ~= nil and not inWindow(gains[1], now) do
        table.remove(gains, 1)
    end
end

-- Pace over the last 30 minutes of play: XP per hour, and the seconds of play it
-- is measured over (up to 30 minutes). nil if less than 5 minutes were measured.
function ns.getPace()
    if not ns.db then return nil end
    local now = playTime()
    local measured = math.min(now, WINDOW)
    if measured < MIN_MEASURED then return nil end
    local xp = 0
    local gains = ns.db.recentGains
    for _, gain in ipairs(type(gains) == "table" and gains or {}) do
        if inWindow(gain, now) then xp = xp + gain.xp end
    end
    return xp * 3600 / measured, measured
end
