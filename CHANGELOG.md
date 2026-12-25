# Changelog

Changes of each version of DailyXPBar, newest first. Each section is also the changelog of the version on GitHub and CurseForge.

## 1.8.0

### New: themes

A new **Theme** setting, at the top of the **Bar** section, changes the look of the bar:

- **Classic**: the look you know, still the default.
- **Retro JRPG**: a 16-bit role-playing game window, navy with a white border, flat colors and blocks.

Choosing a theme also sets its font, ticks, height and colors. You can change them afterwards: your changes are kept.

### New font and defaults

**Liberation Sans**, a plain font like Arial, joins the fonts of the bar. The game has no such font: it comes with DailyXPBar.

For both themes, the text is now size 13 by default, and the bar 110% as tall as Blizzard's XP bar. Classic keeps Friz Quadrata; Retro JRPG uses Liberation Sans. Your current text size and height are kept: to switch, change them in the settings, choose a theme again, or click **Defaults**.

**After updating, restart the game**: a `/reload` isn't enough for this version.

## 1.7.0

### New: quests to turn in

The tooltip of the bar adds up the XP of the quests of your log that are complete but not turned in yet:

    Quests to turn in (2)          3,300 XP

The line only shows when a quest ready to turn in gives XP. The bar itself doesn't change.

`/dxp diag` checks that the game gives the reward XP of the quests.

**After updating, restart the game**: a `/reload` isn't enough for this version.

## 1.6.0

### New settings of the bar

In the **Bar** section of the settings:

- **Height of the bar**: from 50% to 300% of Blizzard's XP bar, 100% by default. A taller bar grows upwards, from the bottom of Blizzard's bar.
- **Font**: Friz Quadrata, like Blizzard's bar, Arial Narrow, sharper at small sizes, Morpheus or Skurri.

Under **Colors**, the new **Text** setting chooses the color of the text, white by default.

### Edit Mode

DailyXPBar now stays shown in Edit Mode, with its look and height, so you see where it goes. Drag the blue frame as usual to move it.

### Sharper text

The text of the bar has a soft drop shadow instead of a black outline, which looked jagged at small sizes.

## 1.5.0

### New: settings of the bar

A new **Bar** section in the settings (right-click on the bar, or `/dxp config`):

- **Text of the bar**: check what it shows: the percentage (as before), the XP (`11,825 / 25,000`), the XP left (`13,175 XP left`), or all of them. Today's XP and rested XP read as percentages when the percentage is checked, in XP otherwise.
- **Text only on hover**: the bar stays clean until the mouse is over it.
- **Text size**: from 8 to 16.
- **Ticks**: every 5%, 10% (as before) or 25%, or none.

Under **Colors**, the new **Background opacity** sets how dark the part of the bar still to earn is, from 0% (no background) to 100%. It was 50%, and still is by default.

Changes apply at once and are shared by all the characters of the account. The **Defaults** button restores them along with the colors.

### New look

- A light relief and a thin dark border frame the bar.
- A glowing spark marks the end of your current XP.

## 1.4.0

### New: time per level

When you reach a level, the chat tells how long it took:

    DailyXPBar: level 24 reached in 1 h 52 min of play time.

- **Only play time counts**: time spent AFK, offline or with XP gain disabled is left out.
- Only levels timed from start to finish are announced, so the first message comes at the second level you reach after this update.

**After updating, restart the game**: a `/reload` isn't enough for this version.

## 1.3.0

### New: time until fully rested

While you rest in an inn or a capital city, the tooltip shows how long until your rested XP is full:

    Rested XP           6,250 XP (25.0%)
    Fully rested in        about 8 d 8 h
    You are resting.

- You gain 5% of the level per 8 hours of rest, up to 150% of the level. Once rested XP is full, the tooltip says **Fully rested.**
- The **Well Rested** perk of your Legacy tree is taken into account: 4% faster per rank, with a maximum 4% higher.

### Other changes

- `/dxp diag` shows the rank of the Well Rested perk, with the rest speed and the maximum used.
- Durations of a day or more read in days and hours: `Level 25 in about 1 d 3 h`.

**After updating, restart the game**: a `/reload` isn't enough for this version.

## 1.2.0

- **Easier to read tooltip**: each label is on the left and its value on the right, and the lines are grouped in blocks (level, today, pace, rested XP) separated by a blank line. The "Today's XP" title is gone: the level comes first. The level you started the day at now has its own line, in the "today" block.
- The time of the next day (daily server reset) moved from the tooltip to the top of the settings (**Options > AddOns > DailyXPBar**, or right-click the bar), with the time left until then. Hover it to see how the day is counted. `/dxp` still shows it too.
- The colors of the settings are now under a **Colors** heading.

## 1.1.0

### New: XP pace

The tooltip now shows how fast you are levelling:

    Pace (last 30 min): 12,540 XP/h
    Level 25 in about 1 h 32 min at this pace

- The pace is the XP gained over your **last 30 minutes of play**, in XP per hour, with the time left to the next level at that pace.
- **Only play time counts**: time spent AFK, offline or with XP gain disabled is left out. The 30 minutes carry over across `/reload` and logouts.
- **All XP counts**: monsters, quests and exploration. Turning in several quests at once makes the pace jump for the next 30 minutes.
- The pace shows up after 5 minutes of play.

### Other changes

- `/dxp diag` also checks the AFK detection.

**After updating, restart the game**: a `/reload` isn't enough for this version.

## 1.0.2

First public release.

- XP bar showing your progress through the level, the XP gained today (since the daily server reset) and the rested XP.
- Tooltip with the details: XP gained today, XP left to the next level, rested XP, time of the next day.
- Settings to choose the colors of the bar, with a right-click on the bar or `/dxp config`.
- `/dxp` commands: summary of the day, reset of the day, compatibility check (`/dxp diag`), and Blizzard's bar back for the session (`/dxp off`).
- Goes inactive at the max level, giving Blizzard's bars back.
- English and French.
