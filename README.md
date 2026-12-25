<p align="center"><img src="media/logo.png" alt="DailyXPBar logo" width="160"></p>

# DailyXPBar — today's XP bar for WoW Forever

An addon for **World of Warcraft: Forever** that replaces the default experience bar with a bar that:

- shows your **progress through the level** as a percentage;
- colors the **XP gained today** differently;
- shows the available **rested XP**, and while you rest, the time until it is full;
- adds up the XP of the **quests ready to turn in**;
- gives your **XP pace** over the last 30 minutes of play, and the time left to the next level at that pace;
- tells you **how long each level took** when you reach the next one;
- can be **adjusted**: a theme (Classic or Retro JRPG), what the text shows, its size, font and color, text only on hover, ticks, height, colors.

Current version: **1.8.0**. Available in English and French (used automatically on a French client).

---

## Installation

| | |
|---|---|
| Game | World of Warcraft: Forever 1.60.1 (interface number `16001`) |
| Folder | `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\DailyXPBar\` |

**With CurseForge** (updates included): install DailyXPBar from the CurseForge app, or from its [CurseForge page](https://www.curseforge.com/wow/addons/dailyxpbar).

**By hand**: download `DailyXPBar-<version>.zip` from the [releases](https://github.com/j3r-dev/WoW-Forever-DailyXPBar/releases) and extract it into `Interface\AddOns`, which gives `Interface\AddOns\DailyXPBar\DailyXPBar.toc`. Then restart the game.

**From the source code**: copy the `DailyXPBar` folder of this repository into `Interface\AddOns`.

When updating, a `/reload` is enough if only `.lua` files changed. If `DailyXPBar.toc` changed (new files or saved variables, for instance), restart the game.

---

## What the bar shows

The bar represents the current level, from 0% on the left to 100% on the right:

```
|██████████████████▓▓▓▓▓▓▓▓▒▒▒▒▒▒▒▒▒▒░░░░░░░░░░░░░░|
 ^ XP before today       ^ gained   ^ rested  ^ still to earn
   (purple)                today      (blue)    (dark background)
                           (green)
```

- **Look**: a light relief (lighter at the top, darker at the bottom) and a thin dark border frame the bar. A glowing spark marks the end of the current XP. The Retro JRPG theme changes this look (see [Settings](#settings)).
- **Ticks**: a thin translucent line every 10% helps to estimate progress at a glance. The lines go under the text. They can be set to every 5% or 25%, or turned off.
- **Rested**: the blue zone starts at the current XP and covers the available rested XP, without going past the end of the bar.
- **Level up during the day**: the bar starts again from zero, and the whole filled part is green.
- **XP disabled**: DailyXPBar hides itself and Blizzard's bar comes back, until XP is enabled again.
- **Max level**: DailyXPBar becomes inactive on the character. Blizzard's bars come back and the chat says so when the level is reached. A character logging in at the max level isn't affected at all: DailyXPBar doesn't need to be disabled for it.

**Text on the bar**: the level, then the parts checked in the settings, then today's XP and rested XP. Percentages are truncated to one decimal.

| Part | Example | Default |
|---|---|---|
| Percentage | `47.3%` | shown |
| XP | `11,825 / 25,000` | hidden |
| XP left | `13,175 XP left` | hidden |

| Situation | Text (by default) |
|---|---|
| No XP gained yet today | `Lvl 23 — 35.2%` |
| XP gained today | `Lvl 23 — 47.3% (+12.1% today)` |
| Level(s) gained today | `Lvl 24 — 23.4% (+1 lvl today)` |
| With rested XP | `… · rested 25.0%` (can go over 100%) |

Today's XP and rested XP read as percentages when the percentage is checked, in XP otherwise:

| Parts checked | Text |
|---|---|
| All three | `Lvl 23 — 47.3% · 11,825 / 25,000 · 13,175 XP left (+12.1% today) · rested 25.0%` |
| XP only | `Lvl 23 — 11,825 / 25,000 (+3,025 today) · rested 6,250` |
| None | `Lvl 23 (+3,025 today) · rested 6,250` |

**Tooltip on hover**: a label on the left and its value on the right, in blocks: the level, the quests to turn in, today, the pace, rested XP (with the time until full while resting). The level line comes first, in the larger font WoW gives the first line of a tooltip.

```
Level 24                          23.4%
XP                       5,850 / 25,000
Left to level 25              19,150 XP

