-- Themes of the bar: the look of its fills, frame, ticks and spark.
-- Choosing a theme in the settings also sets its font, ticks, height and colors
-- (its preset, the defaults for the settings it doesn't give); the player can
-- change them afterwards. Classic is the original look, with the default settings.
-- Every texture comes with the game.
local _, ns = ...

-- fill: texture of the three fills. frame: a frame of the game around the bar
-- (edge texture and size, how far it sticks out); the thin dark border without
-- it. ticks: color and width in pixels. spark: the glowing spark at the end of
-- the current XP.
ns.THEMES = {
    classic = {
        fill = "Interface\\TargetingFrame\\UI-StatusBar",
        spark = true,
        ticks = { color = { 1, 1, 1, 0.25 }, width = 1 },
        preset = {},
    },
    -- 16-bit role-playing games: a navy window with a white border, flat colors,
    -- blocks every 5%.
    jrpg = {
        fill = "Interface\\Tooltips\\UI-Tooltip-Background",
        frame = { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, outset = 3 },
        ticks = { color = { 0, 0, 0, 0.7 }, width = 2 },
        preset = { font = "liberation", tickStep = 5, colorText = "ffffffff", colorToday = "ff60e070",
                   colorRested = "ff40a0ff", colorBackground = "ff101850" },
    },
}

-- Settings a theme sets when it is chosen.
ns.THEME_PRESET_KEYS = { "font", "fontSize", "tickStep", "barHeight", "backgroundOpacity", "colorText",
    "colorBefore", "colorToday", "colorRested", "colorBackground" }
