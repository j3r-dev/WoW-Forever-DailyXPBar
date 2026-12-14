-- Placement over Blizzard's status bars, and Edit Mode.
--
-- Blizzard spreads its bars (XP, reputation...) over two containers. In Forever,
-- XP has the lowest priority: when a reputation is tracked, it takes the main
-- container, and XP moves to the secondary container or isn't shown at all.
--
-- DailyXPBar sits on the container showing XP and makes its content invisible
-- (bars, frame, dividers). If no container shows XP, it sits on an empty
-- container without hiding anything. The transparency of the containers
-- themselves is never touched: Blizzard uses it for its fades, and a container
-- at 0 stops it from assigning the bars.
local _, ns = ...
local L = ns.L

-- Blizzard's containers, main one first.
ns.CONTAINER_NAMES = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }
local FALLBACK_WIDTH  = 800 -- size used if Blizzard's bar can't be found
local FALLBACK_HEIGHT = 14

local bar = ns.bar
local containers = {}       -- Blizzard containers found, main one first
local hiddenContainer       -- container whose content is currently invisible
local anchoredTo = false    -- container DailyXPBar sits on (nil: fallback position)
local anchoredAbove = false -- true if DailyXPBar sits above that container
local anchoredHeight        -- height given to DailyXPBar
local hiddenElements = {}   -- Blizzard elements made invisible by DailyXPBar

function ns.getBarsEnum()
    local info = StatusTrackingBarInfo
    return info and info.BarsEnum
end
local getBarsEnum = ns.getBarsEnum

-- Container currently showing Blizzard's XP bar, if any.
function ns.findXPContainer()
    local enum = getBarsEnum()
    if not enum or enum.Experience == nil then return nil end
    for _, c in ipairs(containers) do
        if c.shownBarIndex == enum.Experience then return c end
    end
    return nil
end

local function isEmpty(c)
    local enum = getBarsEnum()
    return c.shownBarIndex == nil or (enum ~= nil and c.shownBarIndex == enum.None)
end

