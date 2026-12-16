-- Quests to turn in: the XP of the quests of the log that are complete but not
-- turned in yet, for the tooltip.
local _, ns = ...
local L = ns.L

-- Number and total reward XP of the quests ready to be turned in, counting only
-- those that give XP. Returns (count, xp, nil), or (nil, nil, reason) if the
-- quest log can't be read. A header of the log has no quest ID: ReadyForTurnIn
-- fails on it, so it is left out.
function ns.readQuestsToTurnIn()
    local log = C_QuestLog or {}
    if type(GetQuestLogRewardXP) ~= "function" then return nil, nil, L.ERR_NO_FUNCTION end
    local entries, err = ns.readNumber(log.GetNumQuestLogEntries)
    if err then return nil, nil, err end
    local count, total = 0, 0
    for i = 1, entries do
        local info = ns.safeCall(log.GetInfo, i)
        if type(info) == "table" and ns.readBool(log.ReadyForTurnIn, info.questID) then
            local xp = ns.readNumber(GetQuestLogRewardXP, info.questID)
            if xp and xp > 0 then count, total = count + 1, total + xp end
        end
    end
    return count, total, nil
end
