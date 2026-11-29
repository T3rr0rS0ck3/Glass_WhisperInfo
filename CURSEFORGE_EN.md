# Glass Forever - Whisper Info

**Who's whispering you? Class, level, guild and zone right in Glass' whisper windows, plus WIM-style buttons to invite, add friend, /who, ignore and copy the name.**

Whisper Info is a plugin for **Glass Forever**. It turns Glass' minimal whisper windows into something as handy as WIM, while keeping the Glass look. You see at a glance who you're talking to, and the most common actions are one click away.

---

## Features

### Who you're talking to
- **Class icon** in front of the name (size adjustable)
- **Level** in the difficulty color, **race**, **guild** and **zone**, plus "offline" when known
- Shown **on its own line** under the name or **directly in the title** after the name, so nothing is shown twice
- The class is left out of the text while the class icon shows it (or shown as text too, if you like)
- **Tooltip** with all the details: guild rank, guild note, friend, guild member, in your group, ignored, and where the info came from

### Buttons
- **Invite to group** (also Battle.net friends playing WoW)
- **Add as friend**
- **Who is this?** (`/who`)
- **Ignore** (click again to stop ignoring)
- **Copy name**
- Placed in a column on the **right side** of the window, in the Glass look; size adjustable, each button can be turned off
- The messages always move aside, so the buttons **never cover any text**

### Loads the info by itself
- When someone whispers you (or you whisper someone), the plugin looks them up with `/who` automatically
- The game only allows `/who` from addons right after a key press or click, so it goes out with your **next key press** – practically instantly
- The chat lines of these automatic lookups are hidden; your own `/who` stays visible
- No lookup for guild members (the guild roster already has everything) and at most every 15 minutes per person

### Uses every source it can
Guild roster, friends list, Battle.net friends' games, `/who`, your target, mouseover and group, and the whisper itself. What it learns is **remembered** (60 days by default, adjustable).

### Settings
A real settings page in the game's Options under **AddOns → Glass Forever → Whisper Info**, with its own logo: where the info is shown, class icon size, title font size, info font size, button size, single buttons, automatic `/who` and stored info.

### Languages
**English** and **German** (follows the game client's language).

---

## Commands

| Command | Description |
|---|---|
| `/gwi` | Open the settings |
| `/gwi bar` | Info line under the name on/off |
| `/gwi title` | Info in the title, after the name |
| `/gwi icon` | Class icon on/off |
| `/gwi auto` | Automatic `/who` for whispers on/off |
| `/gwi reset` | Delete the stored player info |

---

## Requirements

**Glass Forever** with whisper windows turned on (Glass Options → Messages → Whisper windows).

Whisper Info doesn't change any of Glass' files: it finds Glass' whisper windows and adds to them, so updating Glass doesn't break it.
