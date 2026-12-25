<p align="center"><img src="Media/logo.png" width="160" alt="Glass Forever - Whisper Info"></p>

# Glass Forever - Whisper Info

A plugin for **Glass Forever** that turns its whisper windows into something like **WIM**: you see **who you're talking to** (class, level, race, guild, zone) and get **buttons to invite them, add them as a friend, look them up, ignore them and copy their name**.

## Features

- **Info bar under the name**: level (in the difficulty color), race, class (in the class color), guild and zone, plus "offline" when that's known
- **Class icon** in front of the name in the window's title
- **Detailed tooltip** on the bar: guild rank, guild note, friend, guild member, in your group, ignored, and where the information came from
- **Buttons** in the Glass look (gold icons with a dark outline):
  - Invite to group (also Battle.net friends who are playing WoW)
  - Add friend
  - Who (`/who`): fetches level, guild and zone
  - Ignore (click again to stop ignoring)
  - Copy name (Glass' copy window)
- **Loads the information by itself** when someone whispers you: the `/who` goes out with your next key press or click (the game only allows `/who` from addons after one of yours), and its chat lines are hidden
- **Uses every source it can**: your guild roster, your friends list, Battle.net friends' games, `/who`, your target, mouseover and your group, and the whisper itself
- **Remembers** what it learned (60 days by default, adjustable)
- **Info on its own line or in the title**, class left out of the text while the class icon shows it
- **Adjustable sizes**: class icon, title font, info font, buttons (buttons sit in a column on the right and never cover text)
- **Default channel per chat window**: give each chat tab its own channel (Say, Guild, Party, /1 …) – switch to the "Guild" tab and you type in guild chat. Set in the settings or by right-clicking a tab, saved per character; "Unchanged" leaves a window alone. Not changed in instances or combat (the game guards its chat there), set again when you're out.
- **Settings page** in the game's Options, under Glass Forever → Whisper Info
- **English and German**, following the game client's language
- **No changes to Glass**: the plugin finds Glass' whisper windows and adds to them, so updating Glass doesn't break it

## Requirements

- **Glass Forever** with whisper windows on (Glass Options → Messages → Whisper windows)

## Installation

1. Download the latest release zip (or the CurseForge file).
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so the folder structure is:
   ```
   Interface\AddOns\Glass_WhisperInfo\Glass_WhisperInfo.toc
   ```
3. Restart the game or type `/reload`.

To install from source, clone the repository into a folder named exactly `Glass_WhisperInfo`. WoW only loads the addon if the folder name matches the `.toc` file.

## Usage

Open a whisper window in Glass; the bar appears under the name.

| Command | Description |
|---|---|
| `/gwi` | Open the settings |
| `/gwi bar` | Info line under the name on/off (German: `leiste`) |
| `/gwi title` | Info in the title, after the name (German: `titel`) |
| `/gwi icon` | Class icon on/off |
| `/gwi auto` | Automatic `/who` for whispers on/off |
| `/gwi reset` | Delete the stored player information |

## Settings

Options → AddOns → Glass Forever → **Whisper Info**:

- Where the info is shown (own line, in the title, off), the class icon, the class as text, text size
- Button size
- Each button on its own
- Automatic `/who` for whispers, and hiding its chat lines
- How long player information is kept, and deleting it

## Notes

- There is no "Target" button on purpose: a secure button in Glass' window would block Glass from showing and hiding it in combat.
- In dungeons the game hides the text of messages from addons; whispers there don't trigger an automatic `/who`.

## Releasing

Push a tag like `v1.0.0`. The GitHub workflow builds the package with the BigWigs packager, creates a GitHub release and uploads it to CurseForge (needs `## X-Curse-Project-ID` in the `.toc` and the `CF_API_KEY` secret).
