# AutoClam Forever

Opens clams, coin purses, crates and unlocked lockboxes in your bags for you, so
the stuff you pick up while killing things stops eating bag space. Built for
WoW Forever.

## Features

- **Opens containers automatically** in the background, one at a time, waiting
  for each loot window before the next.
- **Keeps bag slots free.** Choose how many (0–20, default 4). Opening pauses
  below that and resumes when you make room. Profession bags don't count.
- **Openables List.** Every container Forever can open (239 of them), each set to
  **Open** or **Ignore**. Raid gem sacks, holiday gifts and containers holding
  Bind on Pickup or unique loot start on Ignore so you can sell or trade them
  sealed. Add your own items by ID, item link, drag-and-drop, or "Add from Bags".
  Remove anything, and Restore Defaults puts it all back.
- **Holds off when it should:** in combat, while casting, stealthed, at a
  vendor, mailbox, bank, auction house or trade window, and optionally inside
  dungeons and raids, while grouped, or with a fishing pole equipped.
- **Leaves other players' lockboxes alone.** A lockbox that arrives still locked by mail,
  trade or from the guild bank (a rogue picking boxes for friends) is never opened
  automatically, even after it's picked. Boxes that come back already unlocked open as usual.
- **Auto Loot warning.** Without Auto Loot, every container leaves a loot window
  to click, so you're told at login. `/acf autoloot` turns it on.
- **Minimap button.** Left-click turns auto-opening on or off, right-click opens
  the options. The tooltip shows status and how many containers are waiting.
- **Two looks:** a stock Blizzard window, or the EllesmereUI theme, which uses
  EllesmereUI's skinning API and follows your EUI accent color and font.

## Commands

| Command | What it does |
| --- | --- |
| `/acf` or `/autoclam` | Open the options window |
| `/acf toggle`, `/acf on`, `/acf off` | Switch auto-opening |
| `/acf add <item>` | Put an item on the list as Open (ID or shift-clicked link) |
| `/acf ignore <item>` | Put an item on the list as Ignore |
| `/acf autoloot` | Turn on the game's Auto Loot |

## Data

`Data.lua` is generated from WoW Forever's item table (ItemSparse, build
1.60.1.71309, via wago.tools): every item flagged "<Right Click to Open>" that
can't be equipped, minus test items, the unobtainable "Level N" boxes and the
Season of Discovery block. The default Ignore choices follow the research behind
GogoLoot / Open Sesame by Gogo1951 (MIT).

## Credits

Inspired by pipsqueakcurse's [AutoClam](https://www.curseforge.com/wow/addons/autoclam)
and Gogo1951's [Open Sesame](https://www.curseforge.com/wow/addons/open-sesame).
