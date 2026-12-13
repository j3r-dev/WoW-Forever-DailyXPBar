-- Play time of each level: a chat message when a level is reached, with the time
-- played since the previous one.
--
-- The time is the one of the play clock (Pace.lua): AFK and offline time excluded.
-- Only for a level timed from start to finish: DailyXPBar must have seen the
-- previous level-up too, and no XP may have been gained without it since.
local _, ns = ...
local L = ns.L

local level -- last level seen this session; nil until the first update

-- True if the level completed was timed from its start (saved data).
local function wasTimed(start, completed)
    return type(start) == "table" and start.level == completed and type(start.at) == "number"
end

-- Called by every update, after the play clock has moved forward and before the
-- saved data (last known level and XP) is updated.
function ns.trackLevel(s)
    local db = ns.db
    if level == nil then
        if not s.valid then return end
        level = s.level
        -- XP or a level gained while DailyXPBar wasn't running (game crash, addon
        -- disabled): part of the level wasn't timed.
        if s.level ~= db.lastLevel or s.xp ~= db.lastXP then db.levelStart = nil end
        return
    end
    if s.level == nil or s.level <= level then return end
    local now = math.floor(db.playTime + 0.5)
    if wasTimed(db.levelStart, level) and s.level == level + 1 and not ns.state.disabledForSession then
        ns.print(L.LEVEL_REACHED:format(s.level, ns.fmtDuration(now - db.levelStart.at)))
    end
    db.levelStart = { level = s.level, at = now }
    level = s.level
end
