# Changelog

Changes of each version of DailyXPBar, newest first. Each section is also the changelog of the version on GitHub and CurseForge.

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