Quests to turn in (2)          3,300 XP

Gained today                  14,210 XP
Start of day                   level 23

Pace (last 30 min)          12,540 XP/h
Level 25 in            about 1 h 32 min

Rested XP              6,250 XP (25.0%)
Fully rested in           about 8 d 8 h
You are resting.

Right-click: settings
```

Labels are in gold and values in white, like Blizzard's tooltips; today's XP is in green and rested XP in blue, like the bar's default colors. The quests block only shows when a quest ready to turn in gives XP, and the pace block after 5 minutes of play.

**The day** starts at the **daily server reset**, at the time given by the game. For European realms, that is 05:00 Paris time in winter and 06:00 in summer. The settings and `/dxp` show when the next day starts. The starting point is the character's state at the first login after the reset, or at the reset if the character is online. It is saved per character and kept across `/reload` and logouts. If the game doesn't provide the reset time, the day starts at midnight (computer time).

**The pace** is the XP gained over the **last 30 minutes of play**, as XP per hour. It counts all XP: monsters, quests, exploration. Only play time counts: time AFK, offline, or while XP is disabled is left out, so the 30 minutes can span a `/reload` or two sessions. The tooltip shows it after 5 minutes of play; before 30 minutes, it is measured over the play time so far (`Pace (last 12 min)`). With no XP over those minutes, it reads `no XP` and there is no estimate. The estimate assumes the same pace until the next level: turning in several quests at once makes the pace jump, then drop 30 minutes later.

**Rested XP**: while you rest (inn or capital city), the tooltip shows the time until rested XP is full, then `Fully rested.` once it is. You gain **5% of the level per 8 hours** of rest, up to **150% of the level**. The **Well Rested** perk of the Legacy tree increases both by 4% per rank: 5.6% per 8 hours, up to 168%, at rank 3. DailyXPBar reads the rank in game, and `/dxp diag` shows it. Durations of a day or more read in days and hours (`8 d 8 h`).

**Quests to turn in**: the tooltip adds up the reward XP of the quests of your log that are complete but not turned in yet, the XP the quest log shows. Quests without XP are left out of the count. The bar itself doesn't show this XP.

**Time per level**: when you reach a level, the chat tells how long you played since the previous one, for example `level 24 reached in 1 h 52 min of play time.` Like for the pace, time AFK, offline, or while XP is disabled is left out. Only levels timed from start to finish are announced: after installing DailyXPBar, the first message comes at the second level you reach.

---

## Commands

| Command | Effect |
|---|---|
| `/dxp` | Summary of the day in the chat |
| `/dxp config` | Opens the settings |
| `/dxp reset` | Resets today's XP to zero from now on |
| `/dxp diag` | Compatibility and troubleshooting check (see below) |
| `/dxp off` | Disables DailyXPBar until `/dxp on` or the next `/reload`, to see Blizzard's original bars |
| `/dxp on` | Enables DailyXPBar again |

At the max level, DailyXPBar is inactive: only `/dxp config` and `/dxp diag` work.

---

## Settings

**Right-click on the bar**, `/dxp config`, or **Options > AddOns > DailyXPBar**. At the top, the settings show when the next day starts, for example `New day at 05:00 (in 9 h 12 min)`; hovering it explains how the day is counted.

Under **Bar**:

| Setting | What it does | Default |
|---|---|---|
| Theme | look of the bar (see below); also sets its font, ticks, height and colors | Classic |
| Text: percentage | shows the progress through the level as a percentage (`47.3%`) | checked |
| Text: XP | shows the XP in the level (`11,825 / 25,000`) | unchecked |
| Text: XP left | shows the XP left to the next level (`13,175 XP left`) | unchecked |
| Text only on hover | hides the text until the mouse is over the bar | unchecked |
| Text size | from 8 to 16 | 13 |
| Font | Friz Quadrata (like Blizzard's bar), Liberation Sans (like Arial), Arial Narrow, Morpheus or Skurri | Friz Quadrata |
| Ticks | none, every 25%, every 10% or every 5% | every 10% |
| Height of the bar | from 50% to 300% of Blizzard's XP bar, by 10%. A taller bar grows upwards, from the bottom of Blizzard's bar. | 110% |

**Themes**: each theme has its own textures, frame and ticks, and comes with its font, ticks, height and colors. Choosing a theme sets them; you can change them afterwards, and your changes are kept.

| Theme | Look | Settings it sets |
|---|---|---|
| Classic | the original look: relief, thin dark border, spark | the defaults: Friz Quadrata 13, a tick every 10%, height 110%, purple, green and blue on black |
| Retro JRPG | a 16-bit role-playing game window: white border, flat fills, dark gaps between the blocks, relief, no spark | Liberation Sans 13, a block every 5%, height 110%, white text, purple, green and light blue on navy |

Under **Colors**, you choose the color of the text and of each zone of the bar:

| Setting | Default color | Transparency |
|---|---|---|
| Text | white | opaque |
| XP before today | purple | opaque |
| XP gained today | green | opaque |
| Rested XP | blue | translucent (45%) |
| Background (still to earn) | black | 50% opaque, set by **Background opacity** |

- Clicking a color opens the game's color picker, and the bar changes live. "Cancel" goes back to the previous color.
- The color picker of the game's settings doesn't offer transparency, so it is fixed for each zone, except the background.
- **Background opacity**, just below the colors, goes from 0% (no background) to 100% (opaque), by 5%.

Every change applies at once. The **Defaults** button of the settings restores the original settings and colors. Settings and colors are shared by all the characters of the account.

---

## Troubleshooting

`/dxp diag` first prints the version loaded in game, then one line per check, with `OK` or `PROBLEM`:

- **XP, rested, level**: the values are readable, that is, not hidden by Midnight's "secret values" restrictions, which also apply in Forever.
- **Max level, XP disabled and AFK**: the matching functions exist. Without the AFK one, the time AFK counts as play time in the pace.
- **Rest**: the rank of the Well Rested perk is readable; the line also gives the speed and the maximum of rested XP used for the time until fully rested. Otherwise, the values without the perk are used. An account without a Legacy tree yet counts as rank 0.
- **Quests to turn in**: the quest log and the reward XP of its quests are readable (`C_QuestLog`, `GetQuestLogRewardXP`). The line gives how many quests ready to turn in give XP, and their total. Otherwise, the tooltip has no quests block.
- **Settings menu**: it is registered in the game's settings. Otherwise, the default settings and colors are used.
- **Day start**: the time of the next daily reset is known (`C_DateAndTime.GetSecondsUntilDailyReset`). Otherwise, midnight is used.
- **Blizzard bar**: Blizzard's bar is found, and the check tells which container shows XP.

The following lines are for information. For each Blizzard container, they give what it shows, its position and its transparency, and how many of its elements are invisible or hidden by DailyXPBar. The last line tells where DailyXPBar sits and which container it hides, or that it is disabled (`/dxp off`) or inactive (max level).

If a check fails at load, a message suggests typing `/dxp diag`; there is no message at the max level, where DailyXPBar is inactive. The addon then carries on as best it can:
- an unreadable value is shown as `?`;
- if Blizzard's bar can't be found, DailyXPBar sits at the bottom center of the screen.

To show Lua errors: `/console scriptErrors 1`. This is a game setting, not a custom script.

---

## How it works

### Integration with Blizzard's bars

Reference code: `Blizzard_StatusTrackingBar`, `forever` branch of the public [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source) repository.

- **Two containers**: Blizzard spreads its bars (XP, reputation, honor...) over `MainStatusTrackingBarContainer` and `SecondaryStatusTrackingBarContainer`. Each container has its own bar of each type, a frame and dividers; its `shownBarIndex` field tells which bar is shown.
- **In Forever, XP has the lowest priority**: when a reputation is tracked, it takes the main container (on top), and XP moves to the secondary one (just above the action bar).
- **Placement**: DailyXPBar is anchored to the bottom corners of the container showing XP, whose content is made invisible. It therefore follows its position and width, including after a move in Edit Mode. Its height is the container's, times the **Height of the bar** setting, read again on every update: a taller bar grows upwards.
  - If no container shows XP (transition, or XP left out by Blizzard), DailyXPBar goes on an empty container without hiding anything.
  - If both containers are busy, it sits just above the secondary one.
- **Edit Mode**: DailyXPBar stays shown, with its look and height, so you see where it goes. Edit Mode's blue frame sits above it (frame level 1000) and receives the clicks: the bar moves as usual. Blizzard rearranges its bars when Edit Mode opens and closes, so DailyXPBar checks its placement again, as after a bar change.
- **Updates**: when Blizzard changes a bar (`ApplyPendingBarToShow`), DailyXPBar moves on the next frame, then checks again 1.5 s later, once the fades are over.

**Pitfalls found, to keep in mind**:

1. **Never change the transparency of the containers themselves.** Blizzard uses it for its fades. With a container at 0, it skips the fade but still waits for its end before assigning the bars, and the reputation no longer appears.
2. **Only hide the content** (bars, frame, dividers), and set it back to alpha **1**, never to a value read before hiding: at game launch, it reads 0.
3. **On every update, set back to 1 any invisible element of the containers DailyXPBar doesn't hide.** Without this, the reputation stayed invisible when tracked after launching the game without a tracked reputation. The exact cause was never found: an in-game trace showed that no other code sets these elements to 0.

### Max level

At the max level, DailyXPBar goes to sleep until the end of the session: it unregisters its events, cancels its timer and no longer changes Blizzard's bars. Its hooks on Blizzard's code can't be removed, so they return at once.

- **Detection**: `IsPlayerAtEffectiveMaxLevel()`; if the function doesn't exist, `UnitLevel("player") >= GetMaxLevelForPlayerExpansion()`. `UnitXPMax` is not used: it can read 0 for a moment when entering the world.
- **Level reached during the session**: Blizzard's bars are given back at once and again 1.5 s later, once Blizzard has rearranged its bars, then a chat message says DailyXPBar is inactive.
- **Login at the max level**: DailyXPBar falls asleep on its first update, before changing anything, without a message. It saves no data.
- **XP disabled** (`IsXPUserDisabled`) is not the max level: the player can enable XP again, so DailyXPBar keeps listening and only hides itself.

### XP pace

- **Play clock**: DailyXPBar keeps its own clock per character, in seconds (`playTime`). It runs while the character is online, not AFK (`UnitIsAFK("player")`), and can gain XP (not at the max level, not with XP disabled). It moves forward on every update, using `GetTime()`; the tooltip reads it live. `PLAYER_FLAGS_CHANGED` (AFK on or off) triggers an update; `PLAYER_LOGOUT` (logout or `/reload`) adds the last seconds before the saved variables are written, and rounds the clock to the second.
- **Gains**: every XP gain counted in today's total is also recorded with the clock time it happened at, to the second (`recentGains`). Gains out of the window are dropped when a new one is recorded.
- **Pace** = XP of the gains of the last 1,800 s of the clock × 3,600 / measured time, where measured time = min(clock, 1,800 s). Nothing is shown below 300 s.
- **Estimate** = XP left in the level / pace, rounded to the minute.
- **XP found at login**: the first update of a session finds the XP gained while DailyXPBar wasn't running, after a game crash (the saved variables weren't written) or with the addon disabled. It counts in today's total but not in the pace, since the clock didn't run during that time.
- The pace doesn't depend on the day: the daily reset and `/dxp reset` leave it alone.

### Time per level

- **Start of the level**: when a level is reached, its number and the time of the play clock (`playTime`, see [XP pace](#xp-pace)) are saved (`levelStart`). At the next level, the difference gives the time played.
- **Not announced**: a level whose start wasn't seen, two levels gained at once (the time of each is unknown), and any level while DailyXPBar is disabled (`/dxp off`; the timing goes on).
- **XP or level gained without DailyXPBar** (game crash, addon disabled): the first update of a session that finds an XP or level different from the last known ones drops `levelStart`, since part of the level wasn't timed.
- **Max level**: the message comes just before DailyXPBar goes to sleep.

### Rested XP

- **Time until full** (resting only, `IsResting()`) = (maximum × `max` − `rested`) / `max` / speed. Within 1 XP of the maximum, rested XP is full (rounding); more than 1 XP above it, the maximum isn't the expected one and there is no estimate.
- **Speed and maximum**: 5% of the level per 8 hours and 150% of the level, both multiplied by `1 + 0.04 × rank` of the Well Rested perk. The speed was checked in game at rank 3: 2,994 XP gained in about 3 h 10 min offline at level 48 (135,100 XP), that is 5.6% per 8 hours.
- **Rank of the perk**: `C_Traits.GetNodeInfo(configID, 110301).currentRank`, where `configID` is `C_Traits.GetConfigIDByTreeID(1188)` (Adventure tree; the spell of the perk is 1225478). It is read each time the tooltip shows, so a change of rank applies at once. Without a `configID`, the account has no Legacy tree yet: rank 0.
- **Pitfall**: at `PLAYER_LOGOUT`, the character has already left the world (`PLAYER_LEAVING_WORLD`). A first version read rested XP there to measure the speed, and never saved anything.

### Quests to turn in

- **Quests**: the entries of the log (`C_QuestLog.GetNumQuestLogEntries`, `C_QuestLog.GetInfo`). A quest counts if `C_QuestLog.ReadyForTurnIn(questID)` is true and `GetQuestLogRewardXP(questID)` gives more than 0 XP. A header of the log has no quest ID: `ReadyForTurnIn` fails on it, and it is left out, like any entry that can't be read.
- **XP**: the first value of `GetQuestLogRewardXP`, the total XP of the reward, which the quest log shows. Checked in game: it equals the second value, the base XP.
- The log is read each time the tooltip shows, and when it is refreshed while the mouse stays over the bar. No data is saved.

### Themes

`Themes.lua` describes each theme: texture of the fills; frame, a backdrop of the game (`BackdropTemplate`: edge texture and size, how far it sticks out of the bar), otherwise the thin dark border; ticks (color, width in pixels); spark or not; and its preset of settings. Retro JRPG uses textures of the game's tooltips: `UI-Tooltip-Border` for the frame, `UI-Tooltip-Background` for the fills.

- **Choosing a theme** sets its preset through the settings of the panel (`SetValue`), so that the controls show the new values: font, text size, ticks, height, background opacity and the five colors. A setting it doesn't give goes back to its default; a setting the panel couldn't register is written directly.
- **Without backdrops**, Retro JRPG keeps the thin dark border.
- The frame sits outside the bar: at the bottom of the screen, its bottom edge can be cut off.

### Saved data

Account-wide settings (`## SavedVariables: DailyXPBarSettings`), colors in the `AARRGGBB` format of the game's settings. Only `RRGGBB` is used; an invalid color goes back to the default color, and so does any other invalid setting.

