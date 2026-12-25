-- DailyXPBar's own bar: the three fills, relief, border, spark, ticks, colors,
-- text and tooltip, in the look of the chosen theme (Themes.lua).
local _, ns = ...
local L = ns.L

local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"
local BORDER_COLOR  = { 0, 0, 0, 0.8 }
-- Relief: a light top half and a darker bottom half, over all the zones.
local SHINE_ALPHA   = 0.15
local SHADE_ALPHA   = 0.3

-- Colors of the bar's zones, set in Options > AddOns > DailyXPBar. Values use
-- the AARRGGBB format of Blizzard's settings; only RR, GG and BB are used: the
-- color picker of the settings doesn't offer transparency. Each zone has a fixed
-- transparency (alpha), except the background, whose opacity is a setting of the
-- bar (opacity: its key).
ns.COLOR_SETTINGS = {
    { key = "colorText", variable = "DAILYXPBAR_COLOR_TEXT", default = "ffffffff", alpha = 1,
      name = L.COLOR_TEXT, tooltip = L.COLOR_TEXT_TOOLTIP },
    { key = "colorBefore", variable = "DAILYXPBAR_COLOR_BEFORE", default = "ff94008c", alpha = 1,
      name = L.COLOR_BEFORE, tooltip = L.COLOR_BEFORE_TOOLTIP },
    { key = "colorToday", variable = "DAILYXPBAR_COLOR_TODAY", default = "ff1acc4d", alpha = 1,
      name = L.COLOR_TODAY, tooltip = L.COLOR_TODAY_TOOLTIP },
    { key = "colorRested", variable = "DAILYXPBAR_COLOR_RESTED", default = "ff0063e0", alpha = 0.45,
      name = L.COLOR_RESTED, tooltip = L.COLOR_RESTED_TOOLTIP },
    { key = "colorBackground", variable = "DAILYXPBAR_COLOR_BACKGROUND", default = "ff000000",
      opacity = "backgroundOpacity", name = L.COLOR_BACKGROUND, tooltip = L.COLOR_BACKGROUND_TOOLTIP },
}

-- Settings of the bar, under "Bar" in the settings panel, in this order, or after
-- the colors (underColors). Account-wide, like the colors. A checkbox for a
-- boolean, a slider from min to max (by step, shown as a percentage if percent),
-- or a list of values (in the order of the list, with their labels).
ns.BAR_SETTINGS = {
    { key = "theme", variable = "DAILYXPBAR_THEME", default = "classic",
      values = { "classic", "jrpg" }, labels = { classic = L.THEME_CLASSIC, jrpg = L.THEME_JRPG },
      name = L.OPTIONS_THEME, tooltip = L.OPTIONS_THEME_TOOLTIP },
    { key = "textPercent", variable = "DAILYXPBAR_TEXT_PERCENT", default = true,
      name = L.OPTIONS_TEXT_PERCENT, tooltip = L.OPTIONS_TEXT_PERCENT_TOOLTIP },
    { key = "textXP", variable = "DAILYXPBAR_TEXT_XP", default = false,
      name = L.OPTIONS_TEXT_XP, tooltip = L.OPTIONS_TEXT_XP_TOOLTIP },
    { key = "textRemaining", variable = "DAILYXPBAR_TEXT_REMAINING", default = false,
      name = L.OPTIONS_TEXT_REMAINING, tooltip = L.OPTIONS_TEXT_REMAINING_TOOLTIP },
    { key = "textOnHover", variable = "DAILYXPBAR_TEXT_ON_HOVER", default = false,
      name = L.OPTIONS_TEXT_ON_HOVER, tooltip = L.OPTIONS_TEXT_ON_HOVER_TOOLTIP },
    { key = "fontSize", variable = "DAILYXPBAR_FONT_SIZE", default = 13, min = 8, max = 16,
      name = L.OPTIONS_FONT_SIZE, tooltip = L.OPTIONS_FONT_SIZE_TOOLTIP },
    { key = "font", variable = "DAILYXPBAR_FONT", default = "friz",
      values = { "friz", "liberation", "arialn", "morpheus", "skurri" },
      labels = { friz = L.FONT_FRIZ, liberation = L.FONT_LIBERATION, arialn = L.FONT_ARIALN,
                 morpheus = L.FONT_MORPHEUS, skurri = L.FONT_SKURRI },
      name = L.OPTIONS_FONT, tooltip = L.OPTIONS_FONT_TOOLTIP },
    { key = "tickStep", variable = "DAILYXPBAR_TICKS", default = 10, values = { 0, 25, 10, 5 },
      labels = { [0] = L.TICKS_NONE, [25] = L.TICKS_EVERY:format(25), [10] = L.TICKS_EVERY:format(10),
                 [5] = L.TICKS_EVERY:format(5) },
      name = L.OPTIONS_TICKS, tooltip = L.OPTIONS_TICKS_TOOLTIP },
    { key = "barHeight", variable = "DAILYXPBAR_BAR_HEIGHT", default = 110, min = 50, max = 300, step = 10,
      percent = true, name = L.OPTIONS_BAR_HEIGHT, tooltip = L.OPTIONS_BAR_HEIGHT_TOOLTIP },
    { key = "backgroundOpacity", variable = "DAILYXPBAR_BACKGROUND_OPACITY", default = 50, min = 0, max = 100,
      step = 5, percent = true, underColors = true,
      name = L.OPTIONS_BACKGROUND_OPACITY, tooltip = L.OPTIONS_BACKGROUND_OPACITY_TOOLTIP },
}

