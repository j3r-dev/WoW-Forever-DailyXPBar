-- DailyXPBar's own bar: the three fills, the 10% ticks, colors, text and tooltip.
local _, ns = ...
local L = ns.L

local BAR_TEXTURE   = "Interface\\TargetingFrame\\UI-StatusBar"
local FONT_SIZE     = 10
-- Ticks: a thin line every 10%, transparent enough to stay discreet.
local TICK_SEGMENTS = 10
local TICK_COLOR    = { 1, 1, 1, 0.25 }

-- Colors of the bar's zones, set in Options > AddOns > DailyXPBar. Values use
-- the AARRGGBB format of Blizzard's settings; only RR, GG and BB are used. Each
-- zone has a fixed transparency: Blizzard's color picker in the settings doesn't
-- offer one.
ns.COLOR_SETTINGS = {
    { key = "colorBefore", variable = "DAILYXPBAR_COLOR_BEFORE", default = "ff94008c", alpha = 1,
      name = L.COLOR_BEFORE, tooltip = L.COLOR_BEFORE_TOOLTIP },
    { key = "colorToday", variable = "DAILYXPBAR_COLOR_TODAY", default = "ff1acc4d", alpha = 1,
      name = L.COLOR_TODAY, tooltip = L.COLOR_TODAY_TOOLTIP },
    { key = "colorRested", variable = "DAILYXPBAR_COLOR_RESTED", default = "ff0063e0", alpha = 0.45,
      name = L.COLOR_RESTED, tooltip = L.COLOR_RESTED_TOOLTIP },
    { key = "colorBackground", variable = "DAILYXPBAR_COLOR_BACKGROUND", default = "ff000000", alpha = 0.5,
      name = L.COLOR_BACKGROUND, tooltip = L.COLOR_BACKGROUND_TOOLTIP },
}

---------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------

-- "Lvl 23 — 49.3% (+12.0% today) · rested 25.0%"
function ns.buildBarText(s)
    local db = ns.db
    if not s.valid or not ns.hasSnapshot() then
        return L.BAR_LEVEL:format(s.level and tostring(s.level) or "?", ns.unknownPercent())
    end
    local text = L.BAR_LEVEL:format(s.level, ns.fmtPercent(s.xp, s.max))
    local levels = s.level - db.startLevel
    if levels > 0 then
        text = text .. L.BAR_LEVELS_TODAY:format(levels)
    elseif s.xp > db.startXP then
        text = text .. L.BAR_PCT_TODAY:format(ns.fmtPercent(s.xp - db.startXP, s.max))
    end
    if s.rested == nil then
        text = text .. L.BAR_RESTED:format(ns.unknownPercent())
    elseif s.rested > 0 then
        text = text .. L.BAR_RESTED:format(ns.fmtPercent(s.rested, s.max))
    end
    return text
end

-- Tooltip colors: labels in gold and values in white, like Blizzard's tooltips;
-- today's XP in green and rested XP in blue, like the bar's default colors.
local GOLD  = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local GREEN = { 0.1, 0.8, 0.3 }
local BLUE  = { 0.4, 0.6, 1 }
local GREY  = { 0.5, 0.5, 0.5 }

-- One line: the label on the left, the value aligned on the right.
local function addPair(tooltip, label, value, valueColor)
    local r, g, b = unpack(valueColor or WHITE)
    tooltip:AddDoubleLine(label, value, GOLD[1], GOLD[2], GOLD[3], r, g, b)
end

-- Space between two blocks.
local function addGap(tooltip)
    tooltip:AddLine(" ")
end

-- Blocks: the level, today, the pace (after 5 minutes of play), rested XP (with
-- the time until full while resting). No title: the first line, in the
-- tooltip's larger font, is the level.
local function fillTooltip(tooltip, s)
    local db, fmtInt = ns.db, ns.fmtInt
    if not s.valid or not ns.hasSnapshot() then
        tooltip:AddLine(L.TT_UNREADABLE, 1, 0.3, 0.3, true)
        addGap(tooltip)
        tooltip:AddLine(L.TT_RIGHT_CLICK, unpack(GREY))
        return
    end
    addPair(tooltip, L.TT_LEVEL:format(s.level), ns.fmtPercent(s.xp, s.max))
    addPair(tooltip, L.TT_XP, fmtInt(s.xp) .. " / " .. fmtInt(s.max))
    addPair(tooltip, L.TT_REMAINING:format(s.level + 1), L.TT_XP_AMOUNT:format(fmtInt(s.max - s.xp)))

    addGap(tooltip)
    addPair(tooltip, L.TT_GAINED, L.TT_XP_AMOUNT:format(fmtInt(db.gainedXP or 0)), GREEN)
    addPair(tooltip, L.TT_DAY_START, L.TT_DAY_START_LEVEL:format(db.startLevel))

    local perHour, measured = ns.getPace()
    if perHour then
        addGap(tooltip)
        local label = L.TT_PACE:format(math.floor(measured / 60))
        if perHour > 0 then
            addPair(tooltip, label, L.TT_PACE_VALUE:format(fmtInt(perHour + 0.5)))
            addPair(tooltip, L.TT_LEVEL_IN:format(s.level + 1),
                L.TT_ABOUT:format(ns.fmtDuration((s.max - s.xp) / perHour * 3600)))
        else
            addPair(tooltip, label, L.TT_PACE_NONE)
        end
    end

    addGap(tooltip)
    local rested = L.TT_RESTED_NONE
    if s.rested == nil then
        rested = L.TT_RESTED_UNREADABLE
    elseif s.rested > 0 then
        rested = L.TT_RESTED_VALUE:format(fmtInt(s.rested), ns.fmtPercent(s.rested, s.max))
    end
    addPair(tooltip, L.TT_RESTED, rested, BLUE)
    if ns.readBool(IsResting) then
        local untilFull = ns.timeToFullRest(s)
        if untilFull == 0 then
            tooltip:AddLine(L.TT_RESTED_FULL, unpack(BLUE))
        elseif untilFull then
            addPair(tooltip, L.TT_RESTED_FULL_IN, L.TT_ABOUT:format(ns.fmtDuration(untilFull)), BLUE)
        end
        tooltip:AddLine(L.TT_RESTING, unpack(BLUE))
    end

    addGap(tooltip)
    tooltip:AddLine(L.TT_RIGHT_CLICK, unpack(GREY))