```lua
DailyXPBarSettings = {
  theme             = "classic",  -- "classic" or "jrpg" (Retro JRPG)
  textPercent       = true,       -- text: percentage
  textXP            = false,      -- text: XP in the level
  textRemaining     = false,      -- text: XP left
  textOnHover       = false,      -- text only on hover
  fontSize          = 13,         -- text size, 8 to 16
  font              = "friz",     -- font: "friz" (Friz Quadrata), "liberation" (Liberation Sans),
                                  --   "arialn" (Arial Narrow), "morpheus", "skurri"
  tickStep          = 10,         -- a tick every 5, 10 or 25%; 0: no ticks
  barHeight         = 110,        -- height, 50 to 300% of Blizzard's XP bar
  backgroundOpacity = 50,         -- opacity of the background, 0 to 100%
  colorText         = "ffffffff", -- text (white)
  colorBefore       = "ff94008c", -- XP before today (purple)
  colorToday        = "ff1acc4d", -- XP gained today (green)
  colorRested       = "ff0063e0", -- rested XP (blue)
  colorBackground   = "ff000000", -- background (black)
}
```

The settings use the game's native `Settings` API: `RegisterVerticalLayoutCategory`, `RegisterAddOnSetting`, `CreateDropdown`, `CreateCheckbox`, `CreateSlider` and `CreateColorSwatch`, with section headers (`CreateSettingsListSectionHeaderInitializer`). The text of the next day's header is computed again each time the panel shows it (`customNameUpdateFunc`). Without section headers, the panel has no headers; a control the game can't create is left out, and the others remain.

