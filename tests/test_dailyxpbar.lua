-- DailyXPBar tests, outside the game, with a simulated WoW API.
-- Usage, from any folder: lua5.1 tests/test_dailyxpbar.lua [path/to/DailyXPBar]
assert(_VERSION == "Lua 5.1", "the tests need Lua 5.1, the version of WoW")
local TEST_DIR = arg[0]:match("^(.*)[/\\]") or "."
local ADDON_DIR = arg[1] or TEST_DIR .. "/../DailyXPBar"

local M = dofile(TEST_DIR .. "/wowmock.lua")
M.ADDON_DIR = ADDON_DIR

local passed, failed = 0, 0
local function check(cond, msg)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end
local function eq(actual, expected, msg)
    check(actual == expected, ("%s\n    expected: %s\n    actual:   %s"):format(msg, tostring(expected), tostring(actual)))
end
local function near(actual, expected, msg)
    check(type(actual) == "number" and math.abs(actual - expected) < 1e-9,
        ("%s (expected %s, actual %s)"):format(msg, tostring(expected), tostring(actual)))
end
local function contains(list, needle, msg)
    for _, line in ipairs(list) do if line:find(needle, 1, true) then passed = passed + 1; return end end
    failed = failed + 1
    print("FAIL: " .. msg .. "\n    looked for: " .. needle .. "\n    in:         " .. table.concat(list, " | "))
end
local function color(c, r, g, b, a, msg)
    check(type(c) == "table" and math.abs(c[1] - r) < 0.01 and math.abs(c[2] - g) < 0.01
        and math.abs(c[3] - b) < 0.01 and c[4] == a,
        ("%s (expected %s %s %s %s, actual %s)"):format(msg, r, g, b, a,
            type(c) == "table" and table.concat({ tostring(c[1]), tostring(c[2]), tostring(c[3]), tostring(c[4]) }, " ") or "nothing"))
end
local function xpEvent(W) W.fire("PLAYER_XP_UPDATE", "player"); W.advance(1) end

-- Content of a container fully invisible, or back to its original alpha.
local function contentHidden(W, c, msg)
    local a = W.contentAlphas(c)
    check(a.frame == 0 and a.rep == 0 and a.xp == 0 and a.divider == 0,
        ("%s (frame %s, reputation %s, xp %s, divider %s)"):format(msg, a.frame, a.rep, a.xp, a.divider))
end
local function contentVisible(W, c, msg)
    local a = W.contentAlphas(c)
    check(a.frame == 1 and a.rep == 1 and a.xp == 1 and a.divider == 1,
        ("%s (frame %s, reputation %s, xp %s, divider %s)"):format(msg, a.frame, a.rep, a.xp, a.divider))
end
-- Lines printed by the last /dxp diag (from its header on).
local function lastDiag(W)
    local start = 1
    for i, line in ipairs(W.printed) do
        if line:find("DailyXPBar|r", 1, true) and line:find("diagnostic", 1, true) then start = i end
    end
    local out = {}
    for i = start, #W.printed do out[#out + 1] = W.printed[i] end
    return out
end
-- The alpha of the containers themselves is left to Blizzard's fades.
local function containersUntouched(W, msg)
    eq(W.container().setAlphaCalls, nil, msg .. ": main container alpha never changed")
    eq(W.secondary().setAlphaCalls, nil, msg .. ": secondary container alpha never changed")
end