-- True if value is allowed for the setting entry.
function ns.isValidBarSetting(entry, value)
    if entry.values then
        for _, allowed in ipairs(entry.values) do
            if value == allowed then return true end
        end
        return false
    end
    if entry.min then
        return type(value) == "number" and value == math.floor(value) and value >= entry.min and value <= entry.max
    end
    return type(value) == "boolean"
end

-- Current value of a setting of the bar; the default if missing or damaged.
function ns.barSetting(key)
    for _, entry in ipairs(ns.BAR_SETTINGS) do
        if entry.key == key then
            local value = ns.settings and ns.settings[key]
            if ns.isValidBarSetting(entry, value) then return value end
            return entry.default
        end
    end
end
local barSetting = ns.barSetting

-- Default value of a setting of the bar or of a color.
function ns.settingDefault(key)
    for _, list in ipairs({ ns.BAR_SETTINGS, ns.COLOR_SETTINGS }) do
        for _, entry in ipairs(list) do
            if entry.key == key then return entry.default end
        end
    end
end

local function currentTheme()
    return ns.THEMES[barSetting("theme")]
end

---------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------

-- Text of the bar, with the parts checked in the settings (percentage, XP, XP left):
--   "Lvl 23 — 49.3% · 12,325 / 25,000 · 12,675 XP left (+12.0% today) · rested 25.0%"
-- Today's XP and rested XP read as percentages if the percentage is shown, in XP
-- otherwise. With no part checked: "Lvl 23 (+3,000 today) · rested 6,250".
function ns.buildBarText(s)
    local db, percent = ns.db, barSetting("textPercent")
    local function amount(xp)
        if percent then return ns.fmtPercent(xp, s.max) end
        return ns.fmtInt(xp)
    end
    local unknown = percent and ns.unknownPercent() or "?"
    if not s.valid or not ns.hasSnapshot() then
        return L.BAR_LEVEL:format(s.level and tostring(s.level) or "?", unknown)
    end
    local parts = {}
    if percent then parts[#parts + 1] = ns.fmtPercent(s.xp, s.max) end
    if barSetting("textXP") then parts[#parts + 1] = ns.fmtInt(s.xp) .. " / " .. ns.fmtInt(s.max) end
    if barSetting("textRemaining") then parts[#parts + 1] = L.BAR_REMAINING:format(ns.fmtInt(s.max - s.xp)) end
    local text = #parts > 0 and L.BAR_LEVEL:format(s.level, table.concat(parts, L.BAR_SEPARATOR))
        or L.BAR_LEVEL_ONLY:format(s.level)
    local levels = s.level - db.startLevel
    if levels > 0 then
        text = text .. L.BAR_LEVELS_TODAY:format(levels)
    elseif s.xp > db.startXP then
        text = text .. L.BAR_TODAY:format(amount(s.xp - db.startXP))
    end
    if s.rested == nil then
        text = text .. L.BAR_RESTED:format(unknown)
    elseif s.rested > 0 then
        text = text .. L.BAR_RESTED:format(amount(s.rested))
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

-- Blocks: the level, the quests to turn in (if any), today, the pace (after 5
-- minutes of play), rested XP (with the time until full while resting). No
-- title: the first line, in the tooltip's larger font, is the level.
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

    local quests, questXP = ns.readQuestsToTurnIn()
    if quests and quests > 0 then
        addGap(tooltip)
        addPair(tooltip, L.TT_QUESTS:format(quests), L.TT_XP_AMOUNT:format(fmtInt(questXP)))
    end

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
    fill:SetMinMaxValues(0, 1)
    fill:SetValue(0)
    return fill
end

-- The three fills start from the left and are stacked: "before today" covers
-- "today", which covers "rested".
local restedFill = createFill()
local todayFill  = createFill()
local beforeFill = createFill()

-- Text and ticks, above everything else.
local overlay = CreateFrame("Frame", nil, bar)
overlay:SetAllPoints()
local label = overlay:CreateFontString(nil, "OVERLAY")
label:SetPoint("CENTER")

-- "ff94008c" -> 0.58, 0, 0.55; nil if the value is not in the AARRGGBB format.
function ns.parseHexColor(hex)
    if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x%x%x$") then return nil end
    local function channel(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
    return channel(3), channel(5), channel(7)
end

local function colorOf(entry)
    local r, g, b = ns.parseHexColor(ns.settings and ns.settings[entry.key])
    if not r then r, g, b = ns.parseHexColor(entry.default) end
    return r, g, b, entry.opacity and barSetting(entry.opacity) / 100 or entry.alpha
end

local COLOR_TARGETS = {
    colorText       = function(...) label:SetTextColor(...) end,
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


-- Decoration, between the fills and the text: relief over all the zones, a thin
-- border, and the spark at the end of the current XP.
local decor = CreateFrame("Frame", nil, bar)
decor:SetAllPoints()

-- Relief: vertical gradients (bottom color, top color), if the game offers them.
local function addGradient(r, g, b, bottomAlpha, topAlpha, top)
    if type(CreateColor) ~= "function" then return end
    local texture = decor:CreateTexture(nil, "BORDER")
    texture:SetColorTexture(1, 1, 1, 1)
    if not pcall(texture.SetGradient, texture, "VERTICAL",
            CreateColor(r, g, b, bottomAlpha), CreateColor(r, g, b, topAlpha)) then
        texture:Hide()
        return
    end
    texture:SetPoint("LEFT")
    texture:SetPoint("RIGHT")
    texture:SetPoint(top and "TOP" or "BOTTOM")
    return texture
end
local shine = addGradient(1, 1, 1, 0, SHINE_ALPHA, true)
local shade = addGradient(0, 0, 0, SHADE_ALPHA, 0, false)

-- Border: four lines along the inside edges.
local borders = {}
for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local line = decor:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(BORDER_COLOR))
    borders[side] = line
end

-- Frame of the theme around the bar, instead of the border: a backdrop of the
-- game. Without backdrops, every theme keeps the border.
local themeFrame
do
    local ok, frame = pcall(CreateFrame, "Frame", nil, decor, "BackdropTemplate")
    if ok and frame and type(frame.SetBackdrop) == "function" then themeFrame = frame end
end

local function applyFrame(theme)
    local spec = themeFrame and theme.frame
    for _, line in pairs(borders) do line:SetShown(not spec) end
    if not themeFrame then return end
    themeFrame:SetShown(spec and true or false)
    if not spec then return end
    themeFrame:ClearAllPoints()
    themeFrame:SetPoint("TOPLEFT", -spec.outset, spec.outset)
    themeFrame:SetPoint("BOTTOMRIGHT", spec.outset, -spec.outset)
    themeFrame:SetBackdrop({ edgeFile = spec.edgeFile, edgeSize = spec.edgeSize })
    themeFrame:SetBackdropBorderColor(1, 1, 1, 1)
end

local spark = decor:CreateTexture(nil, "OVERLAY")
spark:SetTexture(SPARK_TEXTURE)
spark:SetBlendMode("ADD")
spark:SetWidth(12)
spark:Hide()

-- Ticks, above the fills and below the text, created as needed (19 at most).
-- Their position depends on the bar's width, only known once the bar is anchored.
local ticks = {}
local function getTick(i)
    if not ticks[i] then ticks[i] = overlay:CreateTexture(nil, "ARTWORK") end
    return ticks[i]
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

-- Width and height of the bar; nil until it is anchored.
local function barSize()
    local width, height = bar:GetWidth(), bar:GetHeight()
    if type(width) ~= "number" or ns.isSecret(width) or width <= 0 then return nil end
    if type(height) ~= "number" or ns.isSecret(height) or height <= 0 then return nil end
    return width, height
end

-- Ticks, border and relief: placed again when the size, the scale, the step of
-- the ticks or the theme changes.
local laidOut = {}
local function layoutBar()
    local width, height = barSize()
    if not width then return end
    local thickness, step, theme = tickThickness(), barSetting("tickStep"), currentTheme()
    if width == laidOut.width and height == laidOut.height and thickness == laidOut.thickness
            and step == laidOut.step and theme == laidOut.theme then
        return
    end
    laidOut.width, laidOut.height, laidOut.thickness, laidOut.step = width, height, thickness, step
    laidOut.theme = theme
    local segments = step > 0 and 100 / step or 0
    for i = 1, math.max(segments - 1, #ticks) do
        local tick = getTick(i)
        if i < segments then
            local x = width * i / segments
            tick:ClearAllPoints()
            tick:SetPoint("TOP", overlay, "TOPLEFT", x, 0)
            tick:SetPoint("BOTTOM", overlay, "BOTTOMLEFT", x, 0)
            tick:SetColorTexture(unpack(theme.ticks.color))
            tick:SetWidth(thickness * theme.ticks.width)
            tick:Show()
        else
            tick:Hide()
        end
    end
    for side, line in pairs(borders) do
        line:ClearAllPoints()
        if side == "TOP" or side == "BOTTOM" then
            line:SetPoint(side .. "LEFT")
            line:SetPoint(side .. "RIGHT")
            line:SetHeight(thickness)
        else
            line:SetPoint("TOP" .. side)
            line:SetPoint("BOTTOM" .. side)
            line:SetWidth(thickness)
        end
    end
    if shine then shine:SetHeight(height / 2) end
    if shade then shade:SetHeight(height / 2) end
end

-- Spark at the end of the current XP, a little taller than the bar; hidden at
-- both ends of the bar, and in themes without it.
local function placeSpark(fraction)
    local width, height = barSize()
    if not width or fraction <= 0 or fraction >= 1 or not currentTheme().spark then
        spark:Hide()
        return
    end
    spark:ClearAllPoints()
    spark:SetPoint("CENTER", decor, "LEFT", width * fraction, 0)
    spark:SetHeight(height * 2)
    spark:Show()
end

local sparkFraction = 0
bar:SetScript("OnSizeChanged", function()
    layoutBar()
    placeSpark(sparkFraction)
end)

-- Text shown, unless it only shows on hover.
local function updateLabelShown()
    label:SetShown(bar.hovered or not barSetting("textOnHover"))
end

-- Fonts of the game: Friz Quadrata (the standard font, like Blizzard's XP bar),
-- Arial Narrow (for numbers), Morpheus (quest titles, mail) and Skurri (damage).
-- The game has no plain sans-serif font: Liberation Sans, shaped like Arial,
-- comes with the addon (SIL Open Font License, Fonts/LiberationSans-LICENSE.txt).
local FONT_FILES = {
    friz = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
    liberation = "Interface\\AddOns\\DailyXPBar\\Fonts\\LiberationSans-Regular.ttf",
    arialn = "Fonts\\ARIALN.TTF",
    morpheus = "Fonts\\MORPHEUS.TTF",
    skurri = "Fonts\\SKURRI.TTF",
}

-- Theme, font, size and ticks, from the settings. The text has a drop shadow
-- rather than an outline, which looks jagged at small sizes.
function ns.applyBarStyle()
    local theme = currentTheme()
    for _, fill in ipairs({ restedFill, todayFill, beforeFill }) do fill:SetStatusBarTexture(theme.fill) end
    applyFrame(theme)
    label:SetFont(FONT_FILES[barSetting("font")], barSetting("fontSize"), "")
    if not label:GetFont() then
        label:SetFontObject(GameFontHighlightSmall)
    end
    label:SetShadowColor(0, 0, 0, 1)
    label:SetShadowOffset(1, -1)
    updateLabelShown()
    layoutBar()
end
ns.applyBarStyle()

-- A setting of the bar changed: applied at once.
function ns.refreshBar()
    ns.applyColors()
    ns.applyBarStyle()
    ns.applyBarHeight()
    if bar:IsShown() then ns.render(ns.readState()) end
end

function ns.setFrameLevels(base)
    bar:SetFrameLevel(base)
    restedFill:SetFrameLevel(base + 1)
    todayFill:SetFrameLevel(base + 2)
    beforeFill:SetFrameLevel(base + 3)
    decor:SetFrameLevel(base + 4)
    if themeFrame then themeFrame:SetFrameLevel(base + 4) end
    overlay:SetFrameLevel(base + 5)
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
    updateLabelShown()
    layoutBar()
    sparkFraction = xpEnd
    placeSpark(xpEnd)
end

function ns.showTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    fillTooltip(GameTooltip, ns.readState())
    GameTooltip:Show()
end

bar:SetScript("OnEnter", function(self)
    self.hovered = true
    updateLabelShown()
    ns.showTooltip(self)
end)
bar:SetScript("OnLeave", function(self)
    self.hovered = false
    updateLabelShown()
    GameTooltip:Hide()
end)
-- Right-click: settings panel.
bar:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then ns.openOptions() end
end)