-- Chooses where to put DailyXPBar. Returns the container to anchor to (nil:
-- fallback position), the container whose content must be hidden (nil: none),
-- and true to sit above the anchor container rather than on it.
local function chooseLayout()
    if #containers == 0 then return nil, nil, false end
    if not getBarsEnum() then
        -- Without Blizzard's information, assume XP is in the main container.
        return containers[1], containers[1], false
    end
    local xp = ns.findXPContainer()
    if xp then return xp, xp, false end
    -- No container shows XP: Blizzard is in a transition (fade), or XP was left
    -- out because other bars take the containers. Sit on an empty container
    -- without hiding anything, staying put if possible.
    if anchoredTo and not anchoredAbove and isEmpty(anchoredTo) then
        return anchoredTo, nil, false
    end
    for _, c in ipairs(containers) do
        if isEmpty(c) then return c, nil, false end
    end
    -- All containers are busy: above the last one.
    return containers[#containers], nil, true
end

local function setElementAlpha(element, alpha)
    pcall(element.SetAlpha, element, alpha)
end

function ns.forEachElement(c, fn)
    for _, region in ipairs({ c:GetRegions() }) do fn(region) end
    for _, child in ipairs({ c:GetChildren() }) do fn(child) end
end
local forEachElement = ns.forEachElement

local function hideContent(c)
    forEachElement(c, function(element)
        setElementAlpha(element, 0)
        hiddenElements[element] = true
    end)
end

-- In Blizzard's code, the elements of a container (bars, frame, dividers) all
-- have an alpha of 1; only the container itself starts at 0 for its fade. Any
-- element not at 1 in a container DailyXPBar doesn't hide is therefore reset to
-- 1, whatever code changed it. A value read before hiding can't be trusted: at
-- game launch, it reads 0 (seen in game).
local function showContent(c)
    forEachElement(c, function(element)
        hiddenElements[element] = nil
        if ns.safeCall(element.GetAlpha, element) ~= 1 then
            setElementAlpha(element, 1)
        end
    end)
end

-- Makes the content of container c invisible and that of the others visible;
-- nil shows everything.
local function hideContainerContent(c)
    hiddenContainer = c
    for _, other in ipairs(containers) do
        if other ~= c then showContent(other) end
    end
    -- Applied every time, to cover elements created in the meantime.
    if c then hideContent(c) end
end

-- Height of DailyXPBar: that of the container (Blizzard's bar), times the height
-- setting.
local function barHeight(target)
    local height = target and target:GetHeight()
    if type(height) ~= "number" or ns.isSecret(height) or height <= 0 then
        height = FALLBACK_HEIGHT
    end
    return height * ns.barSetting("barHeight") / 100
end

-- Puts DailyXPBar on a container (or just above it): it follows the container's
-- position and width, including after a move in Edit Mode. Its bottom stays on
-- the container's bottom (or top): a taller bar grows upwards.
local function anchorTo(target, above)
    local height = barHeight(target)
    if anchoredTo == target and anchoredAbove == above and anchoredHeight == height then return end
    anchoredTo, anchoredAbove, anchoredHeight = target, above, height
    bar:ClearAllPoints()
    if target then
        local edge = above and "TOP" or "BOTTOM"
        bar:SetPoint("BOTTOMLEFT", target, edge .. "LEFT")
        bar:SetPoint("BOTTOMRIGHT", target, edge .. "RIGHT")
        bar:SetHeight(height)
        local level = target:GetFrameLevel()
        if type(level) ~= "number" or ns.isSecret(level) then level = 5 end
        -- Above the container, to receive mouse hover.
        ns.setFrameLevels(level + 20)
    else
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 2)
        bar:SetSize(FALLBACK_WIDTH, height)
        ns.setFrameLevels(20)
    end
end

-- The height setting changed: applied at once.
function ns.applyBarHeight()
    anchorTo(anchoredTo, anchoredAbove)
end

-- Places DailyXPBar and hides Blizzard's XP bar (showOurs), or gives Blizzard's
-- bars back (not showOurs).
function ns.layout(showOurs)
    local target, toHide, above = chooseLayout()
    anchorTo(target, above)
    hideContainerContent(showOurs and toHide or nil)
end

-- Blizzard just changed the bar shown in a container. React on the next frame,
-- so as never to interrupt its own code.
local layoutPending, lateLayoutPending = false, false
local function requestLayout()
    -- The hook can't be removed: asleep (max level), it does nothing.
    if ns.state.asleep then return end
    if not layoutPending then
        layoutPending = true
        C_Timer.After(0, function()
            layoutPending = false
            ns.update(false)
        end)
    end
    -- Second pass once Blizzard's fades are over.
    if not lateLayoutPending then
        lateLayoutPending = true
        C_Timer.After(1.5, function()
            lateLayoutPending = false
            ns.update(false)
        end)
    end
end

function ns.setupContainers()
    bar:SetFrameStrata("MEDIUM")
    for _, name in ipairs(ns.CONTAINER_NAMES) do
        local c = _G[name]
        if c then
            containers[#containers + 1] = c
            if type(c.ApplyPendingBarToShow) == "function" then
                hooksecurefunc(c, "ApplyPendingBarToShow", requestLayout)
            end
        end
    end
    local target, _, above = chooseLayout()
    anchorTo(target, above)
end

-- For /dxp diag.
function ns.getContainers() return containers end
function ns.getPlacement() return anchoredTo, anchoredAbove, hiddenContainer end
function ns.isHiddenByUs(element) return hiddenElements[element] == true end
-- True if DailyXPBar currently hides elements of Blizzard's bars.
function ns.hasHiddenContent() return next(hiddenElements) ~= nil end

-- "main container" / "secondary container"
function ns.containerName(c)
    return (c == _G[ns.CONTAINER_NAMES[1]]) and L.MAIN or L.SECONDARY
end
function ns.containerLabel(c)
    return L.CONTAINER:format(ns.containerName(c))
end

---------------------------------------------------------------------------
-- Edit Mode: Blizzard's bar comes back so that it can be moved.
---------------------------------------------------------------------------

local function setEditMode(active)
    if ns.state.inEditMode == active then return end
    ns.state.inEditMode = active
    ns.update(false)
end

function ns.setupEditModeHooks()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Enter", function() setEditMode(true) end, bar)
        EventRegistry:RegisterCallback("EditMode.Exit", function() setEditMode(false) end, bar)
    end
    if EditModeManagerFrame then
        EditModeManagerFrame:HookScript("OnShow", function() setEditMode(true) end)
        EditModeManagerFrame:HookScript("OnHide", function() setEditMode(false) end)
    end
end