Character data (`## SavedVariablesPerCharacter: DailyXPBarDB`):

```lua
DailyXPBarDB = {
  dayEnd     = 1796875200,   -- end of the day: next reset (2026-12-10 04:00 UTC), in time() seconds
  startLevel = 23,           -- level at the start of the day
  startXP    = 9325,         -- XP in the level at the start of the day
  gainedXP   = 14210,        -- XP gained since the start of the day
  lastLevel  = 24,           -- last known state (to compute gains)
  lastXP     = 5850,
  lastMaxXP  = 25000,
  playTime   = 52380,        -- play clock of the pace, in seconds (AFK and offline excluded)
  recentGains = {            -- gains of the last 30 minutes of play: clock time, XP
    { at = 50710, xp = 350 },
    { at = 52105, xp = 4250 },
  },
  levelStart = {             -- level timed from its start: level, play clock when it was reached
    level = 24, at = 48210,
  },
}
```

### Calculation rules

Notation: `xp = UnitXP("player")`, `max = UnitXPMax("player")`, `lvl = UnitLevel("player")`, `rested = GetXPExhaustion() or 0`.

- **New day**: when `time()` reaches `dayEnd`, the starting point becomes the current state, `gainedXP` goes back to 0 and `dayEnd` moves to the next reset. This is checked at load, on every update, and by a timer set to `dayEnd`. `dayEnd` is `time() + C_DateAndTime.GetSecondsUntilDailyReset()`, rounded to the minute; failing that, the next midnight.
- **Total**: at the same level, `gain = xp - lastXP`; at a higher level, `gain = (lastMaxXP - lastXP) + xp`.
  - A negative gain at the same level is a transient state while levelling up: it is ignored, without updating the last state.
  - If several levels are gained at once, the total is approximate.