-- 1. First login of the day ------------------------------------------------------
local W = M.newWorld()
W.login()
eq(W.text(), "Lvl 23 — 37.3%", "login: text without today's gain")
check(W.bar():IsShown(), "login: bar shown")
contentHidden(W, W.container(), "login: Blizzard's bar invisible")
contentVisible(W, W.secondary(), "login: secondary container untouched")
containersUntouched(W, "login")
eq(W.bar().points[1][2], W.container(), "login: sits on Blizzard's bar")
check(W.bar().level > W.container().level, "login: above Blizzard's bar")
local rested, today, before = W.fills()
near(before, 0.373, "login: purple zone")
near(today, 0.373, "login: empty green zone (= purple)")
near(rested, 0.373, "login: no rested zone")
eq(W.db().dayEnd, W.at(2026, 12, 10, 5), "login: day lasts until the next reset (05:00)")
eq(#W.printed, 0, "login: no compatibility message")

-- 2. XP gain ------------------------------------------------------------------------
W.state.xp = 12345
xpEvent(W)
eq(W.text(), "Lvl 23 — 49.3% (+12.0% today)", "gain: text")
today, before = select(2, W.fills())
near(before, 0.373, "gain: purple zone unchanged")
near(today, 0.4938, "gain: green zone")
eq(W.db().gainedXP, 3020, "gain: total")

-- 3. Rested XP ---------------------------------------------------------------------
W.state.rested = 6250
W.fire("UPDATE_EXHAUSTION"); W.advance(1)
eq(W.text(), "Lvl 23 — 49.3% (+12.0% today) · rested 25.0%", "rested: text")
rested = W.fills()
near(rested, (12345 + 6250) / 25000, "rested: blue zone")
W.state.rested = 50000 -- more than what is left in the level
W.fire("UPDATE_EXHAUSTION"); W.advance(1)
rested = W.fills()
near(rested, 1, "rested: blue zone capped at the end of the bar")
check(W.text():find("rested 200.0%", 1, true) ~= nil, "rested: percentage not capped (" .. W.text() .. ")")
W.state.rested = 6250
W.fire("UPDATE_EXHAUSTION"); W.advance(1)

-- 4. Level up, with a transient state (new XP, old level) ----------------------------
W.state.xp = 5850
W.fire("PLAYER_XP_UPDATE", "player"); W.advance(1)
eq(W.db().gainedXP, 3020, "level up: transient state ignored")
W.state.level = 24
W.fire("PLAYER_LEVEL_UP", 24); W.fire("PLAYER_XP_UPDATE", "player"); W.advance(1)
eq(W.db().gainedXP, 3020 + (25000 - 12345) + 5850, "level up: total after levelling")
eq(W.text(), "Lvl 24 — 23.4% (+1 lvl today) · rested 25.0%", "level up: text")
today, before = select(2, W.fills())
eq(before, 0, "level up: no purple zone")
near(today, 0.234, "level up: everything is green")

-- 5. Tooltip --------------------------------------------------------------------------
W.state.resting = true
local tip = W.hover()
-- A label on the left and its value on the right ("left | right"), in blocks
-- separated by a blank line.
eq(table.concat(tip, "\n"), table.concat({
    "Level 24 | 23.4%",
    "XP | 5,850 / 25,000",
    "Left to level 25 | 19,150 XP",
    " ",
    "Gained today | 21,525 XP",
    "Start of day | level 23",
    " ",
    "Rested XP | 6,250 XP (25.0%)",
    "Fully rested in | about 8 d 8 h",
    "You are resting.",
    " ",
    "Right-click: settings",
}, "\n"), "tooltip: lines (the next day is in the settings)")
-- Colors: labels in gold and values in white; today's XP in green, rested XP in blue.
local function rgb(c, r, g, b, msg)
    check(type(c) == "table" and c[1] == r and c[2] == g and c[3] == b,
        ("%s (expected %s %s %s, actual %s)"):format(msg, r, g, b,
            type(c) == "table" and table.concat({ tostring(c[1]), tostring(c[2]), tostring(c[3]) }, " ") or "nothing"))
end
local tipColors = W.env.GameTooltip.colors
rgb(tipColors[2].left, 1, 0.82, 0, "tooltip: gold label")
rgb(tipColors[2].right, 1, 1, 1, "tooltip: white value")
rgb(tipColors[5].right, 0.1, 0.8, 0.3, "tooltip: today's XP in green")
rgb(tipColors[8].right, 0.4, 0.6, 1, "tooltip: rested XP in blue")
rgb(tipColors[9].left, 1, 0.82, 0, "tooltip: time until fully rested, gold label")
rgb(tipColors[9].right, 0.4, 0.6, 1, "tooltip: time until fully rested in blue")
rgb(tipColors[10], 0.4, 0.6, 1, "tooltip: resting in blue")
rgb(tipColors[12], 0.5, 0.5, 0.5, "tooltip: grey hint")
W.state.xp = 6000
xpEvent(W)
contains(W.env.GameTooltip.lines, "XP | 6,000 / 25,000", "tooltip: updated while hovering")
W.bar().scripts.OnLeave(W.bar())
W.state.resting = false

-- 6. /reload the same day --------------------------------------------------------------
local saved = M.deepcopy(W.db())
local W2 = M.newWorld({ savedDB = saved, now = W.now, state = W.state })
W2.login()
eq(W2.text(), W.text(), "reload: same display")
eq(W2.db().gainedXP, saved.gainedXP, "reload: total kept")

-- 7. Login the next day ------------------------------------------------------------------
local W3 = M.newWorld({ savedDB = M.deepcopy(W.db()), now = W.now + 86400, state = W.state })
W3.login()
eq(W3.text(), "Lvl 24 — 24.0% · rested 25.0%", "next day: no gain today yet")
eq(W3.db().gainedXP, 0, "next day: total reset")
eq(W3.db().dayEnd, W3.at(2026, 12, 11, 5), "next day: lasts until the following reset")

-- 8. Daily reset during the session (05:00) ---------------------------------------------
-- Midnight no longer starts a new day.
local W4 = M.newWorld({ now = W.at(2026, 12, 9, 23, 59) })
W4.login()
eq(W4.db().dayEnd, W4.at(2026, 12, 10, 5), "reset: the day ends at the next reset")
W4.state.xp = 10000
xpEvent(W4)
W4.advance(120)
check(W4.text():find("today", 1, true) ~= nil, "reset: midnight doesn't reset today's gain")
-- Just before the reset, same day; just after, a new day without any event.
W4.now = W4.at(2026, 12, 10, 4, 59)
W4.advance(30)
check(W4.text():find("today", 1, true) ~= nil, "reset: 04:59, still the same day")
W4.advance(60)
eq(W4.db().dayEnd, W4.at(2026, 12, 11, 5), "reset: new day until the following reset")
eq(W4.text(), "Lvl 23 — 40.0%", "reset: today's gain back to zero")
W4.advance(86400)
eq(W4.db().dayEnd, W4.at(2026, 12, 12, 5), "reset: the timer is set again every day")

-- Login before the reset, after a day started the day before: same day.
local W4b = M.newWorld({ savedDB = M.deepcopy(W4.db()), now = W4.at(2026, 12, 12, 3, 0), state = W4.state })
W4b.login()
eq(W4b.db().dayEnd, W4.at(2026, 12, 12, 5), "reset: login at 03:00, previous day still running")

-- Without the game's reset information: back to midnight.
local W4c = M.newWorld({ noResetApi = true, now = W.at(2026, 12, 9, 23, 59) })
W4c.login()
eq(W4c.db().dayEnd, W4c.at(2026, 12, 10, 0), "no reset API: the day ends at midnight")
W4c.slash("diag")
contains(lastDiag(W4c), "Day start (GetSecondsUntilDailyReset): |cffff3333PROBLEM|r (function missing: using midnight, next at 00:00", "no reset API: diag")

-- 9. /dxp, /dxp reset, /dxp diag ---------------------------------------------------------
W.slash("")
contains(W.lastPrints(4), "|cff1acc4dDailyXPBar|r: Lvl 24 — 24.0% (+1 lvl today)", "/dxp: summary")
contains(W.lastPrints(4), "Gained today: 21,675 XP (start of day: level 23)", "/dxp: gained today")
contains(W.lastPrints(4), "New day at 05:00", "/dxp: next reset time")
contains(W.lastPrints(4), "Commands: /dxp config, /dxp reset, /dxp diag, /dxp off, /dxp on", "/dxp: help")
W.slash(" RESET ")
eq(W.text(), "Lvl 24 — 24.0% · rested 25.0%", "/dxp reset: gain back to zero")
eq(W.db().gainedXP, 0, "/dxp reset: total back to zero")
contains(W.lastPrints(1), "today's starting point set to the current state.", "/dxp reset: message")
W.slash("diag")
local diag = lastDiag(W)
eq(diag[1], "|cff1acc4dDailyXPBar|r: diagnostics (version test)", "diag: header with the version")
for _, line in ipairs(diag) do check(not line:find("PROBLEM", 1, true), "diag: " .. line) end
contains(diag, "XP (UnitXP / UnitXPMax): |cff33ff33OK|r (6,000 / 25,000)", "diag: XP")
contains(diag, "Rested XP (GetXPExhaustion): |cff33ff33OK|r (6,250)", "diag: rested")
contains(diag, "Level (UnitLevel): |cff33ff33OK|r (24, max 60)", "diag: level")
contains(diag, "Max level (IsPlayerAtEffectiveMaxLevel): |cff33ff33OK|r (no)", "diag: max level")
contains(diag, "XP disabled (IsXPUserDisabled): |cff33ff33OK|r (no)", "diag: XP disabled")
contains(diag, "Blizzard bar (MainStatusTrackingBarContainer): |cff33ff33OK|r (found)", "diag: Blizzard bar")
contains(diag, "Day start (GetSecondsUntilDailyReset): |cff33ff33OK|r (daily reset, next at 05:00 (in ", "diag: day start")
contains(diag, "XP location (StatusTrackingBarInfo): |cff33ff33OK|r (main container)", "diag: XP location")
contains(diag, "Main container: |cff33ff33OK|r (XP, shown, alpha 1.0, x 364 y 0)", "diag: main container")
contains(diag, "Secondary container: |cff33ff33OK|r (nothing, shown, alpha 1.0, x 364 y 17)", "diag: secondary container")
contains(diag, "DailyXPBar: |cff33ff33OK|r (on the main container, hidden content: main container)", "diag: placement")
contains(diag, "Shown bar (main): |cff33ff33OK|r (visible, alpha 0.0 (effective 0.0), 1189 x 14, strata LOW)", "diag: main container's shown bar")
contains(diag, "Content (main): |cff33ff33OK|r (5 elements, 5 invisible, 5 hidden by DailyXPBar)", "diag: main content hidden")
contains(diag, "Content (secondary): |cff33ff33OK|r (5 elements, 0 invisible, 0 hidden by DailyXPBar)", "diag: secondary content untouched")

-- 10. Secret values ---------------------------------------------------------------------
local W5 = M.newWorld()
W5.secretFields.xp = true
W5.secretFields.rested = true
W5.login()
eq(W5.text(), "Lvl 23 — ?%", "secret: bar shows ?")
check(W5.bar():IsShown(), "secret: bar still shown")
contains(W5.printed, "compatibility problem detected, type /dxp diag", "secret: message at load")
local count = 0
for _, line in ipairs(W5.printed) do if line:find("compatibility problem", 1, true) then count = count + 1 end end
W5.fire("PLAYER_ENTERING_WORLD", false, false); W5.advance(5)
local count2 = 0
for _, line in ipairs(W5.printed) do if line:find("compatibility problem", 1, true) then count2 = count2 + 1 end end
eq(count2, count, "secret: message shown only once")
W5.slash("diag")
contains(lastDiag(W5), "XP (UnitXP / UnitXPMax): |cffff3333PROBLEM|r (secret value)", "secret: diag XP")
contains(lastDiag(W5), "Rested XP (GetXPExhaustion): |cffff3333PROBLEM|r (secret value)", "secret: diag rested")
local tip5 = W5.hover()
eq(tip5[1], "XP unreadable: type /dxp diag for details.", "secret: tooltip")
W5.slash("reset")
contains(W5.lastPrints(1), "can't reset, XP unreadable", "secret: reset refused")
-- Only rested XP unreadable: the tooltip says so, the rest is shown.
local W5r = M.newWorld()
W5r.secretFields.rested = true
W5r.login()
local tip5r = W5r.hover()
contains(tip5r, "Rested XP | unreadable", "secret rested XP: tooltip")
contains(tip5r, "XP | 9,325 / 25,000", "secret rested XP: XP still shown")

-- 11. XP disabled / max level ---------------------------------------------------------------
-- XP disabled by the player: hidden until XP is enabled again.
W.state.disabled = true
W.fire("DISABLE_XP_GAIN"); W.advance(1)
check(not W.bar():IsShown(), "XP disabled: bar hidden")
contentVisible(W, W.container(), "XP disabled: Blizzard's bar visible")
W.slash("")
contains(W.lastPrints(2), "XP not tracked (XP gain disabled).", "XP disabled: /dxp")
W.state.disabled = false
W.fire("ENABLE_XP_GAIN"); W.advance(1)
check(W.bar():IsShown(), "XP enabled again: bar shown again")

local INACTIVE = "inactive on this character: max level reached."
local function countPrinted(world, text)
    local n = 0
    for _, line in ipairs(world.printed) do if line:find(text, 1, true) then n = n + 1 end end
    return n
end

-- Max level reached during the session: Blizzard's bars come back, a message,
-- then DailyXPBar stops (UnitXPMax reads 0 at the max level).
local Wm = M.newWorld({ state = { level = 59, xp = 200000, max = 209800 } })
Wm.login()
check(Wm.bar():IsShown(), "level 59: bar shown")
contentHidden(Wm, Wm.container(), "level 59: Blizzard's XP bar invisible")
local db59 = M.deepcopy(Wm.db())
Wm.state.level, Wm.state.xp, Wm.state.max, Wm.state.atMax = 60, 0, 0, true
Wm.fire("PLAYER_LEVEL_UP", 60); Wm.fire("PLAYER_XP_UPDATE", "player"); Wm.advance(1)
check(not Wm.bar():IsShown(), "max level reached: bar hidden")
contentVisible(Wm, Wm.container(), "max level reached: Blizzard's bars back")
eq(countPrinted(Wm, INACTIVE), 1, "max level reached: one message")
-- Blizzard rearranges its bars: given back once more after its fades.
local repBarM = Wm.container().bars[W.BarsEnum.Reputation]
repBarM:SetAlpha(0)
Wm.advance(1)
eq(repBarM.alpha, 1, "max level reached: Blizzard's bars given back after the fades")
-- Then nothing: events, Blizzard's bar changes, Edit Mode and daily resets are ignored.
repBarM:SetAlpha(0)
Wm.fire("UPDATE_FACTION")
Wm.showBars(W.BarsEnum.Reputation, W.BarsEnum.None)
Wm.env.EventRegistry:TriggerEvent("EditMode.Enter")
Wm.env.EventRegistry:TriggerEvent("EditMode.Exit")
Wm.advance(3 * 86400)
eq(repBarM.alpha, 0, "asleep: Blizzard's bars left alone")
check(not Wm.bar():IsShown(), "asleep: bar stays hidden")
local registered, pending = 0, 0
for _, frames in pairs(Wm.eventFrames) do registered = registered + #frames end
for _, t in ipairs(Wm.timers) do if not t.cancelled then pending = pending + 1 end end
eq(registered, 0, "asleep: no event registered")
eq(pending, 0, "asleep: no timer left")
eq(countPrinted(Wm, INACTIVE), 1, "asleep: no other message")
-- Commands: only the settings and the diagnostics still work.
Wm.slash("")
contains(Wm.lastPrints(1), INACTIVE, "asleep: /dxp")
Wm.slash("reset")
contains(Wm.lastPrints(1), INACTIVE, "asleep: /dxp reset")
eq(Wm.db().startXP, db59.startXP, "asleep: /dxp reset leaves the data alone")
Wm.slash("on")
contains(Wm.lastPrints(1), INACTIVE, "asleep: /dxp on")
check(not Wm.bar():IsShown(), "asleep: /dxp on doesn't show the bar")
Wm.slash("config")
eq(Wm.openedCategory, Wm.registeredCategory:GetID(), "asleep: /dxp config opens the settings")
Wm.slash("diag")
contains(lastDiag(Wm), "Max level (IsPlayerAtEffectiveMaxLevel): |cff33ff33OK|r (yes)", "asleep: diag max level")
contains(lastDiag(Wm), "DailyXPBar: |cff33ff33OK|r (inactive (max level reached))", "asleep: diag")

-- Logging in at the max level: Blizzard's bars never touched, no message, no data.
local Wl = M.newWorld({ contentAlphaAtLogin = 0.42, mainShows = W.BarsEnum.None,
    state = { level = 60, xp = 0, max = 0, atMax = true } })
Wl.login()
Wl.advance(3 * 86400)
check(not Wl.bar():IsShown(), "login at max level: bar hidden")
for _, c in ipairs({ Wl.container(), Wl.secondary() }) do
    local a = Wl.contentAlphas(c)
    check(a.frame == 0.42 and a.rep == 0.42 and a.xp == 0.42 and a.divider == 0.42,
        "login at max level: Blizzard's bars never touched")
end
eq(#Wl.printed, 0, "login at max level: no message")
eq(next(Wl.db()), nil, "login at max level: no data saved")
Wl.slash("")
contains(Wl.lastPrints(1), INACTIVE, "login at max level: /dxp")

-- Max level only known on the second pass when entering the world: Blizzard's
-- bars given back, without the message meant for reaching the max level.
local Wl2 = M.newWorld({ state = { level = 60, xp = 0, max = 209800, atMax = false } })
Wl2.fire("ADDON_LOADED", "DailyXPBar")
Wl2.fire("PLAYER_LOGIN")
Wl2.fire("PLAYER_ENTERING_WORLD", true, false)
contentHidden(Wl2, Wl2.container(), "max level known late: Blizzard's XP bar hidden at first")
Wl2.state.atMax = true
Wl2.advance(5)
check(not Wl2.bar():IsShown(), "max level known late: bar hidden")
contentVisible(Wl2, Wl2.container(), "max level known late: Blizzard's bars given back")
eq(countPrinted(Wl2, INACTIVE), 0, "max level known late: no message")

-- At the max level, a compatibility problem doesn't matter: no message at login.
local Ws = M.newWorld({ state = { level = 60, atMax = true } })
Ws.secretFields.xp = true
Ws.login()
eq(#Ws.printed, 0, "max level, secret XP: no compatibility message")

-- Without IsPlayerAtEffectiveMaxLevel: level compared with GetMaxLevelForPlayerExpansion.
local W6 = M.newWorld({ noAtMaxApi = true, state = { level = 60, maxLevel = 60 } })
W6.login()
check(not W6.bar():IsShown(), "max level (GetMaxLevelForPlayerExpansion fallback): bar hidden")
W6.slash("")
contains(W6.lastPrints(1), INACTIVE, "max level (GetMaxLevelForPlayerExpansion fallback): inactive")

-- UnitXPMax reading 0 for a moment when entering the world isn't the max level.
local Wt = M.newWorld({ state = { level = 30, xp = 0, max = 0 } })
Wt.fire("ADDON_LOADED", "DailyXPBar")
Wt.fire("PLAYER_LOGIN")
Wt.fire("PLAYER_ENTERING_WORLD", true, false)
check(not Wt.bar():IsShown(), "XP max at 0 when entering the world: bar hidden for now")
Wt.state.xp, Wt.state.max = 1000, 30000
Wt.advance(5)
check(Wt.bar():IsShown(), "XP max at 0 when entering the world: bar shown on the second pass")
eq(countPrinted(Wt, INACTIVE), 0, "XP max at 0 when entering the world: not inactive")

-- 12. Edit Mode: DailyXPBar stays shown, Blizzard's bar stays invisible ------------------------
-- Blizzard rearranges its bars when Edit Mode opens and closes: each signal
-- (EventRegistry, EditModeManagerFrame) makes DailyXPBar hide them again.
local xpBarW = W.container().bars[W.BarsEnum.Experience]
for _, step in ipairs({
    { "Edit Mode open (EventRegistry)", function() W.env.EventRegistry:TriggerEvent("EditMode.Enter") end },
    { "Edit Mode closed (EventRegistry)", function() W.env.EventRegistry:TriggerEvent("EditMode.Exit") end },
    { "Edit Mode open (EditModeManagerFrame)", function() W.env.EditModeManagerFrame:Show() end },
    { "Edit Mode closed (EditModeManagerFrame)", function() W.env.EditModeManagerFrame:Hide() end },
}) do
    xpBarW:SetAlpha(1)
    step[2]()
    W.advance(2)
    check(W.bar():IsShown(), step[1] .. ": DailyXPBar shown")
    contentHidden(W, W.container(), step[1] .. ": Blizzard's bar invisible")
end

-- 13. Tracked reputation: in Forever, it takes the main container and XP moves
--     to the secondary container ---------------------------------------------------------
local E = W.BarsEnum
W.showBars(E.Reputation, E.Experience)
eq(W.bar().points[1][2], W.secondary(), "reputation: DailyXPBar follows XP into the secondary container")
contentVisible(W, W.container(), "reputation: reputation bar visible in the main container")
contentHidden(W, W.secondary(), "reputation: Blizzard's XP bar invisible")
check(W.bar():IsShown(), "reputation: DailyXPBar shown")
W.slash("diag")
contains(lastDiag(W), "XP location (StatusTrackingBarInfo): |cff33ff33OK|r (secondary container)", "reputation: diag")
-- Blizzard transition (fades): for a moment, no container shows XP.
W.showBars(E.None, E.None)
eq(W.bar().points[1][2], W.secondary(), "transition: DailyXPBar stays put")
check(W.bar():IsShown(), "transition: DailyXPBar still shown")
-- Reputation no longer tracked: XP is back in the main container.
W.showBars(E.Experience, E.None)
eq(W.bar().points[1][2], W.container(), "untracked: DailyXPBar back in the main container")
contentHidden(W, W.container(), "untracked: Blizzard's XP bar invisible")
contentVisible(W, W.secondary(), "untracked: secondary container restored")

-- XP left out by Blizzard: reputation takes the main container and XP is shown
-- nowhere. DailyXPBar goes on the empty container without hiding anything.
W.showBars(E.Reputation, E.None)
eq(W.bar().points[1][2], W.secondary(), "XP left out: DailyXPBar on the empty container")
eq(W.bar().points[1][3], "BOTTOMLEFT", "XP left out: on the container, not above")
contentVisible(W, W.container(), "XP left out: reputation visible")
contentVisible(W, W.secondary(), "XP left out: nothing hidden")
check(W.bar():IsShown(), "XP left out: DailyXPBar shown")
W.slash("diag")
contains(lastDiag(W), "XP location (StatusTrackingBarInfo): |cff33ff33OK|r (not shown by Blizzard)", "XP left out: diag")
contains(lastDiag(W), "Main container: |cff33ff33OK|r (reputation, shown", "XP left out: diag main container")
contains(lastDiag(W), "DailyXPBar: |cff33ff33OK|r (on the secondary container, hidden content: none)", "XP left out: diag placement")

-- Both containers busy (reputation + honor): above the secondary one.
W.showBars(E.Reputation, E.Honor)
eq(W.bar().points[1][3], "TOPLEFT", "containers busy: DailyXPBar above")
eq(W.bar().points[1][2], W.secondary(), "containers busy: above the secondary container")
eq(W.bar().height, 18.7, "containers busy: 110% of the bars")
contentVisible(W, W.container(), "containers busy: reputation visible")
contentVisible(W, W.secondary(), "containers busy: honor visible")
W.slash("diag")
contains(lastDiag(W), "DailyXPBar: |cff33ff33OK|r (above the secondary container, hidden content: none)", "containers busy: diag placement")

-- Safety net: bars changed without the hook, caught by UPDATE_FACTION.
W.showBars(E.Experience, E.None)
W.container().shownBarIndex, W.secondary().shownBarIndex = E.Reputation, E.Experience
W.fire("UPDATE_FACTION"); W.advance(1)
eq(W.bar().points[1][2], W.secondary(), "UPDATE_FACTION: DailyXPBar moved")
contentVisible(W, W.container(), "UPDATE_FACTION: reputation visible")
W.showBars(E.Experience, E.None)
eq(W.bar().points[1][2], W.container(), "back to normal: main container")
contentHidden(W, W.container(), "back to normal: Blizzard's XP bar invisible")
containersUntouched(W, "reputation")

-- /dxp off and /dxp on: compare with Blizzard's original display.
W.slash("off")
check(not W.bar():IsShown(), "/dxp off: DailyXPBar hidden")
contentVisible(W, W.container(), "/dxp off: Blizzard's bar restored")
contains(W.lastPrints(1), "disabled until /dxp on", "/dxp off: message")
xpEvent(W)
check(not W.bar():IsShown(), "/dxp off: stays hidden after an XP gain")
W.slash("diag")
contains(lastDiag(W), "DailyXPBar: |cff33ff33OK|r (disabled (/dxp on to re-enable)", "/dxp off: diag")
contains(lastDiag(W), "Content (main): |cff33ff33OK|r (5 elements, 0 invisible, 0 hidden by DailyXPBar)", "/dxp off: diag content restored")
W.slash("on")
check(W.bar():IsShown(), "/dxp on: DailyXPBar shown again")
contentHidden(W, W.container(), "/dxp on: Blizzard's bar invisible again")
contains(W.lastPrints(1), "re-enabled", "/dxp on: message")

-- Reputation already tracked at login.
local W12 = M.newWorld({ mainShows = E.Reputation, secondaryShows = E.Experience })
W12.login()
eq(W12.bar().points[1][2], W12.secondary(), "reputation at login: on the secondary container")
contentVisible(W12, W12.container(), "reputation at login: reputation visible")
contentHidden(W12, W12.secondary(), "reputation at login: Blizzard's XP invisible")

-- Game launched without a tracked reputation, then a reputation tracked (bug
-- seen in game): at launch, the alpha of the container's elements reads 0;
-- "restoring" it left the reputation invisible.
local W14 = M.newWorld({ contentAlphaAtLogin = 0 })
W14.login()
contentHidden(W14, W14.container(), "launch without reputation: Blizzard's XP invisible")
W14.showBars(E.Reputation, E.Experience)
contentVisible(W14, W14.container(), "launch without reputation: reputation visible once tracked")
contentHidden(W14, W14.secondary(), "launch without reputation: Blizzard's XP invisible in the secondary")
W14.showBars(E.Experience, E.None)
W14.showBars(E.Reputation, E.Experience)
contentVisible(W14, W14.container(), "launch without reputation: reputation visible when tracked again")

-- Other code sets the reputation bar to 0: DailyXPBar sets it back to 1 on the
-- next update.
local repBar = W14.container().bars[E.Reputation]
repBar:SetAlpha(0)
W14.fire("UPDATE_FACTION"); W14.advance(1)
contentVisible(W14, W14.container(), "other code: reputation visible again")

-- Blizzard's information missing: fall back to the main container.
local W13 = M.newWorld({ noBarInfo = true })
W13.login()
eq(W13.bar().points[1][2], W13.container(), "no StatusTrackingBarInfo: on the main container")
contains(W13.printed, "compatibility problem detected", "no StatusTrackingBarInfo: message at load")
W13.slash("diag")
contains(lastDiag(W13), "XP location (StatusTrackingBarInfo): |cffff3333PROBLEM|r (information missing)", "no StatusTrackingBarInfo: diag")

-- 14. Blizzard's bar not found ----------------------------------------------------------
local W7 = M.newWorld({ noContainer = true })
W7.login()
check(W7.bar():IsShown(), "no Blizzard bar: bar shown")
eq(W7.bar().points[1][1], "BOTTOM", "no Blizzard bar: bottom center")
eq(W7.bar().width, 800, "no Blizzard bar: default width")
contains(W7.printed, "compatibility problem detected", "no Blizzard bar: message at load")
W7.slash("diag")
contains(lastDiag(W7), "Blizzard bar (MainStatusTrackingBarContainer): |cffff3333PROBLEM|r (not found)", "no Blizzard bar: diag")
contains(lastDiag(W7), "DailyXPBar: |cff33ff33OK|r (fallback position (bottom of the screen), hidden content: none)", "no Blizzard bar: diag placement")

-- 15. Event unknown to the client ---------------------------------------------------------
local ok, err = pcall(function()
    local W8 = M.newWorld({ unknownEvents = { DISABLE_XP_GAIN = true, ENABLE_XP_GAIN = true } })
    W8.login()
    return W8
end)
check(ok, "unknown event: the addon still loads (" .. tostring(err) .. ")")

-- 16. Rounding ------------------------------------------------------------------------------
local W9 = M.newWorld({ state = { xp = 24999, max = 25000 } })
W9.login()
eq(W9.text(), "Lvl 23 — 99.9%", "rounding: never 100.0% before the level")
local W10 = M.newWorld({ state = { xp = 1234567, max = 2000000 } })
W10.login()
local tip10 = W10.hover()
eq(tip10[2], "XP | 1,234,567 / 2,000,000", "thousands separator")

-- 17. Inconsistent data at login (restored character) -------------------------------------
local W11 = M.newWorld({ savedDB = { dayEnd = W.at(2026, 12, 10, 5), startLevel = 30, startXP = 100,
    gainedXP = 500, lastLevel = 30, lastXP = 600, lastMaxXP = 30000 } })
W11.login()
eq(W11.db().startLevel, 23, "inconsistent: new starting point")
eq(W11.db().gainedXP, 0, "inconsistent: total back to zero")

-- 18. Color settings (Options > AddOns > DailyXPBar) ----------------------------------------
local W15 = M.newWorld()
W15.login()
local col = W15.colors()
color(col.before, 0.58, 0.00, 0.55, 1, "colors: purple by default")
color(col.today, 0.10, 0.80, 0.30, 1, "colors: green by default")
color(col.rested, 0.00, 0.39, 0.88, 0.45, "colors: translucent blue by default")
color(col.background, 0, 0, 0, 0.5, "colors: semi-transparent background by default")
color(col.text, 1, 1, 1, 1, "colors: white text by default")
for _, variable in ipairs({ "DAILYXPBAR_COLOR_TEXT", "DAILYXPBAR_COLOR_BEFORE", "DAILYXPBAR_COLOR_TODAY",
                            "DAILYXPBAR_COLOR_RESTED", "DAILYXPBAR_COLOR_BACKGROUND" }) do
    local s = W15.settings[variable]
    check(s ~= nil and s.swatch ~= nil and s.callback ~= nil, "settings: " .. variable .. " with a color picker")
end
eq(W15.settings.DAILYXPBAR_COLOR_TODAY.name, "XP gained today", "settings: English name")
eq(W15.settings.DAILYXPBAR_COLOR_TODAY.swatch.tooltip, "XP gained since the daily reset.", "settings: English tooltip")
eq(W15.registeredCategory and W15.registeredCategory.name, "DailyXPBar", "settings: Options > AddOns > DailyXPBar category")
eq(W15.env.DailyXPBarSettings.colorToday, "ff1acc4d", "settings: default value saved")

-- The player picks a color: the bar changes at once, the zone keeps its transparency.
W15.settings.DAILYXPBAR_COLOR_TODAY:SetValue("ffffcc00")
color(W15.colors().today, 1, 0.8, 0, 1, "settings: new color applied live")
W15.settings.DAILYXPBAR_COLOR_RESTED:SetValue("ffff0000")
color(W15.colors().rested, 1, 0, 0, 0.45, "settings: rested keeps its transparency")
W15.settings.DAILYXPBAR_COLOR_BACKGROUND:SetValue("00336699") -- the format's alpha is ignored
color(W15.colors().background, 0.2, 0.4, 0.6, 0.5, "settings: background keeps its transparency")
W15.settings.DAILYXPBAR_COLOR_TEXT:SetValue("ffffcc00")
color(W15.colors().text, 1, 0.8, 0, 1, "settings: text color applied live")
eq(W15.settings.DAILYXPBAR_COLOR_TEXT.swatch.tooltip, "Color of the text of the bar.", "settings: text color explained")

-- Colors are kept on the next launch (account-wide settings).
local W16 = M.newWorld({ savedSettings = M.deepcopy(W15.env.DailyXPBarSettings) })
W16.login()
color(W16.colors().today, 1, 0.8, 0, 1, "settings: color kept on the next launch")
color(W16.colors().text, 1, 0.8, 0, 1, "settings: text color kept on the next launch")

-- A damaged value goes back to the default color.
local W17 = M.newWorld({ savedSettings = { colorBefore = "not a color", colorToday = 42, colorText = "red" } })
W17.login()
color(W17.colors().before, 0.58, 0.00, 0.55, 1, "settings: damaged value replaced by the default purple")
eq(W17.env.DailyXPBarSettings.colorToday, "ff1acc4d", "settings: damaged value fixed in the settings")
color(W17.colors().text, 1, 1, 1, 1, "settings: damaged text color back to white")

-- /dxp config opens the category.
W15.slash("config")
eq(W15.openedCategory, W15.registeredCategory:GetID(), "/dxp config: opens Options > AddOns > DailyXPBar")
W15.slash("diag")
contains(lastDiag(W15), "Settings menu (Settings): |cff33ff33OK|r (Options > AddOns > DailyXPBar)", "diag: settings menu")

-- Right-click on the bar: opens the settings; left-click: nothing.
W15.openedCategory = nil
W15.bar().scripts.OnMouseUp(W15.bar(), "LeftButton")
eq(W15.openedCategory, nil, "left-click: doesn't open the settings")
W15.bar().scripts.OnMouseUp(W15.bar(), "RightButton")
eq(W15.openedCategory, W15.registeredCategory:GetID(), "right-click: opens Options > AddOns > DailyXPBar")
-- Opening refused by the game (in combat, for instance): a message instead of an error.
W15.env.Settings.OpenToCategory = function() error("blocked") end
W15.bar().scripts.OnMouseUp(W15.bar(), "RightButton")
contains(W15.lastPrints(1), "can't open the settings menu right now", "right-click refused: message")

-- The panel starts with the time of the next day, computed each time it shows,
-- then the colors under their header.
eq(table.concat(W15.panelRows(), " | "), "# New day at 05:00 (in 13 h 59 min) | "
    .. "# Bar | Theme | Text: percentage | Text: XP | Text: XP left | Text only on hover | Text size | Font | "
    .. "Ticks | Height of the bar | # Colors | "
    .. "Text | XP before today | XP gained today | Rested XP | Background (still to earn) | Background opacity",
    "settings panel: rows")
eq(W15.panelHeaderTooltip(1), "Today's XP is counted from the daily server reset, at the time given by the game, "
    .. "or from midnight if the game doesn't give it.", "settings panel: next day explained")
W15.advance(3600)
eq(W15.panelRows()[1], "# New day at 05:00 (in 12 h 59 min)", "settings panel: next day up to date when shown")

-- Without the game's section headers, or if they fail: the colors alone.
local W15b = M.newWorld({ noSectionHeaders = true })
W15b.login()
eq(table.concat(W15b.panelRows(), " | "), "Theme | Text: percentage | Text: XP | Text: XP left | Text only on hover | "
    .. "Text size | Font | Ticks | Height of the bar | "
    .. "Text | XP before today | XP gained today | Rested XP | Background (still to earn) | Background opacity",
    "settings panel without headers: the settings alone")
local W15c = M.newWorld()
W15c.env.CreateSettingsListSectionHeaderInitializer = function() error("broken") end
W15c.login()
eq(#W15c.panelRows(), 15, "settings panel, headers failing: settings still there")
W15c.slash("diag")
contains(lastDiag(W15c), "Settings menu (Settings): |cff33ff33OK|r", "settings panel, headers failing: diag OK")

-- Without the Settings API: default colors, a clear message, the addon works.
local W18 = M.newWorld({ noSettingsApi = true })
W18.login()
check(W18.bar():IsShown(), "no settings: bar shown")
color(W18.colors().today, 0.10, 0.80, 0.30, 1, "no settings: default colors")
W18.slash("config")
contains(W18.lastPrints(1), "settings menu unavailable", "no settings: /dxp config explains")
W18.slash("diag")
contains(lastDiag(W18), "Settings menu (Settings): |cffff3333PROBLEM|r (Settings API missing)", "no settings: diag")

-- 19. Ticks every 10%: discreet, below the text, following the width ------------------------
local W19 = M.newWorld()
W19.login()
eq(#W19.ticks(), 0, "ticks: none before the bar has a size")
W19.resize(1000)
local ticks = W19.ticks()
eq(#ticks, 9, "ticks: 9 lines for 10 segments")
check(W19.bar().children[4].level > W19.bar().children[3].level, "ticks: above the fills")
eq(ticks[1].layer, "ARTWORK", "ticks: below the text (OVERLAY layer)")
color(ticks[1].color, 1, 1, 1, 0.25, "ticks: translucent white")
W19.resize(1000)
local function tickX(tick) return tick.points[1] and tick.points[1][4] end
eq(tickX(ticks[1]), 100, "ticks: 10% of 1000")
eq(tickX(ticks[5]), 500, "ticks: 50% of 1000")
eq(tickX(ticks[9]), 900, "ticks: 90% of 1000")
eq(#ticks[1].points, 2, "ticks: full height (top and bottom)")
eq(ticks[1].width, 1, "ticks: 1 thick without PixelUtil")
W19.resize(500)
eq(tickX(ticks[3]), 150, "ticks: follow a width change")
-- A new update without a size change doesn't move anything.
ticks[3].points = {}
W19.fire("PLAYER_XP_UPDATE", "player"); W19.advance(1)
eq(#ticks[3].points, 0, "ticks: no needless repositioning")

-- 20. French client: same texts as before the English version ------------------------------
local F = M.newWorld({ locale = "frFR" })
F.login()
eq(F.text(), "Niv 23 — 37,3 %", "frFR: login text")
F.state.xp, F.state.rested = 12345, 6250
xpEvent(F)
eq(F.text(), "Niv 23 — 49,3 % (+12,0 % aujourd'hui) · repos 25,0 %", "frFR: gain and rested")
F.state.resting = true
local ftip = F.hover()
eq(table.concat(ftip, "\n"), table.concat({
    "Niveau 23 | 49,3 %",
    "XP | 12 345 / 25 000",
    "Reste avant le niveau 24 | 12 655 XP",
    " ",
    "Gagné aujourd'hui | 3 020 XP",
    "Début de journée | niveau 23",
    " ",
    "XP de repos | 6 250 XP (25,0 %)",
    "Repos plein dans | 8 j 8 h environ",
    "Vous vous reposez.",
    " ",
    "Clic droit : configuration",
}, "\n"), "frFR: tooltip")
F.bar().scripts.OnLeave(F.bar())
F.state.xp, F.state.level = 1000, 24
F.fire("PLAYER_LEVEL_UP", 24); xpEvent(F)
eq(F.text(), "Niv 24 — 4,0 % (+1 niv aujourd'hui) · repos 25,0 %", "frFR: level up")
F.slash("")
contains(F.lastPrints(4), "|cff1acc4dDailyXPBar|r : Niv 24 — 4,0 % (+1 niv aujourd'hui)", "frFR: /dxp summary")
contains(F.lastPrints(4), "Gagné aujourd'hui : 16 675 XP (début de journée : niveau 23)", "frFR: /dxp gained")
contains(F.lastPrints(4), "Nouvelle journée à 05:00 (dans 13 h 59 min)", "frFR: /dxp next reset")
contains(F.lastPrints(4), "Commandes : /dxp config, /dxp reset, /dxp diag, /dxp off, /dxp on", "frFR: /dxp help")
eq(table.concat(F.panelRows(), " | "), "# Nouvelle journée à 05:00 (dans 13 h 59 min) | # Barre | Thème | "
    .. "Texte : pourcentage | Texte : XP | Texte : XP restante | Texte seulement au survol | Taille du texte | "
    .. "Police | Graduations | Hauteur de la barre | # Couleurs | "
    .. "Texte | XP avant aujourd'hui | XP gagnée aujourd'hui | XP de repos | Fond (reste à gagner) | Opacité du fond",
    "frFR: settings panel")
eq(F.panelHeaderTooltip(1), "L'XP du jour est comptée depuis le reset quotidien du serveur, à l'heure donnée par le jeu, "
    .. "ou depuis minuit si le jeu ne la donne pas.", "frFR: settings next day tooltip")
F.slash("diag")
local fdiag = lastDiag(F)
eq(fdiag[1], "|cff1acc4dDailyXPBar|r : diagnostic (version test)", "frFR: diag header")
contains(fdiag, "XP de repos (GetXPExhaustion) : |cff33ff33OK|r (6 250)", "frFR: diag rested")
contains(fdiag, "Début de journée (GetSecondsUntilDailyReset) : |cff33ff33OK|r (reset quotidien, prochain à 05:00", "frFR: diag day start")
contains(fdiag, "Conteneur principal : |cff33ff33OK|r (XP, affiché, transparence 1,0, x 364 y 0)", "frFR: diag main container")
contains(fdiag, "Barre affichée (principal) : |cff33ff33OK|r (visible, transparence 0,0 (effective 0,0), 1189 x 14, strate LOW)", "frFR: diag shown bar")
contains(fdiag, "Contenu (principal) : |cff33ff33OK|r (5 éléments, 5 invisibles, 5 masqués par DailyXPBar)", "frFR: diag content")
contains(fdiag, "DailyXPBar : |cff33ff33OK|r (sur le conteneur principal, contenu masqué : conteneur principal)", "frFR: diag placement")
eq(F.settings.DAILYXPBAR_COLOR_TODAY.name, "XP gagnée aujourd'hui", "frFR: settings name")
eq(F.settings.DAILYXPBAR_COLOR_TODAY.swatch.tooltip, "XP gagnée depuis le reset quotidien.", "frFR: settings tooltip")
local F2 = M.newWorld({ locale = "frFR" })
F2.secretFields.xp = true
F2.login()
eq(F2.text(), "Niv 23 — ? %", "frFR: unreadable XP")
contains(F2.printed, "problème de compatibilité détecté, tapez /dxp diag pour le détail.", "frFR: startup message")

-- Any other client language falls back to English.
local G = M.newWorld({ locale = "deDE" })
G.login()
eq(G.text(), "Lvl 23 — 37.3%", "deDE: English texts")

-- 21. Translations: same keys and same placeholders as English --------------------------------
local function loadLocale(file, locale, base)
    local env = setmetatable({ GetLocale = function() return locale end }, { __index = _G })
    local ns = { L = base }
    M.loadAddonFile(ADDON_DIR .. "/Locales/" .. file, env, ns)
    return ns.L
end
local function placeholders(text)
    local out = {}
    for spec in text:gmatch("%%[-%d.]*[%a%%]") do
        if spec ~= "%%" then out[#out + 1] = spec end
    end
    return table.concat(out, " ")
end
local en = loadLocale("enUS.lua", "enUS")
local fr = loadLocale("frFR.lua", "frFR", {})
for key, text in pairs(en) do
    if fr[key] == nil then
        check(false, "frFR: missing key " .. key)
    else
        eq(placeholders(fr[key]), placeholders(text), "frFR: same placeholders for " .. key)
    end
end
for key in pairs(fr) do
    check(en[key] ~= nil, "frFR: key unknown in English " .. key)
end

-- 22. Icon of the AddOns list (## IconTexture): a TGA of the addon folder ----------------------
local iconPath
for line in io.lines(ADDON_DIR .. "/DailyXPBar.toc") do
    iconPath = iconPath or line:match("^## IconTexture:%s*Interface\\AddOns\\DailyXPBar\\(.-)%s*$")
end
check(iconPath ~= nil, "icon: ## IconTexture in the addon folder")
local iconFile = iconPath and io.open(ADDON_DIR .. "/" .. iconPath:gsub("\\", "/") .. ".tga", "rb")
check(iconFile ~= nil, "icon: TGA file present")
if iconFile then
    local header = iconFile:read(18)
    iconFile:close()
    eq(header:byte(3), 2, "icon: uncompressed true-color TGA")
    eq(("%dx%d"):format(header:byte(13) + header:byte(14) * 256, header:byte(15) + header:byte(16) * 256),
        "64x64", "icon: 64 x 64")
    eq(header:byte(17), 32, "icon: 32 bits, with transparency")
end

-- 23. XP pace: XP gained over the last 30 minutes of play, AFK time excluded ------------------
local T0 = W.at(2026, 12, 9, 15, 0) -- login time of a new world
local function goTo(world, t) world.advance(t - world.now) end
local function closeTo(actual, expected, msg)
    check(type(actual) == "number" and math.abs(actual - expected) < 0.01,
        ("%s (expected %s, actual %s)"):format(msg, tostring(expected), tostring(actual)))
end
-- Pace lines of the tooltip (English or French), joined by " ; ".
local function paceLines(world)
    local out = {}
    for _, line in ipairs(world.hover()) do
        if line:find("^Pace") or line:find("^Rythme") or line:find("^Level %d+ in |")
                or line:find("^Niveau %d+ dans |") then
            out[#out + 1] = line
        end
    end
    world.bar().scripts.OnLeave(world.bar())
    return table.concat(out, " ; ")
end

eq(W.ns.fmtDuration(5520), "1 h 32 min", "duration: hours and minutes")
eq(W.ns.fmtDuration(2535), "42 min", "duration: minutes only")
eq(W.ns.fmtDuration(10), "1 min", "duration: at least one minute")
eq(W.ns.fmtDuration(86369), "23 h 59 min", "duration: hours up to a day")
eq(W.ns.fmtDuration(86370), "1 d 0 h", "duration: days from a day on, rounded to the hour")
eq(W.ns.fmtDuration(2 * 86400 + 3 * 3600 + 1799), "2 d 3 h", "duration: days and hours, rounded down")
eq(W.ns.fmtDuration(2 * 86400 + 3 * 3600 + 1800), "2 d 4 h", "duration: days and hours, rounded up")

-- The play clock starts at login; the pace needs 5 minutes of play.
local P = M.newWorld()
P.login()
goTo(P, T0 + 60)
P.state.xp = 9325 + 3150
xpEvent(P)
eq(paceLines(P), "", "pace: nothing before 5 minutes of play")
goTo(P, T0 + 630)
eq(paceLines(P), "Pace (last 10 min) | 18,000 XP/h ; Level 24 in | about 42 min",
    "pace: measured over the play time so far")
local tipP = P.hover()
eq(tipP[6], "Start of day | level 23", "pace: after today's block")
eq(tipP[7], " ", "pace: its own block")
eq(tipP[8], "Pace (last 10 min) | 18,000 XP/h", "pace: first pace line")
eq(tipP[10], " ", "pace: block closed")
eq(tipP[11], "Rested XP | none", "pace: rested XP after the pace")
P.bar().scripts.OnLeave(P.bar())

-- AFK: the play clock stops, then starts again.
P.setAFK(true)
goTo(P, T0 + 630 + 3600)
eq(paceLines(P), "Pace (last 10 min) | 17,991 XP/h ; Level 24 in | about 42 min",
    "AFK: the time away doesn't lower the pace")
P.setAFK(false)
P.advance(1)
closeTo(P.db().playTime, 630.3, "AFK: the hour away isn't play time")
-- Group members going AFK don't matter.
local timersBefore = #P.timers
P.fire("PLAYER_FLAGS_CHANGED", "party1")
eq(#P.timers, timersBefore, "AFK: other units' flags ignored")

-- The window slides: after 30 minutes of play, the first gain (at 60.3 s of
-- play) drops out. Play clock c = real time T0 + 3600 + c.
goTo(P, T0 + 3600 + 1850)
eq(paceLines(P), "Pace (last 30 min) | 6,300 XP/h ; Level 24 in | about 1 h 59 min",
    "window: 30 minutes at most")
goTo(P, T0 + 3600 + 1870)
eq(paceLines(P), "Pace (last 30 min) | no XP", "window: no XP in the last 30 minutes, no estimate")
P.state.xp = P.state.xp + 1000
xpEvent(P)
eq(#P.db().recentGains, 1, "window: gains out of the window dropped from the saved data")
eq(P.db().recentGains[1].at, 1870, "window: gain recorded at the play clock time, to the second")
eq(P.db().recentGains[1].xp, 1000, "window: gain recorded")

-- /reload or logout: the clock is saved and the window carries on, offline time
-- not counted.
goTo(P, T0 + 3600 + 1900.4)
local savedP = P.logout()
eq(savedP.playTime, 1900, "logout: play clock saved, to the second")
local P2 = M.newWorld({ savedDB = savedP, now = P.now + 8 * 3600, state = P.state })
P2.login()
eq(paceLines(P2), "Pace (last 30 min) | 2,000 XP/h ; Level 24 in | about 5 h 46 min",
    "logout: pace kept the next session")

-- XP found at login (game crash, addon disabled): counted today, not in the pace.
local P3 = M.newWorld({ savedDB = savedP, now = P.now + 600,
    state = { xp = P.state.xp + 5000, level = 23, max = 25000 } })
P3.login()
eq(P3.db().gainedXP, savedP.gainedXP + 5000, "XP found at login: counted today")
eq(#P3.db().recentGains, 1, "XP found at login: not in the pace")
eq(paceLines(P3), "Pace (last 30 min) | 2,000 XP/h ; Level 24 in | about 3 h 16 min",
    "XP found at login: pace unchanged")
P3.state.xp = P3.state.xp + 500
xpEvent(P3)
eq(#P3.db().recentGains, 2, "XP found at login: the next gains count")

-- XP disabled: the play clock stops too.
local Q = M.newWorld()
Q.login()
goTo(Q, T0 + 300)
Q.state.disabled = true
Q.fire("DISABLE_XP_GAIN")
goTo(Q, T0 + 300 + 3600)
Q.state.disabled = false
Q.fire("ENABLE_XP_GAIN")
Q.advance(1)
closeTo(Q.db().playTime, 300.3, "XP disabled: not play time")

-- Without UnitIsAFK: the clock always runs, and /dxp diag says so.
local Q2 = M.newWorld({ noAfkApi = true })
Q2.login()
goTo(Q2, T0 + 400)
Q2.state.xp = 9325 + 1000
xpEvent(Q2)
eq(paceLines(Q2), "Pace (last 6 min) | 8,978 XP/h ; Level 24 in | about 1 h 38 min",
    "no UnitIsAFK: pace still shown, rounded to the nearest XP")
Q2.slash("diag")
contains(lastDiag(Q2), "AFK (UnitIsAFK): |cffff3333PROBLEM|r (function missing)", "no UnitIsAFK: diag")
P.slash("diag")
contains(lastDiag(P), "AFK (UnitIsAFK): |cff33ff33OK|r (no)", "diag: AFK")

-- Max level: no play clock, nothing saved.
local Q3 = M.newWorld({ state = { level = 60, xp = 0, max = 0, atMax = true } })
Q3.login()
Q3.setAFK(true)
Q3.advance(3600)
eq(next(Q3.logout()), nil, "max level: no pace data saved")

-- Logout before the first update (disconnected while loading): nothing saved.
local Q4 = M.newWorld()
Q4.fire("ADDON_LOADED", "DailyXPBar")
Q4.fire("PLAYER_LOGIN")
eq(next(Q4.logout()), nil, "logout while loading: no pace data saved")

-- French client.
local FP = M.newWorld({ locale = "frFR" })
FP.login()
goTo(FP, T0 + 60)
FP.state.xp = 9325 + 3150
xpEvent(FP)
goTo(FP, T0 + 630)
eq(paceLines(FP), "Rythme (10 dernières min) | 18 000 XP/h ; Niveau 24 dans | 42 min environ",
    "frFR: pace")
goTo(FP, T0 + 1850)
eq(paceLines(FP), "Rythme (30 dernières min) | 6 300 XP/h ; Niveau 24 dans | 1 h 59 min environ",
    "frFR: pace over 30 minutes")
FP.slash("diag")
contains(lastDiag(FP), "Absent (UnitIsAFK) : |cff33ff33OK|r (non)", "frFR: diag AFK")

-- 24. Rested XP: time until full while resting --------------------------------------------
-- Rested XP block of the tooltip (English or French), joined by " ; ".
local function restLines(world)
    local out, inBlock = {}, false
    for _, line in ipairs(world.hover()) do
        if line:find("^Rested XP |") or line:find("^XP de repos |") then inBlock = true end
        if line == " " then inBlock = false end
        if inBlock then out[#out + 1] = line end
    end
    world.bar().scripts.OnLeave(world.bar())
    return table.concat(out, " ; ")
end
local function setRested(world, xp)
    world.state.rested = xp
    world.fire("UPDATE_EXHAUSTION"); world.advance(1)
end

-- Without the Well Rested perk: 5% of the level per 8 hours, up to 150% of the level.
local R = M.newWorld({ state = { rested = 12500 } })
R.login()
eq(restLines(R), "Rested XP | 12,500 XP (50.0%)", "rest: no estimate outside a rest area")
R.state.resting = true
R.fire("PLAYER_UPDATE_RESTING"); R.advance(1)
eq(restLines(R), "Rested XP | 12,500 XP (50.0%) ; Fully rested in | about 6 d 16 h ; You are resting.",
    "rest: one level to go at 5% per 8 h")
setRested(R, 37498)
eq(restLines(R), "Rested XP | 37,498 XP (149.9%) ; Fully rested in | about 1 min ; You are resting.",
    "rest: 2 XP before the maximum")
setRested(R, 37499)
eq(restLines(R), "Rested XP | 37,499 XP (149.9%) ; Fully rested. ; You are resting.",
    "rest: full at 150% of the level, 1 XP of rounding")
setRested(R, 37501)
eq(restLines(R), "Rested XP | 37,501 XP (150.0%) ; Fully rested. ; You are resting.",
    "rest: full, 1 XP above the maximum")
setRested(R, 37502)
eq(restLines(R), "Rested XP | 37,502 XP (150.0%) ; You are resting.",
    "rest: above the expected maximum: no estimate")
setRested(R, 0)
eq(restLines(R), "Rested XP | none ; Fully rested in | about 10 d 0 h ; You are resting.",
    "rest: from nothing, 30 periods of 8 h")
R.slash("diag")
contains(lastDiag(R), "Rest (Well Rested perk, C_Traits): |cff33ff33OK|r (rank 0: 5.0% of the level per 8 h, maximum 150.0%)",
    "rest: diag, without the perk")
local W5rr = M.newWorld({ state = { resting = true } })
W5rr.secretFields.rested = true
W5rr.login()
eq(restLines(W5rr), "Rested XP | unreadable ; You are resting.", "rest: unreadable, no estimate")

eq(R.ns.timeToFullRest({ valid = false, rested = 100 }), nil, "rest: no estimate without the XP of the level")

-- The Well Rested perk: 4% per rank, on the speed and on the maximum. Real values
-- read in game: rank 3, level 48.
local RP = M.newWorld({ state = { level = 48, xp = 132564, max = 135100, rested = 7984, resting = true, perkRank = 3 } })
RP.login()
eq(restLines(RP), "Rested XP | 7,984 XP (5.9%) ; Fully rested in | about 9 d 16 h ; You are resting.",
    "perk: faster, with a higher maximum")
near(RP.ns.getRestRules(), 0.05 * 1.12 / 8, "perk: 12% faster at rank 3")
RP.slash("diag")
contains(lastDiag(RP), "Rest (Well Rested perk, C_Traits): |cff33ff33OK|r (rank 3: 5.6% of the level per 8 h, maximum 168.0%)",
    "perk: diag")
setRested(RP, 202650)
eq(restLines(RP), "Rested XP | 202,650 XP (150.0%) ; Fully rested in | about 1 d 2 h ; You are resting.",
    "perk: not full at 150%")
setRested(RP, 226967)
eq(restLines(RP), "Rested XP | 226,967 XP (167.9%) ; Fully rested. ; You are resting.", "perk: full at 168%")
-- A rank bought or given back during the session: taken into account at once.
RP.state.perkRank = 5
setRested(RP, 0)
eq(restLines(RP), "Rested XP | none ; Fully rested in | about 10 d 0 h ; You are resting.",
    "perk: same time from nothing at any rank")
setRested(RP, 226967)
eq(restLines(RP), "Rested XP | 226,967 XP (167.9%) ; Fully rested in | about 16 h 00 min ; You are resting.",
    "perk: 180% at rank 5")

-- No Legacy tree yet on the account: no perk, and it isn't a problem.
local RN = M.newWorld({ noLegacyTree = true, state = { rested = 12500, resting = true, perkRank = 3 } })
RN.login()
eq(restLines(RN), "Rested XP | 12,500 XP (50.0%) ; Fully rested in | about 6 d 16 h ; You are resting.",
    "perk: no Legacy tree, values without the perk")
check(not RN.ns.hasProblem(), "perk: no Legacy tree isn't a problem")

-- Perk unreadable: values without the perk, and /dxp diag says so.
local function perkProblem(opts, setup, reason)
    opts.state = { rested = 12500, resting = true, perkRank = 3 }
    local RX = M.newWorld(opts)
    if setup then setup(RX) end
    RX.login()
    eq(restLines(RX), "Rested XP | 12,500 XP (50.0%) ; Fully rested in | about 6 d 16 h ; You are resting.",
        "perk unreadable: values without the perk, " .. reason)
    RX.slash("diag")
    contains(lastDiag(RX), "Rest (Well Rested perk, C_Traits): |cffff3333PROBLEM|r (" .. reason
        .. ": 5.0% of the level per 8 h, maximum 150.0%)", "perk unreadable: diag, " .. reason)
end
perkProblem({ noTraitsApi = true }, nil, "function missing")
perkProblem({}, function(world) world.env.C_Traits.GetNodeInfo = nil end, "function missing")
perkProblem({}, function(world) world.env.C_Traits.GetNodeInfo = function() error("no") end end, "call failed")
perkProblem({}, function(world) world.env.C_Traits.GetNodeInfo = function() end end, "not found")
perkProblem({}, function(world) world.perkNode = { ID = 0, currentRank = 0 } end, "not found")
perkProblem({}, function(world) world.perkNode = { ID = 110301 } end, "not a number")
perkProblem({}, function(world) world.secretFields.perkRank = true end, "secret value")

-- French client.
local FR = M.newWorld({ locale = "frFR", state = { rested = 12500, resting = true, perkRank = 3 } })
FR.login()
eq(restLines(FR), "XP de repos | 12 500 XP (50,0 %) ; Repos plein dans | 7 j 1 h environ ; Vous vous reposez.",
    "frFR: time until fully rested")
setRested(FR, 42000)
eq(restLines(FR), "XP de repos | 42 000 XP (168,0 %) ; Repos plein. ; Vous vous reposez.", "frFR: fully rested")
FR.slash("diag")
contains(lastDiag(FR), "Repos (talent Bien reposé, C_Traits) : |cff33ff33OK|r (rang 3 : 5,6 % du niveau par 8 h, maximum 168,0 %)",
    "frFR: diag, perk")

-- 25. Play time of each level: message when a level is reached --------------------------------
local REACHED = " of play time."
local function levelUp(world, level, xp)
    world.state.level, world.state.xp = level, xp or 0
    world.fire("PLAYER_LEVEL_UP", level)
    xpEvent(world)
end

-- The first level-up seen starts the timing: the level before it was only timed in part.
local V = M.newWorld()
V.login()
goTo(V, T0 + 600)
levelUp(V, 24, 500)
eq(countPrinted(V, REACHED), 0, "level time: nothing for a level timed in part")
eq(V.db().levelStart.level, 24, "level time: level started")
eq(V.db().levelStart.at, 600, "level time: start on the play clock, to the second")
-- AFK time is left out: 30 minutes of play, 1 hour away, 30 minutes of play.
goTo(V, T0 + 600 + 1800)
V.setAFK(true)
goTo(V, T0 + 600 + 1800 + 3600)
V.setAFK(false)
V.state.xp = 9000 -- XP gains in the level don't matter
xpEvent(V)
V.slash("reset") -- nor does today's starting point
goTo(V, T0 + 600 + 1800 + 3600 + 1800)
levelUp(V, 25, 100)
contains(V.lastPrints(1), "|cff1acc4dDailyXPBar|r: level 25 reached in 1 h 00 min of play time.", "level time: message")
eq(countPrinted(V, REACHED), 1, "level time: one message")
xpEvent(V)
eq(countPrinted(V, REACHED), 1, "level time: no other message at the same level")

-- The new XP comes before the new level, then the level before the XP is readable.
goTo(V, T0 + 10000)
V.state.xp = 50
xpEvent(V)
eq(countPrinted(V, REACHED), 1, "level time: transient state ignored")
V.state.level = 26
V.secretFields.max = true
xpEvent(V)
V.secretFields.max = nil
xpEvent(V)
eq(countPrinted(V, REACHED), 2, "level time: one message, XP unreadable for a moment")

-- Kept across logouts, offline time left out, including on another day.
goTo(V, V.now + 1200)
local savedV = V.logout()
local V2 = M.newWorld({ savedDB = savedV, now = V.now + 2 * 86400, state = V.state })
V2.login()
goTo(V2, V2.now + 595)
levelUp(V2, 27, 0)
contains(V2.lastPrints(1), "level 27 reached in 30 min of play time.", "level time: level spread over two sessions")

-- XP gained while DailyXPBar wasn't running: the level wasn't fully timed. The next one is.
local V3 = M.newWorld({ savedDB = savedV, now = V.now + 600, state = { level = 26, xp = V.state.xp + 1, max = 25000 } })
V3.login()
eq(V3.db().levelStart, nil, "level time: XP gained without DailyXPBar, level not timed")
levelUp(V3, 27)
eq(countPrinted(V3, REACHED), 0, "level time: no message for it")
V3.advance(2 * 60)
levelUp(V3, 28)
contains(V3.lastPrints(1), "level 28 reached in 2 min of play time.", "level time: next level timed")
local V4 = M.newWorld({ savedDB = savedV, now = V.now + 600, state = { level = 27, xp = V.state.xp, max = 25000 } })
V4.login()
eq(V4.db().levelStart, nil, "level time: level gained without DailyXPBar, not timed")
eq(countPrinted(V4, REACHED), 0, "level time: no message at login")
-- XP not readable yet when entering the world: compared once it is.
local V5 = M.newWorld({ savedDB = savedV, now = V.now + 600, state = V.state })
V5.secretFields.xp = true
V5.fire("ADDON_LOADED", "DailyXPBar"); V5.fire("PLAYER_LOGIN"); V5.fire("PLAYER_ENTERING_WORLD", true, false)
V5.secretFields.xp = nil
V5.advance(5)
eq(type(V5.db().levelStart), "table", "level time: XP readable a moment after login, timing kept")
-- Level unreadable for a moment during the session.
V5.secretFields.level = true
xpEvent(V5)
V5.secretFields.level = nil
levelUp(V5, 27)
eq(countPrinted(V5, REACHED), 1, "level time: level unreadable for a moment, message kept")

-- Two levels at once: the time of each is unknown.
levelUp(V3, 30)
eq(countPrinted(V3, REACHED), 1, "level time: no message for two levels at once")
-- /dxp off: no message, but the timing goes on.
V3.slash("off")
levelUp(V3, 31)
eq(countPrinted(V3, REACHED), 1, "level time: no message while disabled")
V3.slash("on")
V3.advance(5 * 60)
levelUp(V3, 32)
contains(V3.lastPrints(1), "level 32 reached in 5 min of play time.", "level time: timed while disabled")

-- Damaged saved data: no message, no error.
for _, damaged in ipairs({ "start", { level = 26 }, { level = 26, at = "x" }, { level = 25, at = 100 } }) do
    local data = M.deepcopy(savedV)
    data.levelStart = damaged
    local VD = M.newWorld({ savedDB = data, now = V.now + 600, state = V.state })
    VD.login()
    levelUp(VD, 27)
    eq(countPrinted(VD, REACHED), 0, "level time: damaged data ignored (" .. type(damaged) .. ")")
end

-- Max level: the message comes before DailyXPBar goes to sleep. French client.
local VM = M.newWorld({ locale = "frFR", state = { level = 58, xp = 200000, max = 209800 } })
VM.login()
levelUp(VM, 59)
goTo(VM, VM.now + 3 * 3600 + 25 * 60)
VM.state.max, VM.state.atMax = 0, true
levelUp(VM, 60)
eq(table.concat(VM.lastPrints(2), "\n"), "|cff1acc4dDailyXPBar|r : niveau 60 atteint en 3 h 25 min de jeu.\n"
    .. "|cff1acc4dDailyXPBar|r : inactif sur ce personnage : niveau maximum atteint.", "level time: max level")

-- 26. Settings of the bar: parts of the text, text on hover, text size, ticks ------------------
local B = M.newWorld({ state = { rested = 6250 } })
B.login()
B.state.xp = 12345
xpEvent(B)
local function barSet(world, variable, value) world.settings[variable]:SetValue(value) end
local function label(world) return world.bar().children[4].fontStrings[1] end

-- The controls of the panel.
for _, variable in ipairs({ "DAILYXPBAR_TEXT_PERCENT", "DAILYXPBAR_TEXT_XP", "DAILYXPBAR_TEXT_REMAINING",
        "DAILYXPBAR_TEXT_ON_HOVER" }) do
    eq(B.settings[variable] and B.settings[variable].control.kind, "checkbox", "bar settings: " .. variable .. ", a checkbox")
end
eq(B.settings.DAILYXPBAR_TEXT_PERCENT.control.tooltip, "Progress through the level as a percentage: 47.3%. "
    .. "Today's XP and rested XP then read as percentages too; otherwise, in XP.", "bar settings: percentage explained")
eq(B.settings.DAILYXPBAR_TEXT_XP.control.tooltip, "XP in the level: 11,825 / 25,000.", "bar settings: XP explained")
eq(B.settings.DAILYXPBAR_TEXT_REMAINING.control.tooltip, "XP left to the next level: 13,175 XP left.",
    "bar settings: XP left explained")
eq(B.settings.DAILYXPBAR_TEXT_ON_HOVER.control.tooltip, "Hides the text of the bar until the mouse is over it.",
    "bar settings: text on hover explained")
local size = B.settings.DAILYXPBAR_FONT_SIZE.control
eq(size.kind, "slider", "bar settings: text size, a slider")
eq(size.options.minValue .. "-" .. size.options.maxValue .. " in " .. size.options.steps .. " steps", "8-16 in 8 steps",
    "bar settings: text size from 8 to 16")
eq(size.options.labelType, 2, "bar settings: text size shown next to the slider")
eq(size.tooltip, "Size of the text of the bar.", "bar settings: text size explained")
eq(B.settings.DAILYXPBAR_TICKS.control.tooltip, "Thin lines across the bar to estimate the progress at a glance.",
    "bar settings: ticks explained")
local labels = {}
for _, option in ipairs(B.settings.DAILYXPBAR_TICKS.control.options()) do
    labels[#labels + 1] = option.value .. "=" .. option.label
end
eq(table.concat(labels, ", "), "0=None, 25=Every 25%, 10=Every 10%, 5=Every 5%", "bar settings: ticks")
local savedB = B.env.DailyXPBarSettings
eq(tostring(savedB.textPercent) .. " " .. tostring(savedB.textXP) .. " " .. tostring(savedB.textRemaining),
    "true false false", "bar settings: defaults saved")

-- Parts of the text, applied at once, also to /dxp.
eq(B.text(), "Lvl 23 — 49.3% (+12.0% today) · rested 25.0%", "text: percentage by default")
barSet(B, "DAILYXPBAR_TEXT_XP", true)
barSet(B, "DAILYXPBAR_TEXT_REMAINING", true)
eq(B.text(), "Lvl 23 — 49.3% · 12,345 / 25,000 · 12,655 XP left (+12.0% today) · rested 25.0%",
    "text: all the parts, today and rested as percentages")
B.slash("")
contains(B.lastPrints(4), "Lvl 23 — 49.3% · 12,345 / 25,000 · 12,655 XP left (+12.0% today) · rested 25.0%",
    "text: /dxp too")
barSet(B, "DAILYXPBAR_TEXT_PERCENT", false)
eq(B.text(), "Lvl 23 — 12,345 / 25,000 · 12,655 XP left (+3,020 today) · rested 6,250",
    "text: without the percentage, today and rested in XP")
barSet(B, "DAILYXPBAR_TEXT_REMAINING", false)
eq(B.text(), "Lvl 23 — 12,345 / 25,000 (+3,020 today) · rested 6,250", "text: XP only")
barSet(B, "DAILYXPBAR_TEXT_XP", false)
eq(B.text(), "Lvl 23 (+3,020 today) · rested 6,250", "text: no part checked")
barSet(B, "DAILYXPBAR_TEXT_REMAINING", true)
eq(B.text(), "Lvl 23 — 12,655 XP left (+3,020 today) · rested 6,250", "text: XP left only")
levelUp(B, 24, 1000)
eq(B.text(), "Lvl 24 — 24,000 XP left (+1 lvl today) · rested 6,250", "text: level gained today")
B.secretFields.rested = true
xpEvent(B)
eq(B.text(), "Lvl 24 — 24,000 XP left (+1 lvl today) · rested ?", "text: rested XP unreadable")
B.secretFields.xp = true
xpEvent(B)
eq(B.text(), "Lvl 24 — ?", "text: XP unreadable")
barSet(B, "DAILYXPBAR_TEXT_PERCENT", true)
eq(B.text(), "Lvl 24 — ?%", "text: XP unreadable, with the percentage")
B.secretFields.xp = nil
xpEvent(B)
eq(B.text(), "Lvl 24 — 4.0% · 24,000 XP left (+1 lvl today) · rested ?%", "text: rested XP unreadable, with the percentage")
B.secretFields.rested = nil
barSet(B, "DAILYXPBAR_TEXT_REMAINING", false)
eq(B.text(), "Lvl 24 — 4.0% (+1 lvl today) · rested 25.0%", "text: back to the percentage")

-- Text only on hover.
check(label(B):IsShown(), "text on hover: text shown by default")
barSet(B, "DAILYXPBAR_TEXT_ON_HOVER", true)
check(not label(B):IsShown(), "text on hover: hidden at once")
xpEvent(B)
check(not label(B):IsShown(), "text on hover: still hidden after an update")
B.hover()
check(label(B):IsShown(), "text on hover: shown on hover")
xpEvent(B)
check(label(B):IsShown(), "text on hover: still shown while hovering")
B.bar().scripts.OnLeave(B.bar())
check(not label(B):IsShown(), "text on hover: hidden when the mouse leaves")
barSet(B, "DAILYXPBAR_TEXT_ON_HOVER", false)
check(label(B):IsShown(), "text on hover: shown again when unchecked")

-- Text size.
eq(select(2, label(B):GetFont()), 13, "text size: 13 by default")
barSet(B, "DAILYXPBAR_FONT_SIZE", 14)
eq(select(2, label(B):GetFont()), 14, "text size: applied at once")
eq(select(3, label(B):GetFont()), "", "text size: no outline")

-- Font: Friz Quadrata by default, like Blizzard's bar; a drop shadow, no outline.
local function listOf(world, variable)
    local items = {}
    for _, option in ipairs(world.settings[variable].control.options()) do
        items[#items + 1] = option.value .. "=" .. option.label
    end
    return table.concat(items, ", ")
end
eq(listOf(B, "DAILYXPBAR_FONT"), "friz=Friz Quadrata (like Blizzard), liberation=Liberation Sans (like Arial), "
    .. "arialn=Arial Narrow, morpheus=Morpheus, skurri=Skurri", "font: the choices")
eq(B.settings.DAILYXPBAR_FONT.control.tooltip, "Font of the text of the bar.", "font: explained")
local function fontOf(world)
    local fs = label(world)
    local file, height, flags = fs:GetFont()
    return ("%s %s %s, shadow %s (%s)"):format(file, height, flags == "" and "none" or flags,
        table.concat(fs.shadowColor, " "), table.concat(fs.shadowOffset, " "))
end
eq(fontOf(B), "Fonts\\FRIZQT__.TTF 14 none, shadow 0 0 0 1 (1 -1)", "font: Friz Quadrata with a shadow by default")
barSet(B, "DAILYXPBAR_FONT", "arialn")
eq(fontOf(B), "Fonts\\ARIALN.TTF 14 none, shadow 0 0 0 1 (1 -1)", "font: Arial Narrow, applied at once")
barSet(B, "DAILYXPBAR_FONT", "morpheus")
eq(fontOf(B), "Fonts\\MORPHEUS.TTF 14 none, shadow 0 0 0 1 (1 -1)", "font: Morpheus")
barSet(B, "DAILYXPBAR_FONT", "skurri")
eq(fontOf(B), "Fonts\\SKURRI.TTF 14 none, shadow 0 0 0 1 (1 -1)", "font: Skurri")
-- Liberation Sans comes with the addon, with its license: a TrueType file of the
-- addon folder.
barSet(B, "DAILYXPBAR_FONT", "liberation")
local liberationPath = label(B):GetFont()
eq(liberationPath, "Interface\\AddOns\\DailyXPBar\\Fonts\\LiberationSans-Regular.ttf", "font: Liberation Sans")
local liberationFile = io.open(ADDON_DIR .. "/" .. liberationPath:gsub("^Interface\\AddOns\\DailyXPBar\\", "")
    :gsub("\\", "/"), "rb")
check(liberationFile ~= nil, "font: Liberation Sans file present")
if liberationFile then
    eq(liberationFile:read(4), "\0\1\0\0", "font: Liberation Sans, a TrueType file")
    liberationFile:close()
end
local liberationLicense = io.open(ADDON_DIR .. "/Fonts/LiberationSans-LICENSE.txt", "rb")
check(liberationLicense and liberationLicense:read("*a"):find("SIL Open Font License", 1, true),
    "font: Liberation Sans license present")
if liberationLicense then liberationLicense:close() end
barSet(B, "DAILYXPBAR_FONT", "friz")

-- Ticks: none, every 25% or every 5%.
B.resize(1000)
barSet(B, "DAILYXPBAR_TICKS", 0)
eq(#B.ticks(), 0, "ticks: none")
barSet(B, "DAILYXPBAR_TICKS", 25)
local ticksB = B.ticks()
eq(#ticksB, 3, "ticks: every 25%")
eq(ticksB[3].points[1][4], 750, "ticks: 75%")
barSet(B, "DAILYXPBAR_TICKS", 5)
ticksB = B.ticks()
eq(#ticksB, 19, "ticks: every 5%")
eq(ticksB[19].points[1][4], 950, "ticks: 95%")
barSet(B, "DAILYXPBAR_TICKS", 10)
eq(#B.ticks(), 9, "ticks: back to every 10%")

-- Background opacity, a slider after the colors.
local opacity = B.settings.DAILYXPBAR_BACKGROUND_OPACITY.control
eq(opacity.kind, "slider", "background opacity: a slider")
eq(opacity.options.minValue .. "-" .. opacity.options.maxValue .. " in " .. opacity.options.steps .. " steps",
    "0-100 in 20 steps", "background opacity: from 0 to 100% by 5")
eq(opacity.options.labelType, 2, "background opacity: shown next to the slider")
eq(opacity.options.formatter and opacity.options.formatter(35), "35%", "background opacity: shown as a percentage")
eq(opacity.options.formatter and opacity.options.formatter(34.9999), "35%", "background opacity: rounded")
eq(size.options.formatter, nil, "text size: shown as a number")
eq(opacity.tooltip, "Opacity of the background of the bar, where XP is still to earn. 0%: no background.",
    "background opacity: explained")
color(B.colors().background, 0, 0, 0, 0.5, "background opacity: 50% by default")
barSet(B, "DAILYXPBAR_BACKGROUND_OPACITY", 80)
color(B.colors().background, 0, 0, 0, 0.8, "background opacity: applied at once")
barSet(B, "DAILYXPBAR_COLOR_BACKGROUND", "ff336699")
color(B.colors().background, 0.2, 0.4, 0.6, 0.8, "background opacity: kept with a new color")
barSet(B, "DAILYXPBAR_BACKGROUND_OPACITY", 0)
color(B.colors().background, 0.2, 0.4, 0.6, 0, "background opacity: no background")
color(B.colors().rested, 0.00, 0.39, 0.88, 0.45, "background opacity: rested XP unchanged")

-- Kept on the next launch; damaged values back to the defaults.
local B2 = M.newWorld({ savedSettings = M.deepcopy(B.env.DailyXPBarSettings) })
B2.login()
eq(select(2, label(B2):GetFont()), 14, "bar settings: kept on the next launch")
color(B2.colors().background, 0.2, 0.4, 0.6, 0, "background opacity: kept on the next launch")
for _, damaged in ipairs({ { textPercent = "no" }, { textXP = 1 }, { textRemaining = "yes" }, { textOnHover = "yes" }, { fontSize = 40 }, { fontSize = 4 }, { fontSize = 9.5 },
        { fontSize = "12" }, { tickStep = 7 },
        { backgroundOpacity = 101 }, { backgroundOpacity = -5 }, { backgroundOpacity = 0.5 },
        { barHeight = 40 }, { barHeight = 310 }, { font = "comic" }, { theme = "neon" } }) do
    local key = next(damaged)
    local B3 = M.newWorld({ savedSettings = damaged })
    B3.login()
    B3.resize(1000)
    local defaults = { textPercent = true, textXP = false, textRemaining = false, textOnHover = false, fontSize = 13,
                       tickStep = 10, backgroundOpacity = 50, barHeight = 110, font = "friz", theme = "classic" }
    eq(B3.env.DailyXPBarSettings[key], defaults[key], "bar settings: damaged " .. key .. " back to the default")
    eq(B3.text(), "Lvl 23 — 37.3%", "bar settings: damaged " .. key .. ", text by default")
    eq(#B3.ticks(), 9, "bar settings: damaged " .. key .. ", ticks by default")
    color(B3.colors().background, 0, 0, 0, 0.5, "bar settings: damaged " .. key .. ", background by default")
    eq(B3.bar().height, 18.7, "bar settings: damaged " .. key .. ", height by default")
    eq(fontOf(B3), "Fonts\\FRIZQT__.TTF 13 none, shadow 0 0 0 1 (1 -1)", "bar settings: damaged " .. key .. ", font by default")
end

-- A control the game can't create: the others and the colors remain.
local B4 = M.newWorld()
B4.env.Settings.CreateDropdown = nil
B4.login()
eq(table.concat(B4.panelRows(), " | "):gsub("^# New day[^|]*| ", ""), "# Bar | Text: percentage | Text: XP | Text: XP left | Text only on hover | Text size | "
    .. "Height of the bar | # Colors | Text | XP before today | XP gained today | Rested XP | Background (still to earn) | Background opacity",
    "bar settings: lists unavailable, the other settings remain")
B4.slash("diag")
contains(lastDiag(B4), "Settings menu (Settings): |cff33ff33OK|r", "bar settings: lists unavailable, diag OK")

-- 27. Look of the bar: relief, border, spark ----------------------------------------------------
local D = M.newWorld()
D.login()
D.resize(1000, 14)
local decor = D.decor()
check(D.bar().children[5].level > D.bar().children[3].level and D.bar().children[5].level < D.bar().children[4].level,
    "look: decoration between the fills and the text")
-- Relief: a light top half, a darker bottom half.
eq(decor.shine and decor.shine.height, 7, "look: shine over the top half")
eq(decor.shine and decor.shine.points[3][1], "TOP", "look: shine at the top")
eq(decor.shine and table.concat(decor.shine.gradient.bottom, " ") .. " / " .. table.concat(decor.shine.gradient.top, " "),
    "1 1 1 0 / 1 1 1 0.15", "look: shine, white fading downwards")
eq(decor.shade and decor.shade.points[3][1], "BOTTOM", "look: shade at the bottom")
eq(decor.shade and table.concat(decor.shade.gradient.bottom, " ") .. " / " .. table.concat(decor.shade.gradient.top, " "),
    "0 0 0 0.3 / 0 0 0 0", "look: shade, black fading upwards")
-- Border: four 1-pixel lines along the edges.
eq(#decor.borders, 4, "look: four border lines")
local sides = {}
for _, line in ipairs(decor.borders) do
    sides[#sides + 1] = line.points[1][1] .. "+" .. line.points[2][1] .. ":" .. (line.height or line.width)
    color(line.color, 0, 0, 0, 0.8, "look: dark border")
end
table.sort(sides)
eq(table.concat(sides, " "), "BOTTOMLEFT+BOTTOMRIGHT:1 TOPLEFT+BOTTOMLEFT:1 TOPLEFT+TOPRIGHT:1 TOPRIGHT+BOTTOMRIGHT:1",
    "look: border on the four sides")
-- Spark at the end of the current XP, taller than the bar.
local sparkD = decor.spark
eq(sparkD.texture, "Interface\\CastingBar\\UI-CastingBar-Spark", "spark: texture")
eq(sparkD.blend, "ADD", "spark: glowing")
check(sparkD.shown, "spark: shown")
eq(sparkD.points[1][4], 1000 * 9325 / 25000, "spark: at the current XP")
eq(sparkD.height, 28, "spark: twice the height of the bar")
D.state.xp = 12500
xpEvent(D)
eq(sparkD.points[1][4], 500, "spark: follows the XP")
D.resize(800, 14)
eq(sparkD.points[1][4], 400, "spark: follows the width")
D.state.xp = 0
xpEvent(D)
check(not sparkD.shown, "spark: hidden at the start of the bar")
D.secretFields.xp = true
xpEvent(D)
check(not sparkD.shown, "spark: hidden when the XP is unreadable")
-- Without the game's gradients: no relief, the rest works.
local D2 = M.newWorld({ noCreateColor = true })
D2.login()
D2.resize(1000, 14)
eq(D2.decor().shine, nil, "look without CreateColor: no relief")
check(D2.decor().spark.shown and #D2.decor().borders == 4, "look without CreateColor: border and spark")

-- French client.
local FB = M.newWorld({ locale = "frFR", state = { rested = 6250 } })
FB.login()
FB.state.xp = 12345
xpEvent(FB)
barSet(FB, "DAILYXPBAR_TEXT_XP", true)
barSet(FB, "DAILYXPBAR_TEXT_REMAINING", true)
eq(FB.text(), "Niv 23 — 49,3 % · 12 345 / 25 000 · reste 12 655 XP (+12,0 % aujourd'hui) · repos 25,0 %",
    "frFR: all the parts")
barSet(FB, "DAILYXPBAR_TEXT_PERCENT", false)
eq(FB.text(), "Niv 23 — 12 345 / 25 000 · reste 12 655 XP (+3 020 aujourd'hui) · repos 6 250", "frFR: XP and XP left")
barSet(FB, "DAILYXPBAR_TEXT_XP", false)
barSet(FB, "DAILYXPBAR_TEXT_REMAINING", false)
eq(FB.text(), "Niv 23 (+3 020 aujourd'hui) · repos 6 250", "frFR: no part checked")
labels = {}
for _, option in ipairs(FB.settings.DAILYXPBAR_TICKS.control.options()) do labels[#labels + 1] = option.label end
eq(table.concat(labels, ", "), "Aucune, Tous les 25 %, Tous les 10 %, Tous les 5 %", "frFR: ticks")
eq(FB.settings.DAILYXPBAR_BACKGROUND_OPACITY.control.options.formatter(35), "35 %", "frFR: background opacity")
eq(listOf(FB, "DAILYXPBAR_FONT"), "friz=Friz Quadrata (comme Blizzard), liberation=Liberation Sans (comme Arial), "
    .. "arialn=Arial Narrow, morpheus=Morpheus, "
    .. "skurri=Skurri", "frFR: fonts")

-- 28. Height of the bar --------------------------------------------------------------------------
do
    local H = M.newWorld()
    H.login()
    local slider = H.settings.DAILYXPBAR_BAR_HEIGHT.control
    eq(slider.kind, "slider", "height: a slider")
    eq(slider.options.minValue .. "-" .. slider.options.maxValue .. " in " .. slider.options.steps .. " steps",
        "50-300 in 25 steps", "height: from 50 to 300% by 10")
    eq(slider.options.formatter and slider.options.formatter(150), "150%", "height: shown as a percentage")
    eq(slider.tooltip, "Height of the bar, as a percentage of Blizzard's XP bar. A taller bar grows upwards.",
        "height: explained")
    local function anchors(world)
        local parts = {}
        for _, p in ipairs(world.bar().points) do parts[#parts + 1] = p[1] .. ">" .. p[3] end
        return table.concat(parts, " ")
    end
    eq(H.bar().height, 18.7, "height: 110% of Blizzard's height by default")
    eq(H.bar().points[1][2], H.container(), "height: on Blizzard's bar")
    eq(anchors(H), "BOTTOMLEFT>BOTTOMLEFT BOTTOMRIGHT>BOTTOMRIGHT", "height: along the bottom of Blizzard's bar")
    H.settings.DAILYXPBAR_BAR_HEIGHT:SetValue(200)
    eq(H.bar().height, 34, "height: applied at once")
    eq(anchors(H), "BOTTOMLEFT>BOTTOMLEFT BOTTOMRIGHT>BOTTOMRIGHT", "height: grows upwards")
    -- Blizzard's bar changes height (Edit Mode): followed on the next update.
    H.container().height = 20
    xpEvent(H)
    eq(H.bar().height, 40, "height: follows Blizzard's height")
    -- Above the secondary container, when both are busy.
    H.showBars(E.Reputation, E.Honor)
    eq(H.bar().points[1][2], H.secondary(), "height: above the secondary container")
    eq(anchors(H), "BOTTOMLEFT>TOPLEFT BOTTOMRIGHT>TOPRIGHT", "height: above, grows upwards")
    eq(H.bar().height, 34, "height: above, twice the secondary container")
    -- Kept on the next launch.
    local H2 = M.newWorld({ savedSettings = M.deepcopy(H.env.DailyXPBarSettings) })
    H2.login()
    eq(H2.bar().height, 34, "height: kept on the next launch")
    -- Without Blizzard's bar: from the default height.
    local H3 = M.newWorld({ noContainer = true, savedSettings = { barHeight = 150 } })
    H3.login()
    eq(H3.bar().height, 21, "height: without Blizzard's bar, 150% of 14")
    H3.settings.DAILYXPBAR_BAR_HEIGHT:SetValue(50)
    eq(H3.bar().height, 7, "height: without Blizzard's bar, applied at once")
    eq(H3.bar().width, 800, "height: without Blizzard's bar, same width")
    -- French client.
    local H4 = M.newWorld({ locale = "frFR" })
    H4.login()
    eq(H4.settings.DAILYXPBAR_BAR_HEIGHT.control.options.formatter(150), "150 %", "frFR: height")
end

-- 29. Quests to turn in: their XP in the tooltip ---------------------------------------------
do
    local QL = M.newWorld()
    QL.login()
    local function questBlock(world)
        local lines = {}
        for _, line in ipairs(world.hover()) do
            if line:find("^Quests to turn in") or line:find("^Quêtes à rendre") then
                lines[#lines + 1] = line
            end
        end
        return table.concat(lines, "\n")
    end
    local QUESTS_DIAG = "Quests to turn in (C_QuestLog, GetQuestLogRewardXP): "
    eq(questBlock(QL), "", "quests: no block without quests to turn in")
    local done = { questID = 3, ready = true, xp = 2800 }
    local notDone = { questID = 2, ready = false, xp = 4900 }
    QL.quests = {
        { isHeader = true },
        { questID = 1, ready = true, xp = 500 },
        notDone,
        done,
        { questID = 4, ready = true, xp = 0 },
    }
    eq(table.concat(QL.hover(), "\n", 1, 6), table.concat({
        "Level 23 | 37.3%",
        "XP | 9,325 / 25,000",
        "Left to level 24 | 15,675 XP",
        " ",
        "Quests to turn in (2) | 3,300 XP",
        " ",
    }, "\n"), "quests: a block after the level, only ready quests giving XP")
    local getInfo = QL.env.C_QuestLog.GetInfo
    QL.env.C_QuestLog.GetInfo = function(i)
        if i == 2 then error("unreadable entry") end
        return getInfo(i)
    end
    eq(questBlock(QL), "Quests to turn in (1) | 2,800 XP", "quests: unreadable entry left out")
    QL.env.C_QuestLog.GetInfo = getInfo
    done.xp = M.SECRET
    eq(questBlock(QL), "Quests to turn in (1) | 500 XP", "quests: secret reward left out")
    QL.slash("diag")
    contains(lastDiag(QL), QUESTS_DIAG .. "|cff33ff33OK|r (1 giving XP, 500 XP)", "quests: diag")
    -- Quest log without the reward XP function: no block, the problem in the diag.
    QL.env.GetQuestLogRewardXP = nil
    eq(questBlock(QL), "", "quests: no reward XP function, no block")
    QL.slash("diag")
    contains(lastDiag(QL), QUESTS_DIAG .. "|cffff3333PROBLEM|r (function missing)", "quests: no reward XP function, diag")
    -- Without the quest API: no block, the problem in the diag.
    local QN = M.newWorld({ noQuestApi = true })
    QN.login()
    eq(questBlock(QN), "", "quests: no API, no block")
    QN.slash("diag")
    contains(lastDiag(QN), QUESTS_DIAG .. "|cffff3333PROBLEM|r (function missing)", "quests: no API, diag")
    QN.env.GetQuestLogRewardXP = function() return 100 end
    QN.slash("diag")
    contains(lastDiag(QN), QUESTS_DIAG .. "|cffff3333PROBLEM|r (function missing)", "quests: no quest log, diag")
    -- French client.
    local QF = M.newWorld({ locale = "frFR" })
    QF.login()
    QF.quests = { { questID = 1, ready = true, xp = 30000 } }
    eq(questBlock(QF), "Quêtes à rendre (1) | 30 000 XP", "frFR: quests")
end

-- 30. Themes: the look of the bar, and its font, ticks and colors to start with ----------------
do
    local TH = M.newWorld()
    TH.login()
    TH.resize(1000, 17)
    local thSaved = TH.env.DailyXPBarSettings
    local function themeFrame(world) return world.bar().children[5].children[1] end
    -- Texture of the three fills, if they share it.
    local function fillTexture(world)
        local c = world.bar().children
        if c[1].barTexture ~= c[2].barTexture or c[2].barTexture ~= c[3].barTexture then return "different" end
        return c[1].barTexture
    end
    local function bordersShown(world)
        local n = 0
        for _, line in ipairs(world.decor().borders) do if line.shown then n = n + 1 end end
        return n
    end
    local function look(world)
        local d = world.decor()
        local frame = themeFrame(world)
        return ("relief %s/%s, spark %s, border %d, frame %s"):format(tostring(d.shine.shown), tostring(d.shade.shown),
            tostring(d.spark.shown), bordersShown(world), frame.shown and frame.backdrop.edgeFile .. " "
            .. frame.backdrop.edgeSize .. " out " .. frame.points[2][2] or "none")
    end
    local function preset(world)
        local s = world.env.DailyXPBarSettings
        return ("%s %d, ticks %d, height %d%%, background %d%%, %s %s %s %s %s"):format(s.font, s.fontSize, s.tickStep,
            s.barHeight, s.backgroundOpacity, s.colorText, s.colorBefore, s.colorToday, s.colorRested, s.colorBackground)
    end
    local CLASSIC_PRESET = "friz 13, ticks 10, height 110%, background 50%, ffffffff ff94008c ff1acc4d ff0063e0 ff000000"
    local JRPG_PRESET = "liberation 13, ticks 5, height 110%, background 50%, ffffffff ff94008c ff60e070 ff40a0ff ff101850"

    -- The control, first of the bar's settings.
    local control = TH.settings.DAILYXPBAR_THEME.control
    eq(control.kind, "dropdown", "themes: a list")
    eq(listOf(TH, "DAILYXPBAR_THEME"), "classic=Classic, jrpg=Retro JRPG", "themes: the choices")
    eq(control.tooltip, "Look of the bar: textures, frame and ticks. Choosing a theme also sets its font, ticks, "
        .. "height and colors; you can change them afterwards.", "themes: explained")

    -- Classic by default: the original look.
    eq(thSaved.theme, "classic", "themes: classic by default")
    eq(fillTexture(TH), "Interface\\TargetingFrame\\UI-StatusBar", "classic: fills")
    eq(look(TH), "relief true/true, spark true, border 4, frame none", "classic: look")
    local tick = TH.ticks()[1]
    color(tick.color, 1, 1, 1, 0.25, "classic: light ticks")
    eq(tick.width, 1, "classic: thin ticks")
    eq(preset(TH), CLASSIC_PRESET, "classic: default settings")

    -- Retro JRPG, chosen through the panel after a change of height, background
    -- opacity and color of past XP: its look, its ticks and colors, and the
    -- defaults for the rest, set through the panel's settings.
    barSet(TH, "DAILYXPBAR_BAR_HEIGHT", 200)
    barSet(TH, "DAILYXPBAR_BACKGROUND_OPACITY", 80)
    barSet(TH, "DAILYXPBAR_COLOR_BEFORE", "ffff0000")
    local throughPanel = {}
    for _, variable in ipairs({ "DAILYXPBAR_FONT", "DAILYXPBAR_COLOR_BACKGROUND" }) do
        local setting = TH.settings[variable]
        local setValue = setting.SetValue
        setting.SetValue = function(self, value)
            throughPanel[#throughPanel + 1] = variable .. "=" .. tostring(value)
            return setValue(self, value)
        end
    end
    barSet(TH, "DAILYXPBAR_THEME", "jrpg")
    eq(table.concat(throughPanel, " "), "DAILYXPBAR_FONT=liberation DAILYXPBAR_COLOR_BACKGROUND=ff101850",
        "jrpg: preset set through the panel")
    eq(fillTexture(TH), "Interface\\Tooltips\\UI-Tooltip-Background", "jrpg: flat fills")
    eq(look(TH), "relief true/true, spark false, border 0, frame Interface\\Tooltips\\UI-Tooltip-Border 12 out 3",
        "jrpg: white window frame, relief, no spark")
    local frame = themeFrame(TH)
    eq(table.concat(frame.points[1], " ") .. " / " .. table.concat(frame.points[2], " "), "TOPLEFT -3 3 / BOTTOMRIGHT 3 -3",
        "jrpg: frame around the bar")
    color(frame.borderColor, 1, 1, 1, 1, "jrpg: frame in its own colors")
    eq(frame.level, TH.bar().children[5].level, "jrpg: frame between the fills and the text")
    eq(preset(TH), JRPG_PRESET, "jrpg: Liberation Sans 13, height, opacity and past XP as classic, navy window, blocks every 5%")
    eq(fontOf(TH), "Interface\\AddOns\\DailyXPBar\\Fonts\\LiberationSans-Regular.ttf 13 none, shadow 0 0 0 1 (1 -1)",
        "jrpg: font applied")
    eq(TH.bar().height, 18.7, "jrpg: height applied")
    color(TH.colors().before, 0.58, 0.00, 0.55, 1, "jrpg: purple past XP applied")
    color(TH.colors().background, 0.06, 0.09, 0.31, 0.5, "jrpg: navy background, 50% opaque, applied")
    eq(#TH.ticks(), 19, "jrpg: 20 blocks")
    tick = TH.ticks()[1]
    color(tick.color, 0, 0, 0, 0.7, "jrpg: dark gaps between the blocks")
    eq(tick.width, 2, "jrpg: 2-pixel gaps")
    -- The player changes a color afterwards: kept, even on the next launch.
    barSet(TH, "DAILYXPBAR_COLOR_TODAY", "ffff8000")
    color(TH.colors().today, 1, 0.5, 0, 1, "jrpg: color changed afterwards")
    local TH2 = M.newWorld({ savedSettings = M.deepcopy(thSaved) })
    TH2.login()
    TH2.resize(1000, 17)
    eq(TH2.env.DailyXPBarSettings.colorToday, "ffff8000", "themes: color changed afterwards, kept")
    eq(fillTexture(TH2), "Interface\\Tooltips\\UI-Tooltip-Background", "themes: theme kept on the next launch")
    eq(fontOf(TH2), "Interface\\AddOns\\DailyXPBar\\Fonts\\LiberationSans-Regular.ttf 13 none, shadow 0 0 0 1 (1 -1)",
        "themes: font kept on the next launch")

    -- Back to Classic, with the ticks already every 10% and another height: the
    -- original look and the default settings.
    barSet(TH, "DAILYXPBAR_TICKS", 10)
    barSet(TH, "DAILYXPBAR_BAR_HEIGHT", 200)
    barSet(TH, "DAILYXPBAR_THEME", "classic")
    eq(fillTexture(TH), "Interface\\TargetingFrame\\UI-StatusBar", "back to classic: fills")
    eq(look(TH), "relief true/true, spark true, border 4, frame none", "back to classic: look")
    eq(preset(TH), CLASSIC_PRESET, "back to classic: default settings")
    eq(TH.bar().height, 18.7, "back to classic: 110% of Blizzard's height")
    color(TH.ticks()[1].color, 1, 1, 1, 0.25, "back to classic: light ticks")

    -- Without backdrops: the thin border.
    local TH3 = M.newWorld({ noBackdrop = true, savedSettings = { theme = "jrpg" } })
    TH3.login()
    TH3.resize(1000, 17)
    eq(bordersShown(TH3), 4, "no backdrops: thin border")
    eq(fillTexture(TH3), "Interface\\Tooltips\\UI-Tooltip-Background", "no backdrops: the rest of the theme")
    -- A setting the panel couldn't register is still set by the theme.
    local TH4 = M.newWorld()
    local register = TH4.env.Settings.RegisterAddOnSetting
    TH4.env.Settings.RegisterAddOnSetting = function(category, variable, ...)
        if variable == "DAILYXPBAR_FONT" then error("broken") end
        return register(category, variable, ...)
    end
    TH4.login()
    barSet(TH4, "DAILYXPBAR_THEME", "jrpg")
    eq(TH4.env.DailyXPBarSettings.font, "liberation", "themes: font set without its control")
    eq(select(1, label(TH4):GetFont()), "Interface\\AddOns\\DailyXPBar\\Fonts\\LiberationSans-Regular.ttf",
        "themes: font applied without its control")
    -- French client.
    local TH5 = M.newWorld({ locale = "frFR" })
    TH5.login()
    eq(listOf(TH5, "DAILYXPBAR_THEME"), "classic=Classique, jrpg=JRPG rétro", "frFR: themes")
end

print(("%d checks passed, %d failed"):format(passed, failed))
if failed > 0 then error("tests failed") end
