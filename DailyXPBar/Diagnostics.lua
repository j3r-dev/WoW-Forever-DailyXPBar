-- /dxp diag: checks every game API DailyXPBar relies on, and describes where
-- Blizzard's bars and DailyXPBar are.
local _, ns = ...
local L = ns.L

local function barName(index)
    if index == nil then return L.BAR_None end
    for key, value in pairs(ns.getBarsEnum() or {}) do
        if value == index then return L["BAR_" .. key] or key end
    end
    return tostring(index)
end

local function readFrameNumber(fn, frame)
    local value = ns.safeCall(fn, frame)
    return type(value) == "number" and value or nil
end

local function fmtAlpha(value)
    return value and ns.fmtDecimal(value) or "?"
end

local function capitalize(text)
    return text:sub(1, 1):upper() .. text:sub(2)
end

-- "reputation, shown, alpha 1.0, x 364 y 0"
local function describeContainer(c)
    local parts = { barName(c.shownBarIndex) }
    parts[#parts + 1] = ns.readBool(c.IsShown, c) and L.SHOWN or L.HIDDEN
    parts[#parts + 1] = L.ALPHA:format(fmtAlpha(readFrameNumber(c.GetAlpha, c)))
    local left, bottom = readFrameNumber(c.GetLeft, c), readFrameNumber(c.GetBottom, c)
    parts[#parts + 1] = (left and bottom)
        and ("x %d y %d"):format(math.floor(left + 0.5), math.floor(bottom + 0.5))
        or L.UNKNOWN_POSITION
    return table.concat(parts, ", ")
end

-- "visible, alpha 1.0 (effective 1.0), 1189 x 14, strata LOW"
local function describeFrame(frame)
    local parts = { ns.readBool(frame.IsVisible, frame) and L.VISIBLE or L.INVISIBLE }
    parts[#parts + 1] = L.ALPHA_EFFECTIVE:format(
        fmtAlpha(readFrameNumber(frame.GetAlpha, frame)),
        fmtAlpha(readFrameNumber(frame.GetEffectiveAlpha, frame)))
    local width, height = readFrameNumber(frame.GetWidth, frame), readFrameNumber(frame.GetHeight, frame)
    parts[#parts + 1] = (width and height)
        and ("%d x %d"):format(math.floor(width + 0.5), math.floor(height + 0.5))
        or L.UNKNOWN_SIZE
    local strata = ns.safeCall(frame.GetFrameStrata, frame)
    parts[#parts + 1] = L.STRATA:format(type(strata) == "string" and strata or "?")
    return table.concat(parts, ", ")
end

-- Elements of the container (frame, bars, dividers): total, at alpha 0, and
-- hidden by DailyXPBar.
local function countContent(c)
    local total, invisible, ours = 0, 0, 0
    ns.forEachElement(c, function(element)
        total = total + 1
        if readFrameNumber(element.GetAlpha, element) == 0 then invisible = invisible + 1 end
        if ns.isHiddenByUs(element) then ours = ours + 1 end
    end)
    return total, invisible, ours
end

-- Returns a list of { label, ok, detail }.
function ns.runDiagnostics()
    local results = {}
    local function add(label, ok, detail)
        results[#results + 1] = { label = label, ok = ok, detail = detail }
    end
    local readNumber, readBool, fmtInt = ns.readNumber, ns.readBool, ns.fmtInt

    local xp, xpErr = readNumber(UnitXP, "player")
    local max, maxErr = readNumber(UnitXPMax, "player")
    if xp and max then
        add("XP (UnitXP / UnitXPMax)", true, fmtInt(xp) .. " / " .. fmtInt(max))
    else
        add("XP (UnitXP / UnitXPMax)", false, xpErr or maxErr)
    end

    local rested, restedErr = ns.readRested()
    if rested then
        add(L.DIAG_RESTED, true, rested > 0 and fmtInt(rested) or L.NONE)
    else
        add(L.DIAG_RESTED, false, restedErr)
    end

    local level, levelErr = readNumber(UnitLevel, "player")
    local maxLevel = readNumber(GetMaxLevelForPlayerExpansion)
    if level then
        add(L.DIAG_LEVEL, true, maxLevel and ("%d, max %d"):format(level, maxLevel) or tostring(level))
    else
        add(L.DIAG_LEVEL, false, levelErr)
    end

    local atMax, atMaxErr = readBool(IsPlayerAtEffectiveMaxLevel)
    if atMax ~= nil then
        add(L.DIAG_MAX_LEVEL:format("IsPlayerAtEffectiveMaxLevel"), true, atMax and L.YES or L.NO)
    elseif maxLevel then
        add(L.DIAG_MAX_LEVEL:format("GetMaxLevelForPlayerExpansion"), true, tostring(maxLevel))
    else
        add(L.DIAG_MAX_LEVEL:format("IsPlayerAtEffectiveMaxLevel / GetMaxLevelForPlayerExpansion"),
            false, atMaxErr)
    end

    local disabled, disabledErr = readBool(IsXPUserDisabled)
    if disabled ~= nil then
        add(L.DIAG_XP_DISABLED, true, disabled and L.YES or L.NO)
    else
        add(L.DIAG_XP_DISABLED, false, disabledErr)
    end

    local afk, afkErr = readBool(UnitIsAFK, "player")
    if afk ~= nil then
        add(L.DIAG_AFK, true, afk and L.YES or L.NO)
    else
        add(L.DIAG_AFK, false, afkErr)
    end

    local restRate, restCap, perkRank, perkErr = ns.getRestRules()
    add(L.DIAG_REST, perkRank ~= nil, L.DIAG_REST_DETAIL:format(
        perkRank and L.DIAG_REST_RANK:format(perkRank) or perkErr,
        L.PERCENT:format(ns.fmtDecimal(restRate * 8 * 100)),
        L.PERCENT:format(ns.fmtDecimal(restCap * 100))))

    local quests, questXP, questErr = ns.readQuestsToTurnIn()
    add(L.DIAG_QUESTS, quests ~= nil, quests and L.DIAG_QUESTS_DETAIL:format(quests, fmtInt(questXP)) or questErr)

    local mainName = ns.CONTAINER_NAMES[1]
    add(L.DIAG_BLIZZARD_BAR:format(mainName), _G[mainName] ~= nil,
        _G[mainName] and L.FOUND or L.NOT_FOUND)

    local optionsOk, optionsErr = ns.getOptionsStatus()
    add(L.DIAG_OPTIONS, optionsOk, optionsOk and "Options > AddOns > DailyXPBar" or optionsErr)

    local _, kind = ns.nextDayBoundary()
    if kind == "reset" then
        add(L.DIAG_DAY, true, L.DIAG_DAY_RESET:format(ns.describeDayEnd()))
    else
        add(L.DIAG_DAY, false, L.DIAG_DAY_MIDNIGHT:format(ns.describeDayEnd()))
    end

    if not ns.getBarsEnum() then
        add(L.DIAG_XP_LOCATION, false, L.DIAG_INFO_MISSING)
    else
        local c = ns.findXPContainer()
        add(L.DIAG_XP_LOCATION, true, c and ns.containerLabel(c) or L.DIAG_XP_NOT_SHOWN)
    end

    -- Detailed state of Blizzard's containers and of DailyXPBar (for troubleshooting).
    for _, c in ipairs(ns.getContainers()) do
        local which = ns.containerName(c)
        add(capitalize(ns.containerLabel(c)), true, describeContainer(c))
        local shownBar = type(c.bars) == "table" and c.shownBarIndex and c.bars[c.shownBarIndex]
        if shownBar then
            add(L.DIAG_SHOWN_BAR:format(which), true, describeFrame(shownBar))
        end
        add(L.DIAG_CONTENT:format(which), true, L.DIAG_CONTENT_DETAIL:format(countContent(c)))
    end
    if ns.state.asleep then
        add("DailyXPBar", true, L.DIAG_INACTIVE)
        return results
    end
    local anchoredTo, anchoredAbove, hiddenContainer = ns.getPlacement()
    local placement = L.FALLBACK_POSITION
    if anchoredTo then
        placement = (anchoredAbove and L.PLACED_ABOVE or L.PLACED_ON):format(ns.containerLabel(anchoredTo))
    end
    if ns.state.disabledForSession then placement = L.DIAG_DISABLED:format(placement) end
    add("DailyXPBar", true, L.DIAG_PLACEMENT:format(placement,
        hiddenContainer and ns.containerLabel(hiddenContainer) or L.DIAG_HIDDEN_NONE))

    return results
end

function ns.hasProblem()
    for _, result in ipairs(ns.runDiagnostics()) do
        if not result.ok then return true end
    end
    return false
end

function ns.printDiagnostics()
    ns.print(L.DIAG_HEADER:format(ns.addonVersion()))
    for _, r in ipairs(ns.runDiagnostics()) do
        local status = r.ok and ("|cff33ff33" .. L.OK .. "|r") or ("|cffff3333" .. L.PROBLEM .. "|r")
        print(L.DIAG_LINE:format(r.label, status, r.detail or "?"))
    end
end