- **Consistency when entering the world**: if the level or XP are below the starting point (restored character), a new starting point is created.
- **Zones** (as a fraction of the bar):

| Situation | Purple | Green | Blue (rested) |
|---|---|---|---|
| `lvl == startLevel` | `startXP / max` | `(xp - startXP) / max` | `min(rested, max - xp) / max` |
| `lvl > startLevel` | `0` | `xp / max` | `min(rested, max - xp) / max` |

- **Ticks**: textures in the color of the theme (Classic: white at 25% opacity; Retro JRPG: black at 70%, twice as thick), `100 / step − 1` of them (9 for 10%), placed at `width × i × step / 100` on the text frame (above the fills, `ARTWORK` layer under the text in `OVERLAY`). They are created as needed, and the extra ones are hidden. Their thickness is rounded to a whole number of screen pixels (`PixelUtil.GetNearestPixelSize`, at least 1). They are moved when the bar changes size (`OnSizeChanged`), the step or the theme changes, and checked on every redraw.
- **Look**: the fills use the texture of the theme (Classic: `Interface\TargetingFrame\UI-StatusBar`). A frame between the fills and the text holds the relief, the border and the spark.
  - **Relief**: two vertical gradients (`SetGradient`), each covering half of the bar: white from 0 to 15% opacity towards the top, black from 30 to 0% opacity towards the bottom. Without `CreateColor`, or if `SetGradient` fails, there is no relief.
  - **Border**: four black lines at 80% opacity along the inside edges, as thick as the ticks. In Retro JRPG, the frame of the theme replaces them.
  - **Spark**: the cast bar's spark (`Interface\CastingBar\UI-CastingBar-Spark`, `ADD` blending), 12 wide and twice as tall as the bar, centered on the end of the current XP. It is hidden at 0% and at 100%, and in Retro JRPG.
  - **Text**: a black drop shadow (offset 1, −1) rather than an outline, which looks jagged at small sizes. Friz Quadrata is the game's standard font (`STANDARD_TEXT_FONT`), Arial Narrow its font for numbers (`Fonts\ARIALN.TTF`), Morpheus that of quest titles and mail (`Fonts\MORPHEUS.TTF`), Skurri that of damage numbers (`Fonts\SKURRI.TTF`). The game has no plain sans-serif font like Arial: Liberation Sans, designed with the same metrics as Arial, comes with the addon (`Fonts\LiberationSans-Regular.ttf`, version 2.1.5). If the game can't load the font, the text falls back to `GameFontHighlightSmall`.