end

---------------------------------------------------------------------------
-- The bar
---------------------------------------------------------------------------

local bar = CreateFrame("Frame", "DailyXPBarFrame", UIParent)
bar:Hide()
bar:EnableMouse(true)
ns.bar = bar

local background = bar:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()

local function createFill()
    local fill = CreateFrame("StatusBar", nil, bar)
    fill:SetAllPoints()
    fill:SetStatusBarTexture(BAR_TEXTURE)
    fill:SetMinMaxValues(0, 1)
    fill:SetValue(0)
    return fill
end

-- The three fills start from the left and are stacked: "before today" covers
-- "today", which covers "rested".
local restedFill = createFill()
local todayFill  = createFill()
local beforeFill = createFill()

-- "ff94008c" -> 0.58, 0, 0.55; nil if the value is not in the AARRGGBB format.
function ns.parseHexColor(hex)
    if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x%x%x$") then return nil end
    local function channel(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
    return channel(3), channel(5), channel(7)
end

local function colorOf(entry)
    local r, g, b = ns.parseHexColor(ns.settings and ns.settings[entry.key])
    if not r then r, g, b = ns.parseHexColor(entry.default) end
    return r, g, b, entry.alpha
end

local COLOR_TARGETS = {
    colorBefore     = function(...) beforeFill:SetStatusBarColor(...) end,
    colorToday      = function(...) todayFill:SetStatusBarColor(...) end,
    colorRested     = function(...) restedFill:SetStatusBarColor(...) end,
    colorBackground = function(...) background:SetColorTexture(...) end,
}

function ns.applyColors()
    for _, entry in ipairs(ns.COLOR_SETTINGS) do
        COLOR_TARGETS[entry.key](colorOf(entry))
    end
end
ns.applyColors()

local overlay = CreateFrame("Frame", nil, bar)
overlay:SetAllPoints()
local label = overlay:CreateFontString(nil, "OVERLAY")
label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", FONT_SIZE, "OUTLINE")
if not label:GetFont() then
    label:SetFontObject(GameFontHighlightSmall)
end
label:SetTextColor(1, 1, 1)
label:SetPoint("CENTER")

-- Ticks, above the fills and below the text. Their position depends on the
-- bar's width, only known once the bar is anchored.
local ticks = {}
for i = 1, TICK_SEGMENTS - 1 do
    local tick = overlay:CreateTexture(nil, "ARTWORK")
    tick:SetColorTexture(unpack(TICK_COLOR))
    ticks[i] = tick
end

-- Thickness rounded to a whole number of screen pixels (at least 1), so that
-- all lines are crisp and identical.
local function tickThickness()
    local scale = bar.GetEffectiveScale and bar:GetEffectiveScale()
    if PixelUtil and PixelUtil.GetNearestPixelSize and type(scale) == "number" and scale > 0 then
        return PixelUtil.GetNearestPixelSize(1, scale, 1)
    end
    return 1
end

local ticksWidth, ticksThickness
local function layoutTicks()
    local width = bar:GetWidth()
    if type(width) ~= "number" or ns.isSecret(width) or width <= 0 then return end
    local thickness = tickThickness()
    if width == ticksWidth and thickness == ticksThickness then return end
    ticksWidth, ticksThickness = width, thickness
    for i, tick in ipairs(ticks) do
        local x = width * i / TICK_SEGMENTS
        tick:ClearAllPoints()
        tick:SetPoint("TOP", overlay, "TOPLEFT", x, 0)
        tick:SetPoint("BOTTOM", overlay, "BOTTOMLEFT", x, 0)
        tick:SetWidth(thickness)
    end
end
bar:SetScript("OnSizeChanged", layoutTicks)

function ns.setFrameLevels(base)
    bar:SetFrameLevel(base)
    restedFill:SetFrameLevel(base + 1)
    todayFill:SetFrameLevel(base + 2)
    beforeFill:SetFrameLevel(base + 3)
    overlay:SetFrameLevel(base + 4)
end

function ns.render(s)
    local db = ns.db
    local beforeEnd, xpEnd, restedEnd = 0, 0, 0
    if s.valid and ns.hasSnapshot() then
        xpEnd = s.xp / s.max
        if s.level == db.startLevel then
            beforeEnd = math.min(db.startXP, s.xp) / s.max
        end
        restedEnd = math.min(s.xp + (s.rested or 0), s.max) / s.max
    end
    beforeFill:SetValue(beforeEnd)
    todayFill:SetValue(xpEnd)
    restedFill:SetValue(restedEnd)
    label:SetText(ns.buildBarText(s))
    layoutTicks()
end

function ns.showTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    fillTooltip(GameTooltip, ns.readState())
    GameTooltip:Show()
end

bar:SetScript("OnEnter", function(self)
    self.hovered = true
    ns.showTooltip(self)
end)
bar:SetScript("OnLeave", function(self)
    self.hovered = false
    GameTooltip:Hide()
end)
-- Right-click: settings panel.
bar:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then ns.openOptions() end
end)
