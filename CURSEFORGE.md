# AutoClam Forever

**Automatically opens clams, coin purses, crates and unlocked lockboxes in your bags on WoW Forever.**

**TL;DR:** Kill things, loot clams, keep killing. Your containers open themselves in the background, the stuff worth keeping sealed stays sealed, and your last few bag slots are kept free for the drops that matter.

---

## Features

🐚 **Hands-free opening.** Clams, coin purses, sacks, crates and every other container that needs no key open on their own, one at a time, as soon as it's safe to do so.

🔐 **Lockboxes too, once they're unlocked.** AutoClam can't pick a lock, but the moment a rogue (or a key) opens one, it pops open like everything else.

🤝 **Safe for rogues who pick for others.** A lockbox that arrives still locked by mail, trade or from the guild bank belongs to someone else, so AutoClam never opens it, even after you pick it. Your own lockboxes still open once picked, and a box that comes back to its owner already unlocked opens as usual.

📋 **The Openables List.** All 239 containers WoW Forever can open, each set to **Open** or **Ignore**. Search it, filter it, flip any item with one click, remove what you never want touched, or add your own: type an item ID, shift-click a link, drag an item in, or pick from the containers in your bags.

💰 **Smart defaults.** 25 containers start on Ignore because they're usually worth more sealed or hold something you'll want to choose when to open: raid gem sacks, Love is in the Air gifts, and containers holding unique or Bind on Pickup loot. Change any of them in a click.

🎒 **Bag space you control.** Choose how many bag slots to keep free (0–20, default 4). Opening pauses below that so drops always have room, and resumes on its own when you make space. Profession bags don't count.

🦺 **Knows when to wait.** Never opens in combat, mid-cast, while stealthed, or with a vendor, mailbox, bank, auction house, trade or quest window open, so nothing gets sold or mailed by accident. Optionally, it can also hold off inside dungeons and raids, while grouped, or while a fishing pole is equipped so clams don't break your fishing rhythm.

🎨 **Two looks.** A stock Blizzard window, or an **EllesmereUI** theme that follows your EUI accent color and font.

---

## Getting Started

1. Install AutoClam Forever.
2. Log in. Auto-opening is on straight away.
3. If the game's **Auto Loot** is off, you'll get a reminder: every container would otherwise leave a loot window open for you to click. Type `/acf autoloot` or turn it on in *Options → Controls*.
4. Go kill something.
5. Type `/acf` to fine-tune things whenever you like.

---

## How It Works

### What gets opened

- **Everything on the Openables List set to Open**, as long as you meet its level requirement.
- **Locked boxes wait** in your bags until they're unlocked, then open automatically.
- **Other players' lockboxes stay sealed.** If a lockbox arrives still locked by mail, trade or from the guild bank, it's someone else's box: it's never opened automatically, even after you pick it. You'll get a chat line saying so once it's unlocked.
- **Items you add yourself** work exactly like the built-in ones. Gear and bags can't be added, since "opening" them would equip them.

### What doesn't

- **Anything set to Ignore.** Optionally, you get a chat line the first time an ignored container lands in your bags each session.
- **Anything the game refuses to open** (an out-of-season holiday gift, for example). After a few tries it's left alone until you level up or reload, so you won't see the same red error over and over.

### When it waits

| Situation | What happens |
| --- | --- |
| Fewer free bag slots than your setting | Pauses, tells you in chat, resumes when you make room |
| Bags completely full | Pauses until a slot frees up |
| In combat | Waits until combat ends |
| Casting, stealthed, or Shadowmelded | Waits until you're done |
| Vendor, mailbox, bank, auction house, trade, quest or gossip window open | Waits until you close it |
| Inside a dungeon or raid *(optional)* | Waits until you leave |
| In a group *(optional)* | Waits until you're solo |
| Fishing pole equipped *(on by default, can be turned off)* | Waits until you swap it out |

---

## Options

Open with `/acf`, the minimap button, or *Options → AddOns → AutoClam Forever*.

**General**
- Open containers automatically
- Bag slots to keep free (slider, 0–20)
- Only outside dungeons and raids
- Only when not in a group
- Keep opening with a fishing pole equipped
- Leave other players' lockboxes sealed
- Chat message when opening pauses for bag space
- Chat message when an ignored container lands in your bags
- Warn at login when Auto Loot is off
- Show minimap button
- Window theme: Blizzard or EllesmereUI

**Openables List**
- Search by name or item ID
- Show: All, Open, Ignore, or In my bags
- Open / Ignore toggle and remove button on every row
- Add by item ID, item link, drag and drop, or **Add from Bags**
- Restore Defaults

Settings and the list are account-wide, so every character shares them.

---

## Minimap Button

| Action | Effect |
| --- | --- |
| Hover | Status, why it's paused (if it is), containers waiting, free bag slots |
| Left-click | Turn auto-opening on or off |
| Right-click | Open the options window |

The icon goes grey when auto-opening is off and amber when containers are waiting on bag space.

---

## Commands

| Command | What it does |
| --- | --- |
| `/acf` or `/autoclam` | Open the options window |
| `/acf toggle` / `/acf on` / `/acf off` | Turn auto-opening on or off |
| `/acf add <item>` | Add an item as Open (item ID or shift-click a link) |
| `/acf ignore <item>` | Add or switch an item to Ignore |
| `/acf autoloot` | Turn on the game's Auto Loot |
| `/acf help` | List the commands |

---

## Compatibility

🟢 **WoW Forever** (1.60.1)

The container list comes straight from WoW Forever's own item data and is checked against each new game build.

Works alongside bag addons (Baganator, EllesmereUI Bags and others). If you also run another auto-opener (Open Sesame, GogoLoot's opening feature), turn one of them off so they don't race each other.

---

## Feedback & Source

Bugs and suggestions are welcome on [GitHub](https://github.com/kdim953/AutoClamForever/issues). The source is MIT licensed.

---

## Appreciation & History

AutoClam Forever is a fresh, lightweight take on a long line of auto-openers:

- pipsqueakcurse's [AutoClam](https://www.curseforge.com/wow/addons/autoclam), where the name comes from
- Gogo1951's [Open Sesame](https://www.curseforge.com/wow/addons/open-sesame), now part of [GogoLoot](https://www.curseforge.com/wow/addons/gogoloot). Its research into which containers are worth keeping sealed shaped the default Ignore list.

If you want speedy loot, roll automation and master looting too, GogoLoot does it all. If you just want your clams opened, you're in the right place.

*Happy as a clam.* 🐚