### Events

`PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP`, `UPDATE_EXHAUSTION`, `PLAYER_UPDATE_RESTING`, `DISABLE_XP_GAIN`, `ENABLE_XP_GAIN`, `UPDATE_FACTION` and `PLAYER_FLAGS_CHANGED` (for the player only: AFK) trigger an update **delayed by 0.3 s**. The delay groups events that come close together and lets the state settle while levelling up. `PLAYER_LOGOUT` saves the play clock of the pace. Events are registered carefully: an event unknown to the client doesn't prevent loading. At the max level, all events are unregistered (see [Max level](#max-level)).

---

## Development

```
WoW-Forever-DailyXPBar/
├── README.md
├── CHANGELOG.md              ← changes of each version
├── LICENSE
├── .luacheckrc               ← Luacheck configuration (static analysis)
├── .github/
│   ├── workflows/
│   │   └── build.yml         ← CI: Luacheck, tests, zip, GitHub release, CurseForge
│   └── luacheck-matcher.json ← Luacheck warnings as annotations of the CI
├── scripts/
│   ├── package.sh            ← builds the addon zip in dist/
│   ├── changelog.sh          ← prints a version's section of CHANGELOG.md
│   └── curseforge.sh         ← uploads the zip to CurseForge
├── media/
│   ├── DailyXPBar.jpeg       ← original logo (1024 × 1024)
│   └── logo.png              ← logo of this README
├── DailyXPBar/               ← folder to copy into Interface\AddOns
│   ├── DailyXPBar.toc        ← metadata and load order of the files
│   ├── Icon.tga              ← icon in the game's AddOns list (64 × 64, transparent)
│   ├── Fonts/
│   │   ├── LiberationSans-Regular.ttf ← font like Arial (Liberation Fonts 2.1.5)
│   │   └── LiberationSans-LICENSE.txt ← its license (SIL Open Font License 1.1)
│   ├── Locales/
│   │   ├── enUS.lua          ← English strings (default)
│   │   └── frFR.lua          ← French translation
│   ├── Core.lua              ← shared state, careful API reads, number formatting
│   ├── Data.lua              ← the day and its saved data
│   ├── Pace.lua              ← XP pace over the last 30 minutes of play
│   ├── LevelTime.lua         ← play time of each level, in the chat
│   ├── Rest.lua              ← rested XP: time until full
│   ├── Quests.lua            ← XP of the quests to turn in
│   ├── Themes.lua            ← themes of the bar: look, font and colors to start with
│   ├── Bar.lua               ← the bar: fills, look, ticks, settings, text, tooltip
│   ├── BlizzardBars.lua      ← placement over Blizzard's bars, Edit Mode
│   ├── Options.lua           ← settings panel
│   ├── Diagnostics.lua       ← /dxp diag
│   └── Main.lua              ← update loop, max level, /dxp commands, events
└── tests/                    ← tests outside the game (simulated WoW API)
    ├── wowmock.lua
    └── test_dailyxpbar.lua
```

