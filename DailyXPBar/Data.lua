-- The day and its saved data (DailyXPBarDB): where the day started and the XP
-- gained since.
local _, ns = ...
local L = ns.L

-- The day ends at the next daily server reset, as given by the game
-- (C_DateAndTime.GetSecondsUntilDailyReset); if the game doesn't provide it, at
-- midnight (computer time). Returns the end time (seconds since 1970) and
-- where it comes from: "reset" or "midnight".
function ns.nextDayBoundary()
    local now = time()
    local secs = ns.readNumber(C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset)
    local boundary, kind
    if secs and secs >= 0 then
        -- The reset falls on a whole minute; rounding absorbs the one-second
        -- drift possible between two calls.
        boundary, kind = math.floor((now + secs + 30) / 60) * 60, "reset"
    else
        local t = date("*t", now)
        boundary, kind = now + (24 - t.hour) * 3600 - t.min * 60 - t.sec, "midnight"
    end
    -- Called exactly at the reset: the day that starts lasts until the next one.
    if boundary <= now then boundary = boundary + 86400 end
    return boundary, kind
end

-- "05:00 (in 9 h 12 min)"
function ns.describeDayEnd()
    local db = ns.db
    local boundary = (db and db.dayEnd) or ns.nextDayBoundary()
    local remaining = math.max(boundary - time(), 0)
    return L.DAY_END_IN:format(date("%H:%M", boundary),
        math.floor(remaining / 3600), math.floor(remaining % 3600 / 60))
end

function ns.hasSnapshot()
    local db = ns.db
    return db ~= nil and db.dayEnd ~= nil and db.startLevel ~= nil and db.startXP ~= nil
        and db.lastLevel ~= nil and db.lastXP ~= nil and db.lastMaxXP ~= nil
end

function ns.startNewDay(s)
    local db = ns.db
    db.dayEnd = ns.nextDayBoundary()
    db.startLevel, db.startXP = s.level, s.xp
    db.gainedXP = 0
    db.lastLevel, db.lastXP, db.lastMaxXP = s.level, s.xp, s.max
end

-- Adds the XP gained since the last known state to today's total, and to the
-- pace if forPace.
local function accumulate(s, forPace)
    local db = ns.db
    local gain
    if s.level == db.lastLevel then
        gain = s.xp - db.lastXP
        -- XP going down at the same level: transient state while levelling up
        -- (new XP, old level). Keep the previous state and wait.
        if gain < 0 then return end
    elseif s.level > db.lastLevel then
        -- Approximate if several levels are gained at once.
        gain = math.max(db.lastMaxXP - db.lastXP, 0) + s.xp
    else
        return -- level going down: inconsistent, ignored
    end
    db.gainedXP = (db.gainedXP or 0) + gain
    if forPace and gain > 0 then ns.recordGain(gain) end
    db.lastLevel, db.lastXP, db.lastMaxXP = s.level, s.xp, s.max
end

-- The first update of the session finds the XP gained while DailyXPBar wasn't
-- running (game crash before the saved variables were written, addon disabled):
-- it counts today, but not in the pace, whose play clock didn't run.
local sessionSynced = false

-- Updates today's data. checkConsistency (when entering the world): start over
-- if the saved data no longer matches the character.
function ns.syncData(s, checkConsistency)
    local db = ns.db
    if not s.valid or not db then return end
    if not ns.hasSnapshot() or time() >= db.dayEnd then
        ns.startNewDay(s)
    elseif checkConsistency and (s.level < db.startLevel
            or (s.level == db.startLevel and s.xp < db.startXP)) then
        ns.startNewDay(s)
    else
        accumulate(s, sessionSynced)
    end
    sessionSynced = true
end
