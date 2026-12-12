-- Rested XP: time left until it is full, while resting (inn or capital city).
--
-- 5% of the level per 8 hours of rest, up to 150% of the level. The "Well Rested"
-- perk of the account's Legacy tree increases both by 4% per rank (5 ranks).
local _, ns = ...
local L = ns.L

local BASE_RATE  = 0.05 / 8 -- share of the level per hour of rest
local BASE_CAP   = 1.5      -- maximum, in share of the level
local RANK_BONUS = 0.04     -- increase of both per rank of the perk

local LEGACY_TREE = 1188   -- Adventure (Constants.LegacyConsts.LEGACY_TREE_ADVENTURE_ID)
local PERK_NODE   = 110301 -- Well Rested (spell 1225478)

-- Rank of the perk: 0 without it, or if the account has no Legacy tree yet.
-- Returns (rank, nil) on success, (nil, reason) otherwise.
local function readPerkRank()
    local traits = C_Traits or {}
    local configID, configErr = ns.safeCall(traits.GetConfigIDByTreeID, LEGACY_TREE)
    if configErr then return nil, configErr end
    if configID == nil then return 0, nil end
    local node, nodeErr = ns.safeCall(traits.GetNodeInfo, configID, PERK_NODE)
    if nodeErr then return nil, nodeErr end
    if type(node) ~= "table" or node.ID ~= PERK_NODE then return nil, L.NOT_FOUND end
    if ns.isSecret(node.currentRank) then return nil, L.ERR_SECRET end
    if type(node.currentRank) ~= "number" then return nil, L.ERR_NOT_NUMBER end
    return node.currentRank, nil
end

-- Speed of the rest (share of the level per hour), maximum (share of the level),
-- rank of the perk. Rank unreadable: values without the perk, nil and the reason.
function ns.getRestRules()
    local rank, err = readPerkRank()
    local bonus = 1 + RANK_BONUS * (rank or 0)
    return BASE_RATE * bonus, BASE_CAP * bonus, rank, err
end

-- Seconds until the rested XP is full in a rest area; 0 if it is full, nil if
-- unknown: unreadable, or above the expected maximum. A tolerance of 1 XP covers
-- the way the game rounds the maximum.
function ns.timeToFullRest(s)
    if not s.valid or s.rested == nil then return nil end
    local rate, cap = ns.getRestRules()
    local maxRested = math.floor(cap * s.max + 0.5)
    if s.rested > maxRested + 1 then return nil end
    if s.rested >= maxRested - 1 then return 0 end
    return (maxRested - s.rested) / s.max / rate * 3600
end