The files share the addon table (`local ADDON_NAME, ns = ...`) and only create the globals WoW requires: the saved variables, the `/dxp` command and the `DailyXPBarFrame` frame.

**Translations**: every displayed string is in `Locales/enUS.lua`. A translation is a file that only applies on its client language (`GetLocale()`) and replaces the strings it defines; missing strings stay in English. Add the file to `DailyXPBar.toc` after `enUS.lua`.

**Tests**: they load the addon with Lua 5.1, the version used by WoW, in the order of the `.toc`, with a simulated WoW API. They replay the main scenarios: login, XP gain, rested XP, level up, `/reload`, next day, daily reset, commands, secret values, XP disabled, max level (reached during the session or at login), XP pace (AFK, sliding window, logout, XP found at login), time until fully rested (with and without the Well Rested perk), quests to turn in (unreadable reward or entry, missing functions), play time of each level, Edit Mode, tracked reputation, missing Blizzard bar, settings panel, settings of the bar (parts of the text, text on hover, text size, font, ticks, height, background opacity, invalid values), themes (look, preset through the panel, changes kept, back to Classic, without backdrops), look of the bar (relief, border, spark), French client. They also check that the French translation has the same strings and placeholders as English, that the icon declared in the `.toc` is a 64 × 64, 32-bit TGA, and that Liberation Sans is a TrueType file of the addon, with its license.

Install Lua 5.1 with `sudo apt install lua5.1`, then run them from the repository root:

```bash
lua5.1 tests/test_dailyxpbar.lua
```

**Static analysis**: [Luacheck](https://github.com/lunarmodules/luacheck) checks the Lua code: undefined or accidental global variables, unused variables, shadowing, line length. Its configuration, `.luacheckrc`, lists the game functions the addon uses: add a new one there when the addon starts using it. Install it with `sudo apt install lua-check` (or `luarocks install luacheck`), then run it from the repository root:

```bash
luacheck .
```

Bump `## Version` in `DailyXPBar.toc` on every change to the addon's files (`DailyXPBar` folder): `/dxp diag` shows the version, which tells which version is loaded in game. Describe the change for players in the version's section of [CHANGELOG.md](CHANGELOG.md) (`## 1.1.0`). A change to the tests, the CI or the documentation alone doesn't need a new version. Versions follow [semantic versioning](https://semver.org/): the last number goes up for a fix (1.0.3), the middle one for a new feature (1.1.0), the first one for an incompatible change (2.0.0).

### Release

The [Build](.github/workflows/build.yml) workflow runs Luacheck and the tests, checks that `CHANGELOG.md` has a section for the version, and builds the zip on every push and pull request. The zip is attached to the run, as `DailyXPBar-<version>-<branch>.zip` in its artifacts. It contains the `DailyXPBar` folder and the license. `<branch>` is the branch name, normalized: lowercase, `a-z` and `0-9` kept, anything else turned into `-`, cut to its first 8 characters (`feature/Max-Level` gives `feature`). The zip of a release has no suffix: `DailyXPBar-<version>.zip`.

To publish a version:

1. Set the version in `## Version` of `DailyXPBar.toc` and in "Current version" at the top of this README, and describe it in its `## <version>` section of `CHANGELOG.md`.
2. Merge into `main`, then tag and push the tag: `git tag v1.1.0 && git push origin v1.1.0`.
3. The workflow checks that the tag matches both versions, that the changelog has the section, and that CurseForge accepts the token and knows the game version. Then it creates the GitHub release with the zip, and the section as notes, and uploads the same zip to [CurseForge](https://www.curseforge.com/wow/addons/dailyxpbar) as a release, with the section as changelog (Markdown).

**CurseForge**: `scripts/curseforge.sh` uploads the zip. The game version is WoW Forever's, from `## Interface` in `DailyXPBar.toc`: `16001` gives `1.60.1`. The upload needs a CurseForge API token, created in the [author settings](https://authors.curseforge.com/#/settings/api-tokens) and saved as the `CF_API_TOKEN` secret of the GitHub repository (Settings > Secrets and variables > Actions). Without the secret, or if CurseForge doesn't know the game version, the workflow stops before publishing anything. To check the token and the game version locally, without uploading (needs `curl` and `jq`): `read -rs CF_API_TOKEN && export CF_API_TOKEN && scripts/curseforge.sh`, then paste the token and press Enter: it doesn't show and stays out of the shell history. If the upload fails after the GitHub release, upload the zip of the release by hand, with `scripts/changelog.sh` for the changelog.

To build the zip locally (committed files only): `scripts/package.sh` writes `dist/DailyXPBar-<version>-<branch>.zip` for the current branch, and `scripts/package.sh ""` writes the release zip, without suffix.

### Still to verify in game

- [ ] Midnight doesn't reset the green zone.
- [ ] Online during the reset (05:00): the green zone starts again from zero, without a logout. At the first login after the reset, it does.
- [ ] Max level: `/dump UnitXP("player"), UnitXPMax("player"), IsPlayerAtEffectiveMaxLevel(), GetMaxLevelForPlayerExpansion()` on a max-level character gives `true` for the third value, or the character's level for the fourth one.
- [ ] Max level reached: the bar goes away, Blizzard's bars come back, and the chat says DailyXPBar is inactive.
- [ ] Height of the bar: taller, it grows upwards; the text, the ticks, the border and the spark follow.
- [ ] Quests to turn in: turning them in gives the XP of the tooltip.
- [ ] Retro JRPG: the frame fits around the bar, and the panel shows the font and colors of the theme once chosen.
- [ ] Liberation Sans: the text of the bar shows in this font (otherwise it falls back to the small font of the game).

---

## Ideas

- **XP of completed quests on the bar**: a fourth zone (yellow, for instance) showing the XP of the quests ready to turn in, which the tooltip already gives: "if I turn everything in, I reach 78%".
- **History of the last 7 days**: XP gained, levels and play time of each day, with a command or in the tooltip ("Yesterday: +1.2 levels in 2 h 10 min").
- **Reputation at the max level**: follow the reputation gained today instead of going to sleep. A big change: Blizzard's reputation bar has to be integrated.
- **LibDataBroker feed**: the pace or today's XP in Titan Panel, ChocolateBar and similar addons.
- **More languages** (German, Spanish...), to be reviewed by native players.

---

## License

[MIT](LICENSE). The Liberation Sans font in `DailyXPBar/Fonts` is under the [SIL Open Font License 1.1](DailyXPBar/Fonts/LiberationSans-LICENSE.txt).
